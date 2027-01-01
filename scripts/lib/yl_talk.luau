-- Talk to the captain at the helm, from anywhere aboard. E or X starts it, then the choices are buttons on screen.
local N=vise.native.call
local A=require("yl_actions")
local T={}
local t
-- The same buttons walk, jump or attack on foot: hold those back while talking (list from yl_lounge).
local held={0xD9D0E1C0,0x8FFC75D6,0xCEFD9220,0x972F8D1E,0x4D8FB4C1,0xFDA83190,0xB2F377E8,0xF19BE385,0xFEFAB9B4,0x07CE1E61,0xDE794E3E,0xE30CD707,0x4CF871D0}
local function down(button,key,control)
    return vise.input.pad_is_down(button) or vise.input.is_down(key) or N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,control)
end
function T.active() return t~=nil end
function T.stop()
    if t then A.clear(t) t=nil end
end
function T.start(now) T.stop() t={since=now,last=now,was={go=true,speed=true,back=true}} end
-- Returns a message to show, if any. Ends by itself when you leave the yacht or do nothing.
function T.step(p,captain,now,aboard)
    if not t then return end
    if not (if aboard~=nil then aboard else captain.near(p,2.6)) or now-t.last>15 then T.stop() return end
    for _,id in held do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,false) end
    local halted,speed=captain.state()
    local text=if halted then "Sail on" else "Stop here"
    local shown=A.show(t,text..speed,{{A.accept,text},{A.sleep,"Speed: "..speed},{A.cancel,"Back"}})
    local keys={go=down("A","ENTER",0xC7B5340A) or (shown and A.pressed(t,A.accept)),
        speed=down("X","X",0x6DB8C62F) or (shown and A.pressed(t,A.sleep)),
        back=down("B","BACKSPACE",0x156F7119) or (shown and A.pressed(t,A.cancel))}
    local hit
    for k,v in keys do if v and not t.was[k] then hit=k end end
    t.was=keys
    if not hit then return end
    t.last=now
    if hit=="back" then T.stop() return end
    return if hit=="go" then captain.halt(now) else captain.speed()
end
return T
