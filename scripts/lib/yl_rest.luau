-- Lying and sitting aboard with the game's own poses: walking up, lying down and getting up it does itself. Under way
-- you are fixed to a seat on the yacht instead (yl_seats). t.berth is what is going on.
local N=vise.native.call
local F=require("yl_fleet")
local I=require("yl_interior")
local G=require("yl_guest")
local Seats=require("yl_seats")
local R={}
local SIT,PHONE_BED,PHONE=0xA16BAC02,0x5932996B,0x69D31728 -- on a couch; on your back with the phone, in bed and on a couch
local LEFT,RIGHT=0x5D1CA272,0x6543649E -- asleep on that side
-- Where to lie with the phone and to watch TV on the Dibnah, with the camera for each.
local SPOTS={
    sofa={rest={-1.06,-4.03,1.832,0},tv={-.89,-3.48,1.832,-math.pi/2},
        close={eye={.11,-2.84,2.7},aim={-1.02,-4.1,2.17},fov=44},watch={eye={-1.19,-5.30,2.71},aim={.53,-3.39,2.48},fov=63}},
    bed={rest={-.55,-2.83,2.025,-math.pi/2},tv={-.54,-2.49,2.025,-1.84},
        close={eye={.95,-3.44,2.94},aim={-.53,-2.25,2.34},fov=46},watch={eye={-1.25,-1.51,2.96},aim={1.14,-3.22,2.45},fov=54}},
}
local UPRIGHT={eye={.78,-2.62,2.77},aim={-.95,-3.46,2.22},fov=47} -- the straight sofa has no room to lie
local function timer() return N("MISC::GET_GAME_TIMER","->i32") end
local function doing(p,pose)
    return p and vise.native.handle_valid(p) and N("ENTITY::DOES_ENTITY_EXIST","h->b",p) and N("PED::IS_PED_USING_SCENARIO_HASH","h,u32->b",p,pose)
end
local function active(p) return N("TASK::IS_PED_ACTIVE_IN_SCENARIO","h,b->b",p,true) end
local function begin(h,p,q,pose,walk)
    local x,y,z=F.offset(h,q[1],q[2],q[3])
    N("TASK::TASK_START_SCENARIO_AT_POSITION","h,u32,v3,f32,i32,b,b,i32,f32,b->",p,pose,x,y,z,F.heading(h)+q[4],-1,walk==true,not walk,0,0,false)
end
local function onSeat(t,h,q,floor,pose)
    if Seats.busy(t.p) then Seats.stand(t.p) end
    return Seats.sit(h,t.p,Seats.spot(q,floor,pose),timer()/1000,false)
end
local function still(r) -- a yacht that lies still for this, and only if it did not already
    if N("ENTITY::_IS_ENTITY_FROZEN","h->b",r.h) then return end
    N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",r.h,true)
    r.fixed=true
end
local function near(r,p,q,wide,high)
    local x,y,z=I.relative(r.h,p)
    return F.distance(x,y,q[1],q[2])<wide and math.abs(z-q[3])<high
end
local function afloat(t,r)
    r.sat=r.sat or Seats.settled(t.p)
    return r.sat==true and Seats.busy(t.p)
end
-- With the phone, or watching TV. Returns the view for it; nil when it cannot be done.
function R.seat(t,h,watch)
    local room=I.layout.dibnah
    if not I.supports(h,t.p,room.sofa) or not (t.sailing or F.anchor(h,true)) then return nil end
    local spot=if room.bed then SPOTS.bed else SPOTS.sofa
    local up=watch or room.straight
    local r={h=h,id="dibnah",room=room,point=if up then spot.tv else spot.rest,pose=if not up then PHONE elseif room.bed then PHONE_BED else SIT}
    t.berth=r
    if t.sailing then
        r.afloat=true
        if not onSeat(t,h,r.point,room.floor,r.pose) then t.berth=nil return nil end
    else
        still(r)
        begin(h,t.p,r.point,r.pose,true)
    end
    return if watch then spot.watch elseif room.straight then UPRIGHT else spot.close
end
-- Is he lying (or sitting) there now?
function R.seated(t)
    local r=t.berth
    if not r then return false end
    if r.afloat then return afloat(t,r) end
    if r.room~=I.layout.dibnah or not doing(t.p,r.pose) then return false end
    -- Once active, only the pose itself counts: "active" drops out now and then while you simply lie there.
    if active(t.p) then r.begun=true elseif not r.begun then return false end
    return near(r,t.p,r.point,.42,.25)
end
-- For the log: why somebody does not count as lying.
function R.why(t)
    local r=t.berth
    if not r then return "no bed" end
    if r.afloat then return "under way, seated "..tostring(Seats.busy(t.p)) end
    local q=r.point
    local x,y,z=I.relative(r.h,t.p)
    return string.format("pose %s, active %s, %.2f m from the point, %.2f high",tostring(doing(t.p,r.pose)),tostring(active(t.p)),if q then F.distance(x,y,q[1],q[2]) else 0,if q then z-q[3] else 0)
end
-- To sleep, with q beside you when there is room. False when it cannot be done here.
function R.start(t,h,id,q)
    local plan=I.layout[id]
    if not plan.sofa then return false end
    local old=t.berth
    local mine,other=LEFT,RIGHT
    if plan.bed then mine,other=RIGHT,LEFT end
    if t.sailing then
        if not old and not I.supports(h,t.p,plan.sofa) then return false end
        t.berth={h=h,id=id,pose=mine,afloat=true}
        if onSeat(t,h,plan.sofa,plan.floor,mine) then return true end
        t.berth=nil
        return false
    end
    if old and (old.h~=h or not doing(t.p,old.pose)) then return false end
    if not F.anchor(h,true) or not I.supports(h,t.p,plan.sofa) then return false end
    local r={h=h,id=id,pose=mine,guestPose=other,fixed=old and old.fixed}
    t.berth=r
    still(r)
    if q and not plan.straight and G.ready(t.p,q) and F.aboard(h,q) and I.supports(h,q,plan.second) then r.q=q end
    begin(h,t.p,plan.sofa,mine,not t.sat)
    if r.q then begin(h,r.q,plan.second,other,not t.sat) end
    return true
end
-- Both asleep in their places?
function R.ready(t)
    local r=t.berth
    if r.afloat then return afloat(t,r) end
    local plan=I.layout[r.id]
    local function lies(p,q,pose) return doing(p,pose) and active(p) and near(r,p,q,.23,.16) end
    return lies(t.p,plan.sofa,r.pose) and (not r.q or lies(r.q,plan.second,r.guestPose))
end
local function getUp(p,pose) if doing(p,pose) then N("TASK::CLEAR_PED_TASKS","h,b,b->",p,false,false) end end
function R.rise(t,now)
    local r=t.berth
    if not r then return false end
    t.rising,t.limit=now,now+15
    if r.afloat then Seats.stand(t.p,now) return true end
    getUp(t.p,r.pose)
    getUp(r.q,r.guestPose)
    return true
end
-- On your feet again: nothing of it seen for half a second, for in between it is gone for a moment too.
function R.standing(t,now)
    local r=t.berth
    if not r then return true end
    if doing(t.p,r.pose) or doing(r.q,r.guestPose) then r.quiet=nil return false end
    r.quiet=r.quiet or now
    return now-r.quiet>.48
end
function R.stop(t)
    local r=t.berth
    if not r then return end
    t.berth=nil
    if r.afloat then Seats.stand(t.p) return end
    if r.fixed and F.matches(r.h,vise.mm3_64(r.id)) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",r.h,false) end
    getUp(t.p,r.pose)
    getUp(r.q,r.guestPose)
end
return R
