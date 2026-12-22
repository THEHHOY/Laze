local lib = {}
local term;

function lib.loadBuffer(buff)
    term = buff
end

local function internalPixel(x,y,color)
    term.setCursorPos(x,y)
    term.blit(" ","0",colors.toBlit(color))
end

function lib.drawRectangle(x,y,w,h,color)
    local row = {
        (" "):rep(w),
        ("0"):rep(w),
        colors.toBlit(color):rep(w)
    }
    
    for l=1,h do
        term.setCursorPos(x,y+l-1)
        term.blit(row[1],row[2],row[3])
    end
end

function lib.setPixel(x,y,color) internalPixel(x,y,color) end

return lib