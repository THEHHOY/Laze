local rpc = require("ipcRpcProtocol")
local serv = require("services")
local terminal = require("term")

local ui = require("ui")
local bimg = require("bimg")

local sesPid = serv.getServicePID("session")

local session = rpc.proxy(sesPid)

local apps = {}

-- Create a buffer
local w,h = session.getTerminalSize()

local term = terminal.buff.new(w,h)
ui.loadBuffer(term)

local questionMark = bimg.load("questionMark.bimg").getBuffer()

local function refreshApps()
    apps = {}
    local appList = session.getApplications()
    for i, app in ipairs(appList) do
        local data = session.getApplicationInfo(app)
        table.insert(apps,{
            meta = data.meta,
            innerName = app,
            icon = data.icon or questionMark
        })
    end
end

refreshApps()

while true do
    local ev = coroutine.yield("pullEvent","any")

    if ev[1] == "term_resize" then
        w,h = session.getTerminalSize()
        refreshApps()
    end
    
    ui.feedEvent(ev)

    term.setBackgroundColor(colors.black)
    term.clear()

    local CELL_W = 8
    local cols = math.max(1, math.floor(w / CELL_W))
    local marginX = math.floor((w - cols * CELL_W) / 2)

    for i, app in ipairs(apps) do
        local col = (i-1) % cols
        local y = math.floor((i-1) / cols) * 3 + 1
        local x = marginX + col * CELL_W + math.floor((CELL_W - 3) / 2) + 1

        if ui.imageButton{
            img = app.icon,
            x = x,
            y = y
        } then
            session.launchApp(app.innerName)
        end

        local name = app.meta.displayName:sub(1, CELL_W - 1)
        term.setCursorPos(x + 1 - math.floor(#name / 2), y + 2)
        term.write(name)
    end

    session.flushBuffer(term.getBuffer())
end