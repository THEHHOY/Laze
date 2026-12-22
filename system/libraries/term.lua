-- THE terminal library.
-- You get easy support to draw for your apps

local term = {}
local buff = {}
term.buff = buff

-- Makes the buffer what you use to send to session
function buff.new(w,h)
    local buffer = {}
    local obj = {}

    local cursor = {1,1}
    local color = {colors.white,colors.black}

    function obj.blit(text, fg, bg)
        if not (#text == #fg and #text == #bg) then
            error("Arguments are different size", 2)
        end

        local x, y = cursor[1], cursor[2]
        local row = buffer[y]
        cursor[1] = x + #text

        if not row then return end

        local first = math.max(1, x)
        local last  = math.min(#row[1], x + #text - 1)
        if first > last then return end

        
        local i, j = first - x + 1, last - x + 1
        text, fg, bg = text:sub(i, j), fg:sub(i, j), bg:sub(i, j)

        buffer[y] = {
            row[1]:sub(1, first - 1) .. text .. row[1]:sub(last + 1),
            row[2]:sub(1, first - 1) .. fg   .. row[2]:sub(last + 1),
            row[3]:sub(1, first - 1) .. bg   .. row[3]:sub(last + 1),
        }
    end

    function obj.write(text)
        obj.blit(
            text,
            (colors.toBlit(color[1])):rep(#text),
            (colors.toBlit(color[2])):rep(#text)
        )
    end

    function obj.setCursorPos(x,y)
        cursor = {
            x,
            y
        }
    end

    function obj.getCursorPos(x,y)
        return table.unpack(cursor)
    end

    function obj.clearLine()
        buffer[cursor[2]] = {
            (" "):rep(w),
            (colors.toBlit(color[1])):rep(w),
            (colors.toBlit(color[2])):rep(w)
        }
    end

    function obj.clear()
        for y = 1, h do
            cursor[2] = y
            obj.clearLine()
        end
    end

    function obj.setBackgroundColor(clr)
        color[2] = clr
    end

    function obj.setTextColor(clr)
        color[1] = clr
    end

    function obj.getBuffer()
        return buffer
    end
    
    function obj.addBuffer(rawBuff)
        local x,y = cursor[1], cursor[2]
        for offset, line in ipairs(rawBuff) do
            obj.setCursorPos(x,y+offset-1)
            obj.blit(line[1],line[2],line[3])
        end
    end

    obj.clear()

    return obj
end

return term