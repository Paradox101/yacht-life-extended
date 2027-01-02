"""Runs the real yacht_life.luau against a small fake game. Usage: python yacht_life.py <path to luau.exe>"""
import os,re,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S=os.path.join(root,'scripts'); T=tempfile.mkdtemp()
MOCK='''
local W=require("./wereld")
local function def(sig)
    local r=string.match(sig,"->(.*)$") or ""
    if r=="b" then return false elseif r=="v3" then return 0,0,0 elseif r=="" or r=="h" then return nil end
    return 0
end
local vise={mm3_64=function(s) return s end,joaat=function(s) return #s end,log=function(s) table.insert(W.log,s) end,
    storage={get=function(k) if k=="hips" then return W.hips end return W.saved end,set=function(k,v) if k=="hips" then W.hips=v return true end W.saves+=1 W.saved=v return true end},
    subtitle={show=function() return 1 end,clear=function() end},input={is_down=function() return false end,just_pressed=function(k) return k=="X" and W.snooze==true end,pad_is_down=function() return false end},
    gameui={phone={is_open=function() return false end}},events={on=function(k,f) W.on=W.on or {} W.on[k]=f end,emit=function(k,d) if W.emit then W.emit(k,d) end end},hot={take=function() return nil end,keep=function() end},
    on_tick=function(f) W.tick=f end,on_unload=function(f) W.unload=f end,
    native={available=function() return true end,handle_valid=function(h) return h~=nil end}}
vise.native.call=function(n,sig,...)
    local f=W.N[string.match(n,"::(.+)$")]
    if f then return f(...) end
    return def(sig)
end
return vise
'''
WORLD='return {log={},saves=0,N={},saved={v=3,active="dibnah",home=false,boats={dibnah={id="dibnah",x=100,y=0,hd=0,wreck=false}}}}'
TEST='''
local W=require("./wereld") local F=require("./yl_fleet")
local fails,n=0,0
local function c(name,ok) n+=1 if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..name) end
local sea={me={x=90,y=0},ship=nil,spawns=0,v=0}
local id=0
W.N.GET_GAME_TIMER=function() return W.now*1000 end W.now=100
W.N.PLAYER_PED_ID=function() return "me" end W.N._GET_PLAYER_CHARACTER_HASH=function() return 0x072B3FF4 end
W.N.IS_PLAYER_PLAYING=function() return true end W.N._INVENTORY_GET_INVENTORY_ID_FROM_PED=function() return 5 end W.N._INVENTORY_GET_INVENTORY_IS_VALID=function() return true end
W.N.IS_PED_ON_FOOT=function() return true end W.N.IS_SCREEN_FADED_IN=function() return true end W.N.HAS_MODEL_LOADED=function() return true end
W.N.IS_ENTITY_UPSIDEDOWN=function() return sea.flip==true end
W.N._ADD_CASH=function(_,d) return 50000 end
local function me() if sea.on and sea.ship then return sea.ship.x,sea.ship.y end return sea.me.x,sea.me.y end
F.at=function(h) if h=="me" then return me() end local s=sea.ship return s.x,s.y,0 end
F.speed=function() return sea.v end F.heading=function() return 0 end F.deep=function() return if sea.shallow then nil else 0 end F.ground=function() end F.water=function() return 0 end
F.matches=function(h) return h~=nil and sea.ship~=nil and sea.ship.h==h end F.live=function(h) return F.matches(h) and not sea.ship.dead end
F.driver=function() return nil end F.inVehicle=function() return false end F.aboard=function(h) return h~=nil and sea.on==true end F.unlocked=function() return true end F.release=function() end F.thrust=function() return false end
F.hold=function() return true end F.vacant=function() return true end F.empty=function() return true end
F.queue=function(t) t.requested=true return true end
F.collect=function(t) id+=1 sea.spawns+=1 sea.ship={h="s"..id,x=t.x,y=t.y} return sea.ship.h end
local K=require("./yl_captain") local new=K.new K.new=function(E) sea.cap=new(E) return sea.cap end
do local Y=require("./yl_bring") local make=Y.new Y.new=function(E) local S=make(E) local step=S.step S.step=function() if sea.far then return sea.far end return step() end return S end end
require("./yacht_life")
local function run(s) for _=1,s*20 do W.now+=.05 if sea.ship then sea.ship.y+=sea.v*.05 end if sea.lag then sea.lag() end W.tick(.05) end end
local function logged(s) for _,l in W.log do if string.find(l,s,1,true) then return true end end return false end
local function boat() return W.saved.boats.dibnah end
run(8) c("yacht appears nearby",sea.spawns==1) sea.on=true
run(3) W.saves=0 sea.v=13 run(40) c("place saved while sailing",math.abs(boat().y-sea.ship.y)<260 and boat().y>200 and W.saves>=2 and W.saves<=4)
local y=sea.ship.y sea.me={x=100,y=y} sea.on=false sea.v=0 sea.ship=nil run(12)
c("vanished hull comes back, free",sea.spawns==2 and not boat().wreck and not logged("Yacht lost") and sea.ship and math.abs(sea.ship.y-y)<5)
for _=1,3 do run(3) sea.me={x=100,y=sea.ship.y} sea.ship=nil run(14) end run(3) local k=sea.spawns
c("keeps vanishing: waits, never a wreck",not boat().wreck and k<=5) run(65) c("and tries again later",sea.ship~=nil and not boat().wreck)
do -- De tweede kopie: Homestead bewaart geen boot die niet te besturen is, dus alleen met iemand aan het roer wel.
    local seat,off,sets,engine=nil,false,0,false local d,v=F.driver,F.inVehicle local rel=W.N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS W.N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS=function() return 0,2,5 end
    W.N.SET_VEHICLE_UNDRIVEABLE=function(h,on) assert(h==sea.ship.h) off=on sets+=1 end W.N.IS_VEHICLE_DRIVEABLE=function() return not off end W.N.SET_VEHICLE_ENGINE_ON=function(_,on) engine=on end
    F.driver=function() return seat end F.inVehicle=function() return seat=="me" end
    local at=F.at F.at=function(h) local x,y,z=at(h) return x,y,z or 0 end
    sea.on=true seat="me" run(2) c("at the helm: can sail",not off)
    seat=nil run(1) c("off the helm: other mods leave it alone",off) local k=sets run(5) c("set once, not every frame",sets==k)
    off=false run(3) c("undone by the game: set again",off)
    engine=false seat="cap" run(1) c("the captain sits down: can sail, engine on",not off and engine)
    seat=nil run(1) c("and off again",off) seat="me" run(1) c("and you again",not off)
    F.at=at W.N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS=rel F.driver,F.inVehicle=d,v for _,n in {"SET_VEHICLE_UNDRIVEABLE","IS_VEHICLE_DRIVEABLE","SET_VEHICLE_ENGINE_ON"} do W.N[n]=nil end sea.on=false run(1)
end
-- Stoelen: een tafelstoel en een ligbed aan de romp, een losse stoel op de kade.
do
    local objs={c1={m="prop_am_chair_wicker_09a",x=1.2,y=-2.8,z=3.8,hd=0},l1={m="prop_am_lounger_08b",x=1.2,y=-6,z=3.8,hd=0},k1={m="prop_am_chair_wicker_09a",x=9,y=0,z=1,hd=0,loose=true},v1={m="prop_am_chair_wicker_09a",x=-1.4,y=3,z=3.8,hd=0,hidden=true}}
    local all,order={"k1","c1","l1","v1"},{} local rel=nil local at=F.at local press=false
    local peds={me={x=0,y=0,z=4.8},luc={x=1.1,y=-8.2,z=2.5}}
    F.at=function(h) local s=sea.ship if objs[h] then return s.x+objs[h].x,s.y+objs[h].y,objs[h].z end if peds[h] then return s.x+peds[h].x,s.y+peds[h].y,peds[h].z end return at(h) end
    F.heading=function(h) return if objs[h] then objs[h].hd elseif peds[h] then peds[h].hd or 0 else 0 end
    F.offset=function(h,x,y,z) return sea.ship.x+x,sea.ship.y+y,z end
    W.N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS=function(h,x,y,z) return x-sea.ship.x,y-sea.ship.y,z end
    W.N.IS_ITEMSET_VALID=function() return true end W.N.CREATE_ITEMSET=function() return 1 end W.N.GET_ITEMSET_SIZE=function() return #order end
    W.N._GET_ENTITIES_NEAR_POINT=function(x,y,z,rad) order={} for _,k in all do local o=objs[k] if #order<1 and math.sqrt((o.x+sea.ship.x-x)^2+(o.y+sea.ship.y-y)^2+(o.z-z)^2)<rad then table.insert(order,k) end end end
    W.N.GET_INDEXED_ITEM_IN_ITEMSET=function(i) return i end W.N._GET_OBJECT_FROM_INDEXED_ITEM=function(i) return order[i+1] end
    W.N.IS_ENTITY_VISIBLE=function(o) return not (objs[o] and objs[o].hidden) end
    W.N.DOES_ENTITY_EXIST=function() return true end W.N.GET_ENTITY_MODEL=function(o) return objs[o] and objs[o].m end
    W.N.IS_ENTITY_ATTACHED_TO_ENTITY=function(o) if objs[o] then return not objs[o].loose end return peds[o].fixed==true end
    -- Zoals gemeten in het spel: vastzetten telt alleen voor wie al even helemaal los is en als de houding in
    -- hetzelfde beeldje begint. Anders wordt het genegeerd, of glijdt de persoon weg en zakt die in het dek.
    W.N.ATTACH_ENTITY_TO_ENTITY=function(p,_,_,x,y,z,_,_,hd,b1,b2,b3,b4) local q=peds[p] if q.fixed or sea.slippery then return end if q.pose then q.since=q.since or W.now end
        q.loose=not b4 q.fixed,q.pinned,q.x,q.y,q.z,q.hd=true,W.now,x,y,z,hd end
    W.N.DETACH_ENTITY=function(p) peds[p].fixed=false sea.detached=(sea.detached or 0)+1 end W.N.IS_ENTITY_ATTACHED=function(p) return peds[p]~=nil and peds[p].fixed==true end
    F.anchor=function() return true end W.N._IS_ENTITY_FROZEN=function() return sea.frozen==true end W.N.FREEZE_ENTITY_POSITION=function(_,v) sea.frozen=v end
    W.N.TASK_START_SCENARIO_AT_POSITION=function(p,pose,x,y,z,hd) if sea.badpose==pose or sea.blocked then return end peds[p].pose=pose peds[p].walked=(peds[p].walked or 0)+1 local o=({[0xDCB81ADD]={-.03,.15},[0xAED6A34C]={.02,.10}})[pose] or {.3,-.25} peds[p].x,peds[p].y,peds[p].z,peds[p].hd,peds[p].since=x-sea.ship.x,y-sea.ship.y,z,hd,W.now end
    W.N.TASK_START_SCENARIO_IN_PLACE_HASH=function(p,pose) if peds[p].fixed and peds[p].pinned~=W.now then peds[p].loose=true end if sea.badpose==pose then return end peds[p].pose=pose peds[p].since=W.now peds[p].count=(peds[p].count or 0)+1 end
    W.N.CLEAR_PED_TASKS=function(p,hard) if not hard then peds[p].soft=(peds[p].soft or 0)+1 end peds[p].pose=nil end W.N.TASK_STAND_STILL=function(p) peds[p].still=(peds[p].still or 0)+1 end
    W.N.IS_PED_USING_SCENARIO_HASH=function(p,h) return peds[p].pose==h and not (p=="me" and peds[p].on~=nil) end W.N.IS_PED_USING_ANY_SCENARIO=function(p) return peds[p].pose~=nil end W.N.IS_PED_ACTIVE_IN_SCENARIO=function(p) return peds[p].pose~=nil end
    require("./vise_mock").input.just_pressed=function(k) if k=="E" and press then press=false return true end return k=="X" and W.snooze==true end
    -- Vormen, gezien van boven: dek, dubbel ligbed (plat), bank met rug, salontafel zonder rug, en het benedendek.
    local function shape(x,y,top)
        if top<3.7 then return if x> -1.7 and x< -.3 and y> -5.2 and y< -1.2 then 1.832 else 1.39 end
        if math.abs(x-1.2)<.9 and math.abs(y+6)<1.1 then return 4.12 end
        if y>0 and y<2 and x> -2.05 and x< -1.35 then return 4.25 end
        if y>0 and y<2 and x> -2.4 and x<= -2.05 then return 4.95 end
        if sea.corner and y>=1.2 and y<2 and x> -1.36 and x< -.7 then return 4.25 end
        if y>0 and y<2 and x>2.5 and x<3.1 then return 4.25 end
        return 3.8
    end
    local ray W.N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function(a,b,top,_,_,bottom) ray={a-sea.ship.x,b-sea.ship.y,top,bottom} return 1 end
    W.N.GET_SHAPE_TEST_RESULT=function(_,hit,point) local g=shape(ray[1],ray[2],ray[3]) buffer.writei32(hit,0,if g<=ray[3] and g>=ray[4] then 1 else 0) buffer.writef32(point,8,g) return 2 end
    -- De heupen zitten in elke houding ergens anders dan het punt waarop iemand vastzit.
    W.N.GET_ENTITY_BONE_INDEX_BY_NAME=function() return 3 end
    -- Het lichaam komt pas na ruim twee seconden tot rust.
    local function hips(q) local k,m=math.cos(q.hd or 0),math.sin(q.hd or 0) local late=math.max(0,2.2-(W.now-(q.since or 0)))*.4 local o=({[0xDCB81ADD]={-.03,.15},[0xAED6A34C]={.02,.10},[0x256E182A]={-.05,.10},[0x3E5C6B0D]={.03,.18}})[q.pose] or {.3,-.25} return q.x-m*o[1]+late,q.y+k*o[1],q.z+o[2]+late end
    W.N.GET_WORLD_POSITION_OF_ENTITY_BONE=function(q) local x,y,z=hips(peds[q]) return sea.ship.x+x,sea.ship.y+y,z end
    W.N.SET_ENTITY_COORDS_NO_OFFSET=function(q,x,y,z) peds[q].x,peds[q].y,peds[q].z=x-sea.ship.x,y-sea.ship.y,z end
    F.move=function(q,x,y,z) peds[q].moved=W.now peds[q].fixed=false peds[q].x,peds[q].y,peds[q].z=x-sea.ship.x,y-sea.ship.y,z end
    local function on(q,x,y,z) local a,b,d=hips(q) return math.abs(a-x)<.06 and math.abs(b-y)<.06 and math.abs(d-z)<.04 end
    local me=peds.me sea.on=true run(14) c("chair and both halves of the lounger found, not the one ashore",logged("3 seats"))
    press=true run(1) c("not near a chair: nothing",me.pose==nil and not me.fixed) press=false
    me.x,me.y=1,-2.2 sea.badpose=0x3E5C6B0D run(.5) press=true run(18) c("sits, second pose when the first fails",me.pose==0xCE2530B4 and math.abs(me.hd-math.pi)<.01)
    sea.v=13 run(20) c("stays seated while sailing",me.pose~=nil and me.fixed) press=true run(1) c("stands up where they were",(me.soft or 0)==0 and me.pose==nil and not me.fixed and math.abs(me.x-1)<.01 and math.abs(me.y+2.2)<.01)
    press=true run(9) c("sits down while the yacht is moving",me.pose~=nil and me.fixed) me.pose=nil run(5) c("pose lost: taken again",me.pose~=nil and me.fixed) press=true run(1) sea.v=0
    me.x,me.y,me.z=1.4,-5.6,4.8 run(1) press=true run(6) c("yacht still: walks up and lies down by itself, flat, on one mattress",me.pose==0xAED6A34C and me.walked and on(me,1.6,-6,4.23)) press=true run(1) c("and gets up with its own animation",me.soft==1 and me.pose==nil and not me.fixed)
    me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(6) c("sits on a bench, back to the backrest",me.pose==0xDCB81ADD and sea.frozen and on(me,-1.81,1,4.43) and math.abs(-math.sin(me.hd)-1)<.01) press=true run(1)
    do local at=W.N.TASK_START_SCENARIO_AT_POSITION W.N.TASK_START_SCENARIO_AT_POSITION=function(p,...) at(p,...) if peds[p].pose then peds[p].x+=.3 peds[p].z+=.2 end end
        me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(16) c("game sets them down beside the cushion: put right, exactly",me.pose and on(me,-1.81,1,4.43)) press=true run(1) W.N.TASK_START_SCENARIO_AT_POSITION=at end
    me.x,me.y,me.z=-.8,1,4.8 sea.blocked=true run(1) press=true run(24) c("cannot walk there: placed on the cushion",me.fixed and on(me,-1.81,1,4.43)) press=true run(1) sea.blocked=false
    me.x,me.y,me.z=-.8,1,4.8 sea.v=13 run(1) press=true run(5) c("second time under way: on the cushion again",me.fixed and on(me,-1.81,1,4.43)) press=true run(1) sea.v=0
    me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(4) sea.v=13 run(6) c("sat down by itself, then the yacht leaves: stays on the cushion",me.fixed and me.pose and on(me,-1.81,1,4.43)) press=true run(1) sea.v=0
    me.x,me.y,me.z=2,1,4.8 run(1) press=true run(2) c("not on a coffee table",me.pose==nil and not me.fixed) press=false
    do -- De bedscene van het spel, als de plugin er is: eigen wekker, een nacht, opstaan waar je stond, spel bewaard.
        local I=require("./yl_interior") local B=require("./yl_berth") I.layout.dibnah.bed=true B.double={at={-1.531,-2.54,1.402},yaw=math.pi/2,mattress={.62,1,0,-1.16,1.76}}
        require("./yl_bed").handle=function() return "1 1" end
        local keep={} for k,v in W.N do keep[k]=v end
        local ids,hit,clock,saves,load,stops,going={},nil,0,0,"1 0",0,false
        W.emit=function(k,d) if k~="yacht_bed" then return end local r="0 0" if d.q=="loaded" then r=load elseif d.q=="running" then r="1 0" elseif d.q=="start" then going=true elseif d.q=="stop" then going=false stops+=1 end W.on.yacht_bed_says({r=r}) end
        W.N.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS=function(_,x,y,z) return sea.ship.x+x,sea.ship.y+y,z end
        local EMPTY=string.rep("\\0",16) local hv,drv=require("./vise_mock").native.handle_valid,F.driver F.driver=function(h) return drv(h) or EMPTY end -- zo komt een lege stoel echt terug
        require("./vise_mock").native.handle_valid=function(h) return h~=EMPTY and hv(h) end
        W.N._IS_CUTSCENE_PLAYING=function() return going end -- ook als het spel dit een tussenfilmpje noemt
        W.N._REGISTER_INTERACTION_GROUP=function() ids={} return 1 end W.N._ADD_INTERACTION_OPTION=function(_,k) table.insert(ids,k) return #ids end
        W.N._IS_INTERACTION_DISABLED=function(k) return if hit and ids[k]==hit then 1 else 0 end
        W.N.ADD_TO_CLOCK_TIME=function(h) clock+=h end W.N.GET_CLOCK_HOURS=function() return 22 end W.N._REQUEST_SCRIPT_SAVE=function() saves+=1 return true end
        local function tap(k) hit=nil run(.5) hit=k run(.1) hit=nil end
        me.x,me.y,me.z,me.hd=1.1,-2.1,2.39,0 run(1) press=true run(9) press=false
        c("native bed: lies down",going and sea.frozen==true)
        do local TS=require("./yl_tvset") local asked,held=0,0 local V=require("./vise_mock") local old=V.input.is_down V.input.is_down=function(k) return k=="F" end
            local act=require("./yl_actions").show local label require("./yl_actions").show=function(t,name,rows) if name=="Turn on TV" then label=name end return act(t,name,rows) end
            run(.3) V.input.is_down=old run(.3) require("./yl_actions").show=act c("native bed: the TV can be used from it",label=="Turn on TV") end
        tap(0xE3F63A64) tap(0x4C059837) run(20)
        c("native bed: one night, up again beside it",clock==9 and not going and not sea.frozen and math.abs(me.x-1.1)<.05 and math.abs(me.y+2.1)<.05 and logged("Rested aboard. 07:00") and W.saved.home==true)
        run(4) c("native bed: the game is saved once",saves==1)
        load="0 0" me.x,me.y,me.z=1.1,-2.1,2.39 run(1) local n0=stops press=true run(5) press=false c("scene does not load: the old way goes on",stops==n0+1 and not going and logged("does not load")) run(40)
        F.driver=drv require("./vise_mock").native.handle_valid=hv
        W.emit=nil I.layout.dibnah.bed=nil for k in W.N do W.N[k]=keep[k] end run(5)
    end
    -- Tv, rusten en slapen terwijl de kapitein vaart: het jacht mag niet vastgezet worden, de camera vaart mee.
    do
        objs.tv={m="prop_am_tv_03a",x=1.82,y=-3.36,z=2.291,hd=0} table.insert(all,1,"tv") local match=F.matches F.matches=function(h,m) if objs[h] then return objs[h].m==m end return match(h) end
        local cam,froze,clock=nil,false,0 W.N.CREATE_CAMERA_WITH_PARAMS=function() return 7 end W.N.DOES_CAM_EXIST=function() return true end W.N.IS_CAM_ACTIVE=function() return true end W.N.IS_GAMEPLAY_CAM_RENDERING=function() return true end
        W.N.SET_CAM_COORD=function(_,x,y) cam=y-sea.ship.y end W.N.ATTACH_CAM_TO_ENTITY=function(_,_,x,y) cam=y end W.N.SET_CAM_ROT=function(_,_,_,yaw) sea.yaw=yaw end W.N.GET_CONTROL_UNBOUND_NORMAL=function() return sea.stick or 0 end W.N.FREEZE_ENTITY_POSITION=function(_,v) froze=froze or v sea.frozen=v end W.N._GET_BINK_MOVIE_LOAD_STATE=function() return 2 end W.N._UPDATE_BINK_MOVIE_ON_ENTITY=function() return true end W.N.ADD_TO_CLOCK_TIME=function(h) clock+=h end
        sea.cap.busy=function() return true end sea.cap.sailing=function() return true end sea.cap.tick=function() end sea.v=13
        local ui=require("./vise_mock").gameui ui.text_set=function() return true end ui.text_clear=function() end ui.generation=function() return 1 end W.N._UI_PROMPT_REGISTER_BEGIN=function() return 1 end W.N._UI_PROMPT_IS_VALID=function() return true end
        local keys={} require("./vise_mock").input.is_down=function(k) return keys[k]==true end
        me.x,me.y,me.z,me.hd=.9,-3.36,2.39,-math.pi/2 run(1) press=true run(2) press=false c("TV under way: E does nothing there",not logged("Started tv"))
        local seen,blocked,middle,sub,G=false,false,false,require("./vise_mock").subtitle,require("./vise_mock").gameui local old,set,dis=sub.show,G.text_set,W.N.DISABLE_CONTROL_ACTION sub.show=function(s,...) if string.find(s,"TV") then middle=true end return old(s,...) end G.text_set=function(l,s,...) if s=="Turn on TV" then seen=true end return set(l,s,...) end W.N.DISABLE_CONTROL_ACTION=function(_,id) if id==require("./vise_mock").joaat("INPUT_ENTER") then blocked=true end end
        me.x=-3 run(1) me.x=.9 run(1) c("TV: the game's own button only, the key is not blocked",seen and not blocked and not middle) sub.show,G.text_set,W.N.DISABLE_CONTROL_ACTION=old,set,dis
        keys.F=true run(.2) keys.F=nil run(2) c("TV under way: F, on, still standing",logged("TV on, channel") and logged("programme") and not me.fixed and not froze) keys.F=true run(1) keys.F=nil run(5)
        do local set for k,o in objs do if math.abs(o.x-1.82)<.3 and math.abs(o.y+3.36)<.3 then set=o end end local m,y=set.m,set.y set.m,set.y="other set",y+.4 local r=W.N._GET_RENDERTARGET_NUM_OF_MODEL W.N._GET_RENDERTARGET_NUM_OF_MODEL=function(q) return if q=="other set" then 1 else 0 end
            local n=#W.log keys.F=true run(.2) keys.F=nil run(2) local on=false for k=n+1,#W.log do if string.find(W.log[k],"TV on, channel",1,true) then on=true end end c("another set at that place: works too",on) keys.F=true run(1) keys.F=nil run(5) set.m,set.y=m,y W.N._GET_RENDERTARGET_NUM_OF_MODEL=r end me.hd=0
        me.x,me.y,me.z=-.2,-3.4,2.39 run(1) press=true run(8) c("rest under way",logged("Started rest") and me.fixed and me.pose==0x69D31728 and not froze)
        do local was=sea.yaw sea.stick=1 run(.6) sea.stick=0 local now_=sea.yaw run(1) c("rest: look around, camera stays with the yacht",was and now_<was-.5 and sea.yaw==now_ and math.abs(cam)<8) end
        keys.X=true run(.3) keys.X=nil run(1) keys.ENTER=true run(.3) keys.ENTER=nil run(25) c("sleep under way, then up again",clock>0 and not me.fixed and me.pose==nil and not froze)
        sea.v=0 sea.cap.busy=function() return false end sea.cap.sailing=function() return false end table.remove(all,1)
    end
    -- Wie niet vastzit, blijft achter als het jacht vaart.
    sea.lag=function() if sea.v>1 then for _,q in peds do if q.pose and (not q.fixed or q.loose or q.pose==0x4867E9C3 or q.pose==0xCE2530B4) then q.y-=sea.v*.05 end end end end
    me.x,me.y,me.z=1.4,-4.75,4.8 sea.v=13 run(1) press=true run(9) c("lies down under way: stays on the mattress",me.pose==0xAED6A34C and me.fixed and on(me,1.6,-6,4.24)) press=true run(1)
    me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(9) c("sits down under way: stays on the bench",me.pose==0xDCB81ADD and me.fixed and on(me,-1.81,1,4.43)) press=true run(1)
    me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(4) me.fixed=false run(4) c("comes loose under way: fixed again at once, without getting up",me.pose and me.fixed and on(me,-1.81,1,4.43)) press=true run(1) c("never detaches anyone who still sits",not sea.detached)
    sea.corner=true me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(6) c("corner of a bench: moves along until both legs have room",me.pose and me.fixed and me.y<.9 and me.y>.3) press=true run(1) sea.corner=false
    -- Zoals gemeten: het spel laat de speler los zodra de houding echt begint, telkens als die opnieuw gestart wordt.
    do local go=W.N.TASK_START_SCENARIO_IN_PLACE_HASH W.N.TASK_START_SCENARIO_IN_PLACE_HASH=function(p,...) go(p,...) if p=="me" then sea.drop=W.now+.25 end end
        local lag=sea.lag sea.lag=function() if sea.drop and W.now>=sea.drop then me.fixed=false sea.drop=nil end lag() end
        me.x,me.y,me.z=-.8,1,4.8 run(1) local k=me.count press=true run(5) c("game lets go when the pose starts: fixed again, pose not started over",me.pose and me.fixed and me.count-k==1 and on(me,-1.81,1,4.43)) press=true run(1)
        W.N.TASK_START_SCENARIO_IN_PLACE_HASH=go sea.lag=lag end
    -- Zoals gezien bij het optrekken: volgens het spel vast, maar toch weggeschoven.
    do me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(5) local k,y=me.count,me.y me.y+=.9 run(.5)
        c("slid away while attached: back in place, pose not started over",me.pose and me.fixed and me.count==k and math.abs(me.y-y)<.05) press=true run(1) end
    me.x,me.y,me.z=1.4,-4.75,4.8
    sea.slippery=true run(1) press=true run(14) press=false c("fixing never holds: on their feet again, not left behind",me.pose==nil and not me.fixed) sea.slippery=false sea.v=0
    local lay=require("./yl_interior").layout.dibnah local dive=lay.dive lay.dive={-1.1,-8.32,1.396}
    me.x,me.y,me.z=-1.1,-8,2.4 run(1) local st=W.N.GET_SHAPE_TEST_RESULT W.N.GET_SHAPE_TEST_RESULT=function(_,hit,point) local x=ray[1] local g=if x>-1.5 then 1.39 elseif x>-2.1 then 1.84 else 2.5 buffer.writei32(hit,0,if g<=ray[3] and g>=ray[4] then 1 else 0) buffer.writef32(point,8,g) return 2 end
    press=true run(2) c("next to the diving bag: no sit button over it",me.pose==nil and not me.fixed) press=false me.y=-6.6 run(1) press=true run(4) c("further along the same bench: sits",me.pose~=nil) press=true run(1.5) W.N.GET_SHAPE_TEST_RESULT=st lay.dive=dive
    -- Deint het jacht, dan deint wie zit mee; en blijft iemand toch achter, dan wordt dat hersteld.
    me.x,me.y,me.z=-.8,1,4.8 sea.v=.9 run(1) press=true run(6) c("waves, no captain: own animation, yacht held still",me.pose and not me.fixed and sea.frozen==true) sea.v=0
    press=true run(1.5) c("standing up lets the yacht go",me.pose==nil and sea.frozen==false)
    me.x,me.y,me.z=-.8,1,4.8 sea.v=13 run(1) local k0=me.count or 0 press=true run(12) c("under way: one pose start, no jerking",(me.count or 0)-k0==1 and on(me,-1.81,1,4.43)) press=true run(1) sea.v=0
    -- Vastzetten en verplaatsen genegeerd: niet in de lucht blijven hangen.
    do local att,mv=W.N.ATTACH_ENTITY_TO_ENTITY,F.move W.N.ATTACH_ENTITY_TO_ENTITY=function() end F.move=function() end
        me.x,me.y,me.z=1.4,-3.9,4.8 me.x,me.y=1.4,-4.75 sea.v=13 run(1) press=true run(18) press=false c("placing ignored: up again, not left floating",me.pose==nil and logged("came loose")) sea.v=0 W.N.ATTACH_ENTITY_TO_ENTITY,F.move=att,mv end
    -- De zitplekken van het spel zelf: een punt dat aan het jacht vastzit. Wie daarop zit vaart uit zichzelf mee.
    do local Y,pts,used,active=require("./yl_seats"),{},0,0
        local function ride() for id,q in peds do local o=q.on if o and q.pose~=nil and not o.on then q.on=nil elseif o and not o.loose then q.x,q.y,q.z=o.x,o.y,o.z end end end
        W.N.CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY=function(h,none,pose,x,y,z,hd) assert(h==sea.ship.h and #none==16) local o={pose=pose,x=x,y=y,z=z,hd=hd,on=true} table.insert(pts,o) return o end
        W.N.DOES_SCENARIO_POINT_EXIST=function(o) return type(o)=="table" and o.pose~=nil end
        W.N._SCENARIO_POINT_GET_COORDS=function(o) return sea.ship.x+o.x,sea.ship.y+o.y,o.z end
        W.N._SET_SCENARIO_POINT_ACTIVE=function(o,v) o.on=v end
        W.N.TASK_USE_SCENARIO_POINT=function(p,o) if sea.full then return end used+=1 local q=peds[p] q.pose,q.on,q.fixed,q.since=o.pose,o,false,W.now q.hd=o.hd+(sea.crooked or 0) q.x,q.y,q.z=o.x,o.y,o.z end
        local clear=W.N.CLEAR_PED_TASKS W.N.CLEAR_PED_TASKS=function(p,...) peds[p].on=nil clear(p,...) end
        local lag=sea.lag sea.lag=function() ride() lag() end
        Y.renew() sea.v=0 me.fixed=false me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(12)
        c("seat of the game: sits on it, not fixed, yacht free",used>0 and me.on~=nil and me.on.on and not me.fixed and not sea.frozen and on(me,-1.81,1,4.43))
        local k=used sea.v=13 run(20) c("rides along on it, pose never started over",me.on~=nil and used==k and not me.fixed and logged("rides along on the game's own seat")) sea.v=0
        local pt=me.on press=true run(2) c("gets up; the point is off",me.pose==nil and pt~=nil and not pt.on)
        local n=#pts me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(6) c("same seat again: same point",me.on~=nil and #pts==n) press=true run(2)
        sea.crooked=1.5 me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(34) c("faces the wrong way on it: the old way",me.pose~=nil and me.on==nil and logged("the old way") and logged("the other way of counting")) press=true run(2) sea.crooked=nil
        sea.full=true me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(14) c("fails once: the old way, but not forgotten",me.pose~=nil and me.on==nil) press=true run(2) sea.full=false
        me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(5) c("next time on the seat of the game again",me.on~=nil) local k2=used run(20) c("stays seated: not got up for a few centimetres",me.on~=nil and used==k2) press=true run(2)
        sea.full=true Y.renew() me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(45) c("does not get onto it: the old way",me.pose~=nil and me.on==nil and logged("does not get onto the game's own seat") and logged("Yachts] the old way")) press=true run(2)
        me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(6) c("and the next time at once",me.pose~=nil and me.on==nil) press=true run(2) sea.full=false
        do local use=W.N.TASK_USE_SCENARIO_POINT W.N.TASK_USE_SCENARIO_POINT=function(p,o,a,b,c1,c2,d,e,f,g,i) if g~=true then return end use(p,o) end
            Y.renew() me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(28) c("tries the ways of asking until one works",me.on~=nil and logged("on a seat of the game, way 4")) press=true run(2)
            me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(4) c("remembers it: sits at once",me.on~=nil) press=true run(2) W.N.TASK_USE_SCENARIO_POINT=use end
        sea.full=false
        me.x,me.y,me.z=-.8,1,4.8 Y.renew() run(1) press=true run(6) sea.v=13 for _=1,90 do if me.on then me.on.loose=true me.y-=.05 end run(.1) end
        c("left behind on it under way: the old way",me.pose~=nil and me.fixed and logged("does not stay on the game's own seat")) press=true run(2) sea.v=0
        for _,s in {"CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY","DOES_SCENARIO_POINT_EXIST","_SCENARIO_POINT_GET_COORDS","_SET_SCENARIO_POINT_ACTIVE","TASK_USE_SCENARIO_POINT"} do W.N[s]=nil end
        W.N.CLEAR_PED_TASKS=clear sea.lag=lag me.on=nil Y.renew() end
 do -- De kapitein vanaf het hele schip.
        local ui=require("./vise_mock").gameui local set,gen=ui.text_set,ui.generation ui.text_set=function() return true end ui.text_clear=ui.text_clear or function() end ui.generation=function() return 1 end
        local b,v,h,st,ha=W.N._UI_PROMPT_REGISTER_BEGIN,W.N._UI_PROMPT_IS_VALID,sea.cap.hears,sea.cap.state,sea.cap.halt W.N._UI_PROMPT_REGISTER_BEGIN=function() return 1 end W.N._UI_PROMPT_IS_VALID=function() return true end
        local halted=0 sea.cap.hears=function() return true end sea.cap.state=function() return halted%2==1,"Cruise" end sea.cap.halt=function() halted+=1 return "ok" end
        local K=require("./vise_mock").input local keys,was={},K.is_down K.is_down=function(k) return keys[k]==true end local T=require("./yl_talk")
        me.x,me.y,me.z=1.9,-10,4.8 run(1) press=true run(.3) c("open deck far from the helm: E talks to him",T.active()) keys.ENTER=true run(.3) keys.ENTER=nil c("and he stops",halted==1) keys.BACKSPACE=true run(.3) keys.BACKSPACE=nil run(1.5) c("back",not T.active())
        me.x,me.y,me.z=-.8,1,4.8 run(1) press=true run(6) local pose=me.pose W.snooze=true run(.1) W.snooze=false run(.3) c("seated: X talks to him, you stay seated",T.active() and pose~=nil and me.pose==pose)
        keys.ENTER=true run(.3) keys.ENTER=nil c("seated: he sails on",halted==2 and me.pose==pose) keys.BACKSPACE=true run(.3) keys.BACKSPACE=nil run(1.5) c("still seated",me.pose==pose) keys.W=true run(.3) keys.W=nil run(2) c("W stands up",not require("./yl_seats").busy(peds.me and "me" or "me") and me.pose~=pose)
        K.is_down=was ui.text_set,ui.generation=set,gen W.N._UI_PROMPT_REGISTER_BEGIN,W.N._UI_PROMPT_IS_VALID,sea.cap.hears,sea.cap.state,sea.cap.halt=b,v,h,st,ha end
    -- Eigen bed waar eerst de vaste bank stond: liggen en slapen, geen "Rest".
    do local B=require("./yl_berth") B.couch=false require("./yl_seats").mattresses("0xCA5009836B65671A,0.61,-1,0.00,-0.90,1.60;") objs.bed={m="0xCA5009836B65671A",x=-.9,y=-2.6,z=3.8-2.41,hd=0} table.insert(all,1,"bed") require("./yl_seats").changed()
        local shape=W.N.GET_SHAPE_TEST_RESULT W.N.GET_SHAPE_TEST_RESULT=function(_,hit,point) local g=if math.abs(ray[1]+.9)<1 and math.abs(ray[2]+3.5)<1.05 then 1.89 else 1.39 buffer.writei32(hit,0,if g<=ray[3] and g>=ray[4] then 1 else 0) buffer.writef32(point,8,g) return 2 end
        me.x,me.y,me.z=.2,-3.5,2.4 run(20) local n=#W.log press=true run(8) local rest=false for k=n+1,#W.log do if string.find(W.log[k],"Started rest",1,true) then rest=true end end
        c("own bed instead of the fixed sofa: lies down, no Rest",me.pose~=nil and not rest) c("lies flat on the mattress, head at the headboard",(me.pose==0xAED6A34C or me.pose==0x256E182A) and logged("mattress 0.61 (measured)") and math.abs(me.y+3.5)<.3 and math.abs(math.abs(me.x+.9)-.4)<.15) c("asleep is possible there",require("./yl_seats").bed("me"))
        local clock=0 W.N.ADD_TO_CLOCK_TIME=function() clock+=1 end W.N._UI_PROMPT_REGISTER_BEGIN=function() return 5 end W.snooze=true run(.2) W.snooze=false run(4)
        c("sleeps once, still in bed, morning",clock==1 and me.pose~=nil and logged("Rested aboard. 07:00") and W.saved.home==true) press=true run(2) c("gets up from it",me.pose==nil)
        B.couch=nil objs.bed=nil table.remove(all,1) W.N.GET_SHAPE_TEST_RESULT=shape require("./yl_seats").changed() W.saves=0 end
    -- De vaste radio naast de tv: E is aan, X uit, zenders kies je op de radio zelf; een stap opzij is het weer de tv.
    do local B=require("./yl_berth") B.couch=true objs.rad={m="r",x=1.82,y=-2.6,z=2.29,hd=0} B.radio=function() return "rad",{1.82,-2.6,2.291} end
        local on,id=false,0xF3992334 W.N.GET_NUM_UNLOCKED_RADIO_STATIONS=function() return 2 end W.N.GET_RADIO_STATION_NAME=function(n) return if n==0 then 0xF3992334 else 0x89290E4E end W.N._TURN_ENTITY_RADIO_ON=function() on=true end W.N._TURN_ENTITY_RADIO_OFF=function() on=false end
        W.N._CHANGE_ENTITY_RADIO_STATION=function(_,q) id=q return true end W.N._GET_ENTITY_RADIO_IS_ON=function(h) return on and h=="rad" end W.N._GET_ENTITY_RADIO_STATION=function() return id end
        me.x,me.y,me.z=1.2,-2.55,2.4 run(2) press=true run(3) c("radio beside the TV: E plays",on and id==0xF3992334 and me.pose==nil) press=true run(3) press=false c("E again: leaves the station alone",on and id==0xF3992334) id=0x89290E4E run(2) c("chosen on the radio itself: stays",on and id==0x89290E4E) W.snooze=true run(.2) W.snooze=false run(1) c("X: music off",not on)
        local n=#W.log me.y=-3.5 run(1) press=true run(1) local tv=false for k=n+1,#W.log do if string.find(W.log[k],"Started tv",1,true) then tv=true end end c("a step aside: no E for the TV any more",not tv) press=false run(8)
        B.radio=function() return nil end B.couch=nil objs.rad=nil press=true run(4) press=false end
    -- Partner
    W.N._GET_PARTNER_PED=function() return "luc" end W.N._GET_PARTNER_PLAYER_CHARACTER_HASH=function() return 0xD058819F end W.N._ARE_BOTH_PEDS_IN_SAME_BUDDY_GROUP=function() return true end
    local luc,seen,kinds,sat=peds.luc,{},0,false me.x,me.y=0,0
    local hang=false W.N.IS_ENTITY_ON_SCREEN=function() return true end
    for _=1,40 do run(4) if luc.fixed and luc.z>2.8 then hang=true end end c("in view: does not float up to another deck",not hang) W.N.IS_ENTITY_ON_SCREEN=function() return false end
    for _=1,500 do run(5) if luc.pose and not seen[luc.pose] then seen[luc.pose]=true kinds+=1 end sat=sat or luc.fixed==true or luc.pose~=nil end
    do local moves,last,places,n=0,nil,{},0 for _=1,2000 do run(2) local at=if luc.pose then string.format("%.0f %.0f",luc.x,luc.y) else last if last and at~=last then moves+=1 end if at and not places[at] then places[at]=true n+=1 end last=at end
        c("partner: random places, all over the yacht",n>=4) c("partner calm: another place every few minutes, not more",moves>=10 and moves<=35) if n<4 or moves<10 or moves>35 then print("  places",n,"moves",moves) end end
    c("partner does different things and sits down",kinds>=4 and sat and (luc.still or 0)<4)
    do local Y=require("./yl_seats") -- Ga jij zitten, dan komt je partner naast je.
        for _=1,400 do if math.sqrt((luc.x+1.8)^2+(luc.y-1)^2)>1.6 then break end run(5) end -- niet al op jouw plek
        me.x,me.y,me.z=-.8,1,4.8 run(6) press=true run(8) local s=Y.since("me") c("you sit on the bench",s~=nil)
        run(25) local d=math.sqrt((luc.x-me.x)^2+(luc.y-me.y)^2) c("partner comes to sit with you",Y.busy("luc") and d<5.2) if not (Y.busy("luc") and d<5.2) then print("  partner",Y.busy("luc"),d) end
        press=true run(4) me.x,me.y,me.z=-.8,1,4.8 run(2) sea.blocked=true local full=sea.full sea.full=true press=true run(.5) local K=require("./vise_mock").input local was=K.is_down local trying=Y.busy("me") K.is_down=function(k) return k=="W" end run(1.5) K.is_down=was
        c("W on the way to the seat: no more tries",trying and not Y.busy("me") and logged("walks off before sitting down")) sea.blocked,sea.full=nil,full run(2) press=true run(8) run(20)
        local x,y=luc.x,luc.y run(200) c("and stays as long as you do",math.abs(luc.x-x)<.3 and math.abs(luc.y-y)<.3) press=true run(4) c("you are up again",not Y.busy("me")) me.x,me.y=0,0 run(2) end
    local drv=F.driver F.driver=function() return "cap" end F.solo=function() return true end W.N.IS_ENTITY_ON_SCREEN=function() return false end for _=1,800 do if not luc.fixed then break end run(.5) end W.N.IS_ENTITY_ON_SCREEN=function() return true end sea.v=13 luc.pose=nil run(16) if not (luc.pose and luc.fixed) then print("  partner:",luc.pose,luc.fixed) end
    c("partner is busy while the captain sails",luc.pose~=nil and luc.fixed)
    W.N.IS_ENTITY_ON_SCREEN=function() return false end local varied,n={},0 for _=1,500 do run(4) if luc.pose and not varied[luc.pose] then varied[luc.pose]=true n+=1 end end c("and keeps changing",n>=3)
    luc.pose=nil run(3) c("pose lost under way: taken again",luc.pose~=nil and luc.fixed)
    -- Zoals gezien: een zithouding die uit zichzelf telkens weer eindigt. Dan een andere, niet steeds dezelfde.
    do local seat,bad={[0x7E3A8C0F]=true,[0xDCB81ADD]=true,[0x4867E9C3]=true,[0x1D47D2B5]=true,[0x15EA3162]=true,[0x3E5C6B0D]=true,[0xCE2530B4]=true},nil
        W.N.IS_ENTITY_ON_SCREEN=function() return false end
        for _=1,3000 do run(1) if not bad and seat[luc.pose] then local q=luc.pose run(6) if luc.pose==q then bad=q end end if bad and luc.pose==bad then run(2) if luc.pose==bad then luc.pose=nil end end if logged("partner tries pose") then break end end
        local other=false for _=1,60 do run(1) other=luc.pose~=nil and luc.pose~=bad and luc.fixed if other then break end end c("pose that keeps ending by itself: another one",bad~=nil and logged("partner tries pose") and other) end
    do -- Optrekken: de partner glijdt een meter per seconde weg, al heten ze vast.
        sea.v=5 run(2) local lx,ly,was,worst,n=luc.x,luc.y,luc.pose,0,#W.log
        for _=1,60 do if not luc.fixed or luc.pose~=was then break end luc.y-=.1 run(.1) worst=math.max(worst,math.abs(luc.y-ly)) end
        local pushed=false for k=n+1,#W.log do if string.find(W.log[k],"pushed away",1,true) or string.find(W.log[k],"came loose",1,true) then pushed=true end end
        c("partner slides under way: kept in place in small steps",was~=nil and luc.pose==was and worst<.75 and not pushed) if worst>=.75 or pushed or luc.pose~=was then print("  worst",worst,"pushed",pushed,luc.pose==was) end end
    F.driver=drv sea.v=0
    W.unload("reload") c("unload: nobody stuck",not me.fixed and not luc.fixed and luc.pose==nil) W.N._GET_PARTNER_PED=nil peds={} sea.on=false F.at=at
end
c("a hidden chair is no seat",logged("3 seats on this yacht") and not logged("4 seats on this yacht"))
do -- Anker op verzoek, en het jacht laten komen (via de telefoon).
    local P=require("./yl_phone") local view,key,open=nil,nil,false local poll,draw=P.poll,P.draw local hold,moves,anchored,frozen=F.hold,0,false,false
    P.poll=function(p) if not open or not p then return false end local k=key key=nil return true,k,false end P.draw=function(v) view=v end
    F.hold=function(_,on) anchored=on return true end local isA,frz,isF=W.N.IS_BOAT_ANCHORED,W.N.FREEZE_ENTITY_POSITION,W.N._IS_ENTITY_FROZEN
    W.N.IS_BOAT_ANCHORED=function() return anchored end W.N.FREEZE_ENTITY_POSITION=function(h,on) if h==sea.ship.h then frozen=on end end W.N._IS_ENTITY_FROZEN=function() return frozen end
    local function pick(name) for n,r in view.rows do if r[1]==name then view.focus=n key="A" run(.1) return true end end return false end
    sea.on=true sea.v=0 open=true run(1) pick("Dibnah") if view.page=="main" then key="A" run(.1) end
    c("aboard: anchor row, no bring row",(function() local a,b for _,r in view.rows do if r[1]=="Drop anchor" then a=true end if r[1]=="Bring yacht here" then b=true end end return a and not b end)())
    c("anchor down",pick("Drop anchor") and string.find(view.notice or "","Anchor down")~=nil) run(5) c("holds",anchored and not frozen)
    sea.ship.y+=3 run(1) c("slips: held still where it is",frozen) sea.on=false run(1) c("still held when you swim",frozen and anchored)
    c("anchor up",pick("Weigh anchor") and not frozen)
    F.move=function(h,x,y) if h==sea.ship.h then sea.ship.x,sea.ship.y=x,y moves+=1 end end
    local brought local old=sea.cap.bring sea.cap.bring=function(_,x,y) brought={x,y} end
    local at_=F.at F.at=function(h) local x,y,z=at_(h) if h=="me" then z=3 end return x,y,z end -- op de kade, 3 m boven zee: die hoogte is geen zoekafstand
    sea.me={x=sea.ship.x+120,y=sea.ship.y} c("on shore: bring the yacht",pick("Bring yacht here")) run(8) F.at=at_
    c("starts at sea and comes to you",moves==1 and brought~=nil and math.abs(brought[1]-sea.me.x)<60 and F.distance(brought[1],brought[2],sea.ship.x,sea.ship.y)>=80)
    do local hold_=sea.ship sea.ship=nil sea.on=false open=false sea.me={x=5000,y=0} run(20) c("far away: no yacht in the world",sea.ship==nil)
        local was={boat().x,boat().y} local function call() open=true run(1) local ok=pick("Bring yacht here") open=false return ok end
        sea.far={x=5300,y=0,sx=5440,sy=0,hd=0,dx=1,dy=0,run=140} local collect=F.collect F.collect=function() return nil end brought=nil
        c("called from far",call()) run(75) c("does not come: old berth kept",sea.ship==nil and boat().x==was[1] and boat().y==was[2])
        F.collect=collect c("called again",call()) run(20) c("more than 165 m off: she comes all the same",sea.ship~=nil and math.abs(sea.ship.x-5440)<5 and brought~=nil and brought[1]==5300)
        sea.far=nil end
    sea.cap.bring=old open=false run(1) P.poll,P.draw,F.hold=poll,draw,hold W.N.IS_BOAT_ANCHORED,W.N.FREEZE_ENTITY_POSITION,W.N._IS_ENTITY_FROZEN=isA,frz,isF F.move=nil run(1)
    local d,g=F.driver,F.thrust F.driver=function() return "me" end F.thrust=function() return true end run(.2) F.driver,F.thrust=d,g -- gas: van zijn plek
end
sea.shallow=true local before=boat().y sea.v=13 run(30) c("shallow place under way is not saved",boat().y==before)
sea.v=0 run(3) c("moored at a dock in shallow water: that berth is kept",math.abs(boat().y-sea.ship.y)<.01 and boat().docked==true) sea.shallow=false
sea.v=13 run(40) c("sailing on: no longer a dock berth",boat().docked==false) sea.v=0 run(3)
sea.me={x=100,y=sea.ship.y} run(3) sea.ship.dead=true run(1) c("a real wreck still counts",boat().wreck==true and logged("Yacht lost"))
c("no errors",not logged("Error")) for _,l in W.log do if string.find(l,"Error",1,true) then print(l) end end
print(string.format("%d of %d OK",n-fails,n))
'''
def fix(t): return re.sub(r'require\("(?!\.)','require("./',t)
for d,fs in ((S,['yacht_life.luau']),(os.path.join(S,'lib'),[f for f in os.listdir(os.path.join(S,'lib')) if (f.startswith('yl_') or f=='jacht_inrichten_catalogus.luau') and f.endswith('.luau')])):
    for f in fs: open(os.path.join(T,f),'w',encoding='utf8').write('local vise=require("./vise_mock")\n'+fix(open(os.path.join(d,f),encoding='utf8').read())+('\nreturn true\n' if f=='yacht_life.luau' else ''))
STUB={'yl_phone':'{register=function() end,lock=function() end,poll=function() return false end,close=function() end,unload=function() end,draw=function() end}','yl_marker':'{move=function() end,clear=function() end,unload=function() end}','yl_screen':'{fade=function() end}','yl_berth':'{gear=function() return true end,radio=function() return nil end,clear=function() end,tick=function() end}','yl_housemate':'{clear=function() end,tick=function() end,get=function() end}','yl_wardrobe':'{tick=function() return false end,ready=function() return false end}'}
for f,t in STUB.items(): open(os.path.join(T,f+'.luau'),'w').write('return '+t)
open(os.path.join(T,'vise_mock.luau'),'w').write(MOCK); open(os.path.join(T,'wereld.luau'),'w').write(WORLD); open(os.path.join(T,'test.luau'),'w').write(TEST)
r=subprocess.run([sys.argv[1],os.path.join(T,'test.luau')],capture_output=True,text=True,timeout=50); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit('FAIL' in r.stdout or r.returncode)
