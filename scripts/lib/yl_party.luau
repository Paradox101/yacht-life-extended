-- A party on the yacht: guests who dance on every deck and sit on the yacht's own benches, also under way.
-- They stand and sit on places of the game that are fast to the yacht; fixed to it themselves they would slide.
-- Names of the dances: Kerosene (MIT).
local N=vise.native.call
local valid=vise.native.handle_valid
local F=require("yl_fleet")
-- A set of seats of its own. Only what is built into the yacht is used here, not your furniture.
local Seats=require("yl_seats").another()
Seats.party=true
Seats.sailing=true -- never hold the yacht still for a guest
Seats.crew=function() return true end
local P={detail=function() end}
local GUESTS,SITTERS,SEEK,SWAP=30,15,15,15 -- how many at most, how many of them sit; seconds to fill the seats; seconds between two who change places
local SCOUT=25 -- seconds to look for benches
local AWAY=20 -- seconds you may be away
-- Grown-ups, women and men in turn, and how they dance: for women and men alike.
local KINDS={
    luxury={{"a_f_x_aa_daywearelegant_mixed_mixed_high_00","s_m_x_aa_barstaffformal_00","a_f_x_aa_localrefined_nightlife_mixed_high_00",
        "a_m_m_aa_corporate_formal_mixed_high_00","a_f_x_aa_daywearelegant_mixed_mixed_high_00","s_m_x_aa_hotelstafffrontdeskhigh_00",
        "a_f_m_aa_corporate_formal_mixed_high_00","s_m_x_aa_banktellerhigh_00","a_f_x_aa_daywearelegant_mixed_mixed_high_00",
        "s_m_x_aa_shopkeeperjewelryhigh_00","a_f_x_aa_localrefined_nightlife_mixed_high_00","s_m_x_aa_barstaffformal_00"},
        {0x562CB17D,0x68AA60CB,0x431C74E2,0x24B4D1A8,0x68AA60CB,0x6BDDE801}}, -- latin, a drink, techno low, hiphop low, a drink, rock
    swim={{"a_f_y_aa_localsexy_swim_athletic_mid_00","a_m_y_aa_localsexy_swim_athletic_mid_00","a_f_y_aa_touristsexy_swim_mixed_mid_00","a_m_y_aa_touristsexy_swim_athletic_mid_00",
        "a_f_x_aa_promotergirl_swim_athletic_mid_00","a_m_x_aa_vicecityphony_swim_mixed_high_00","a_f_y_aa_touristhipster_swim_mixed_mid_00","a_m_y_aa_touristhipster_swim_mixed_mid_00"},
        {0x24B4D1A8,0x2D4B22B4,0x7785B0CE,0xB99AA242,0x562CB17D,0x6BDDE801,0xA9227024,0x431C74E2}},
    wild={{"a_f_y_aa_sugarbaby_nightlife_mixed_mid_00","a_m_y_aa_nightlife_sexy_mixed_mid_00","a_f_y_aa_nightlife_sexy_mixed_mid_00","a_m_y_aa_raver_nightlife_mixed_mid_00",
        "a_f_y_aa_localnightlife_sexy_mixed_mid_00","a_m_y_aa_localnightlife_sexy_mixed_mid_00","a_f_y_aa_raver_nightlife_mixed_mid_00","a_m_y_aa_clubgay_nightlife_mixed_mid_00"},
        {0xA9227024,0xC3ED327F,0x7801796B,0xAF92DD46,0x456735B1,0x4C47DFD6,0xE163006E,0xB0472C8E}}, -- hiphop, hands in the air, rock and techno, all high
}
for _,k in KINDS do for i,name in k[1] do k[1][i]=vise.mm3_64(name) end end
local UP=.95 -- the middle of a person above the deck
local function log(s,...) vise.log("[Leonida Yachts] party: "..string.format(s,...)) end
local function detail(s,...) P.detail("[Leonida Yachts] party: "..string.format(s,...)) end
local function exists(h) return h~=nil and valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true end
local function relative(h,x,y,z) return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,x,y,z) end

local now=0
local t=nil -- the party that is on
local going={} -- told to go: looked at again until they are really gone

local function away(h)
    if not exists(h) then return end
    N("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",h,false,false)
    if N("ENTITY::IS_ENTITY_ATTACHED","h->b",h) then N("ENTITY::DETACH_ENTITY","h,b,b->",h,false,true) end
    N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
    N("PED::DELETE_PED","buf->",buffer.fromstring(h))
end
local function stop(why)
    if not t then return end
    local q=t
    t=nil
    log("over: %s, %d guests",why,#q.guests)
    if q.request then pcall(N,"VISE::_CREATE_RELEASE","u32->b",q.request) if q.place then table.insert(q.spots,q.place) end end
    for _,g in q.guests do
        if g.seat then pcall(Seats.leave,g.h) end
        if g.spot then table.insert(q.spots,g.spot) end
        local ok,err=pcall(away,g.h)
        if not ok then log("sending away failed: %s",tostring(err)) end
        if g.point then pcall(N,"TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",g.point,false) end
        table.insert(going,{h=g.h,model=g.model,at=now,n=0})
    end
    if q.loading then for _,m in q.models do pcall(N,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",m) end end
    return q
end
local function sweep()
    for i=#going,1,-1 do
        local g=going[i]
        if now-g.at<1 then continue end
        if not F.matches(g.h,g.model) then
            table.remove(going,i)
            if #going==0 then log("everybody is gone") end
            continue
        end
        g.n+=1
        g.at=now
        if g.n>5 then log("somebody stays behind, the game does not delete them") table.remove(going,i) continue end
        N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",g.h,true,true)
        N("ENTITY::DELETE_ENTITY","buf->",buffer.fromstring(g.h))
    end
end

-- Free deck, felt per floor, so below a roof as well. Seen from the middle of the hull: height, how far off it may be.
-- Dibnah measured; the other two worked out from the places the yacht mod uses there, the log tells what is really there.
local HULLS={
    [vise.mm3_64("dibnah")]={name="Dibnah",from=-8.5,to=9,floors={{1.39,.12,"stern and saloon"},{2.23,.12,"bow"},{3.8,.08,"upper deck"}},keep={{-1.1,-8.32}}},
    [vise.mm3_64("calder")]={name="CB69",from=-9,to=10,floors={{.45,.25,"stern and saloon"},{1.6,.35,"bow"},{2.73,.06,"upper deck"}},keep={{3.65,-6.51}}},
    [vise.mm3_64("yakuruna")]={name="Yakuruna",from=-11.5,to=11,floors={{2.08,.15,"stern and saloon"},{2.67,.06,"bow"},{4.37,.06,"upper deck"}},keep={{1.35,-7.45}},
        -- measured 2027-01-02: its hull bulges behind the sofas, which feels like a bench; so only cushions count, and these
        cushions=true,seats={{-.6,-10.15,2.38,.45,0},{.6,-10.15,2.38,.45,0},{-1.2,-9.65,2.38,.45,-math.pi/2},{1.2,-9.65,2.38,.45,math.pi/2},
            {-.6,5.38,2.67,.46,0},{.6,5.38,2.67,.46,0},{-1.15,5.85,2.67,.46,-math.pi/2},{1.15,6.35,2.67,.46,math.pi/2}}},
}
local FLOORS=HULLS[F.ship].floors
local HEAD=1.75 -- felt from so high above a floor: below the ceiling
local hit,point,normal,entity=buffer.create(32),buffer.create(32),buffer.create(32),buffer.create(32)
-- From one point of the yacht to another. Nil: nothing in between. Else how high the world is there; second: a person.
local function ray(h,p,u,v,w,a,b,c)
    local x,y,z=F.offset(h,u,v,w)
    local i,j,k=F.offset(h,a,b,c)
    local r=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",x,y,z,i,j,k,-1,p,4)
    if N("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",r,hit,point,normal,entity,false)~=2 or buffer.readi32(hit,0)==0 then return nil end
    local o=buffer.readstring(entity,0,16)
    return buffer.readf32(point,8)-z+w,exists(o) and N("ENTITY::IS_ENTITY_A_PED","h->b",o)==true,o
end
local function height(h,p,u,v,floor)
    local z,somebody=ray(h,p,u,v,floor+HEAD,u,v,floor-.3)
    return if somebody then nil else z
end
local GRID={}
local function grid(hull)
    FLOORS,GRID=hull.floors,{}
    for v=hull.from,hull.to,.5 do for _,u in {0,-1.1,1.1,-.7,.7,-1.8,1.8} do table.insert(GRID,{u,v}) end end
end
local AROUND={{1,0},{-1,0},{0,1},{0,-1}}
-- Stairs stay free: from here you could walk onto a step, up or down, or into the opening of a staircase.
local STEPWAYS={{1,0},{-1,0},{0,1},{0,-1},{.707,.707},{.707,-.707},{-.707,.707},{-.707,-.707}}
local function byStairs(p,u,v,z)
    for _,o in STEPWAYS do
        if ray(t.ship,p,u,v,z+.75,u+o[1]*1.15,v+o[2]*1.15,z+.75) then continue end -- a railing, wall or counter in between
        local was=z
        for _,d in {.5,.75,1,1.25} do
            local q,somebody=ray(t.ship,p,u+o[1]*d,v+o[2]*d,z+HEAD,u+o[1]*d,v+o[2]*d,z-3)
            if not q or somebody then break end
            if q<was-.14 then return true end -- down
            if was>z+.1 and q>was+.1 and q<was+.34 then return true end -- a second step up
            if q>z+.34 and was==z then break end -- furniture
            if q>was+.1 then was=q end
        end
    end
    return false
end
local function room(p,u,v,f)
    local z=height(t.ship,p,u,v,f[1])
    if not z or math.abs(z-f[1])>f[2] then return nil end
    for _,q in t.spots do if math.abs(q.floor-z)<.5 and F.distance(u,v,q.x,q.y)<1 then return nil end end
    for _,o in AROUND do
        local q=height(t.ship,p,u+o[1]*.35,v+o[2]*.35,f[1])
        if not q or math.abs(q-z)>.06 then return nil end
    end
    -- No wall, railing or cabinet within reach, at the hips and at the head.
    for _,up in {.9,1.6} do for _,o in AROUND do
        if ray(t.ship,p,u,v,z+up,u+o[1]*.45,v+o[2]*.45,z+up) then return nil end
    end end
    if byStairs(p,u,v,z) then t.steps+=1 return nil end
    return z
end
local function feel(p)
    t.cell+=1
    local c=GRID[t.cell]
    if not c then return true end
    for _,k in t.hull.keep do if F.distance(c[1],c[2],k[1],k[2])<1.1 then return false end end -- the diving gear
    for i,f in FLOORS do
        local z=room(p,c[1],c[2],f)
        if z then table.insert(t.spots,{x=c[1],y=c[2],floor=z,deck=i,hd=math.random()*math.pi*2}) end
    end
    return false
end
-- In turn from every deck, so they are spread over the yacht.
-- Benches that are part of the hull, on every floor. A few at a time, so the game does not stutter.
local WAYS={{0,1},{1,0},{0,-1},{-1,0},{.707,.707},{.707,-.707},{-.707,-.707},{-.707,.707}}
local PLACED={}
pcall(function() for _,group in require("jacht_inrichten_catalogus") do for _,q in group[3] do PLACED[string.upper(string.sub(q[1],3))]=true end end end)
-- The yacht itself, or a part that hangs on it (cushions are loose parts on some yachts). Not what you can put down yourself.
local function builtIn(o)
    if not exists(o) then return false end
    local m=N("ENTITY::GET_ENTITY_MODEL","h->u64",o)
    if m==t.model0 then return not t.hull.cushions end
    if not N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",o,t.ship) then return false end
    local name=string.format("%016X",m)
    t.parts[name]=(t.parts[name] or 0)+1
    return not PLACED[name]
end
local function hullOnly(p,b)
    -- What is really under them: the yacht itself, not a sofa or chair that stands on it.
    for _,d in {{0,0},{.15,0},{-.15,0}} do
        local z,somebody,o=ray(t.ship,p,b.x+d[1],b.y+d[2],b.floor+1.3,b.x+d[1],b.y+d[2],b.floor+.1)
        if not z or somebody or not builtIn(o) then return false end
    end
    return true
end
local function benches(p)
    local began=vise.perf.now_ms()
    while vise.perf.now_ms()-began<3 do
        t.bench+=1
        local n=t.bench-1
        local way=WAYS[n%#WAYS+1] n//=#WAYS
        local f=FLOORS[n%#FLOORS+1] n//=#FLOORS
        local u=({0,-1.1,1.1,-2,2,-.6,.6})[n%7+1] n//=7
        local v=t.hull.from+n*.7
        if v>t.hull.to then return true end
        local z=height(t.ship,p,u,v,f[1])
        if z and math.abs(z-f[1])<=f[2] then
            local b=Seats.feel(t.ship,p,u,v,z,way[1],way[2])
            if b then
                local new=true
                for _,q in t.benches do if F.distance(q.x,q.y,b.x,b.y)<.62 and math.abs(q.floor-b.floor)<.5 then new=false break end end
                if new and hullOnly(p,b) then
                    b.deck=f[3]
                    table.insert(t.benches,b)
                    detail("  built-in seat at %.2f %.2f, %s, floor %.2f, cushion %.2f",b.x,b.y,f[3],b.floor,b.cushion)
                elseif new then t.loose+=1 end
            end
        end
    end
    return false
end
local function spread()
    local by,list={},{}
    for i,f in FLOORS do by[i]={} end
    for _,s in t.spots do table.insert(by[s.deck],math.random(#by[s.deck]+1),s) end
    for i,f in FLOORS do detail("%d free places: %s",#by[i],f[3]) end
    while #list<#t.spots do for i in FLOORS do local s=table.remove(by[i]) if s then table.insert(list,s) end end end
    t.spots=list
end

local function pose(g) return t.dances[g.dance] end
-- The old way: fixed to the yacht themselves. They slide when it speeds up, and putting them back ends the dance.
local function fix(g)
    local s=g.spot
    local x,y,z=F.offset(t.ship,s.x,s.y,s.floor+UP)
    F.move(g.h,x,y,z,F.heading(t.ship)+s.hd)
    N("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",g.h,t.ship,-1,s.x,s.y,s.floor+UP,0,0,s.hd,false,false,false,true,2)
end
-- The way of the game: a place to dance that is fast to the yacht. The captain rode along on one at 6.4 m/s, 0.00 m off.
local NOBODY=string.rep("\0",16)
local function there(o) return o~=nil and valid(o) and N("TASK::DOES_SCENARIO_POINT_EXIST","h->b",o)==true end
local function unpoint(g)
    if g.point and there(g.point) then N("TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",g.point,false) end
    g.point=nil
end
local function pointFor(g)
    local s=g.spot
    s.points=s.points or {}
    local o=s.points[pose(g)]
    if there(o) then N("TASK::_SET_SCENARIO_POINT_ACTIVE","h,b->",o,true) return o end
    if t.made>=150 then return nil end
    t.made+=1
    o=N("TASK::CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY","h,h,u32,v3,f32,u64,f32,b->h",t.ship,NOBODY,pose(g),s.x,s.y,s.floor+UP,s.hd,0,0,false)
    if not there(o) then return nil end
    s.points[pose(g)]=o
    return o
end
local function show(g,on)
    g.hidden=not on
    N("ENTITY::SET_ENTITY_VISIBLE","h,b->",g.h,on)
end
local function dance(g,n)
    if g.hidden then show(g,true) end
    unpoint(g)
    g.dance=n
    g.start,g.went,g.off,g.stopped=now,nil,0,nil
    local o=if g.old then nil else pointFor(g)
    if o then
        g.point=o
        local s=g.spot
        local x,y,z=F.offset(t.ship,s.x,s.y,s.floor+UP)
        F.move(g.h,x,y,z,F.heading(t.ship)+s.hd)
        N("TASK::TASK_USE_SCENARIO_POINT","h,h,i32,i32,b,b,u32,b,f32,b,b->",g.h,o,0,-1,true,false,0,false,-1,false,false)
        return
    end
    if not g.old then g.old=true detail("guest %d: no place of the game, the old way",g.n) end
    fix(g)
    N("TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",g.h,pose(g),-1,false,0,-1,false)
end
-- Every frame: do they stay where they belong? Under way they slide; then put back in the same frame.
local function hold(g,v)
    local x,y,z=relative(t.ship,F.at(g.h))
    local s=g.spot
    local d=math.sqrt((x-s.x)^2+(y-s.y)^2+(z-s.floor-UP)^2)
    if now-g.start<.5 then return end
    if not g.went then return end
    if d>g.most then g.most=d end
    if g.point then
        -- The game keeps them there. Only whoever is really gone starts again.
        g.off=if d>1.2+v*.06 then g.off+1 else 0
        if g.off>=20 then
            detail("guest %d is %.1f m from the place at %.1f m/s, starts again",g.n,d,v)
            g.slips+=1
            dance(g,g.dance)
        end
        return
    end
    if d>.35+v*.03 or not N("ENTITY::IS_ENTITY_ATTACHED","h->b",g.h) then
        g.slips+=1
        fix(g)
    end
end
-- Now and then: do they dance?
local function watch(g)
    if N("PED::IS_PED_USING_SCENARIO_HASH","h,u32->b",g.h,pose(g)) or (g.point and N("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",g.h,true)) then
        g.stopped=nil
        if not g.went then
            g.went=true
            detail("guest %d dances: %08X, after %.1f s, %s",g.n,pose(g),now-g.start,if g.point then "place of the game" else "old way")
        end
        return
    end
    g.stopped=g.stopped or now
    if now-math.max(g.stopped,g.start)<(if g.went then 1.5 else 5) then return end
    g.tries+=1
    if g.went then g.ends+=1 end
    detail("guest %d: %08X %s (%d)",g.n,pose(g),if g.went then "ended by itself" else "does not start",g.tries)
    if not g.went and g.tries>=5 then g.old=true end
    dance(g,if not g.went and g.tries%2==0 then g.dance%#t.dances+1 else g.dance)
end

local function seen(h) return N("ENTITY::IS_ENTITY_ON_SCREEN","h->b",h)==true end
local function visible(u,v,w)
    local x,y,z=F.offset(t.ship,u,v,w)
    return N("CAMERA::IS_SPHERE_VISIBLE","v3,f32->b",x,y,z,.9)==true
end
-- A seat where nobody is, neither ours nor the captain or your partner. hidden: only where you do not look.
local function seatFor(h,p,hidden)
    local u,v,w=relative(t.ship,F.at(p))
    local first=math.random(#t.benches+1)
    for i=1,#t.benches do
        local s=t.benches[(first+i)%#t.benches+1]
        if s.user or (s.avoid or 0)>now or (F.distance(u,v,s.x,s.y)<1 and math.abs(w-1-s.floor)<1) then continue end
        if hidden and visible(s.x,s.y,s.floor+.8) then continue end
        local x,y,z=F.offset(t.ship,s.x,s.y,s.floor+.8)
        local near=F.people(x,y,z,.6)
        local free=near~=nil
        for q in near or {} do if q~=h then free=false end end
        if free then return s end
    end
    return nil
end
local function sit(g,s)
    if g.spot then unpoint(g) table.insert(t.spots,g.spot) g.spot=nil end
    g.seat=Seats.sit(t.ship,g.h,s,now,true)
    g.place=s
    g.since=now
    g.down=nil
    if g.seat then show(g,false) end -- the game lets them stand on the bench first and then sit down: not for your eyes
    return g.seat
end
local function up(g)
    Seats.leave(g.h)
    g.seat=nil
end
-- Every frame for whoever sits. Lost the seat: another one, or dancing.
local function seated(g,p)
    if Seats.step(g.h,t.ship,now)~="stop" then
        if g.hidden then
            local hips=if Seats.settled(g.h) then Seats.hips(g.h) else nil
            g.down=if hips and math.abs(hips)<.35 then g.down or now else nil
            local late=now-g.since>40
            if late or (g.down and now-g.down>1) then
                show(g,true)
                detail("guest %d is shown after %.1f s, hips %.2f above the cushion%s",g.n,now-g.since,hips or -9,if late then ", waited too long" else "")
            end
        end
        return
    end
    g.seat=nil
    if g.place then g.place.user=nil g.place.avoid=now+300 end
    detail("guest %d lost the seat after %.0f s",g.n,now-g.since)
    local s=seatFor(g.h,p)
    if s and sit(g,s) then return end
    g.spot=table.remove(t.spots)
    if g.spot then dance(g,math.random(#t.dances)) end
end
-- One who sits gets up to dance, or the other way round, when you do not look.
local function swap(p)
    local g=t.guests[math.random(#t.guests)]
    if not g or seen(g.h) then return end
    if g.seat then
        if not Seats.settled(g.h) then return end
        for i,s in t.spots do
            if not visible(s.x,s.y,s.floor+1) then
                local x,y,z=F.offset(t.ship,s.x,s.y,s.floor+1)
                local near=F.people(x,y,z,.9)
                if near and next(near)==nil then
                    up(g)
                    g.spot=table.remove(t.spots,i)
                    dance(g,math.random(#t.dances))
                    detail("guest %d gets up to dance",g.n)
                    return
                end
            end
        end
    else
        local s=seatFor(g.h,p,true)
        if s and sit(g,s) then detail("guest %d sits down",g.n) end
    end
end


-- kind: luxury, swim or wild. Returns what to say. Another kind while one is on: the same places, other guests.
function P.start(kind,h,p,at)
    now=at
    local k=KINDS[kind]
    if not k or t and t.kind==kind then return nil end
    if N("VISE::_IS_MISSION_ACTIVE","->b")==true then return "Not during a mission." end
    local model=exists(h) and N("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    local hull=HULLS[model]
    if not hull or not F.aboard(h,p) then return "Stand on your yacht first." end
    local models={}
    for _,m in k[1] do if N("STREAMING::IS_MODEL_VALID","u64->b",m)~=false then table.insert(models,m) end end
    if #models==0 then return "No guests available." end
    local old=if t then stop("another dress code") else nil
    grid(hull)
    t={kind=kind,models=models,dances=k[2],ship=h,hull=hull,model0=model,phase="feel",cell=0,spots={},guests={},at=now,next=0,look=0,made=0,bench=0,benches={},loose=0,parts={},steps=0}
    if old and old.ship==h and old.ready then
        t.spots,t.benches,t.made,t.ready,t.phase=old.spots,old.benches,old.made,true,"load"
        for _,s in t.benches do s.avoid=nil end
    end
    for _,m in models do N("STREAMING::REQUEST_MODEL","u64->",m) end
    t.loading=true
    log("%s on the %s",kind,hull.name)
    return "Your guests are on their way."
end
function P.stop(why) return stop(why or "sent home")~=nil end
function P.on() return if t then t.kind else nil end
function P.ship() return if t then t.ship else nil end
-- Somebody sits there, or is about to.
function P.taken(x,y,floor)
    if not t then return false end
    for _,g in t.guests do if g.seat and g.place and F.distance(g.place.x,g.place.y,x,y)<.6 and math.abs(g.place.floor-floor)<.8 then return true end end
    return false
end

local function ask(x,y,floor,hd)
    local a,b,c=F.offset(t.ship,x,y,floor+UP)
    t.model=t.models[#t.guests%#t.models+1]
    local id=N("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",t.model,a,b,c,F.heading(t.ship)+hd)
    if type(id)~="number" or id==0 then return false end
    t.request,t.asked=id,now
    return true
end
-- The next guest, somewhere nobody stands.
local function spawn(p)
    for i,s in t.spots do
        local x,y,z=F.offset(t.ship,s.x,s.y,s.floor+1)
        local near=F.people(x,y,z,.9)
        if near and next(near)~=nil then continue end
        if not ask(s.x,s.y,s.floor,s.hd) then t.full=true return end
        t.place=table.remove(t.spots,i)
        return
    end
    t.full=true
end
local function arrive()
    local state,h=N("VISE::_CREATE_RESULT","u32->i32,h",t.request)
    if state==2 and valid(h) then
        N("VISE::_CREATE_RELEASE","u32->b",t.request)
        t.request=nil
        local g={h=h,n=#t.guests+1,model=t.model,spot=t.place,slips=0,most=0,tries=0,ends=0,off=0,start=now}
        t.place=nil
        table.insert(t.guests,g)
        N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
        N("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
        N("ENTITY::RESET_ENTITY_ALPHA","h->",h)
        N("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
        if t.chair then
            local s=t.chair
            t.chair=nil
            sit(g,s)
            return
        end
        t.dancers=(t.dancers or 0)+1
        dance(g,(t.dancers-1)%#t.dances+1)
    elseif (state~=1 and state~=2) or now-t.asked>15 then
        pcall(N,"VISE::_CREATE_RELEASE","u32->b",t.request)
        if t.place then table.insert(t.spots,t.place) end
        t.request,t.place,t.chair,t.full=nil,nil,nil,true
        log("a guest did not come, state %s",tostring(state))
    end
end
local function sitting() local n=0 for _,g in t.guests do if g.seat then n+=1 end end return n end

local function step(p)
    if not exists(t.ship) or not F.live(t.ship,t.model0) then stop("the yacht is gone") return nil end
    if N("ENTITY::IS_ENTITY_DEAD","h->b",p) then stop("you died") return nil end
    local x,y=F.at(p)
    local a,b=F.at(t.ship)
    t.away=if F.distance(x,y,a,b)>60 then t.away or now else nil
    if t.away and now-t.away>AWAY then stop("you left") return "The party is over." end
    local look=now>=t.look
    if look then
        t.look=now+.25
        if N("VISE::_IS_MISSION_ACTIVE","->b")==true then stop("a mission") return "The party is over." end
    end
    local v=F.speed(t.ship)
    for i=#t.guests,1,-1 do
        local g=t.guests[i]
        if not F.live(g.h,g.model) then
            log("guest %d is gone or dead",g.n)
            table.remove(t.guests,i)
            if g.seat then Seats.leave(g.h) end
            unpoint(g)
            away(g.h)
            t.full=true
        elseif g.seat then seated(g,p)
        elseif g.spot then
            hold(g,v)
            if look then watch(g) end
        else -- no seat and no room to dance
            table.remove(t.guests,i)
            away(g.h)
        end
    end
    Seats.frame(now)
    if t.phase=="feel" then
        if now<t.next then return nil end
        t.next=now+.03
        if not feel(p) then return nil end
        if #t.spots<10 and not t.again then t.again,t.cell,t.spots,t.next=true,0,{},now+5 return nil end
        if #t.spots<1 then stop("no room") return "There is no room for a party here." end
        spread()
        t.phase,t.at="benches",now
    elseif t.phase=="benches" then
        if t.hull.seats and not t.fixed then
            t.fixed=true
            for _,q in t.hull.seats do table.insert(t.benches,Seats.fixed(q[1],q[2],q[3],q[4],q[5])) end
        end
        if not benches(p) and now-t.at<SCOUT then return nil end
        log("%d places to dance, %d seats, %d kept free by the stairs",#t.spots,#t.benches,t.steps)
        t.phase,t.at,t.ready="load",now,true
    elseif t.phase=="load" then
        if #going>0 and now-t.at<4 then return nil end -- the guests of before first
        for i=#t.models,1,-1 do
            if not N("STREAMING::HAS_MODEL_LOADED","u64->b",t.models[i]) then
                if now-t.at<20 then return nil end
                table.remove(t.models,i)
            end
        end
        if #t.models==0 then stop("models did not load") return "No guests available." end
        t.phase,t.at="seats",now
    elseif t.phase=="seats" then
        if t.request then arrive() return nil end
        if sitting()>=SITTERS or now-t.at>SEEK or t.full then t.phase="fill" return nil end
        if now>=t.next then
            t.next=now+.5
            local s=seatFor(p,p)
            if not s then t.phase="fill" elseif ask(s.x,s.y,s.floor,s.hd) then t.chair=s end
        end
    elseif t.phase=="fill" then
        if t.request then arrive() return nil end
        if #t.guests<GUESTS and not t.full then spawn(p) return nil end
        t.phase,t.swap="on",now+SWAP
        log("%d guests, %d of them sit",#t.guests,sitting())
        if #t.guests==0 then stop("nobody came") return "No guests available." end
        return "The party is on!"
    elseif now>=t.swap then t.swap=now+SWAP if #t.guests>0 then swap(p) end end
    return nil
end
-- Every frame. Returns a message to show, if any.
function P.tick(p,at)
    now=at
    if #going>0 then sweep() end
    if not t then return nil end
    local ok,said=pcall(step,p)
    if ok then return said end
    log("error: %s",tostring(said))
    pcall(stop,"an error")
    return nil
end
function P.clear() stop("the mod stopped") end
return P
