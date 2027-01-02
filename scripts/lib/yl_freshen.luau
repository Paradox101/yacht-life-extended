-- The washbasin of the CB69: a moment at the mirror, and blood, dirt and water are off you.
local F=require("yl_fleet")
local N=vise.native.call
local X={}
local BASIN={2.72,-1.15,-1.47,math.pi/2} -- where you stand, on the floor, and which way the mirror is
local BOTH,WOMAN=0x9A394245,0x1F808E07 -- at a mirror; at the mirror over a washbasin
local LONG=7
local at=nil -- {h, p, till, poses, try, since, seen}
local function using(p,pose) return N("PED::IS_PED_USING_SCENARIO_HASH","h,u32->b",p,pose)==true end
local function alive(o) return o~=nil and vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o)==true end
local function begin(q,now)
    local x,y,z=F.offset(q.h,BASIN[1],BASIN[2],BASIN[3])
    q.since=now
    N("TASK::TASK_START_SCENARIO_AT_POSITION","h,u32,v3,f32,i32,b,b,i32,f32,b->",q.p,q.poses[q.try],x,y,z,F.heading(q.h)+BASIN[4],-1,false,false,0,0,false)
end
function X.near(h,id,p)
    if at or id~="calder" then return false end
    local x,y,z=F.at(p)
    if not z then return false end
    x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,x,y,z)
    if x<2.2 or x>3.1 or y<-1.8 or y>-.45 or z<-.9 or z>0 then return false end
    return math.cos(F.heading(p)-F.heading(h)-BASIN[4])>.5
end
function X.start(h,p,now)
    local man=N("PED::IS_PED_MALE","h->b",p)
    at={h=h,p=p,till=now+LONG,poses=if man then {BOTH} else {WOMAN,BOTH},try=1}
    if F.speed(h)<.5 then begin(at,now) else at.till=now end -- a pose stays where it is, and the yacht would go on without you
end
function X.busy() return at~=nil end
local function stop(q)
    if alive(q.p) then
        for _,pose in q.poses do if using(q.p,pose) then N("TASK::CLEAR_PED_TASKS","h,b,b->",q.p,true,false) break end end
    end
end
function X.clear()
    local q=at
    at=nil
    if q then stop(q) end
end
-- Every frame. Gives the message when it is done; leave: you want to walk away.
function X.tick(h,p,now,leave)
    local q=at
    if not q then return nil end
    if h~=q.h or p~=q.p or not alive(p) or not alive(h) then X.clear() return nil end
    if q.since and not q.seen then
        if using(p,q.poses[q.try]) then
            q.seen=now
            vise.log(string.format("[Leonida Yachts] freshen up: pose %X",q.poses[q.try]))
        elseif now-q.since>2 then
            q.try+=1
            if q.poses[q.try] then begin(q,now) else q.till=now q.try=1 vise.log("[Leonida Yachts] freshen up: no pose") end
        end
    end
    if now<q.till and not leave and F.speed(h)<1 then return nil end
    N("PED::CLEAR_PED_BLOOD_DAMAGE","h,b->",p,false)
    N("PED::CLEAR_PED_ENV_DIRT","h->",p)
    N("PED::CLEAR_PED_WETNESS","h->",p)
    X.clear()
    return "Freshened up."
end
return X
