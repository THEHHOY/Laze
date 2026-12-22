-- Loads bimg images and makes em into an buffer

local bimg = {}

function bimg.load(filename,nfs)
    local fs = nfs or fs

    if not fs.exists(filename) then return nil end

    local obj = {}
    local image = {}

    local file = fs.open(filename,"r")
    local data = file.readAll()
    file.close()
    
    local parsed = serialisation.unserialise(data)

    if not parsed then return nil, "Not a valid lua table" end
    if type(parsed) ~= "table" then return nil, "Not a valid lua table" end
    
    image = parsed[1]

    function obj.getBuffer()
        return image
    end

    return obj
end

function bimg.toBuffer(data)
    return data[1]
end

return bimg