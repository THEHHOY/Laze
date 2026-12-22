local KERNEL = {}

local arg = {
    logTraceback = false,
    disableDebugLog = false
}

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

local syscalls = {}
local currentPID = 0

local packagePath = {
    "system/libraries/*.lua",
    "~/*.lua"
}

function registerSyscall(name,user,fn)
    syscalls[name] = {user,fn}
end

local w,h = term.getSize()

local processes = {}

local function center(txt,y)
    term.setCursorPos(w/2-#txt/2,y)
    term.write(txt)
end

local function deepcopy(tbl)
    local out = {}
    if type(v) == "table" then
        for k,v in pairs(tbl) do
            if type(v) == "table" then
                out[k] = deepcopy(v)
            else
                out[k] = v
            end
        end
    else
        out = tbl
    end
    return out
end

local function serialise(val, tab)
    local out = "";
    tab = tab or 0
    if type(val) == "table" then
        if next(val) ~= nil then
            out = "{\n"
            for k,v in pairs(val) do
                out = out .. ("%s[%s] = %s,\n"):format(("  "):rep(tab+1),serialise(k,tab+1),serialise(v,tab+1))
            end
            out = out .. ("  "):rep(tab).."}"
        else
            out = out .. "{}"
        end
    elseif type(val) == "string" then
        out = ("\"%s\""):format(val)
    else
        out = tostring(val)
    end

    return out
end

local colors;

local function unserialise(str)
    local func, err = load("return "..str,"=serialization",nil,{colors = colors})
    if not func then return nil, err end
    local succ, err = pcall(func)
    if not succ then return nil, err end
    return err
end

local syslog = {}

do
    local f = fs.open("system.log", "w")
    local function impl(lvl, log)
        f.writeLine(("[%s] %s"):format(lvl,log))
        f.flush()
        if arg.logTraceback then
            f.write(debug.traceback().."\n")
            f.flush()
        end
    end

    local function makeLogType(type, custom, lArg)
        syslog[type] = function(msg)
            if arg[lArg] then return end
            impl(type,msg)
            if custom then custom() end
        end
    end

    makeLogType("info")
    makeLogType("debug",function()
        
    end,"disableDebugLog")
    makeLogType("warn")
    makeLogType("error")
    makeLogType("fatal",function()
        term.setBackgroundColor(0x8000)
        term.setTextColor(0x4000)
        center("Laze has encountered",h/2-1)
        center("a critical error. Please",h/2)
        center("contact support.",h/2+1)
        f.close()
        while true do coroutine.yield() end
    end)
end

syslog.info("Booting Laze Kernel")

-- center("Laze",h/2)

local vfs = {}

do
    function vfs.create(mPath)
        local function getVfsPath(path)
            return fs.combine(mPath,fs.combine(path)):gsub(".","/")
        end

        local function createWrapper(fsFunc)
            return function(path,...)
                return fsFunc(getVfsPath(path),...)
            end
        end

        local obj = {
            attributes = createWrapper(fs.attributes);
            open = createWrapper(fs.open);
            makeDir = createWrapper(fs.makeDir);
            delete = createWrapper(fs.delete);
            isDir = createWrapper(fs.isDir);
            exists = createWrapper(fs.exists);
            getSize = createWrapper(fs.getSize);
            list = createWrapper(fs.list);
            combine = fs.combine;
            getDir = fs.getDir;
            getName = fs.getName;
        }

        return obj
    end
end

local sharedVfsRef = vfs.create("shared")

local function snatchConsts(filePath)
    local f = fs.open(filePath,"r")
    local dat = f.readAll()
    f.close()
    local env = setmetatable({
        dofile = function()
            return {expect=function()end}
        end
    }, {__index=_G})
    local fn = load(dat,"consts",nil,env)
    fn()

    local ret = {}

    for key,value in pairs(env) do
        if type(value) == "number" then
            ret[key] = value
        else
            --syslog.log(key.." "..tostring(value))
        end
    end

    return ret
end

colors = snatchConsts("rom/apis/colors.lua")
do
    local color_hex_lookup = {}
    for i = 0, 15 do
        color_hex_lookup[2 ^ i] = string.format("%x", i)
    end

    colors.toBlit = function(color)
        local hex = color_hex_lookup[color]
        if hex then return hex end

        if color < 1 or color > 0xffff then error("Colour out of range", 2) end
        return string.format("%x", math.floor(math.log(color, 2)))
    end
end

local keys = snatchConsts("rom/apis/keys.lua")

local process = {}

--#region process
do
    local apis = {}

    function process.doSyscall(pid,name,...)
        local call = syscalls[name]
        if not call then error("Unknown Syscall: "..tostring(name)) end
        if call[1] >= processes[pid].level then
            return call[2](pid,...)
        end
    end

    function process.createEnv()
        local env = {
            error = error,
            setmetatable = setmetatable,
            getmetatable = getmetatable,
            string = deepcopy(string),
            table = deepcopy(table),
            pcall = pcall,
            xpcall = xpcall,
            math = deepcopy(math),
            coroutine = deepcopy(coroutine),
            colors = deepcopy(colors),
            keys = deepcopy(keys),
            pairs = pairs,
            ipairs = ipairs,
            type = type,
            os = {
                startTimer = os.startTimer,
                cancelTimer = os.cancelTimer,
                getComputerID = os.getComputerID
            },
            tostring = tostring,
            tonumber = tonumber,
            load = function(chunk,chunkName,_,env)
                if not chunk then error("No code chunk given.") end
                env = env or processes[currentPID].env
                chunkName = chunkName or chunk
                return load(chunk,chunkName,nil,env)
            end,
            deepcopy = deepcopy
        }

        for k,v in pairs(apis) do
            env[k] = deepcopy(v)
        end

        return env
    end

    function process.queueEvent(pid,ev)
        if processes[pid] then
            table.insert(processes[pid].evQueue,ev)
        else
            error("Process not found.") 
        end
    end

    function process.sendIPC(from,to,msg)
        syslog.debug("IPC from "..from.." to "..to)--.. " sent "..serialise(msg))
        --process.dumpInfo(from)
        process.queueEvent(to,{"ipc.message",from,msg})
    end

    function process.registerApi(name,api)
        apis[name] = api
    end

    function process.dumpInfo(pid)
        local p = processes[pid]
        syslog.debug("-- Info about PID:"..pid.." --")
        syslog.debug("Path: "..p.path)
        syslog.debug("Level: "..p.level)
        syslog.debug("EventQueue:")
        for k,v in pairs(p.evQueue) do
            syslog.debug(k..", "..serialise(v))
        end
        syslog.debug("-- EndInfo --")
    end

    function process.spawnProgram(path, level)
        if not fs.exists(path) then
            syslog.error(("Path %s doesnt exist"):format(path))
        elseif fs.isDir(path) then
            syslog.error(("Path %s is a directory"):format(path))
        end
        local f = fs.open(path,"r")
        local code = f.readAll()
        f.close()
        local env = process.createEnv()
        env.fs = vfs.create(fs.getDir(path))
        if level <= 1 then
            env.fsRoot = fs
            env.term = term
        end
        local func, err = load(code,"="..path,nil,env)
        if not func then error(err) end
        local proc = {
            func = func,
            env = env,
            cor = coroutine.create(function ()
                local trace;
                xpcall(func,function(err)
                    trace = debug.traceback(err)
                end)
                error(trace or "exit")
            end),
            ret = {},
            evQueue = {},
            level = level,
            path = path,
            pid = #processes + 1,
            sharedVfs = false,
            paused = false
        }
        debug.sethook(proc.cor,function()
            coroutine.yield("preempt")
        end,10000)
        processes[proc.pid] = proc
        syslog.debug("Program: "..path.." with pid:"..proc.pid.." has been launched succesfully")
        return proc.pid
    end

    function process.pause(pid,bool)
        processes[pid].paused = bool 
    end

    function process.resume(pid,ev,queueEvent)
        currentPID = pid
        local proc = processes[pid]
        if queueEvent then
            if not (proc.level > 2 and inputEvents[ev[1]]) then
                table.insert(proc.evQueue,ev)
            end
        end
        if proc.paused then return end
        if proc then
            local function proCrash(ret)
                if not ret[2]:find("exit") then
                    syslog.error(("Process with pid %d has crashed with error %s"):format(pid,ret[2]))
                    process.dumpInfo(pid)
                    for npid, nproc in pairs(processes) do
                        process.queueEvent(npid,{"process_crash",pid,ret[2]})
                    end
                else
                    syslog.debug(("Process with pid:%d exited successfully"):format(pid))
                    for npid, nproc in pairs(processes) do
                        process.queueEvent(npid,{"process_died",pid})
                    end
                end
                
                if pid == 1 then
                    syslog.fatal("INIT Process has crashed with an error")
                end

                table.remove(processes,pid)
            end

            if #proc.ret < 1 then
                local ret = {coroutine.resume(proc.cor)}
                if ret[1] then
                    proc.ret = ret
                else
                    proCrash(ret)
                end
            else
                if proc.ret[2] == "pullEvent" then
                    if #proc.evQueue > 0 then
                        if proc.ret[3] == "any" then
                            local ret = {coroutine.resume(proc.cor, table.remove(proc.evQueue,1))}
                            if ret[1] then
                                proc.ret = ret
                            else
                                proCrash(ret)
                            end
                        else
                            for i, v in ipairs(proc.evQueue) do
                                if v[1] == proc.ret[3] then
                                    local ret = {coroutine.resume(proc.cor, table.remove(proc.evQueue,i))}
                                    if ret[1] then
                                        proc.ret = ret
                                    else
                                        proCrash(ret)
                                    end
                                end
                            end
                        end
                    end
                elseif proc.ret[2] == "preempt" then
                    local ret = {coroutine.resume(proc.cor)}
                    if ret[1] then
                        proc.ret = ret
                    else
                        proCrash(ret)
                    end
                end
            end
        else
            error("Process does not seem to exist. SOMEHOW.")
        end
    end
end
--#endregion process

local settings = {}

local restrictedSettings = {
    ["password"] = true,
    ["systemApps"] = true
}

do
    local categories = {}

    if fs.exists("system/settings.table") then
        local f = fs.open("system/settings.table","r")
        local dat = f.readAll()
        f.close()
        local setting, err = unserialise(dat)
        if not setting then syslog.critical("Settings loading failed\n"..err) end
        categories = setting
    end

    local function save()
        local f = fs.open("system/settings.table","w")
        f.write(serialise(categories))
        f.close()
    end

    function settings.set(category,setting,value)
        if restrictedSettings[setting] and processes[currentPID].level > 2 then
            return nil
        end
        if not categories[category] then categories[category] = {[setting]=value} else
            categories[categories][setting] = value
        end
        save()
    end

    function settings.get(category,setting)
        if restrictedSettings[setting] and processes[currentPID].level > 2 then
            return nil
        end
        if not categories[category] then return nil end
        return categories[category][setting]
    end
end

process.registerApi("syscall", function(name,...)
    return process.doSyscall(currentPID, name, ...)
end)

process.registerApi("settings", {
    set = function(category,setting,value)
        if processes[currentPID].level <= 1 then
            settings.set(category,setting,value)
        end
    end,
    get = function(category,setting)
        if restrictedSettings[setting] and processes[currentPID].level > 1 then
            return nil
        else
            return settings.get(category,setting)
        end
    end
})

registerSyscall("launchApp",2,function(id,path,lvl)
    return process.spawnProgram(path,lvl)
end)

registerSyscall("shutdown",2,function(id,reboot)
    (reboot and os.reboot or os.shutdown)()
end)

registerSyscall("ipc.send",3,function(id,rec,msg)
    if not processes[rec] then syslog.debug(serialise(msg)) error("Destination is not a valid process") end
    process.sendIPC(currentPID,rec,msg)
end)

registerSyscall("queueEvent",1,function(id,pid,ev)
    process.queueEvent(pid,ev)
end)

registerSyscall("givePermissionToProcess", 1, function(id,pid,perm)
    if not processes[pid] then error("Process not found") end
    if perm == "sharedFS" then
        processes[pid].sharedVfs = true
        processes[pid].env.sharedFS = deepcopy(sharedVfsRef)
    else
        error("Permission not found..")
    end
end)

registerSyscall("pauseProc", 1, function(id,pid,bool)
    process.pause(pid,bool)
end)

process.registerApi("syslog",syslog)

process.registerApi("process",{
    sendIPC = function(rec,msg)process.doSyscall(currentPID,"ipc.send",rec,msg)end,
    request = function(rec,msg)
        process.doSyscall(currentPID,"ipc.send",rec,msg)
        while true do
            local ev = coroutine.yield("pullEvent","ipc.message")
            if ev[2] == rec then
                return ev[3]
            end
        end
    end
})

process.registerApi("serialisation",{
    serialise = serialise,
    unserialise = unserialise
})

process.registerApi("require", function(name)
    local name = name:gsub("%.","/")

    local proc = processes[currentPID]
    if not proc then syslog.critical("Process does not exist") end
    local parent = fs.getDir(proc.path)

    local path = nil

    for i,a in ipairs(packagePath) do
        local testPath = a:gsub("*",name)
        testPath = testPath:gsub("~",parent)
        syslog.debug("Testing requirePath: "..testPath)
        if fs.exists(testPath) then path = testPath break end
    end

    if not path then error("Module not found.") end

    local f = fs.open(path,"r")
    local data = f.readAll()
    f.close()

    local func, err = load(data,"=module."..name,nil,proc.env)
    if not func then error("Module load failed: "..err) end
    
    local succ, err = pcall(func,name,path)
    if not succ then error("Module call failed: "..err) end

    return err
end)

process.spawnProgram("system/programs/init.lua",0)

local cycleClock = os.startTimer(0.05)

-- error("BAD ACTOR!")

while true do
    local ev = table.pack(coroutine.yield())
    local queueEvent = true
    if ev[1] == "timer" and ev[2] == cycleClock then queueEvent = false cycleClock = os.startTimer(0.05) end
    for pid, proc in pairs(processes) do
        process.resume(pid,ev,queueEvent)
    end
end