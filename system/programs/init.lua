local services = {}

local function runService(name,path)
    local pid = syscall("launchApp",path,1)
    syslog.info("Service "..name.." with pid:"..pid.." launched succesfully")
    services[name] = pid
end

runService("popupd","/system/services/popupd.lua")
--runService("test","/system/services/test.lua")
runService("session","/system/services/session.lua")

while true do
    local ev = coroutine.yield("pullEvent","any")
    
    if ev[1] == "ipc.message" then
        local msg = ev[3]
        if type(msg) == "table" then
            syslog.debug("Got a table")
            if msg.req == "getServicePID" then
                syslog.debug("Somebody get service pid \""..msg.svc.."\"")
                process.sendIPC(ev[2],services[msg.svc])
            end
        end
    elseif ev[1] == "process_crash" then
        for name,pid in pairs(services) do
            if ev[2] == pid then
                if name == "session" then
                    syslog.critical("Session has crashed unexpectedly")
                end
            end
        end
    end
end