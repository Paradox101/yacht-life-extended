-- Boats and everything about them: making one, finding it back, anchoring, who is in it, and the water it lies in.
local N=vise.native.call
local valid=vise.native.handle_valid
local F={ship=vise.mm3_64("dibnah"),ski=vise.mm3_64("seashark")}
local HELM,BESIDE=-1,0

function F.distance(x,y,a,b) return math.sqrt((x-a)^2+(y-b)^2) end
function F.at(h) return N("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true) end
function F.speed(h) return N("ENTITY::GET_ENTITY_SPEED","h->f32",h) end
function F.heading(h) return N("ENTITY::GET_ENTITY_HEADING","h->f32",h) end
function F.offset(h,x,y,z) return N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",h,x,y,z) end
local function exists(h) return valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h) end
-- Still that thing? The game gives a number to something else once it is free.
function F.matches(h,model) return h and exists(h) and N("ENTITY::GET_ENTITY_MODEL","h->u64",h)==model end
function F.live(h,model) return F.matches(h,model) and not N("ENTITY::IS_ENTITY_DEAD","h->b",h) end
function F.move(h,x,y,z,hd)
    N("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z)
    N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",h,x,y,z,false,false,false,0)
    N("ENTITY::SET_ENTITY_HEADING","h,f32->",h,hd)
end

-- What is around a point. Keep r small: the game has room for a limited number of handles.
local KINDS={people={1,"MISC::_GET_PED_FROM_INDEXED_ITEM"},boats={2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM"},things={3,"MISC::_GET_OBJECT_FROM_INDEXED_ITEM"}}
local function around(kind,x,y,z,r)
    local set=N("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if N("ITEMSETS::IS_ITEMSET_VALID","i32->b",set)==false then return nil end
    local list={}
    local ok=pcall(function()
        N("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",x,y,z,r,set,KINDS[kind][1])
        for i=0,N("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)-1 do
            local h=N(KINDS[kind][2],"i32->h",N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->i32",i,set))
            if exists(h) then table.insert(list,h) end
        end
    end)
    N("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    return if ok then list else nil
end
local function asSet(list)
    if not list then return nil end
    local s={}
    for _,h in list do s[h]=true end
    return s
end
function F.people(x,y,z,r) return asSet(around("people",x,y,z,r)) end
function F.vessels(x,y,z,r) return asSet(around("boats",x,y,z,r)) end
function F.things(x,y,z,r) return around("things",x,y,z,r) end -- a list, in the order of the game; nil when it cannot

-- In and on it
function F.driver(h) return N("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",h,HELM) end
function F.solo(h) return N("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",h)==0 end
function F.passenger(h)
    if F.solo(h) then return nil end
    return N("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",h,BESIDE)
end
local function free(h,seat) return N("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",h,seat) end
-- Nobody at the helm or beside it; q may sit there.
function F.vacant(h,q)
    if not free(h,HELM) then return false end
    return F.solo(h) or free(h,BESIDE) or (q~=nil and F.passenger(h)==q)
end
function F.inVehicle(p) return N("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",p,false,false,false) end
function F.aboard(h,p)
    if not h then return false end
    if F.inVehicle(p) then return F.driver(h)==p or F.passenger(h)==p end
    return N("PED::IS_PED_ON_SPECIFIC_VEHICLE","h,h->b",p,h)
end
function F.empty(h)
    if not F.vacant(h) then return false end
    local x,y,z=F.at(h)
    local near=F.people(x,y,z,18)
    if not near then return false end -- not known is not empty
    for p in near do if F.aboard(h,p) then return false end end
    return true
end
function F.helm(h,p)
    if not free(h,HELM) then return false end
    F.anchor(h,false)
    N("PED::SET_PED_INTO_VEHICLE","h,h,i32->",p,h,HELM)
    if F.driver(h)==p then
        N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",h,true,true,false)
        return true
    end
    F.anchor(h,true)
    return false
end

-- Anchor, throttle, lock
function F.anchor(h,on)
    N("VEHICLE::SET_BOAT_ANCHOR","h,b->",h,on)
    return N("VEHICLE::IS_BOAT_ANCHORED","h->b",h)==on
end
function F.hold(h,on) -- also with somebody at the helm
    N("VEHICLE::SET_BOAT_REMAINS_ANCHORED_WHILE_PLAYER_IS_DRIVER","h,b,b->",h,on,on)
    return F.anchor(h,on)
end
local PEDALS={vise.joaat("INPUT_VEH_ACCELERATE"),vise.joaat("INPUT_VEH_BRAKE")}
function F.thrust()
    if vise.input.is_down("W") or vise.input.is_down("S") then return true end
    for _,id in PEDALS do if N("PAD::GET_CONTROL_NORMAL","i32,u32->f32",0,id)>.06 then return true end end
    return false
end
function F.unlocked(h)
    local state=N("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",h)
    return state==0 or state==1
end
function F.unlock(h) N("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",h,1) end

-- The water
local out,normal=buffer.create(32),buffer.create(64)
function F.ground(x,y)
    if not N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,6,out,normal) then return nil end
    return buffer.readf32(out,0)
end
function F.water(x,y)
    if not N("WATER::GET_WATER_HEIGHT_NO_WAVES","v3,buf->b",x,y,6,out) then return nil end
    local z=buffer.readf32(out,0)
    return if math.abs(z)<3 then z else nil -- a pool on a roof is no sea
end
-- Room for a yacht there? Felt under the hull, or around it when one lies there already: its roof would count as ground.
local UNDER={{0,0},{-3,-12},{3,-12},{-3,12},{3,12}}
local AROUND={{-5.3,0},{5.3,0},{-4,-13.6},{4,-13.6},{-4,13.6},{4,13.6}}
local DEPTH=1.6
function F.deep(x,y,hd,moored)
    local c,s=math.cos(hd),math.sin(hd)
    local level=nil
    for _,q in if moored then AROUND else UNDER do
        local a,b=x+q[1]*c-q[2]*s,y+q[1]*s+q[2]*c
        local z=F.water(a,b)
        local bed=z and F.ground(a,b)
        if not z or (bed and bed>z-DEPTH) then return nil end
        level=level or z
    end
    return level
end

-- A new one. First asked for, then found where it was asked for.
-- t: model, x, y, hd, docked (you moored it there yourself, so it comes back there, whatever lies beside it)
local BY_SKI,BY_SHIP={{0,0},{-4,0},{4,0},{0,4}},{{0,0},{33,0},{-33,0},{0,34},{0,-34}}
function F.queue(t,now)
    local ski=t.model==F.ski
    local c,s=math.cos(t.hd),math.sin(t.hd)
    for i,q in if ski then BY_SKI else BY_SHIP do
        local x,y=t.x+c*q[1]-s*q[2],t.y+s*q[1]+c*q[2]
        local own=i==1 and not ski and t.docked
        local z=if ski then F.water(x,y) else F.deep(x,y,t.hd)
        if own then z=z or F.water(x,y) or 0 end
        local there=z and F.vessels(x,y,z,if ski or own then 8 else 18)
        if there and next(there)==nil then
            if N("VISE::_CREATE_VEHICLE","u64,v3,f32->i32",t.model,x,y,z+.25,t.hd)~=1 then return false end
            t.x,t.y,t.z,t.requested=x,y,z,now
            return true
        end
    end
    return false
end
function F.collect(t)
    for h in F.vessels(t.x,t.y,t.z,6) or {} do
        if not F.live(h,t.model) or not F.vacant(h) then continue end
        local x,y=F.at(h)
        if F.distance(x,y,t.x,t.y)>2.5 then continue end
        N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
        N("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER","h,b->",h,true)
        N("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",h,false)
        N("VEHICLE::SET_VEHICLE_IS_STOLEN","h,b->",h,false)
        F.unlock(h)
        F.anchor(h,true)
        return h
    end
    return nil
end
-- Left to the game.
function F.release(h,model)
    if F.matches(h,model) then N("ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED","buf->",buffer.fromstring(h)) end
end
-- Sold. Only for a boat we made ourselves. It can stay lying there for a while, so it is closed first.
function F.retire(h,model)
    if not F.matches(h,model) then return end
    if F.empty(h) then
        N("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER","h,b->",h,false)
        N("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",h,2)
        N("VEHICLE::SET_VEHICLE_UNDRIVEABLE","h,b->",h,true)
        if N("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h) then N("VEHICLE::DELETE_VEHICLE","buf->",buffer.fromstring(h)) end
    end
    F.release(h,model)
end
return F
