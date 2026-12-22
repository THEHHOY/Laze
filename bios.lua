-- Laze Bootloader

local w,h = term.getSize()

term.setBackgroundColor(2^15)
term.clear()
term.setCursorBlink(false)

local timer = os.startTimer(5)

local function recovery()
    local sel = 1
    local options = {
        ["View Logs"] = function()
            
        end,
        ["reboot"] = function()
            os.reboot()
        end
    }
    local ev = {}
    while true do
        term.setBackgroundColor(0x8000)
        term.clear()
        term.setTextColor(0x2)
        term.setCursorPos(1,1)
        term.write("Laze Recovery")
        term.setCursorPos(1,2)
        term.write("Use , . - to navigate")
        term.setCursorPos(1,3)
        term.setTextColor(0x800)
        term.write(("-"):rep(w))
        local i = 1
        for text, fn in pairs(options) do
            if i == sel then
                term.setTextColor(0x200)
                if ev[2] == "-" then fn() end
            else
                term.setTextColor(0x800)
            end
            term.setCursorPos(1,i+3)
            term.write(text)
            i = i + 1
        end
        if ev[1] == "char" then
            if ev[2] == "," then
                sel = math.max(sel-1,1)
            elseif ev[2] == "." then
                sel = math.min(sel+1,2)
            end
        end
        ev = {coroutine.yield()}
    end
end

while true do
    local ev = {coroutine.yield()}
    if ev[1] == "timer" and ev[2] == timer then
        break
    elseif ev[1] == "char" and ev[2] == "r" then
        recovery()
    end
end

if fs.exists("system/kernel.lua") then
    local f = fs.open("system/kernel.lua","r")
    local code = f.readAll()
    f.close()
    local func, err = load(code, "=kernel")
    if not func then error(err) end
    func()
else
    error("Error while booting: kernel not found")
end

coroutine.yield("char")