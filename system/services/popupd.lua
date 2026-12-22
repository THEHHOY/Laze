-- Laze popupMgr

local w,h = term.getSize()

local function round(n)
    return math.floor(n+0.5)
end

local function drawBox(title, body)
    local boxWidth = math.max(#body,#title,#("Accept Reject"))
    -- If width is 3 it will be 5 wide like: (# are pixels that are drawn with width) -###-

    -- Line -2
    term.setCursorPos(w/2-boxWidth/2,h/2-2)
    term.blit(
        ("\x81"..string.rep(" ",boxWidth).."\x82"),
        ("f"):rep(boxWidth+2),
        ("0"):rep(boxWidth+2)
    )
    -- Line -1
    term.setCursorPos(w/2-boxWidth/2,h/2-1)
    term.blit(
        (" "):rep(boxWidth+2),
        ("f"):rep(boxWidth+2),
        ("0"):rep(boxWidth+2)
    )
    term.setCursorPos(math.floor(w/2-#title/2)+1,h/2-1)
    term.write(title)
    -- Line 0
    term.setCursorPos(w/2-boxWidth/2,h/2)
    term.blit(
        (" "):rep(boxWidth+2),
        ("7"):rep(boxWidth+2),
        ("0"):rep(boxWidth+2)
    )
    term.setCursorPos(math.floor(w/2-#body/2)+1,h/2)
    term.write(body)
    -- Line 1
    term.setCursorPos(w/2-boxWidth/2,h/2+1)
    term.blit(
        (" "):rep(boxWidth+2),
        ("f"):rep(boxWidth+2),
        ("0"):rep(boxWidth+2)
    )
    term.setCursorPos(math.floor(w/2-13/2)+1,h/2+1)
    term.blit(
        "Accept Reject",
        "ffffff0ffffff",
        "8888880888888"
    )
    -- Line 2
    term.setCursorPos(w/2-boxWidth/2,h/2+2)
    term.blit(
        ("\x90"..string.rep(" ",boxWidth).."\x9F"),
        ("f"):rep(boxWidth+1).."0",
        ("0"):rep(boxWidth+1).."f"
    )
end

local function handleRequest(from,msg)
    if type(msg) ~= "table" then return end

    local body = msg.body
    local title = msg.title

    drawBox(body,title)
end

while true do
    local ev = coroutine.yield("pullEvent","ipc.message")
    syslog.debug("Popupd: Popup request accuired")
    handleRequest(ev[2],ev[3])
end