local lib = {}

function lib.getServicePID(service)
    return process.request(1,{req="getServicePID", svc=service})
end

return lib