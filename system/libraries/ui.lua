local paintutils = require("paintutils")

local ui = {}

local ev = {}
local term = {}

local function checkCollision(x,y,w,h)
    if ev[1] == "mouse_click" then
        local mx = ev[3]
        local my = ev[4]
        return (
            mx >= x and
            mx < x+w and
            my >= y and
            my < y+h
        )
    end
end

function ui.feedEvent(nev)
    ev = nev
end

function ui.loadBuffer(buff)
    term = buff
    paintutils.loadBuffer(buff)
end

function ui.button(attr)
    attr.w = attr.w or #attr.text
    attr.h = attr.h or 1
    paintutils.drawRectangle(attr.x,attr.y,attr.w,attr.h,attr.color)
    term.setCursorPos((attr.x+attr.w-1)/2-#attr.text/2,(attr.y+attr.h-1)/2-attr.h/2)
    term.write(attr.text)
    if checkCollision(attr.x,attr.y,attr.w,attr.h) then
        return true
    end
    return false
end

function ui.imageButton(attr)
    attr.w = attr.w or #attr.img[1]
    attr.h = attr.h or #attr.img
    term.setCursorPos(attr.x,attr.y)
    term.addBuffer(attr.img)
    if checkCollision(attr.x,attr.y,attr.w,attr.h) then
        return true
    end
    return false
end

-- TODO: More elements?

return ui