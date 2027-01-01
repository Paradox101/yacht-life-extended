-- What stands on the counter: a coffee machine, fruit, water and beer. The game itself lets you use them; here they are
-- put down, what you take is counted, and the next day it is filled up. Also hides what the yard left in their place.
local N=vise.native.call
local F=require("yl_fleet")
local I=require("yl_interior")
local K={}
local function model(name) return vise.mm3_64(name) end
-- {model, half its width, half its depth, height}
K.specs={
    {"prop_am_coffee_machine_02b",.315,.227,.569},{"prop_am_bowl_fruit_01a",.108,.108,.14},
    {"prop_am_drinks_tray_01b",.167,.167,.365},{"prop_am_beer_barracho_pack_01a",.107,.073,.259},
}
local BEER=4
-- What lies in the bowl and on the tray, as seen from there.
local INSIDE={
    [2]={name="prop_am_apple_01a",item=0x4406FED0,at={{-.046,-.027,.073},{.046,-.027,.073},{0,.054,.073}}},
    [3]={name="prop_am_water_raine_bottle_01a",item=0xB71C4296,at={{-.073,.02,.016},{.068,.022,.016},{0,-.071,.016}}},
}
-- Free places on the counter, in the order of the list above.
K.points={
    calder={{-1.49,-.674,1.242,0},{-.722,-.872,1.235,.03},{-.986,-.754,1.242,0},{-2.09,-1.06,1.239,.09}},
    yakuruna={{-1.60,-4.44,2.985,math.pi/2},{1.46,-1.13,2.985,0},{1.75,-.70,2.985,0},{1.85,-.98,2.985,-math.pi/2}},
    dibnah={{-1.22,.71,2.693,math.pi},{-.60,.82,2.686,math.pi},{-.27,.772,2.693,math.pi},{.069,.833,2.693,math.pi}},
}
local function attached(o,h) return N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",o,h) end
local function visible(o) return N("ENTITY::IS_ENTITY_VISIBLE","h->b",o) end
local function show(o,on) N("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,on) end
local function solid(o,on) N("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",o,on,false,false) end
local function carried(o) return N("OBJECT::_IS_WORLD_ITEM_CARRIED","h->b",o) end
local function inUse(o) return N("OBJECT::_IS_WORLD_ITEM_IN_USE","h->b",o) end
local function beside(h,o,x,y,z,wide,high)
    local u,v,w=I.relative(h,o)
    return F.distance(u,v,x,y)<wide and math.abs(w-z)<high
end

-- Out of sight, never deleted, and shown again afterwards.
local masked={}
function K.mask(o,kind,keepSolid)
    if masked[o] or not visible(o) then return end
    local was=not keepSolid and not N("ENTITY::GET_ENTITY_COLLISION_DISABLED","h->b",o)
    masked[o]={model=kind,solid=was}
    show(o,false)
    if was then solid(o,false) end
end
function K.unmask(o)
    local was=masked[o]
    masked[o]=nil
    if not was or not F.matches(o,was.model) then return end
    if was.solid then solid(o,true) end
    show(o,true)
end

-- The yard's own things
local FRIDGE,PIZZA=model("prop_am_fridge_half_01a"),model("prop_am_food_box_pizza_pt_01a")
local NICHE={-.90,.40,1.80,math.pi}
local LOOSE={[model("prop_am_cup_stand_01a")]={-1.55,.61},[model("prop_am_coffee_grinder_01a")]={-.614,.548},
    [model("prop_am_coffee_jug_01a")]={-.281,.68},[model("prop_am_coffee_jug_02a")]={-.281,.68}}
local fixed,told=nil,nil -- the fridge we put in its niche, and the hull that was reported for
-- The fridge can slide out of the counter. Fastened like all our things: with its own collision it lags under way.
local function fridge(h,o)
    if fixed==o and visible(o) and attached(o,h) then return end
    if fixed~=o and told~=h then
        told=h
        vise.log(string.format("[Leonida Yachts] fridge back in the counter, was at %.2f %.2f %.2f",I.relative(h,o)))
    end
    fixed=o
    N("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",o,h,-1,NICHE[1],NICHE[2],NICHE[3],0,0,NICHE[4],false,false,false,false,2)
    show(o,true)
    N("ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED","h,b->",o,true)
end
local function tidy(h,id)
    if id=="dibnah" then
        local x,y,z=F.offset(h,.58,1,2.63)
        for _,o in F.things(x,y,z,2.7) or {} do
            local m=N("ENTITY::GET_ENTITY_MODEL","h->u64",o)
            local q=LOOSE[m]
            if m==FRIDGE then if beside(h,o,NICHE[1],NICHE[2],NICHE[3],1.6,1) then fridge(h,o) end -- further off it is somebody else's
            elseif q and attached(o,h) and beside(h,o,q[1],q[2],2.69,.09,.04) then K.mask(o,m) end
        end
    elseif id=="calder" then
        local x,y,z=F.offset(h,-1.49,-.674,1.24)
        for _,o in F.things(x,y,z,2.7) or {} do
            if F.matches(o,PIZZA) and attached(o,h) and beside(h,o,-1.475,-.69,1.24,.09,.04) then K.mask(o,PIZZA) end
        end
    end
end

-- The stock: first the four, then what is inside (parent, and which one it is). used: how many were taken today.
local stock,hull,used={},nil,nil
local again,peek,seen=0,0,{}
local function save() vise.storage.set("pantry_"..used.id,used) end
local function today()
    return (N("CLOCK::GET_CLOCK_YEAR","->i32")*12+N("CLOCK::GET_CLOCK_MONTH","->i32"))*32+N("CLOCK::GET_CLOCK_DAY_OF_MONTH","->i32")
end
local function here(k,h) return k.obj~=nil and F.matches(k.obj,k.model) and attached(k.obj,h) end
local function taken(k) return tonumber(used[(k.parent and stock[k.parent] or k).spec[1]]) or 0 end
local function fill(id)
    for i,q in K.points[id] do stock[i]={at=q,yaw=q[4],spec=K.specs[i],model=model(K.specs[i][1]),last=if INSIDE[i] then #INSIDE[i].at else 1} end
    for _,i in {3,2} do
        local c,at=INSIDE[i],stock[i].at
        for n,q in c.at do table.insert(stock,{parent=i,rank=n,last=n,at={at[1]+q[1],at[2]+q[2],at[3]+q[3]},yaw=n*.36,model=model(c.name),spec={c.name}}) end
    end
    used=vise.storage.get("pantry_"..id)
end
function K.clear(discard)
    for o in table.clone(masked) do K.unmask(o) end
    for _,k in stock do if hull and here(k,hull) and not carried(k.obj) and not inUse(k.obj) then discard(k) end end
    stock,hull,used,fixed={},nil,nil,nil
    again,peek,seen=0,0,{}
end
function K.ready(h,k,p)
    if k.parent then
        local q=stock[k.parent]
        return q~=nil and here(q,h) and used~=nil and taken(k)<k.rank
    end
    local at,s=k.at,k.spec
    local c,d=math.cos(k.yaw),math.sin(k.yaw)
    for _,q in {{-1,-1},{-1,1},{1,-1},{1,1},{0,0}} do
        local a,b=q[1]*s[2],q[2]*s[3]
        if not I.surface(h,p,at[1]+a*c-b*d,at[2]+a*d+b*c,at[3],s[4]+.025) then return false end
    end
    return true
end
-- Taken is what the game puts in your hand as something new to use. Putting it down and picking it up again is nothing new.
local function watch(h,p,now,first)
    if now<peek then return end
    peek=now+.2
    if not N("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION","h->b",p) then return end
    local x,y,z=F.at(p)
    for _,o in F.things(x,y,z,1.5) or {} do
        if seen[o] or not attached(o,p) or N("OBJECT::_GET_ENTITY_ITEM_USE_LIMIT","h->u32",o)<1 then continue end
        seen[o]=true
        if first then continue end -- was in your hand already
        local item=N("ENTITY::_GET_OBJECT_ITEM_HASH","h->u32",o)
        for i,c in INSIDE do
            local k=stock[i]
            if item==c.item and F.matches(k.obj,k.model) and beside(h,p,k.at[1],k.at[2],k.at[3],1.55,.87) then
                used[k.spec[1]]=math.min(k.last,taken(k)+1)
                save()
                again=0
            end
        end
    end
end
-- What should be put down next; nil when everything is there.
function K.next(h,id,p,now,discard)
    if not K.points[id] then return nil end
    local first=hull==nil
    if first then hull=h fill(id) end
    local day=today()
    if type(used)~="table" or used.day~=day or used.id~=id then
        if here(stock[BEER],h) then stock[BEER].old=true end -- half empty: a new one, once nobody has it
        used={day=day,id=id}
        again=0
    end
    watch(h,p,now,first)
    if now<again then return nil end
    tidy(h,id)
    local want=nil
    for i,k in stock do
        local gone=taken(k)>=(k.rank or k.last)
        if k.obj and not here(k,h) then
            k.obj=nil
            if i==BEER and not k.old then -- the whole pack was taken along
                used[k.spec[1]]=1
                gone=true
                save()
            end
        end
        if k.obj and (gone or k.old) and not inUse(k.obj) and not carried(k.obj) then discard(k) end
        if not k.obj then
            k.old=nil
            if not gone and not want and K.ready(h,k,p) then want=k end
        end
    end
    if not want then again=now+1.2 end
    return want
end
return K
