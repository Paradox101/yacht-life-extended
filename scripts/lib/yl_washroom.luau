-- The washroom of the CB69: its door is a loose leaf on the hull that the game never opens. Out of the way it goes, so
-- you can walk in. A leaf that comes back (a repair, or the yacht loaded again) is taken away again.
-- The washbasin is only a picture, with no floor under it: you walked through it into the sea. So something solid and
-- unseen stands in it, a bar fridge of just that size (1.24 x .40 x .85), and the door stays shut until it does.
local F=require("yl_fleet")
local N=vise.native.call
local R={}
local LEAF="B6D94635D9249000"
local HINGE={3.55,-.16,-1.47} -- where the leaf hangs, seen from the middle of the hull
local FILL,AT="0x1867364B73ECF974",{2,-1.15,-1.47,math.pi/2} -- its back to the hull, its front where the basin ends
local gone,again=nil,0
local fill=nil -- {h, o} or while it is being made {h, req, since}
local tries,tried=0,nil -- how often in vain, and on which yacht
local told=nil -- the yacht it was said of
local function there(o) return o~=nil and vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o)==true end
local function put(o,on)
    N("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,on)
    N("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",o,on,on,false)
end
local function empty()
    local q=fill
    fill=nil
    if not q then return end
    if q.req then
        local s,o=N("VISE::_CREATE_RESULT","u32->i32,h",q.req)
        N("VISE::_CREATE_RELEASE","u32->",q.req)
        if s==2 then q.o=o end
    end
    if there(q.o) then
        N("ENTITY::DETACH_ENTITY","h,b,b->",q.o,false,false)
        N("OBJECT::DELETE_OBJECT","buf->",buffer.fromstring(q.o))
    end
end
-- Whether the basin is solid; makes it so.
local function filled(h,now)
    if fill and (fill.h~=h or not fill.req and not there(fill.o)) then empty() end
    if tried~=h then tried,tries=h,0 end -- another yacht, or this one loaded again: a new chance
    if not fill then
        if tries>=3 then return false end
        tries+=1
        local x,y,z=F.offset(h,0,0,11)
        local req=N("VISE::_CREATE_OBJECT_TRACKED","u64,v3,b->u32",FILL,x,y,z,true)
        if type(req)=="number" and req~=0 then fill={h=h,req=req,since=now} end
        return false
    end
    if not fill.req then return true end
    local s,o=N("VISE::_CREATE_RESULT","u32->i32,h",fill.req)
    if s==2 then
        N("VISE::_CREATE_RELEASE","u32->",fill.req)
        fill={h=h,o=o}
        N("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,false)
        N("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",o,true,true,false)
        N("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",o,h,-1,AT[1],AT[2],AT[3],0,0,AT[4],false,false,true,false,2)
        N("ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED","h,b->",o,true)
        vise.log("[Leonida Yachts] washroom: basin made solid")
        tries=0
        return true
    elseif s~=1 or now-fill.since>8 then
        empty()
        vise.log("[Leonida Yachts] washroom: basin could not be made solid")
    end
    return false
end
function R.tick(h,id,p,now)
    if fill and (id~="calder" or h~=fill.h) then empty() end
    if id~="calder" or not h or now<again then return end
    again=now+2
    local x,y,z=F.offset(h,HINGE[1],HINGE[2],HINGE[3])
    local a,b=F.at(p)
    if F.distance(x,y,a,b)>12 then return end
    if not filled(h,now) then
        again=now+.2
        if there(gone) then put(gone,true) gone=nil end -- rather shut than a hole
        return
    end
    if there(gone) and N("ENTITY::IS_ENTITY_VISIBLE","h->b",gone)==false then return end
    for _,o in F.things(x,y,z,1.2) or {} do
        if string.format("%016X",N("ENTITY::GET_ENTITY_MODEL","h->u64",o))==LEAF then
            -- The game gives the same leaf a new handle every second or so; it stays as it was.
            if N("ENTITY::IS_ENTITY_VISIBLE","h->b",o) then put(o,false) end
            if told~=h then told=h vise.log("[Leonida Yachts] washroom: door out of the way") end
            gone=o
            return
        end
    end
end
-- The mod goes: the door is the game's again.
function R.clear()
    if there(gone) then put(gone,true) end
    gone,again,tries,told=nil,0,0,nil
    empty()
end
return R
