-- Your CB69 takes damage while she only lies there, sometimes until she sinks; from what is not known yet. So she is
-- repaired by herself. The other two yachts do not have this.
local N=vise.native.call
local F=require("yl_fleet")
local R={}
local PAUSE=5 -- seconds between two repairs
local look,free=0,0
local function get(name,sig,h,other) local ok,v=pcall(N,name,sig,h) return if ok and type(v)==type(other) then v else other end
-- A repair must not give or cost fuel.
local function tank(h)
    local cap,level=buffer.create(16),buffer.create(16)
    if not pcall(N,"VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL","h,buf,buf->",h,cap,level) then return nil end
    local a,b=buffer.readf32(cap,0),buffer.readf32(level,0)
    return if a>0 and b>=0 and b<=a*1.01 then math.min(1,b/a) else nil
end
function R.tick(h,id,now)
    if id~="calder" or not h or now<look or now<free then return end
    look=now+1
    if not F.live(h,vise.mm3_64(id)) then return end
    local health,engine=get("ENTITY::GET_ENTITY_HEALTH","h->i32",h,1000),get("VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",h,1)
    local body,sinks=get("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",h,1),get("VEHICLE::_IS_BOAT_SINKING","h->b",h,false)
    if health>=990 and engine>=.99 and body>=.99 and not sinks then return end
    free=now+PAUSE
    local fuel=tank(h)
    N("VEHICLE::SET_VEHICLE_FIXED","h->",h)
    if fuel then pcall(N,"VEHICLE::_SET_PETROL_LEVEL_FRACTION","h,f32->",h,fuel) end
    vise.log(string.format("[Leonida Yachts] CB69 repaired: health %d, engine %.2f, body %.2f, sinking %s, %.1f m/s",health,engine,body,tostring(sinks),F.speed(h)))
end
return R
