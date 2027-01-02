-- Sit on the chairs and loungers that the game puts on the yacht.
-- The furniture differs per hull, so it is looked up, never guessed. Seated people are fixed to the
-- hull, so they stay in their chair while the captain sails.
local N=vise.native.call
local F=require("yl_fleet")
local function make()
local S={}
-- Seat height above the foot of the object, and the poses to try in turn.
local chair={kind="sit",z=.46,reach=1.15,poses={0x3E5C6B0D,0xCE2530B4,0x1EDC8D07}} -- at a table, plain, armchair
local lounger={kind="lie",z=.40,reach=1.35,poses={0x8444291C,0x18171368,0xAED6A34C}} -- sunbathing, three kinds of chair
-- Sofas and built-in benches: part of the hull, so found by feeling for a cushion with a back to it.
local bench={kind="bench",z=.44,reach=1.3,poses={0xDCB81ADD,0x4867E9C3,0xCE2530B4}} -- sofa, bench, chair
local guest={bench={0x7E3A8C0F,0xDCB81ADD,0x4867E9C3},sit={0x1D47D2B5,0x15EA3162,0x3E5C6B0D,0xCE2530B4},lie={0x426E2C80,0x8444291C,0x18171368}}
local flat={0xAED6A34C,0x256E182A} -- on the back, on the belly: for a lounger without a raised headrest
local flatGuest={0xAED6A34C,0xE3178AB0}
local models={}
local double={} -- two mattresses side by side
for _,n in {"08a","08b","08c"} do double[vise.mm3_64("prop_am_lounger_"..n)]=.4 end
local function add(kind,prefix,names) for n in string.gmatch(names,"%S+") do models[vise.mm3_64(prefix..n)]=kind end end
add(chair,"prop_am_chair_",[[arm_06a arm_10a arm_11a arm_14a arm_14a_worn arm_14b arm_15a arm_19a arm_20a camping_01a camping_02a
    canvas_01a dated_01a dated_01b dated_02b deck_01a fold_01a leather_02a metal_01a metal_01b metal_01c metal_02a
    metal_02b metal_03a metal_04a metal_06a metal_08a metal_09a metal_09b metal_11a metal_12a metal_13a metal_15a
    metal_15b metal_18a metalpatio_01a modern_01a modern_04a modern_05a modern_06a modern_07a modern_09a modern_14a modern_14b
    modern_21a modern_30a modern_33a modern_41a modern_41b office_01a office_01b office_03a office_04a office_06a office_07a
    office_08a office_09a office_sn42_01a ornate_01a ornate_01b plastic_01a plastic_01b plastic_02a plastic_03a plastic_03b plastic_04a
    plastic_04b plastic_05a plastic_06a plastic_06b plastic_07a plastic_08a wicker_01a wicker_01b wicker_02a wicker_02b wicker_02c
    wicker_03a wicker_04a wicker_05b wicker_05c wicker_06a wicker_08a wicker_08b wicker_09a wood_01a wood_02a wood_03a
    wood_04a wood_04b wood_06a wood_07a wood_07b wood_08a wood_08b wood_09a wood_15b wood_17a wood_18a
    wood_20a wood_21a]])
add(lounger,"prop_am_lounger_",[[01a 01b 01c 02a 02b 02c 03a 04a 05a 06a 08a 08b 08c 11a
    12a 16a 18a 19a 23a 24a 24b 26a 27b 28a 30a 30c 30d 30e
    31e bed_02a bed_02b]])
-- Furniture added with the editor. What has a back is felt from the front, as built-in benches are, for its depth
-- and height differ per model; a pouf or a bed is used by its middle.
local soft={}
local beds={}
local mattress={}
local sleeper=nil -- a day bed that counts as a bed here, on this yacht
do
    local use={Sofa="wide",["Bamboo sofa"]="wide",Armchair="one",["Lounge chair"]="one",["Wicker chair"]="one",["Garden chair"]="one",["Folding chair"]="one",
        Stool=chair,Bench=chair,["Sun lounger"]=lounger,["Double bed"]=lounger,["Queen bed"]=lounger,["King bed"]=lounger}
    for _,g in require("jacht_inrichten_catalogus") do for _,q in g[3] do
        local how=use[q[2]]
        for _,m in {q[1],"0x"..string.gsub(string.sub(q[1],3),"^0+","")} do
            if how and not models[m] then
                if type(how)=="string" then soft[m]=how else models[m]=how soft[m]="middle" end
                if string.find(q[2]," bed$") then double[m]=.4 beds[m]=true end
            end
        end
    end end
end
local queue,asked={},{}
local hull,seats,nextScan=nil,{},0
local feltWay=0
local benches,open,feltPoint,nextFeel={},{},0,0 -- for the partner: benches and free deck, see S.scout()
local function who(r) return if not r.guest then "player" elseif S.crew and S.crew(r.p) then "captain" else "partner" end
local function relative(h,x,y,z) return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,x,y,z) end
-- The game's list seems to be limited, and in a harbour it fills up with things ashore.
-- So look at one small part of the yacht at a time: upper deck, stern, middle, bow.
local spots={{1.2,-3.6,3.8,2.6},{1.2,-6,3.8,2.6},{0,-8,2.5,4},{0,-2,2.5,4},{0,4,2.5,4}}
local spot=0
local function scan(h)
    local list={}
    spot=spot%#spots+1
    local c=spots[spot]
    local x,y,z=F.offset(h,c[1],c[2],c[3])
    local set=N("ITEMSETS::CREATE_ITEMSET","b->i32",true)
    if not N("ITEMSETS::IS_ITEMSET_VALID","i32->b",set) then return list end
    local ok,err=pcall(function()
        N("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",x,y,z,c[4],set,3)
        for i=0,N("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)-1 do
            local o=N("MISC::_GET_OBJECT_FROM_INDEXED_ITEM","i32->h",N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->i32",i,set))
            if vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o) then
                local m=N("ENTITY::GET_ENTITY_MODEL","h->u64",o)
                local kind=models[m]
                local how=soft[m]
                if (how=="wide" or how=="one") and N("ENTITY::IS_ENTITY_VISIBLE","h->b",o)~=false and N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",o,h) then
                    local u,v,w=relative(h,F.at(o))
                    local key=string.format("%.1f %.1f %.1f",u,v,w)
                    if not asked[key] then asked[key]=true table.insert(queue,{x=u,y=v,z=w,hd=F.heading(o)-F.heading(h)+math.pi,wide=how=="wide",n=0}) end
                elseif kind and N("ENTITY::IS_ENTITY_VISIBLE","h->b",o)~=false and N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",o,h) then
                    local u,v,w=relative(h,F.at(o))
                    -- These props face backwards: whoever sits there looks the other way.
                    local hd=F.heading(o)-F.heading(h)+math.pi
                    local q=mattress[m]
                    if q then -- its zero is not its middle
                        local k,l=math.cos(hd-math.pi),math.sin(hd-math.pi)
                        u,v=u+q[3]*k-q[4]*l,v+q[3]*l+q[4]*k
                        hd+=({[1]=0,[-1]=math.pi,[2]=-math.pi/2,[3]=math.pi/2})[q[2]] or 0
                    end
                    for _,side in (if q then (if q[5]>1.15 then {-q[5]/4,q[5]/4} else {0}) elseif double[m] then {-double[m],double[m]} else {0}) do
                        table.insert(list,{kind=kind,x=u+math.cos(hd)*side,y=v+math.sin(hd)*side,z=w+kind.z,floor=w,hd=hd,own=how=="middle" or nil,bed=beds[m] or (sleeper~=nil and m==sleeper),m=m})
                    end
                end
            end
        end
    end)
    N("ITEMSETS::DESTROY_ITEMSET","i32->",set)
    if not ok then error(err,0) end
    return list
end
-- The interior was changed (jacht_inrichten.luau): look for every place again. Whoever sits, stays.
function S.changed() hull,queue,asked=nil,{},{} end
function S.refresh(h,now)
    if h~=hull then hull,seats,nextScan,spot,queue,asked=h,{},0,0,{},{} benches,open,feltPoint,nextFeel,feltWay={},{},0,now+4,0 end
    if not h or now<nextScan then return end
    nextScan=now+(if #seats<3 then 1 else 3)
    -- Furniture fixed to this hull does not move: keep what was found, add what is new.
    local before=#seats
    for _,new in scan(h) do
        local known=false
        for _,old in seats do
            if old.kind==new.kind and F.distance(old.x,old.y,new.x,new.y)<.25 and math.abs(old.z-new.z)<.4 then known=true break end
        end
        if not known then table.insert(seats,new) end
    end
    if #seats~=before then vise.log(string.format("[Leonida Yachts] %d seats on this yacht",#seats)) end
end
local people={} -- everyone this module has seated: ped -> state
-- Where the hips are in each pose, seen from the person: right, forward, up. Measured in game (2026-12-29).
local hipsAt={[0xDCB81ADD]={0,-.03,.15},[0xAED6A34C]={0,.02,.09},[0x256E182A]={0,-.05,.10},[0x3E5C6B0D]={0,.03,.18},
    [0x4867E9C3]={0,-.05,.12},[0xCE2530B4]={0,-.13,.16},[0x1EDC8D07]={0,.11,.12},[0x8444291C]={.01,.10,.08},[0x18171368]={0,-.03,.10},
    [0x426E2C80]={0,0,.09},[0x7E3A8C0F]={0,0,.17},[0x1D47D2B5]={0,-.10,.14},[0x15EA3162]={0,.01,.17},[0xE3178AB0]={0,-.01,.05}}
do -- and what was measured since, for the other poses
    local ok,saved=pcall(vise.storage.get,"hips")
    if ok and type(saved)=="table" then for k,o in saved do
        local pose=tonumber(k,16)
        if pose and not hipsAt[pose] and type(o)=="table" and type(o[1])=="number" and type(o[2])=="number" and type(o[3])=="number" then hipsAt[pose]=o end
    end end
end
local above={sit=.15,lie=.12,bench=.18,deck=.08} -- on deck: the ankles above the floor -- hips above the cushion
local pelvis=vise.joaat("SKEL_Pelvis")
local function alive(p) return p and vise.native.handle_valid(p) and N("ENTITY::DOES_ENTITY_EXIST","h->b",p) and not N("ENTITY::IS_ENTITY_DEAD","h->b",p) end
local function using(p,pose) return N("PED::IS_PED_USING_SCENARIO_HASH","h,u32->b",p,pose) end
-- On a seat of the game the player's pose has no name: IS_PED_USING_SCENARIO_HASH stays false while they sit there,
-- 0.00 m off (measured 2026-12-29). There any pose counts.
local function seated(r) return using(r.p,r.poses[r.try]) or (r.point~=nil and N("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",r.p,true)) end
-- Height of whatever lies under a point of the hull, measured from "floor".
-- Under way the hull that rays hit is not exactly where the game says the yacht is: a frame at 12 m/s is 0.2 m.
-- That put people on the edge of a bench. "lag" is that difference, see calibrate().
local lag=0
local function height(h,p,u,v,floor,top)
    local x,y,z=F.offset(h,u,v+lag,floor)
    local hit,point,normal,entity=buffer.create(32),buffer.create(32),buffer.create(32),buffer.create(32)
    local ray=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",x,y,z+top,x,y,z-.1,-1,p,4)
    if N("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",ray,hit,point,normal,entity,false)==2 and buffer.readi32(hit,0)~=0 then
        -- People are no furniture: the partner's own knees looked like a bench.
        local o=buffer.readstring(entity,0,16)
        if vise.native.handle_valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o) and N("ENTITY::IS_ENTITY_A_PED","h->b",o) then return end
        return buffer.readf32(point,8)-z
    end
end
-- The front edge of the stern bench is part of every Dibnah hull, 8.65 m behind the middle. Where the rays find
-- it now tells how far they are off.
local function calibrate(h,p)
    lag=0
    if F.speed(h)<1 then return end
    for _,x in {-.8,.8} do
        for i=0,13 do
            local v=-8-i*.1
            local c=height(h,p,x,v,1.4,1.3)
            if c and c>.3 then
                if c>.6 or i==0 then break end
                local a,b=v,v+.1
                for _=1,4 do
                    local m=(a+b)/2
                    local d=height(h,p,x,m,1.4,1.3)
                    if d and d>.3 then a=m else b=m end
                end
                lag=math.clamp((a+b)/2+8.65,-.5,.5)
                return
            end
        end
    end
end
-- A cushion in direction dx,dy from u,v: at sitting height, level to both sides, with something to lean on behind it.
local function feel(h,p,u,v,floor,dx,dy)
    local front,seat
    for _,d in {.4,.6,.8} do
        local c=height(h,p,u+dx*d,v+dy*d,floor,1.3)
        if c and c>.62 then return end
        if c and c>.3 then front,seat=d,c break end
    end
    if not front then return end
    local back
    for i=2,18 do
        local d=front+i*.05
        local c=height(h,p,u+dx*d,v+dy*d,floor,1.5)
        if not c or c<seat-.12 then return end
        if c>seat+.2 then back=d break end
    end
    if not back or back-front<.25 then return end
    -- The real front edge: the knees belong just past it, or the lower legs go through the cushion.
    local edge=front
    for i=1,4 do
        local c=height(h,p,u+dx*(front-i*.05),v+dy*(front-i*.05),floor,1.3)
        if not c or math.abs(c-seat)>.09 then break end
        edge=front-i*.05
    end
    -- And room for the back, which leans behind the hips.
    local d=math.max(edge+.2,math.min(back-.29,edge+.45))
    -- Level to both sides, a back behind, and room for both legs in front: in the corner of a bench the knees
    -- would go through the cushion around it. Then move along the bench, to the nearest place that does fit.
    for _,move in {0,.15,-.15,.3,-.3,.45,-.45,.6,-.6} do
        local a,b=u-dy*move,v+dx*move
        local function at(ahead,side) return height(h,p,a+dx*ahead-dy*side,b+dy*ahead+dx*side,floor,1.5) end
        local fits=true
        for _,side in {-.2,.2} do
            local c=at(d,side)
            if not c or math.abs(c-seat)>.09 then fits=false break end
            for _,out in {.1,.3} do
                local leg=at(edge-out,side*1.3)
                if leg and leg>seat-.15 then fits=false break end
            end
            if not fits then break end
        end
        if fits and move~=0 then
            local c=at(back,0)
            if not c or c<seat+.15 then fits=false end
        end
        if fits then return {kind=bench,x=a+dx*d,y=b+dy*d,z=floor+seat,floor=floor,cushion=seat,hd=math.atan2(dx,-dy)} end
    end
end
local ways={{0,1},{1,0},{0,-1},{-1,0},{.707,.707},{.707,-.707},{-.707,-.707},{-.707,.707}}
local feltAt,feltFor=-9,nil
-- The bench next to the player, if any. One direction at a time, all eight in under half a second: feeling them
-- all at once made the game stutter for 0.1 s.
local found,turnTo={},0
function S.bench(h,p,now)
    if feltFor~=h then feltFor,found,feltAt=h,{},-9 end
    local u,v,w=relative(h,F.at(p))
    if now-feltAt>=.05 then
        feltAt=now
        turnTo=turnTo%#ways+1
        calibrate(h,p)
        local d=ways[turnTo]
        local s=feel(h,p,u,v,w-1,d[1],d[2])
        found[turnTo]=if s then {s=s,at=now} else nil
    end
    local best,score
    local hd=F.heading(p)-F.heading(h)
    for i,d in ways do
        local f=found[i]
        if not f or now-f.at>.9 or (best and i>4) then continue end
        if F.distance(f.s.x,f.s.y,u,v)>1.7 or math.abs(w-1-f.s.floor)>.5 then continue end
        -- Prefer the one the player looks at.
        local k=-math.sin(hd)*d[1]+math.cos(hd)*d[2]
        if not score or k>score then best,score=f.s,k end
    end
    if best then
        for _,r in people do if r.h==h and F.distance(r.seat.x,r.seat.y,best.x,best.y)<.6 and math.abs(r.seat.floor-best.floor)<.8 then best=nil break end end
        if best and S.others and S.others(best.x,best.y,best.floor) then best=nil end
    end
    return best
end
-- Fixing someone to the moving yacht: move, fix and pose, all in the same frame. Measured in game with test figures
-- (2026-12-29): that held every time, also for someone already seated. Never call DETACH_ENTITY on somebody who is
-- still in a pose: the game carries it out seconds later, and they come loose after they were fixed again. Moving
-- someone lets them go by itself.
-- Ways to fix somebody (flags 0x10, 0x40, 0x200, 0x400). The first is proven for the player; for the partner the next is
-- tried when they keep sliding.
local GUEST={{false,false,false,true},{false,true,false,true},{true,false,false,true},{false,false,false,false}}
local guestWay=1
local function tie(r,x,y,z,hd)
    local w=GUEST[if r.guest then guestWay else 1]
    N("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",r.p,r.h,-1,x,y,z,0,0,hd,w[1],w[2],w[3],w[4],2)
end
local function place(r,now,x,y,z,hd)
    r.world=nil
    r.goal,r.start,r.off,r.refixed={x,y,z,hd},now,0,nil
    local u,v,w=F.offset(r.h,x,y,z)
    F.move(r.p,u,v,w,F.heading(r.h)+hd)
    tie(r,x,y,z,hd)
    N("TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",r.p,r.poses[r.try],-1,false,0,-1,false) -- no intro: some begin with a step aside
end
local begin
-- Guests of a party: fixed to the yacht themselves a pose ends again and again under way (measured 2027-01-02),
-- a seat of the game holds. So a guest only gets the latter: try again with the next pose, or give the place up.
local function anew(r,now)
    r.misses=(r.misses or 0)+1
    if r.misses>8 then
        vise.log(string.format("[Leonida Yachts] guest cannot sit at %.1f %.1f",r.seat.x,r.seat.y))
        r.lost,r.start=true,now
        return
    end
    r.how,r.try,r.direct,r.noPoint,r.tied=nil,r.try%#r.poses+1,true,nil,nil
    begin(r,now)
end
-- The game's own way (what everybody ashore sits on): a scenario point, made fast to the yacht. Proven in game with the
-- player on a yacht lying still (2026-12-29): walks up, sits down, 0.00 m off. No fixing and no holding the yacht still.
local NOBODY=string.rep("\0",16)
local points,made,refusals,strays,byWorld={},0,0,0,false
-- Which way of asking works differs per pose, and is not known beforehand: a chair at once, a bench or bed did not
-- (2026-12-29). Try them once, briefly, and remember per pose what worked. First: walk up to it. The rest: be there already.
local HOW={{true,false,false,false,false},{true,false,false,false,false},{true,true,false,false,false},{true,false,false,true,false},{true,false,false,false,true}}
-- Places where somebody was pushed off, seen from the yacht: something stands or sticks out there. Not again for a while.
local shun={}
local function shunned(x,y,floor,now)
    for i=#shun,1,-1 do
        local q=shun[i]
        if q[4]<now then table.remove(shun,i) elseif F.distance(x,y,q[1],q[2])<.7 and math.abs(floor-q[3])<.6 then return true end
    end
    return false
end
local know={}
do local keep=vise.storage.get("seatways") if type(keep)=="table" then for k,n in keep do if type(n)=="number" then
    if HOW[n] then know[k]=n elseif n<=-2 then know[k]=0 end
end end end end
-- A pose the game took in no way at all, two times: not tried again, that only makes them jump about.
local function refuse(k)
    local keep=vise.storage.get("seatways")
    if type(keep)~="table" then keep={} end
    local n=keep[k]
    if type(n)=="number" and n>0 then return end
    keep[k]=math.max((n or 0)-1,-2)
    pcall(vise.storage.set,"seatways",keep)
end
local function key(r) return string.format("%08X%s",r.poses[r.try],if r.guest then "g" else "") end
local function there(o) return o~=nil and vise.native.handle_valid(o) and N("TASK::DOES_SCENARIO_POINT_EXIST","h->b",o)==true end
local function unpoint(r)
    if r.point and there(r.point) then pcall(N,"TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",r.point,false) end
    r.point=nil
end
local function pointAt(r,x,y,z,hd)
    if points.hull~=r.h then points,made,refusals,strays={hull=r.h},0,0,0 end
    if not S.party and (refusals>=3 or (strays>=3 and F.speed(r.h)>1)) then return end
    local pose=r.poses[r.try]
    local key=string.format("%08X %.2f %.2f %.2f %.2f %s",pose,x,y,z,hd,tostring(byWorld))
    local o=points[key]
    if there(o) then N("TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",o,true) return o end
    if made>=(if S.party then 300 else 80) then return end
    made+=1
    o=N("TASK::CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY","h,h,u32,v3,f32,u64,f32,b->h",r.h,NOBODY,pose,x,y,z,if byWorld then F.heading(r.h)+hd else hd,0,0,false)
    if there(o) then
        local a,b,c=N("TASK::_SCENARIO_POINT_GET_COORDS","h,b->v3",o,true)
        local u,v,w=F.offset(r.h,x,y,z)
        if F.distance(a,b,u,v)<1.5 and math.abs(c-w)<1.5 then points[key],refusals=o,0 return o end
        N("TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",o,false)
    end
    refusals+=1
    if refusals==3 then vise.log("[Leonida Yachts] the game gives no seats of its own here, the old way then") end
end
-- Where the hips are, or on deck the lowest foot, in the frame of the yacht.
local function bone(r,name)
    local b=N("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",r.p,name)
    if type(b)~="number" or b<0 then return end
    local x,y,z=N("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",r.p,b)
    return x,y,z
end
local footL,footR=vise.joaat("SKEL_L_Foot"),vise.joaat("SKEL_R_Foot")
local function part(r)
    if not r.loop then return bone(r,pelvis) end
    local _,_,a=bone(r,footL)
    local _,_,b=bone(r,footR)
    if not a or not b then return end
    local x,y=F.at(r.p)
    return x,y,math.min(a,b)
end
-- Where the person has to be for the hips to rest on the cushion, or the feet on the deck.
local function goalOf(r)
    local s,pose=r.seat,r.poses[r.try]
    if s.pose then return s.x,s.y,s.z end -- sofa points were made for their pose
    local want=above[s.kind.kind]
    local o=hipsAt[pose] or (if r.loop then {0,0,-.87} else {0,0,want})
    local n=r.nudge or {0,0,0}
    local k,m=math.cos(s.hd),math.sin(s.hd)
    return s.x-k*o[1]+m*o[2]+n[1],s.y-m*o[1]-k*o[2]+n[2],s.floor+(s.cushion or 0)+want-o[3]+n[3]
end
-- While somebody sits or stands in a place of the world, the yacht has to lie still: people that are fixed to it
-- do not follow its rolling (measured: 0.1 to 0.2 m), only things do.
local ice
local function melt(all)
    if not ice then return end
    if not all then
        if S.keep then return end
        for _,r in people do if r.world and not r.point then return end end
    end
    if vise.native.handle_valid(ice) and N("ENTITY::DOES_ENTITY_EXIST","h->b",ice) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",ice,false) end
    ice=nil
end
local function calm(h) return not S.sailing and not vise.native.handle_valid(F.driver(h)) and F.speed(h)<2.5 end
-- Every frame: does whoever is fixed stay with the yacht? If not, fix them again at once.
function S.frame(now)
    local need
    for p,r in people do
        if not alive(p) or not vise.native.handle_valid(r.h) then continue end
        if r.point then
            -- The game keeps them there. See whether it does.
            if r.settled and not r.leaving and not r.lost and now-r.settled>1.5 then -- sitting down itself takes up to 4 s, from a step beside it
                local x,y,z=relative(r.h,F.at(p))
                local g,v=r.spot,F.speed(r.h)
                local d=math.sqrt((x-g[1])^2+(y-g[2])^2+(z-g[3])^2)
                local early=now-r.settled<8
                if not early then r.most,r.fast=math.max(r.most or 0,d),math.max(r.fast or 0,v) end
                -- Others are put right on the spot: whoever is a step away then, is walking off.
                r.off=if d>(if early then (if r.guest then 1 else 2.5) elseif r.loop then 1.2 else .6)+v*.06 then (r.off or 0)+1 else 0
                local name=who(r)
                if v>3 then r.under=r.under or now else r.under=nil end
                if r.off>=20 and r.guest and early and v<1 and not r.redone then
                    r.redone,r.direct=true,true
                    begin(r,now)
                elseif r.off>=20 and r.loop and v<1 and not S.party then
                    -- On deck it is not the place but the point they walk off: fixed there the old way the captain
                    -- stood still for 27 s, 0.00 m off (measured 2027-01-02). So no second try with a point.
                    vise.log(string.format("[Leonida Yachts] %s walks off the game's own place at %.1f %.1f, %.2f m: the old way",name,r.seat.x,r.seat.y,d))
                    r.noPoint=true
                    begin(r,now)
                elseif r.off>=20 and r.guest and v<1 and strays<4 then
                    -- Twice put right on the spot, twice pushed off it: the old way there only makes them jump about.
                    vise.log(string.format("[Leonida Yachts] %s is pushed off at %.1f %.1f, %.2f m: somewhere else",name,r.seat.x,r.seat.y,d))
                    strays+=1
                    table.insert(shun,{r.seat.x,r.seat.y,r.seat.floor,now+900})
                    r.off,r.lost=0,true
                elseif r.off>=20 then
                    vise.log(string.format("[Leonida Yachts] %s does not stay on the game's own seat, %.2f m off at %.1f m/s: the old way",name,d,v))
                    strays+=1
                    if S.party then anew(r,now) continue end
                    r.noPoint=true
                    begin(r,now)
                elseif not r.rode and r.under and now-r.under>10 then
                    r.rode=true
                    vise.log(string.format("[Leonida Yachts] %s rides along on the game's own seat: at most %.2f m off, up to %.1f m/s",name,r.most,r.fast))
                end
            end
            continue
        end
        if r.world and not r.leaving then
            if calm(r.h) then need=r.h
            else
                vise.log(string.format("[Leonida Yachts] under way: %s taken along",who(r)))
                begin(r,now)
            end
        end
        if r.goal and not r.leaving and not r.lost and now>r.start then
            -- Every frame, for at 10 m/s a tenth of a second is a metre. "Attached to the yacht" is also true for
            -- someone who just stands on it; IS_ENTITY_ATTACHED is not.
            local fixed=N("ENTITY::IS_ENTITY_ATTACHED","h->b",p)
            local x,y,z=relative(r.h,F.at(p))
            local g=r.goal
            local d=math.sqrt((x-g[1])^2+(y-g[2])^2+(z-g[3])^2)
            local v=F.speed(r.h)
            -- Under way the partner slides while the yacht speeds up or slows down, although the game calls them attached
            -- (measured: a metre a second). Put back in small steps, before it shows, not a metre at once.
            if r.guest and v>.5 and fixed and not r.refixed and d>.15+v*.03 and d<3 and using(p,r.poses[r.try]) then
                local wx,wy,wz=F.offset(r.h,g[1],g[2],g[3])
                F.move(p,wx,wy,wz,F.heading(r.h)+g[4])
                r.slips=(r.slips or 0)+1
                r.off=0
                if r.slips%40==0 then
                    vise.log(string.format("[Leonida Yachts] partner slides, way %d: put back %d times in %.0f s, yacht %.1f m/s",guestWay,r.slips,now-r.start,v))
                    guestWay=guestWay%#GUEST+1
                end
                tie(r,g[1],g[2],g[3],g[4])
                continue
            end
            -- Some poses shift a little, and a frame of travel is only a difference in when the game says so.
            r.off=if d>(if r.loop then 1 else .45)+v*.03 then -- standing about they wander half a metre by themselves
                 (r.off or 0)+1 else 0
            local name=who(r)
            if r.refixed and now>=r.refixed then
                -- Fixed again without starting the pose over: did that work, and in the right place?
                local good=fixed and d<.2+v*.03
                vise.log(string.format("[Leonida Yachts] %s fixed again without a jerk: %s, %.2f m off",name,tostring(good),d))
                r.refixed=nil
                if not good then begin(r,now) continue end
            end
            if not r.refixed and (not fixed or r.off>=3) then
                r.repin=(r.repin or 0)+1
                vise.log(string.format("[Leonida Yachts] %s came loose after %.1f s, %.2f m off (pose %08X, fixed %s, yacht %.1f m/s)",name,now-r.start,d,r.poses[r.try],tostring(fixed),v))
                if r.guest and fixed and r.repin>=3 then
                    -- Something there keeps pushing the partner away: somewhere else, and not here again for a while.
                    vise.log(string.format("[Leonida Yachts] partner pushed away at %.1f %.1f, tries another place",r.seat.x,r.seat.y))
                    r.seat.avoid=now+600
                    r.lost=true
                elseif r.repin>8 then r.lost=true
                elseif d<1.5+v*.03 and using(p,r.poses[r.try]) then
                    -- Slid away although the game calls them attached (seen when the yacht pulled away): attaching
                    -- alone is ignored then, they have to be moved in the same frame.
                    if fixed or d>.5+v*.03 then
                        local wx,wy,wz=F.offset(r.h,g[1],g[2],g[3])
                        F.move(p,wx,wy,wz,F.heading(r.h)+g[4])
                    end
                    r.off=0
                    -- The game lets the player go itself, about 0.25 s in, when the pose really starts. Starting the
                    -- pose over then only makes that happen again; fix them and let the pose go on.
                    tie(r,g[1],g[2],g[3],g[4])
                    r.refixed=now+.04
                else begin(r,now) end
            elseif now-r.start>10 then
                if not r.held then r.held=true vise.log(string.format("[Leonida Yachts] %s holds, 10 s, %.2f m off, yacht %.1f m/s%s",name,d,v,if r.guest then string.format(", way %d, put back %d times",guestWay,r.slips or 0) else "")) end
                if now-(r.fine or now)>10 then r.repin=0 r.fine=now end
                r.fine=r.fine or now
            end
        end
    end
    if need and not N("ENTITY::_IS_ENTITY_FROZEN","h->b",need) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",need,true) ice=need
    elseif not need then melt() end
end
-- A pose not measured yet: see where the hips are once the body has come to rest, keep that, and put them right once.
-- Seen from the person and not from the yacht, so sailing does not disturb it.
local function watch(r,now)
    local s,pose=r.seat,r.poses[r.try]
    if r.levels>0 or not above[s.kind.kind] or now-(r.watched or 0)<.3 then return end
    r.watched=now
    local x,y,z=part(r)
    if not z then return end
    local a,b,c=F.at(r.p)
    local hd=F.heading(r.h)+s.hd
    local k,m=math.cos(hd),math.sin(hd)
    local dx,dy=x-a,y-b
    local u,v,w=k*dx+m*dy,-m*dx+k*dy,z-c
    local o=r.hips
    r.hips={u,v,w}
    if not o then return end
    r.calm=if F.distance(u,v,o[1],o[2])>.025 or math.abs(w-o[3])>.025 then 0 else (r.calm or 0)+1
    if r.calm<3 then return end
    r.levels=1
    local known=hipsAt[pose]
    vise.log(string.format("[Leonida Yachts] at rest after %.1f s: pose %08X, hips %.2f %.2f %.2f from the body (%s), rays %.2f m off, yacht %.1f m/s",now-r.start,pose,u,v,w,if known then "known" else "new",r.lag or 0,F.speed(r.h)))
    if known or math.abs(u)>.8 or math.abs(v)>.8 or math.abs(w)>1.2 then return end
    hipsAt[pose]={u,v,w}
    local keep={}
    for q,at in hipsAt do keep[string.format("%08X",q)]=at end
    pcall(vise.storage.set,"hips",keep)
    if (if r.loop then math.abs(w+.87)>.03 else F.distance(u,v,0,0)>.12 or math.abs(w-above[s.kind.kind])>.08) then begin(r,now) end
end
-- In a place of the world: see where they ended up, and when that is beside or above the seat, put them right.
local function prove(r,now)
    local s,want=r.seat,above[r.seat.kind.kind]
    if r.proved or not want or now-(r.watched or 0)<.25 then return end
    if r.point and now-r.settled<8 then return end -- sitting down itself: turning, and a step from beside it
    r.watched=now
    local turn=F.heading(r.p)-F.heading(r.h)-s.hd
    turn=math.abs(math.atan2(math.sin(turn),math.cos(turn)))
    if r.point and turn>.6 and not r.loop then
        -- Not known beforehand: is the direction of a point seen from the yacht, or from the north?
        vise.log(string.format("[Leonida Yachts] seat of the game faces %.2f wrong%s",turn,if r.swung then ", the old way" else ", the other way of counting"))
        if r.swung then r.noPoint=true else byWorld,r.swung=not byWorld,true end
        r.direct=true
        begin(r,now)
        return
    end
    -- Under way a place seen from the yacht is some decimetres off: no putting right then.
    if r.point and F.speed(r.h)>.8 then r.hips=nil return end
    local x,y,z=part(r)
    if not z then return end
    local u,v,w=relative(r.h,x,y,z)
    local o=r.hips
    r.hips={u,v,w}
    if not o then return end
    r.calm=if F.distance(u,v,o[1],o[2])>.03 or math.abs(w-o[3])>.03 then 0 else (r.calm or 0)+1
    if r.calm<2 and now-r.settled<(if r.point then 14 else 6) then return end
    r.proved=true
    local up=w-s.floor-(s.cushion or 0)-want
    local dx,dy=if r.loop then 0 else s.x-u,if r.loop then 0 else s.y-v
    local side=F.distance(0,0,dx,dy)
    -- On a seat of the game putting right means getting up and sitting down again: only when it is really wrong.
    local good=side<(if r.point then .3 else .08) and math.abs(up)<(if r.point then .2 else .035) and turn<(if r.point then .6 else .35)
    r.fixes=(r.fixes or 0)+(if good then 0 else 1)
    vise.log(string.format("[Leonida Yachts] %s in place after %.1f s (%s %08X): %.2f m beside, %.2f m too high, turned %.2f: %s",who(r),now-r.start,s.kind.kind,r.poses[r.try],side,up,turn,if good then "good" elseif r.fixes>2 then "left so" else "put right"))
    if good or r.fixes>2 then return end
    local n=r.nudge or {0,0,0}
    r.nudge={math.clamp(n[1]+dx,-.5,.5),math.clamp(n[2]+dy,-.5,.5),math.clamp(n[3]-up,-.5,.5)}
    r.direct=true
    begin(r,now)
end
-- Set from yacht_life: true while a captain is hired.
S.sailing=false
function begin(r,now)
    local s,pose=r.seat,r.poses[r.try]
    r.quiet,r.levels,r.hips,r.calm,r.proved=nil,0,nil,0,nil
    r.start,r.settled=now,nil
    unpoint(r)
    r.off,r.most,r.fast,r.under=0,nil,nil,nil
    if not r.noPoint and not r.tied then
        local x,y,z=goalOf(r)
        -- A few directions are enough for someone standing about: then the points can be used again.
        local hd=if r.loop then math.round(s.hd*4/math.pi)*math.pi/4 else s.hd
        if r.loop then x,y=math.round(x*5)/5,math.round(y*5)/5 end
        local o=pointAt(r,x,y,z,hd)
        if o then
            r.point,r.world,r.goal,r.spot=o,true,nil,{x,y,z}
            local near=r.direct or r.guest or r.loop
            r.how=r.how or know[key(r)] or 1
            if near and r.how==1 then r.how=2 end
            r.patience=if r.how==1 then 7 else 3
            if near or r.how>1 then
                local a,b,c=F.offset(r.h,x,y,z)
                F.move(r.p,a,b,c,F.heading(r.h)+hd)
            end
            N("TASK::TASK_USE_SCENARIO_POINT","h,h,i32,i32,b,b,u32,b,f32,b,b->",r.p,o,0,-1,HOW[r.how][1],HOW[r.how][2],0,HOW[r.how][3],-1,HOW[r.how][4],HOW[r.how][5])
            melt()
            return
        end
        if S.party then r.lost=true return end
        r.noPoint=true
    end
    if not r.tied and calm(r.h) and F.anchor(r.h,true) then
        -- Lying still. Hold the yacht, as Leonida Yachts does for its bed. The player walks up and sits down with the
        -- game's own animations; the partner, out of sight, is simply there.
        if not N("ENTITY::_IS_ENTITY_FROZEN","h->b",r.h) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",r.h,true) ice=r.h end
        r.world,r.goal=true,nil
        local walk=not r.direct and not r.guest and not r.loop
        r.patience=if walk then 9 else 4
        local x,y,z=F.offset(r.h,goalOf(r))
        local hd=F.heading(r.h)+s.hd
        if not walk then F.move(r.p,x,y,z,hd) end
        N("TASK::TASK_START_SCENARIO_AT_POSITION","h,u32,v3,f32,i32,b,b,i32,f32,b->",r.p,pose,x,y,z,hd,-1,walk,not walk,0,0,false)
        return
    end
    r.patience=5
    r.nudge=nil
    local x,y,z=goalOf(r)
    place(r,now,x,y,z,s.hd)
    melt()
end
local function taken(s) return s.user~=nil and people[s.user]~=nil end
-- For the partner: feel the yacht from above, one point at a time, for benches and for free deck to stand on.
local grid={}
for v=-8,9 do for _,u in {0,-1.1,1.1} do table.insert(grid,{u,v}) end end
-- The floors of the Dibnah, measured (2026-12-29): stern and saloon, bow, upper deck. The coaming beside the bow
-- bench (2.7 to 3.0) and the roof (3.9 to 4.1) are flat as well, but nobody belongs there.
local function onDeck(z) return math.abs(z-1.39)<.12 or math.abs(z-2.23)<.12 or math.abs(z-3.8)<.08 end
local function feelSofa(h,p)
    local q=queue[1]
    -- Four ways round, the usual front first; two distances; and for a sofa three places side by side.
    local way,far=q.n%4,if q.n%8<4 then 1.1 else .85
    local side=({0,.6,-.6})[q.n//8+1]
    q.n+=1
    if not side or (side~=0 and not q.wide) then table.remove(queue,1) return end
    local a=(q.face or q.hd+({[0]=0,math.pi,math.pi/2,-math.pi/2})[way])
    local fx,fy=-math.sin(a),math.cos(a)
    local s=feel(h,p,q.x+fx*far+fy*side,q.y+fy*far-fx*side,q.z,-fx,-fy)
    if not s or F.distance(s.x,s.y,q.x,q.y)>1.2 then return end
    q.face=a
    q.n=(q.n+7)//8*8 -- this place is known: on to the next beside it
    for _,b in benches do if F.distance(b.x,b.y,s.x,s.y)<.5 and math.abs(b.floor-s.floor)<.5 then return end end
    table.insert(benches,s)
    vise.log(string.format("[Leonida Yachts] added seat at %.2f %.2f, floor %.2f, cushion %.2f",s.x,s.y,s.floor,s.cushion))
end
function S.scout(h,p,now)
    if h==hull and #queue>0 and now>=nextFeel and F.speed(h)<1 then nextFeel=now+.1 lag=0 feelSofa(h,p) return end
    if h~=hull or feltPoint>#grid or now<nextFeel then return end
    nextFeel=now+.1
    -- One direction at a time: a few rays per go, so the game does not stutter.
    if feltWay==0 then feltPoint+=1 end
    feltWay=(feltWay+1)%5
    calibrate(h,p)
    local u,v=grid[feltPoint][1],grid[feltPoint][2]
    local z=height(h,p,u,v,0,6)
    local deck=z and z>1.2 and z<4.1
    if not deck then feltWay=0
    elseif feltWay>0 then
        local s=feel(h,p,u,v,z,ways[feltWay][1],ways[feltWay][2])
        -- Not over the diving bag.
        if s and onDeck(s.floor) and F.distance(s.x,s.y,-1.1,-8.32)>1.1 then
            local known=false
            for _,b in benches do if F.distance(b.x,b.y,s.x,s.y)<.7 and math.abs(b.floor-s.floor)<.5 then known=true break end end
            if not known then
                table.insert(benches,s)
                vise.log(string.format("[Leonida Yachts] bench at %.2f %.2f, floor %.2f, cushion %.2f",s.x,s.y,s.floor,s.cushion))
            end
        end
    else
        local flat=true
        for _,o in {{.35,0},{-.35,0},{0,.35},{0,-.35}} do
            local c=height(h,p,u+o[1],v+o[2],0,6)
            if not c or math.abs(c-z)>.06 then flat=false break end
        end
        if flat then table.insert(open,{x=u,y=v,floor=z}) end
    end
    if feltPoint==#grid and feltWay==0 then
        feltPoint+=1
        -- Only a real deck: a table or a sunpad is flat as well.
        for i=#open,1,-1 do
            if not onDeck(open[i].floor) or F.distance(open[i].x,open[i].y,-1.1,-8.32)<1 then table.remove(open,i) end
        end
        vise.log(string.format("[Leonida Yachts] places for your partner: %d chairs and loungers, %d benches, %d on deck",#seats,#benches,#open))
    end
end
-- Give up a place without getting up first: place() takes them straight out of the old pose.
function S.leave(p)
    local r=people[p]
    if not r then return end
    people[p]=nil
    unpoint(r)
    if r.seat.user==p then r.seat.user=nil end
end
-- Any place at all, sitting somewhat more often than standing; not where somebody is, nor where they just were.
function S.random(h,q,p,now)
    if h~=hull then return end
    local sit,stand={},{}
    local a,b,c=relative(h,F.at(p))
    local u,v,w=relative(h,F.at(q))
    local function clear(x,y,floor)
        if F.distance(x,y,a,b)<1.2 and math.abs(c-1-floor)<1.2 then return false end
        if F.distance(x,y,u,v)<1 and math.abs(w-1-floor)<1.2 then return false end
        if shunned(x,y,floor,now) or (S.others and S.others(x,y,floor)) then return false end
        for _,r in people do if r.h==h and F.distance(r.seat.x,r.seat.y,x,y)<.8 and math.abs(r.seat.floor-floor)<.8 then return false end end
        return true
    end
    local crew=S.crew~=nil and S.crew(q)==true -- the captain keeps out of your bed
    for _,list in {seats,benches} do
        for _,s in list do if not (crew and (s.bed or mattress[s.m])) and not taken(s) and (s.avoid or 0)<now and clear(s.x,s.y,s.floor) then table.insert(sit,s) end end
    end
    for _,s in open do if (s.avoid or 0)<now and clear(s.x,s.y,s.floor) then table.insert(stand,s) end end
    local list=if #stand==0 or (#sit>0 and math.random()<.6) then sit else stand
    if #list==0 then return end
    return list[math.random(#list)],list==stand
end
-- The editor measures beds before they are fixed to the yacht: height, where the head goes, middle and width.
function S.mattresses(s)
    if type(s)~="string" then return end
    local new=false
    for m,h,side,x,y,w in string.gmatch(s,"(0x%x+),(%-?[%d%.]+),(%-?%d),(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+);") do
        h,side,x,y,w=tonumber(h),tonumber(side),tonumber(x),tonumber(y),tonumber(w)
        if h and x and y and w and h>.15 and h<1.1 and not mattress[m] then mattress[m],new={h,side,x,y,w},true end
    end
    if new then S.changed() end
end
-- A bed whose mattress was measured: its numbers, for the game's own bed scene.
function S.mattress(s) return if s and s.bed and beds[s.m] then mattress[s.m] else nil end
function S.sleeper(m) sleeper=m end
function S.near(h,p)
    if h~=hull or #seats==0 then return end
    local x,y,z=relative(h,F.at(p))
    local best,far
    for _,s in seats do
        local d=F.distance(x,y,s.x,s.y)
        if d<s.kind.reach and math.abs(z-s.floor-1)<.8 and (not far or d<far) and not taken(s) then best,far=s,d end
    end
    return best
end
function S.sit(h,p,s,now,isGuest)
    if people[p] or not s then return false end
    local x,y,z=relative(h,F.at(p))
    local r={h=h,p=p,seat=s,try=1,poses=if isGuest then guest[s.kind.kind] else s.kind.poses,guest=isGuest,from={x,y,z,F.heading(p)-F.heading(h)}}
    -- Walking there only works on the same deck and nearby.
    r.direct=math.abs(z-1-s.floor)>.6 or F.distance(x,y,s.x,s.y)>5
    calibrate(h,p)
    r.lag=lag
    if (s.bed or mattress[s.m]) and not s.turned then
        local q=mattress[s.m]
        s.cushion,s.turned=if q then q[1] else .55,true
        vise.log(string.format("[Leonida Yachts] bed %s: mattress %.2f (%s)",s.m,s.cushion,if q then "measured" else "guessed"))
    end
    if not s.cushion then
        for _,d in {{0,0},{.13,0},{-.13,0},{0,.13},{0,-.13}} do
            local c=height(h,p,s.x+d[1],s.y+d[2],s.floor,if s.own then 1.2 else .75)
            if c and c>.12 and c<(if s.own then .95 else .62) and (not s.cushion or c<s.cushion) then s.cushion=c end
        end
        s.cushion=s.cushion or (if s.kind.kind=="lie" then .32 else .44)
    end
    if s.bed then
        -- Flat, and simply there: walking up to the middle of a bed fails, and the poses for a lounger step aside.
        r.poses,r.direct=if isGuest then flatGuest else flat,true
    elseif s.kind.kind=="lie" then
        if s.own and not s.turned then
            -- The head belongs at the headboard, whichever way the model was made.
            s.turned=true
            local a=height(h,p,s.x+math.sin(s.hd)*1.05,s.y-math.cos(s.hd)*1.05,s.floor,1.6) or 0
            local b=height(h,p,s.x-math.sin(s.hd)*1.05,s.y+math.cos(s.hd)*1.05,s.floor,1.6) or 0
            if b>a+.15 then s.hd+=math.pi end
        end
        -- Is there a raised headrest? Otherwise the back would hang in the air.
        local a=height(h,p,s.x,s.y,s.floor,1.1)
        local b=height(h,p,s.x+math.sin(s.hd)*.75,s.y-math.cos(s.hd)*.75,s.floor,1.1)
        if a and b and a>.12 and b-a<.15 then r.poses=if isGuest then flatGuest else flat end
    end
    if s.pose then r.poses={s.pose} end
    if isGuest then r.try=math.random(#r.poses) end
    -- Rather a pose that is known to work on a seat of the game.
    for _=1,#r.poses do if know[key(r)]~=0 then break end r.try=r.try%#r.poses+1 end
    if know[key(r)]==0 and not S.party then r.noPoint=true if not isGuest then r.try=1 end end
    r.since=now
    people[p],s.user=r,p
    begin(r,now)
    return true
end
-- No chair: hold on to the deck where they stand and keep changing what they do.
function S.deck(h,p,poses,now,at,face)
    if people[p] then return false end
    local x,y,z=relative(h,F.at(p))
    local hd=F.heading(p)-F.heading(h)
    if face then hd=face end
    if at then x,y,z,hd=at.x,at.y,at.floor+.95,math.random()*math.pi*2
    else
        -- The deck itself, not where the body happens to be: halfway up from a seat that was .35 m too high, and the
        -- game then put them on the deck above or below in turn (2.06 m too high, .38 too low).
        local c=height(h,p,x,y,z-1.6,1.2)
        if c then z=z-1.6+c+.95 end
    end
    people[p]={h=h,p=p,seat={kind={kind="deck"},x=x,y=y,z=z,floor=z-.95,hd=hd},try=math.random(#poses),poses=poses,guest=true,loop=true,from={x,y,z,hd}}
    begin(people[p],now)
    return true
end
function S.decked(p) return people[p]~=nil and people[p].loop==true end
function S.busy(p) return people[p]~=nil end
-- Lying in a bed you placed: there you can sleep as well.
function S.bed(p) local r=people[p] return r~=nil and r.settled~=nil and not r.leaving and r.seat.bed==true end
-- Leonida Yachts's own sofa and bed points, for resting and TV while the captain sails.
function S.spot(pt,floor,pose) return {kind={kind="sofa",z=pt[3]-floor,reach=0,poses={pose}},x=pt[1],y=pt[2],z=pt[3],floor=floor,cushion=pt[3]-floor,hd=pt[4],pose=pose} end
function S.settled(p) return people[p]~=nil and people[p].settled~=nil end
-- Up again. With its own animation when the game sat them down; otherwise at once, back where they stood.
function S.stand(p,now)
    local r=people[p]
    if not r then return end
    local here=vise.native.handle_valid(p) and N("ENTITY::DOES_ENTITY_EXIST","h->b",p)
    local ship=vise.native.handle_valid(r.h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",r.h)
    if now and here and ship and r.world and r.settled and not r.guest and (r.point or not S.sailing) then
        if r.leaving then return end
        r.leaving=now
        N("TASK::CLEAR_PED_TASKS","h,b,b->",p,false,false)
        return
    end
    if not r.guest and now==nil then vise.log(string.format("[Leonida Yachts] player up after %.1f s (pose %s, settled %s, yacht %.1f m/s)",N("MISC::GET_GAME_TIMER","->i32")/1000-r.start,tostring(here and using(p,r.poses[r.try])),tostring(r.settled~=nil),if ship then F.speed(r.h) else 0)) end
    people[p]=nil
    unpoint(r)
    if r.seat.user==p then r.seat.user=nil end
    if not here then return end
    N("TASK::CLEAR_PED_TASKS","h,b,b->",p,true,false)
    melt()
    if ship and N("ENTITY::IS_ENTITY_DEAD","h->b",p) then N("ENTITY::DETACH_ENTITY","h,b,b->",p,false,true)
    elseif ship then
        local x,y,z=F.offset(r.h,r.from[1],r.from[2],r.from[3])
        F.move(p,x,y,z,F.heading(r.h)+r.from[4])
    end
end
-- Up on the spot where they are now, not where they once came from: whoever has somewhere to go.
function S.rise(p)
    local r=people[p]
    if not r then return end
    if alive(p) and alive(r.h) then
        local x,y,z=relative(r.h,F.at(p))
        r.from={x,y,z,F.heading(p)-F.heading(r.h)}
    end
    S.stand(p)
end
-- You push a direction: on a seat of the game you simply walk off it. Its own way of getting up only when that fails.
function S.walk(p,now)
    local r=people[p]
    if not r or r.leaving then return end
    if r.point and r.settled then r.leaving,r.walking=now,true else S.stand(p,now) end
end
-- Changed your mind on the way to the seat: no more tries, you stay where you are.
function S.cancel(p,now)
    local r=people[p]
    if not r or r.settled or r.leaving or r.guest or now-(r.since or r.start)<1 then return end
    vise.log("[Leonida Yachts] player walks off before sitting down")
    S.rise(p)
end
-- A free place next to somebody who sits, and for a bed the other half. Not on another deck.
function S.beside(h,q,p,reach)
    local me=people[p]
    if h~=hull or not me or me.loop then return end
    local s=me.seat
    local best,far
    for _,list in {seats,benches} do
        for _,o in list do
            local d=F.distance(o.x,o.y,s.x,s.y)
            if o~=s and (not taken(o) or o.user==q) and d>.55 and d<(reach or 5) and math.abs(o.floor-s.floor)<.6 then
                local free=true
                for w,r in people do if w~=q and r.h==h and F.distance(r.seat.x,r.seat.y,o.x,o.y)<.55 and math.abs(r.seat.floor-o.floor)<.8 then free=false end end
                -- Lying next to somebody lying, sitting next to somebody sitting: the other kind counts as further away.
                local k=d+(if (o.bed==true)~=(s.bed==true) or (o.kind.kind=="lie")~=(s.kind.kind=="lie") then 3 else 0)
                if free and (not far or k<far) then best,far=o,k end
            end
        end
    end
    return best
end
-- Since when somebody sits, to tell one time from the next.
function S.since(p) local r=people[p] return if r and r.settled and not r.leaving and not r.loop then r.settled else nil end
function S.leaving(p) return people[p]~=nil and people[p].leaving~=nil end
-- How far somebody still is from their seat of the game.
local function spare(r)
    local x,y,z=relative(r.h,F.at(r.p))
    return math.sqrt((x-r.spot[1])^2+(y-r.spot[2])^2+(z-r.spot[3])^2)
end
-- Returns "busy", or "stop" once this person no longer sits.
function S.step(p,h,now)
    local r=people[p]
    if not r then return "stop" end
    if h~=r.h or not alive(p) or N("PED::IS_PED_RAGDOLL","h->b",p) then S.stand(p) return "stop" end
    if r.lost then S.stand(p) return "stop" end
    if r.leaving then
        if seated(r) then r.quiet=nil else r.quiet=r.quiet or now end
        if r.walking and now-r.leaving>1.2 and seated(r) then r.walking=nil N("TASK::CLEAR_PED_TASKS","h,b,b->",p,false,false) end
        if r.quiet and now-r.quiet>(if r.walking then .1 else .45) then
            people[p]=nil
            unpoint(r)
            if r.seat.user==p then r.seat.user=nil end
            return "stop"
        end
        if now-r.leaving>6 or (S.sailing and not r.point) then S.stand(p) return "stop" end
        return "busy"
    end
    -- "Active" drops out now and then while they simply sit; it only counts for sitting down.
    if seated(r) and (r.settled or (r.point and now-r.start>.8 and spare(r)<.3) or (using(p,r.poses[r.try]) and N("TASK::IS_PED_ACTIVE_IN_SCENARIO","h,b->b",p,true))) then
        r.quiet=nil
        if not r.settled then
            r.settled=now
            r.fails=0
            if r.point and know[key(r)]~=r.how then
                know[key(r)]=r.how
                local keep={}
                local old=vise.storage.get("seatways")
                if type(old)=="table" then for k,n in old do if type(n)=="number" and n<0 then keep[k]=n end end end
                for k,n in know do if n>0 then keep[k]=n end end
                pcall(vise.storage.set,"seatways",keep)
            end
            vise.log(string.format("[Leonida Yachts] %s %s, pose %d of %d%s",who(r),r.seat.kind.kind,r.try,#r.poses,if r.point then ", on a seat of the game, way "..r.how else ""))
        elseif not r.loop and not r.point and not r.checked and now-r.settled>7 then
            -- Never leave anyone hanging in the air: whoever is not on the seat by now gets up.
            r.checked=true
            local x,y,z=relative(h,F.at(p))
            if F.distance(x,y,r.seat.x,r.seat.y)>1.2 or math.abs(z-r.seat.floor-r.seat.cushion)>.9 then
                vise.log(string.format("[Leonida Yachts] %s not on the seat (%.1f m off), standing up",who(r),F.distance(x,y,r.seat.x,r.seat.y)))
                r.seat.avoid=now+120
                S.stand(p)
                return "stop"
            end
        elseif not r.loop and r.goal then
            watch(r,now)
        elseif r.world and not r.seat.pose and not r.proved then
            prove(r,now)
        elseif r.loop and r.goal and r.levels==0 then
            watch(r,now)
        elseif r.loop and now-r.settled>40 then
            r.nudge,r.fixes=nil,nil
            r.try=r.try%#r.poses+1
            begin(r,now)
        end
    elseif r.settled then
        r.quiet=r.quiet or now
        if now-r.quiet>(if r.world then 2.5 else 1.2) then
            if r.world and not r.guest then S.stand(p) return "stop" end
            -- The game ends a pose by itself now and then; getting up is a step of half a metre (that was the "sliding").
            -- Only quick endings in a row count, and then another pose does better than the same one again.
            r.again=if now-r.start>30 then 1 else (r.again or 0)+1
            if r.again>6 then vise.log("[Leonida Yachts] pose keeps ending") S.stand(p) return "stop" end
            if r.guest and not r.loop and not r.seat.pose and #r.poses>1 and r.again>=2 then
                r.try=r.try%#r.poses+1
                r.nudge,r.fixes=nil,nil
                vise.log(string.format("[Leonida Yachts] pose ended by itself, partner tries pose %d of %d",r.try,#r.poses))
            end
            if r.loop and r.point and r.again>=2 and not S.party then
                r.noPoint=true
                vise.log(string.format("[Leonida Yachts] %s: the pose on deck keeps ending, the old way",who(r)))
            end
            begin(r,now)
        end
    elseif now-r.start>r.patience and r.point then
        local x,y,z=relative(h,F.at(p))
        local d=math.sqrt((x-r.spot[1])^2+(y-r.spot[2])^2+(z-r.spot[3])^2)
        if S.party then anew(r,now) return "busy" end
        r.how+=1
        local first=know[key(r)]==nil and not r.other
        local more=first and HOW[r.how]~=nil
        vise.log(string.format("[Leonida Yachts] %s does not get onto the game's own seat (%s %08X, way %d, any pose %s, %.2f m away)%s",who(r),r.seat.kind.kind,r.poses[r.try],r.how-1,
            tostring(N("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",p,true)),d,if more then "" else ", not with this pose"))
        if not more then
            -- What worked before is not forgotten because of one time.
            if (know[key(r)] or 0)>0 then r.noPoint=true begin(r,now) return "busy" end
            know[key(r)]=0
            if F.speed(r.h)<1 then refuse(key(r)) end
            -- Another pose, briefly; none left: the old way, with the first again.
            r.how,r.other=nil,true
            local was=r.try
            for _=1,#r.poses do
                r.try=r.try%#r.poses+1
                if know[key(r)]~=0 or r.try==was then break end
            end
            if know[key(r)]==0 then r.noPoint,r.try=true,1 vise.log("[Leonida Yachts] the old way") else r.direct=true end
        end
        begin(r,now)
    elseif now-r.start>r.patience and r.world then
        -- Could not get there on foot: straight into place; and if that fails too, fixed to the yacht.
        vise.log("[Leonida Yachts] "..(if r.direct or r.guest then "this pose does not start here" else "could not walk to the seat, placed on it"))
        if r.direct or r.guest then
            r.fails=(r.fails or 0)+1
            r.try=r.try%#r.poses+1
            if r.fails>=#r.poses then r.tied,r.fails=true,0 end
        end
        r.direct=true
        begin(r,now)
    elseif now-r.start>r.patience then
        r.fails=(r.fails or 0)+1
        if r.fails>=#r.poses then vise.log("[Leonida Yachts] no pose works here: "..r.seat.kind.kind) S.stand(p) return "stop" end
        r.try=r.try%#r.poses+1
        begin(r,now)
    end
    return "busy"
end
-- Another yacht, or a fresh start: try the seats of the game again.
function S.renew() table.clear(shun) points,made,refusals,strays,byWorld={},0,0,0,false table.clear(know) end
function S.clear() for p in table.clone(people) do pcall(S.stand,p) end pcall(melt,true) end
-- How high the hips are above the cushion; nil when not known.
function S.hips(p)
    local r=people[p]
    if not r then return nil end
    local x,y,z=bone(r,pelvis)
    if not z then return nil end
    local _,_,w=relative(r.h,x,y,z)
    return w-r.seat.floor-(r.seat.cushion or 0)
end
-- A seat measured beforehand, and feeling for a built-in bench from a place on deck, in one direction.
function S.fixed(x,y,floor,seat,hd) return {kind=bench,x=x,y=y,z=floor+seat,floor=floor,cushion=seat,hd=hd} end
function S.feel(h,p,u,v,floor,dx,dy) return feel(h,p,u,v,floor,dx,dy) end
return S
end
local M=make()
M.another=make -- a set of its own, for the guests of a party
return M
