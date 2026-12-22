-- Minimal libraries of current time of development
local rpc = require("ipcRpcProtocol")
local serv = require("services")
local terminal = require("term")

-- Ask for the session PID from init process.
local sesPid = serv.getServicePID("session")

-- Develop a RPC proxy into session so we can talk to it
local session = rpc.proxy(sesPid)

-- Get terminal size
local w,h = session.getTerminalSize()

-- Make a buffer so we can draw stuff easily
local term = terminal.buff.new(w,h)

local n = 1

while true do
    term.write(tostring(n))
    session.flushBuffer(term.getBuffer())

    coroutine.yield("pullEvent","any")

    n = n + 1
end