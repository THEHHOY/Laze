local services = require("services")

syslog.debug("before")

local pid = services.getServicePID("popupd")

syslog.debug("after")

return function(title,body)
    syslog.debug("Sending popup")
    process.sendIPC(pid,{body=body,title=title})
end