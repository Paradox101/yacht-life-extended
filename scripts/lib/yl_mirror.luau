-- The mirror in the CB69's washroom: the game's own barber menu (hair, beard, make-up) where you stand. The plugin
-- yacht-mirror.asi speaks to it; every question is an event, and the answer comes a moment later.
-- The order of things, and what can go wrong, comes from Kerosene (MIT, see CREDITS.md).
local F=require("yl_fleet")
local View=require("yl_view")
local N=vise.native.call
local M={}
local READY,SHOWN,LEAVING=0x8,0x10,0x20
local ROOM={eye={2.07,-1.15,.20},aim={2.72,-1.15,.12},fov=44} -- from the mirror, at the face
local NOT="The mirror is not available right now."
local open=nil
local said={}
local present,asking=false,0
local cell=buffer.create(4)
local function log(s,...) vise.log("[Leonida Yachts] mirror: "..string.format(s,...)) end
local function bits(v) buffer.writef32(cell,0,v) return buffer.readu32(cell,0) end
local function pair(low,high) return string.format("%X%08X",bits(high),bits(low)) end
local function hex(o) return (string.gsub(o,".",function(c) return string.format("%02X",string.byte(c)) end)) end
local function there(o) return o~=nil and vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o)==true end
local function place(h,p) local x,y,z=F.at(p) return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,x,y,z) end
local function ask(q)
    said[string.match(q,"^%a+")]=nil
    vise.events.emit("yacht_mirror",{q=q})
end
if vise.events then
    vise.events.on("yacht_mirror_says",function(d)
        if type(d)=="table" and type(d.q)=="string" then said[d.q]={r=tostring(d.r),s=tonumber(d.s,16) or 0} present=true end
    end)
end
local back=nil -- afterwards our camera stays a moment: {o, start, look, clear}
function M.busy() return open~=nil or back~=nil end
-- Is the plugin there? Asked only while you stand at the mirror, until it has answered once.
function M.ready(h,now)
    if open or back or not vise.events or F.speed(h)>=.5 then return false end
    if not present and now>=asking then asking=now+3 ask("flags") end
    return present
end
function M.start(h,p,now)
    if open or not vise.events then return end
    local x,y,z=place(h,p)
    open={h=h,p=p,start=now,last=now,asked=now,step="look",x=x,y=y,z=z,hd=F.heading(p)-F.heading(h),flags=-1}
    ask("look")
end
-- As it was, also when it ends halfway.
local function over(o,why,wait)
    log("%s after %.1f s",why,o.last-o.start)
    open=nil
    ask("free")
    if wait and o.cam then back={o=o,start=o.last,look=0} else View.stop(o) end
    if not there(o.p) then return end
    N("ENTITY::SET_ENTITY_VISIBLE","h,b->",o.p,true)
    if not there(o.h) then return end
    local x,y,z=place(o.h,o.p)
    local far=math.sqrt((x-o.x)^2+(y-o.y)^2+(z-o.z)^2)
    if far>1.5 then
        log("you were %.1f m away: put back",far)
        local a,b,c=F.offset(o.h,o.x,o.y,o.z)
        F.move(o.p,a,b,c,F.heading(o.h)+o.hd)
    end
end
function M.clear()
    if back then View.stop(back.o) back=nil end
    local o=open
    if not o then return end
    if o.step=="up" then ask("end") end
    over(o,"stopped")
end
-- The game hides you and shows a copy. Which one is it, and is it here?
local function copyHere(o)
    local x,y,z=F.at(o.p)
    local model,n=N("ENTITY::GET_ENTITY_MODEL","h->u64",o.p),0
    for q in F.people(x,y,z,4) or {} do
        if q~=o.p and N("ENTITY::GET_ENTITY_MODEL","h->u64",q)==model and N("ENTITY::IS_ENTITY_VISIBLE","h->b",q) then n+=1 end
    end
    return n
end
-- Our camera, and no other: the menu turns on the one at the barber's chair.
function M.view(o,h)
    if o.cam and N("CAMERA::IS_CAM_RENDERING","i32->b",o.cam)~=true then
        o.taken=(o.taken or 0)+1
        N("CAMERA::SET_CAM_ACTIVE","i32,b->",o.cam,true)
        N("CAMERA::RENDER_SCRIPT_CAMS","b,b,i32,b,b,i32->",true,false,0,true,false,0)
    end
    View.start(o,h,F,ROOM)
end
-- Afterwards the menu's camera comes back from the barber's shop, kilometres away, and that can take seconds.
local function away(p)
    local x,y,z=F.at(p)
    for id=0,1023 do
        if N("CAMERA::DOES_CAM_EXIST","i32->b",id) then
            local a,b=N("CAMERA::GET_CAM_COORD","i32->v3",id)
            if type(b)=="number" and F.distance(a,b,x,y)>100 then return true end
        end
    end
    return false
end
-- Every frame. Gives a message when it did not work.
function M.tick(h,p,now)
    local w=back
    if w then
        if now>=w.look then
            w.look=now+.1
            w.clear=if there(p) and away(p) then nil else w.clear or now
        end
        if h==w.o.h and there(h) and there(p) and now-w.start<12 and not (w.clear and now-w.clear>.25) then M.view(w.o,h) return nil end
        log("camera back after %.1f s",now-w.start)
        View.stop(w.o)
        back=nil
        return nil
    end
    local o=open
    if not o then return nil end
    o.last=now
    if h~=o.h or p~=o.p or not there(h) or not there(p) then M.clear() return nil end
    if o.step~="look" then M.view(o,h) end -- before the menu comes: else the game shows the barber's shop first
    if o.step=="look" or o.step=="open" then
        local a=said[o.step]
        if a then
            log("%s: %s, %X",o.step,a.r,a.s)
            if string.sub(a.r,1,2)~="ok" then over(o,"no menu") return NOT end
            if o.step=="look" then
                local x,y,z=F.at(p)
                o.step,o.asked="open",now
                ask(string.format("open %s %X %s %s",hex(p),N("PLAYER::_GET_PLAYER_CHARACTER_HASH","i32->u32",N("PLAYER::GET_PLAYER_INDEX","->i32")),pair(x,y),pair(x,z)))
            else o.step,o.asked,o.up="up",0,now end
        elseif now-o.asked>4 then over(o,"no answer to "..o.step) return NOT end
        return nil
    end
    -- the session of the menu
    local a=said.flags
    if a then
        said.flags=nil
        if a.r=="none" then
            if o.seen or now-o.up>10 then over(o,"over",true) return nil end
        else
            o.seen=true
            local f=a.s
            if f~=o.flags then log("%.1f s: state %X",now-o.up,f) o.flags=f end
            local function has(b) return bit32.band(f,b)~=0 end
            if has(SHOWN) then o.shown=o.shown or now end
            if has(READY) and not o.shown and not o.showing then o.showing=true ask("show")
            elseif not o.shown and not has(READY) and now-o.up>7 and not o.ended then o.ended=true log("never ready") ask("end") end
            if has(LEAVING) and not has(2) and not o.ended then o.ended=true ask("end") end
        end
    end
    if now-o.asked>.1 then o.asked=now ask("flags") end
    for _,k in {"show","end"} do if said[k] then log("%s: %s",k,said[k].r) said[k]=nil end end
    if o.shown or o.showing then
        o.since=o.since or now
        if not o.looked and now-o.since>1.2 then
            o.looked=true
            local n=copyHere(o)
            local x,y,z=place(h,p)
            log("copies of you here: %d, you visible %s at %.2f %.2f %.2f, camera %s, taken back %d times",n,tostring(N("ENTITY::IS_ENTITY_VISIBLE","h->b",p)),x,y,z,tostring(o.cam),o.taken or 0)
            if n==0 then N("ENTITY::SET_ENTITY_VISIBLE","h,b->",p,true) end
        end
    end
    if now-o.up>600 then M.clear() end
    return nil
end
return M
