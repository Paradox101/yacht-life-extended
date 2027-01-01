-- The one thing you can do where you stand. With a context button it is a line of our own (yl_actions); otherwise, or
-- when that does not work, a prompt of VISE.
local ui=vise.gameui
local Actions=require("yl_actions")
local P={}
local own={}
local Lang=require("yl_lang")
local other=nil -- {id, text, made}
local function dropOther()
    local o=other
    other=nil
    if o and o.made==ui.generation() then pcall(ui.prompt_hide,o.id) end
end
function P.clear()
    Actions.clear(own)
    dropOther()
end
-- Call it every tick. Returns whether it shows, and whether it was pressed just now.
function P.poll(text,context)
    text=Lang.t(text)
    if not text or not ui.prompt or not ui.generation then P.clear() return false,false end
    local made=ui.generation()
    if other and (other.made~=made or other.text~=text) then P.clear() end
    if context then
        local first=own.actions==nil -- a button still down from before does not count
        if Actions.show(own,text,{{Actions.context,text}}) then return true,not first and Actions.pressed(own,Actions.context) end
    end
    Actions.clear(own)
    if not other then
        local ok,id=pcall(ui.prompt,text)
        if not ok or type(id)~="number" or id<=0 then return false,false end
        other={id=id,text=text,made=made}
        return true,false
    end
    local ok,pressed,lost=pcall(ui.prompt_pressed,other.id)
    if not ok or lost then P.clear() return false,false end
    if pressed then P.clear() end
    return true,pressed
end
return P
