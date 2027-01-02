-- The fire table: on the stern of the CB69, or wherever you put one down. The flame is only there to
-- look at, but a yacht has lost health while one burned (2027-01-02, cause not proven): then it goes out by itself.
-- The name of the flame comes from Kerosene (MIT, see CREDITS.md).
local F=require("yl_fleet")
local N=vise.native.call
local X={}
local TABLE=vise.mm3_64("prop_am_firepit_03a")
local CORE,FLAME=vise.joaat("core"),vise.joaat("ent_amb_fire_torch")
local TOP=.39 -- of the stones, above its foot
local REACH=1.5
local seen,again=nil,0 -- the table near you: {h, o, x, y, z}
local lit=nil -- the one that burns: the same, with ids and since when
local function signed(n) return if n>=2147483648 then n-4294967296 else n end
local function there(o) return o~=nil and vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o)==true end
local function relative(h,x,y,z) return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,x,y,z) end
local function health(h) return N("ENTITY::GET_ENTITY_HEALTH","h->i32",h) end
local function out(q) for _,id in q.ids do pcall(N,"GRAPHICS::STOP_PARTICLE_FX_LOOPED","i32->",id) end q.ids={} end
-- "light" or "douse" when you stand at a table and look at it.
function X.near(h,p,now)
    local x,y,z=F.at(p)
    if not z then return nil end
    if now>=again then
        again,seen=now+.7,nil
        for _,o in F.things(x,y,z-.6,2) or {} do
            if N("ENTITY::GET_ENTITY_MODEL","h->u64",o)==TABLE then
                local a,b,c=relative(h,F.at(o))
                seen={h=h,o=o,x=a,y=b,z=c}
                break
            end
        end
    end
    if not seen or seen.h~=h or not there(seen.o) then return nil end
    local u,v,w=relative(h,x,y,z)
    local far=F.distance(u,v,seen.x,seen.y)
    if far>REACH or math.abs(w-1-seen.z)>.6 then return nil end
    local hd=F.heading(p)-F.heading(h)
    if (-math.sin(hd)*(seen.x-u)+math.cos(hd)*(seen.y-v))/math.max(far,.1)<.6 then return nil end
    return if lit and lit.h==h and F.distance(lit.x,lit.y,seen.x,seen.y)<.3 then "douse" else "light"
end
function X.light(now)
    if not seen then return end
    X.clear()
    lit={h=seen.h,o=seen.o,x=seen.x,y=seen.y,z=seen.z+TOP,ids={},again=0,tries=0,health=health(seen.h)}
    N("STREAMING::REQUEST_NAMED_PTFX_ASSET","u32->",CORE)
    vise.log(string.format("[Leonida Yachts] fire lit at %.2f %.2f %.2f",lit.x,lit.y,lit.z))
end
function X.clear()
    if lit then out(lit) end
    lit=nil
end
X.douse=X.clear
-- Every frame: the glow, and flames that the game dropped are lit again.
function X.tick(h,now)
    local q=lit
    if not q then return end
    if h~=q.h or not there(q.h) or not there(q.o) then return X.clear() end
    if now>=q.again then
        q.again=now+1
        local is=health(q.h)
        if is<q.health-4 then
            vise.log(string.format("[Leonida Yachts] fire out: the yacht went from %d to %d",q.health,is))
            return X.clear()
        end
        q.health=is
        local burns=#q.ids>0
        for _,id in q.ids do if N("GRAPHICS::DOES_PARTICLE_FX_LOOPED_EXIST","i32->b",id)~=true then burns=false end end
        if not burns and N("STREAMING::HAS_NAMED_PTFX_ASSET_LOADED","u32->b",CORE)==true then
            out(q)
            N("GRAPHICS::USE_PARTICLE_FX_ASSET","u32->",CORE)
            local id=N("GRAPHICS::_START_PTFX_LOOPED_ON_ENTITY","i32,h,v3,v3,f32,b,b,b,b,i32->i32",signed(FLAME),q.o,0,0,TOP,0,0,0,1,false,false,false,false,0)
            if type(id)=="number" and id>0 then table.insert(q.ids,id) end
            if #q.ids==0 then
                q.tries+=1
                if q.tries>=5 then vise.log("[Leonida Yachts] fire: the game gives no flames") return X.clear() end
            else q.tries=0 end
        end
    end
    if #q.ids==0 then return end
    local x,y,z=F.offset(q.h,q.x,q.y,q.z+.45)
    N("GRAPHICS::DRAW_LIGHT_WITH_RANGE","v3,i32,i32,i32,f32,f32->",x,y,z,255,140,50,4.5,1.6+.35*math.sin(now*9)+.2*math.sin(now*23))
end
return X
