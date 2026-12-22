local module = {}

local sandbox = require("sandbox")
module.sandbox = sandbox

local w,h = term.getSize()

local diffY = 0
local maxY = 0

local defaultStyle = {
    ["body"] = {
        ["background"] = colors.white,
        ["textColor"] = colors.black,
    },
    ["text"] = {
        ["background"] = colors.white,
        ["textColor"] = colors.black,
    },
    ["button"] = {
        ["background"] = colors.lightGray,
        ["textColor"] = colors.black,
    },
    ["textbox"] = {
        ["background"]= colors.gray,
        ["textColor"] = colors.white
    }
}

local pagedata = {
    eventHooks = {},
    page = {
        objs = {},
        style = {},
        title = "title",
        description = {},
        script = nil
    },
    pagewin = term,
    selectedTextBox = nil,
    origin = "system",
    pcid = 0
}

local function setColors(bg,tx)
    term.setBackgroundColor(bg)
    term.setTextColor(tx)
end

local function getColors(obj)
    local style = {}
    if obj.class and pagedata.page.style["."..tostring(obj.class)] then
        style = pagedata.page.style["."..tostring(obj.class)]
    elseif pagedata.page.style[obj.type] then
        style = pagedata.page.style[obj.type]
    elseif pagedata.page.style["body"] then
        style = pagedata.page.style["body"]
    elseif defaultStyle[obj.type] then
        style = defaultStyle[obj.type]
    else
        style = defaultStyle["body"]
    end
    return style.background, style.textColor
end

local function getBackground()
    term.write(tostring(defaultStyle["body"]["background"]))
    if pagedata.page.style["body"] then
        return pagedata.page.style["body"].background
    else
        return defaultStyle["body"]["background"] or 0x0
    end
end

local renderers = {}

renderers.text = function(obj,i)
    term.setCursorPos(obj.x or 1,obj.y or i)
    setColors(getColors(obj))
    term.write(obj.text)
end

renderers.button = function(obj,i)
    term.setCursorPos(obj.x or 1,obj.y or i)
    setColors(getColors(obj))
    term.write(obj.text)
end

renderers.textbox = function(obj)
    term.setCursorPos(obj.x,obj.y)
    setColors(getColors(obj))
    term.write(obj.text == "" and obj.placeholder or obj.text)
end

renderers.canvas = function(obj)
    obj.__internal.window.redraw()
end

renderers.picture = function(obj)
    paintutils.drawImage(obj.__internal.nfp,obj.x,obj.y)
end

local function clr()
    term.setCursorPos(1,1)
    term.setBackgroundColor(colors.black)
    term.clear()
end

function module.loadPage(page,pcid)
    page.style = page.style or {}
    page.title = page.title or "Document"
    pagedata.eventHooks = {}
    -- pagedata.win = window.create(term.current(),1,2,w,h-1)
    pagedata.page = page
    pagedata.selectedTextBox = nil
    pagedata.pcid = pcid or os.getComputerID()
    diffY = 0

    for _, obj in ipairs(page.objs) do
        if obj.type == "canvas" then
            obj.__internal = {
                window = window.create(pagedata.pagewin,obj.x,obj.y,obj.w,obj.h)
            }
            obj.__internal.window.write("Hello")
            if not obj.__internal.window then
                loadPage({
                    objs = {
                    {
                        type = "text",
                        text = "a canvas is unable to load.."
                    }}
                })
                return
            end
        elseif obj.type == "picture" then
            local p, err = protocol.download(pcid,obj.page)
            if not p then
                loadPage({
                    objs = {
                    {
                        type = "text",
                        text = "Error loading a picture:"
                    },
                    {
                        type = "text",
                        text = err
                    },},
                    title = "Error"
                })
                return
            end
            obj.__internal = {
                nfp = paintutils.parseImage(p)
            }
        end
    end

    if multishell then multishell.setTitle(multishell.getCurrent(), page.title) end

    if page.script then
        local func = sandbox.load(page.script)
        local error = false
        local cor = coroutine.wrap(function()
            xpcall(func,function(err)
                clr()
                print(debug.traceback(err))
                error = true
            end)
        end)
        cor()
        if error then
            os.pullEvent("char")
            loadPage({
                objs = {
                    {type="text",text="Continue by pressing [pause]"}
                },
                title = "Script Error"
            })
        end
    end
end

function module.render()
    term.setBackgroundColor(getBackground())
    term.clear()
    for i,a in ipairs(pagedata.page.objs) do
        a.y = a.y or i
        if a.y > maxY then
            maxY = a.y
        end
    end

    for i,a in ipairs(pagedata.page.objs) do
        a.y = a.y + diffY
        if renderers[a.type] and a.y > 0 then
            renderers[a.type](a,i)
        end
    end
end

local function isInText(x,y,obj)
    return y==obj.y and (x >= obj.x and x < (obj.x+#obj.text))
end

local function isInTextBox(x,y,obj)
    if #obj.placeholder > #obj.text then
        return y==obj.y and (x >= obj.x and x < (obj.x+#obj.placeholder))
    else
        return y==obj.y and (x >= obj.x and x < (obj.x+#obj.text))
    end
end

function module.handleEvent(ev)
    if ev[1] == "term_resize" then
        w,h = term.getSize()
        pagedata.pagewin.reposition(1,2,w,h-1)
    elseif ev[1] == "mouse_scroll" and diffY+ev[2] < 0 and diffY+ev[2] > maxY then
        diffY = diffY + ev[2]
    end
    if pagedata.eventHooks[ev[1]] then
        for i,a in pairs(pagedata.eventHooks[ev[1]]) do
            a(table.unpack(ev,2))
        end
    end
    local dmc = false -- "Did mouse collide?"
    for i,a in ipairs(pagedata.page.objs) do
        if a.type == "button" then
            if ev[1] == "mouse_click" then
                if isInText(ev[3],ev[4],a) then
                    dmc = true
                    if a.web and a.page then
                        loadWeb(a.web,a.page)
                    elseif pagedata.eventHooks["button"] then
                        
                        for i,a2 in ipairs(pagedata.eventHooks["button"]) do
                            a2(a.id,ev[2])
                        end
                    end
                end
            end
        elseif a.type == "textbox" then
            if ev[1] == "mouse_click" then
                if isInTextBox(ev[3],ev[4],a) then
                    dmc = true
                    pagedata.selectedTextBox = a
                end
            elseif ev[1] == "char" then
                if pagedata.selectedTextBox == a then
                    a.text = a.text .. ev[2]
                end
            elseif ev[1] == "key" then
                if pagedata.selectedTextBox == a then
                    if ev[2] == keys.backspace then
                        a.text = a.text:sub(1,-2)
                    elseif ev[2] == keys.enter then
                        pagedata.selectedTextBox = nil
                        if pagedata.eventHooks["textbox_enter"] then
                            for i,a2 in ipairs(pagedata.eventHooks["textbox_enter"]) do
                                a2(a.id,a.text)
                            end
                        end
                    end
                end
            end
        end
    end
    if ev[1] == "mouse_click" and not dmc then
        pagedata.selectedTextBox = nil
    end
    
end

sandbox.registerApi("document",{
    getElementById = function (id)
        for i, a in ipairs(pagedata.page.objs) do
            if a.id == id then
                return a
            end
        end
    end,
    addElement = function(element)
        table.insert(pagedata.page.objs,element)
    end,
    removeElementById = function(id)
        for i,a in ipairs(pagedata.page.objs) do
            if a.id == id then
                table.remove(pagedata.page.objs,i)
            end
        end
    end,
    getPage = function()
        return pagedata.origin
    end,
    redirect = function(web,page)
        loadWeb(web,page)
    end,
    getCanvasFromId = function(id)
        for i, a in ipairs(pagedata.page.objs) do
            if a.id == id and a.type == "canvas" then
                return a.__internal.window
            end
        end
    end
})

sandbox.registerApi("event",{
    hook = function(event,callback)
        local e = pagedata.eventHooks[event]
        if e then
            table.insert(e,callback)
        else
            pagedata.eventHooks[event] = {
                callback
            }
        end
    end,

    startTimer = os.startTimer,

    cancelTimer = os.cancelTimer
})

sandbox.registerApi("style",{
    get = function(class)
        return pagedata.page.style["."..tostring(class)]
    end,
    set = function(class,style)
        pagedata.page.style["."..tostring(class)] = style
    end,
    getElement = function(element)
        return pagedata.page.style[element]
    end,
    setElement = function(element)
        return pagedata
    end
})

--[[sandbox.registerApi("serialize",{
    serialize = textutils.serialize,
    serializeJSON = textutils.serializeJSON,
    unserialize = textutils.unserialize,
    unserializeJSON = textutils.unserializeJSON
})]]

return module