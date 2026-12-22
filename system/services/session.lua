--                        **The Session**                              --
-- Launches the required processes for a session and will do more later

-- Also handles running applications tied to the session and the screen.

local inputEvents = {
    ["char"] = true;
    ["key"] = true;
    ["key_up"] = true;
    ["mouse_click"] = true;
    ["mouse_scroll"] = true;
    ["mouse_up"] = true;
    ["mouse_drag"] = true;
    ["modem_message"] = true;
}

local bimg = require("bimg")

local w, h = term.getSize()

local userPrograms = {}
local appSwitchOrder = {}

local function runProgramInUser(path,name,systemApp)
    local pid = syscall("launchApp",path,3)
    local obj = {
        pid = pid,
        path = path,
        displayName = name,
        permission = {},
        system = systemApp,
        paused = false,
        buff = {}
    }

    userPrograms[pid] = obj

    table.insert(appSwitchOrder,pid)

    return pid
end

local function runApplication(name,systemApp)
    local path = fs.combine("/programs/",fs.combine(name),"main.lua")
    local id = runProgramInUser(path,name,systemApp)
    syslog.debug("Launched: "..name)
    return id
end

local function bumpApplication(index)
    local pid = table.remove(appSwitchOrder,index)
    table.insert(appSwitchOrder,pid)
end

local bottom;
local homeButtonPos;
local backButtonPos;
local switchButtonPos;

local function resizeBottomBar()
    bottom = (" "):rep(w/2-2).."\x11 O ="..""..(" "):rep(w/2-1)
    homeButtonPos = bottom:find("O")
    backButtonPos = bottom:find("\x11")
    switchButtonPos = bottom:find("=")
end

resizeBottomBar()

local rpc = {
    flushBuffer = function(from,buffer)
        userPrograms[from].buff = buffer
    end,
    getTerminalSize = function(from)
        return w,h-1
    end,
    getApplicationInfo = function(from,app)
        local basePath = fs.combine("programs/",fs.combine(app))

        if not fsRoot.exists(basePath) then error("Application doesnt exist.") end

        local file = fsRoot.open(fs.combine(basePath, "app.table"),"r")
        local data = file.readAll()
        file.close()

        local metadata = serialisation.unserialise(data)
        if not metadata then error("Metadata is not valid") end

        local ico = bimg.load(fs.combine(basePath,"appico.bimg"),fsRoot)
        local icon;

        if ico then icon = ico.getBuffer() end

        return {
            meta = metadata,
            icon = icon
        }
    end,
    getApplications = function(from)
        return fsRoot.list("/programs/")
    end,
    launchApp = function(from,appname)
        runApplication(appname,false)
    end
}

local function handleIPC(from,msg)
    if type(msg) ~= "table" then return end
    if not userPrograms[from] then
        process.sendIPC(from,{type="error",reason="You are not my child"})
        return
    end
    if not rpc[msg.func] then
        process.sendIPC(from,{type="error",reason="Function does not exists"})
        return
    end
    local ret = {rpc[msg.func](from,table.unpack(msg.arg))}
    process.sendIPC(from,{type="succ",returnValue=ret})
end

local systemui = runApplication("system.ui",true)

local appSwitchMenu = false;

local selected = #appSwitchOrder

while true do
    if not appSwitchMenu then selected = #appSwitchOrder end
    local prg = userPrograms[appSwitchOrder[selected]]
    if prg then
        for i,a in ipairs(prg.buff) do
            term.setCursorPos(1,i)
            term.blit(table.unpack(a))
        end
    end
    term.setCursorPos(1,h)
    term.blit(
        bottom,
        ("0"):rep(#bottom),
        ("7"):rep(#bottom)
    )

    if appSwitchMenu and prg then
        term.setCursorPos(1,h)
        term.blit(
            (prg.paused and "C" or "P").."S".."<>",
            "0000",
            "7777"
        )
    end

    local ev = coroutine.yield("pullEvent","any")
    if ev[1] == "process_died" then
        if prg.pid ~= systemui then
            userPrograms[prg] = nil
            table.remove(appSwitchOrder,selected)
            selected = #appSwitchOrder
        else
            error("SystemUI is gone!")
        end
    elseif ev[1] == "ipc.message" then
        local msg = ev[3]
        handleIPC(ev[2],msg)
    elseif ev[1] == "mouse_click" then
        if ev[4] == h then
            if ev[3] == homeButtonPos then
                for id,pid in ipairs(appSwitchOrder) do
                    if pid == systemui then
                        bumpApplication(id)
                    end
                end
            elseif ev[3] == switchButtonPos then
                appSwitchMenu = not appSwitchMenu
                if not appSwitchMenu then
                    bumpApplication(selected)
                    selected = #appSwitchOrder
                end
            else
                if appSwitchMenu and prg then
                    if ev[3] == 1 then
                        prg.paused = not prg.paused
                        syscall("pauseProc",prg.pid,prg.paused)
                    elseif ev[3] == 2 then
                        if prg.pid ~= systemui then
                            userPrograms[prg] = nil
                            table.remove(appSwitchOrder,selected)
                            selected = #appSwitchOrder
                        end
                    elseif ev[3] == 3 then
                        selected = math.max(selected-1,1)
                    elseif ev[3] == 4 then
                        selected = math.min(selected+1,#appSwitchOrder)
                    end
                end
            end
        end
    elseif ev[1] == "term_resize" then
        w,h = term.getSize()
        resizeBottomBar()
    end
    
    if inputEvents[ev[1]] then
        syscall("queueEvent", appSwitchOrder[#appSwitchOrder], ev)
    end
end