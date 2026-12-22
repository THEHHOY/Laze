--                        **The Session**                              --
-- Launches the required processes for a session and will do more later

-- Also handles running applications tied to the session and the screen.

local bimg = require("bimg")

local w, h = term.getSize()

local userPrograms = {}

local focused;

local function runProgramInUser(path,name,systemApp)
    local pid = syscall("launchApp",path,3)
    local obj = {
        pid = pid,
        path = path,
        displayName = name,
        permission = {},
        system = systemApp,
        buff = {}
    }

    userPrograms[pid] = obj

    return pid
end

local function runApplication(name,systemApp)
    local path = fs.combine("/programs/",fs.combine(name),"main.lua")
    local id = runProgramInUser(path,name,systemApp)
    focused = id
    return id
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

while true do
    if userPrograms[focused] then
        local prg = userPrograms[focused]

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

    local ev = coroutine.yield("pullEvent","any")

    if ev[1] == "ipc.message" then
        local msg = ev[3]
        handleIPC(ev[2],msg)
    elseif ev[1] == "mouse_click" then
        if ev[4] == h then
            if ev[3] == homeButtonPos then
                focused = systemui
            end
        end
    elseif ev[1] == "term_resize" then
        w,h = term.getSize()
        resizeBottomBar()
    end
end