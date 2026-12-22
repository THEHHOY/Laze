local webPageEngine = require("webPageEngine")
local running = true

webPageEngine.sandbox.registerApi("settings",settings)
webPageEngine.sandbox.registerApi("exit",function()running=false;end)

webPageEngine.loadPage({
    objs = {
        {type="text", text="Setup",x=4,y=1},
        {type="text", text="Password:", x=2,y=3},
        {type="textbox", placeholder="    ", text="", x=13,y=3,id="nopwd"},
        {type="button", text="No password",x=2,5}
    },
    script = [[
        local pass = document.getElementById("nopwd")
        event.setHook("button",function(id)
            settings.set("user","password",false)
            exit()
        end)
        event.setHook("textbox_enter",function()
            settings.set("user","password",pass.text)
            exit()
        end)
    ]]
})

while running do
    webPageEngine.render()
    webPageEngine.handleEvent(coroutine.yield("pullEvent", "any"))
end

syscall("shutdown",true)