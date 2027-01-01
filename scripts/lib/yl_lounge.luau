-- Resting on the Dibnah: lying down with the phone, and from there to sleep with an alarm. Nothing is decided, and no
-- time goes by, until the alarm is confirmed.
local N=vise.native.call
local Actions=require("yl_actions")
local Rest=require("yl_rest")
local View=require("yl_view")
local F=require("yl_fleet")
local Home=require("yl_home")
local I=require("yl_interior")
local L={}
local UNTIL={"morning","noon","evening","night"}
-- What would end the pose or start something else. The phone is in his hand already; a second one cannot be put away.
local OFF={0xD9D0E1C0,0x8FFC75D6,0xCEFD9220,0x972F8D1E,0x4D8FB4C1,0xFDA83190,0xB2F377E8,0xF19BE385,0xFEFAB9B4,0x07CE1E61,0xDE794E3E,0xE30CD707,0x4CF871D0}
local STAND_UP=0x3B24C470 -- of the pose itself, on the same button as our "back"
-- The first hour at least four from now.
local function suggest(hour)
    for i,wake in Home.wakes do if wake>=hour+4 then return i end end
    return 1
end
local function down(t,pad,key,control,line)
    return vise.input.pad_is_down(pad) or vise.input.is_down(key) or N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,control) or (line~=nil and Actions.pressed(t,line))
end
local function lines(t)
    local i=t.alarm
    if not i then return Actions.show(t,"rest",{{Actions.sleep,"Sleep"},{Actions.cancel,"Get up"}}) end
    local hour=Home.wakes[i]
    return Actions.show(t,i,{{Actions.down,string.format("Alarm   %d:00 %s",(hour+11)%12+1,if hour<12 then "am" else "pm")},
        {Actions.accept,"Sleep until "..UNTIL[i]},{Actions.cancel,"Back"}})
end
-- Every tick. Returns "stop" (broken off), "unavailable", "rise" (gets up), or nil while it goes on.
-- Once the alarm is confirmed t.wake is the hour, and t.confirmed when that was.
function L.step(t,h,now)
    if not h or (F.speed(h)>2.5 and not t.sailing) then return "stop" end
    if not t.berth then
        if not F.aboard(h,t.p) then return "stop" end
        t.close=Rest.seat(t,h,false)
        if not t.close then return "unavailable" end
        View.start(t,h,F,I.layout.dibnah)
        t.sat,t.limit=now,now+1800
    end
    local age=now-t.sat
    if not t.cam or (age>.5 and not N("CAMERA::IS_CAM_ACTIVE","i32->b",t.cam)) then return "stop" end
    for _,id in OFF do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,false) end
    if not Rest.seated(t) then return if t.lounging then "rise" elseif age>13 then "stop" else nil end
    if not t.lounging then
        t.since=t.since or now
        if now-t.since>.65 then
            View.start(t,h,F,t.close)
            t.lounging=true
        end
    end
    if vise.gameui.phone.is_open() then return "stop" end
    if now<t.sat+.4 then return nil end
    N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,STAND_UP,true)
    if not lines(t) then return "unavailable" end
    local up=down(t,"DPAD_UP","UP",Actions.up)
    local dn=down(t,"DPAD_DOWN","DOWN",Actions.down,Actions.down)
    local back=down(t,"B","BACKSPACE",0x156F7119,Actions.cancel)
    local yes=down(t,"A","ENTER",0xC7B5340A,Actions.accept)
    local sleep=down(t,"X","X",0x6DB8C62F,Actions.sleep)
    -- One press, one step: everything let go first.
    local free=t.armed
    t.armed=not (up or dn or back or yes or sleep)
    if not free then return nil end
    local i=t.alarm
    if back then
        if not i then return "rise" end
        t.alarm=nil
    elseif not i then
        if sleep or yes then t.alarm=suggest(N("CLOCK::GET_CLOCK_HOURS","->i32")) end
    elseif up or dn then t.alarm=(i-1+(if up then 1 else -1))%#UNTIL+1
    elseif yes then
        Actions.clear(t)
        t.wake,t.confirmed,t.lounging,t.limit=Home.wakes[i],now,nil,now+18
    end
    return nil
end
return L
