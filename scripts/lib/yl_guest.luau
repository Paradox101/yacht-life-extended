-- The other one of the two: is that person here, with you, and free to do something.
local F=require("yl_fleet")
local Home=require("yl_home")
local N=vise.native.call
local G={}
local NOBODY=string.rep("\0",16)
-- who: whom you play. Nil when the other is not there, or dead.
function G.actor(p,who)
    local q=N("PLAYER::_GET_PARTNER_PED","->h")
    if not vise.native.handle_valid(q) or q==p or not N("ENTITY::DOES_ENTITY_EXIST","h->b",q) then return nil end
    local name=N("PLAYER::_GET_PARTNER_PLAYER_CHARACTER_HASH","->u32")
    if name==who or not Home.protagonists[name] then return nil end
    return if N("ENTITY::IS_ENTITY_DEAD","h->b",q) then nil else q
end
-- On the way together, by the game's own Meet Up.
function G.together(p,q) return N("PED::_ARE_BOTH_PEDS_IN_SAME_BUDDY_GROUP","h,h->b",p,q) end
function G.partner(p,who)
    local q=G.actor(p,who)
    return if q and G.together(p,q) then q else nil
end
-- Nothing going on that we would break off.
function G.ready(p,q)
    if not q then return false end
    local busy=N("PED::IS_PED_RAGDOLL","h->b",q) or N("PED::IS_PED_FLEEING","h->b",q) or N("PED::IS_PED_IN_COMBAT","h,h->b",q,p)
        or N("PED::IS_PED_RUNNING_MOBILE_PHONE_TASK","h,b->b",q,false) or N("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",q,true)
    return not busy and (N("PED::IS_PED_ON_FOOT","h->b",q) or N("PED::IS_PED_SWIMMING","h->b",q))
end
-- Stay where you are, for a few seconds; whoever wants it longer asks again.
function G.hold(q) N("TASK::TASK_STAND_STILL","h,i32->",q,3400) end
function G.seat(h,q)
    if F.passenger(h)==q then return true end
    if F.inVehicle(q) or not N("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",h,0) then return false end
    N("PED::SET_PED_INTO_VEHICLE","h,h,i32->",q,h,0)
    return F.passenger(h)==q
end
function G.exit(h,q)
    if F.passenger(h)==q then N("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",q,h,0,NOBODY,0,0) end
end
return G
