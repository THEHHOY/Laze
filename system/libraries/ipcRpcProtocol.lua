local prot = {}

function prot.call(pid,func,...)
    local ret = process.request(pid,{func=func,arg={...}})
    if ret.type == "error" then error(ret.error)
    elseif ret.type == "succ" then return table.unpack(ret.returnValue) end
end

function prot.proxy(pid)
    return setmetatable({},{
        __index = function (_, k)
            return function(...)
                return prot.call(pid,k,...)
            end
        end
    })
end

return prot