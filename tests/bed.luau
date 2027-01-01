-- The game's own bed scene aboard: where it is put, and that it never leaves you stuck.
local M=require("../scripts/lib/yl_bed")
local good,all=0,0
local function ok(n,v) all+=1 if v then good+=1 print("OK   "..n) else print("FOUT "..n) end end
local ME,SHIP=string.rep("\1",16),string.rep("\2",16)
local function world(o)
    o=o or {}
    local w={asked={},ids={},on={},undone=0,moved=nil,frozen=false,solid=true,running=true,slept={},phone=false,hours=22,may=true,group=0,saved=0,props={}}
    local function N(name,_,...)
        local s,a,b,c=string.match(name,"::(.+)$"),...
        if s=="_REGISTER_INTERACTION_GROUP" then w.group+=1 w.ids={} return if o.nolines then 0 else w.group
        elseif s=="_ADD_INTERACTION_OPTION" then table.insert(w.ids,b) return #w.ids
        elseif s=="_UNREGISTER_INTERACTION_GROUP" then w.undone+=1 w.ids={} return
        elseif s=="_IS_INTERACTION_DISABLED" then return if w.press~=nil and w.ids[a]==w.press then 1 else 0
        elseif s=="_GET_HAS_INTERACTION_BEEN_COMPLETED" then return 0
        elseif s=="FREEZE_ENTITY_POSITION" then w.frozen=b return
        elseif s=="_IS_ENTITY_FROZEN" then return w.frozen
        elseif s=="SET_ENTITY_COLLISION" then if w.props[a] then w.props[a].solid=b else w.solid=b end return
        elseif s=="SET_ENTITY_VISIBLE" then w.props[a].seen=b return
        elseif s=="_GET_MOBILE_PHONE_MODEL_FOR_PED" then return 77
        elseif s=="_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND" then return if w.phone then w.own else nil
        elseif s=="GET_ENTITY_COORDS" then return 0,0,0
        elseif s=="GET_ENTITY_MODEL" and _=="h->u32" then return w.props[a] and w.props[a].m32
        elseif s=="GET_ENTITY_MODEL" then return w.props[a] and w.props[a].model or "0x1"
        elseif s=="START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE" then
            local x,y,z,u,v,q=a,b,c,(select(4,...)),(select(5,...)),(select(6,...))
            w.ray=nil
            if x==u and y==v then w.ray={x,y,if math.abs(y+2.3)<.88 then 2.02 else 1.4}
            elseif w.bed then local f=w.bed(y,z-2.02) if f then w.ray={f,y,z} end end -- towards the head is -x
            return 1
        elseif s=="GET_SHAPE_TEST_RESULT" then
            buffer.writei32(b,0,if w.ray then 1 else 0)
            if w.ray then for i=1,3 do buffer.writef32(c,i*4-4,w.ray[i]) end end
            return 2
        elseif s=="GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS" then return b,c,(select(4,...))
        elseif s=="IS_ENTITY_A_PED" then return false
        elseif s=="CREATE_ITEMSET" then w.list={} return 1
        elseif s=="GET_ENTITY_BONE_INDEX_BY_NAME" then return if b==5 then 3 else -1
        elseif s=="GET_WORLD_POSITION_OF_ENTITY_BONE" then return 0,0,0
        elseif s=="IS_ENTITY_VISIBLE" then return w.props[a]~=nil and w.props[a].seen
        elseif s=="_GET_ENTITIES_NEAR_POINT" then
            for h,o in table.clone(w.props) do if o.fresh then o.fresh+=1 w.props[h]=nil w.props[string.format("%016d",o.fresh)]=o end end
            for h in w.props do table.insert(w.list,h) end return #w.list
        elseif s=="GET_ITEMSET_SIZE" then return #w.list
        elseif s=="GET_INDEXED_ITEM_IN_ITEMSET" then return a
        elseif s=="_GET_OBJECT_FROM_INDEXED_ITEM" then return w.list[a+1]
        elseif s=="GET_ENTITY_ROTATION" then return 0,0,0
        elseif s=="GET_CLOCK_HOURS" then return w.hours elseif s=="GET_CLOCK_MINUTES" then return 5
        elseif s=="_SET_TEXT_LABEL" then if a==0x6C32BEEA then w.label=b end return true
        elseif s=="_CLEAR_TEXT_LABEL" then if a==0x6C32BEEA then w.label=nil end return true
        elseif s=="SET_CONTROL_VALUE_NEXT_FRAME" then w.taps=(w.taps or 0)+1 if w.taps>=3 and not w.dead_phone then w.phone=true end return true
        elseif s=="IS_ENTITY_DEAD" then return w.dead==true end
        return nil
    end
    w.B=M.new({N=N,hand=5,wakes={7,12,18,23},offset=function(_,x,y,z) return x,y,z end,heading=function() return 0 end,
        move=function(_,x,y,z,hd) w.moved={x,y,z,hd} end,log=function() end,read=function() return nil end,
        phone=function() return w.phone end,exists=function(h) return h==ME or h==SHIP or h==w.own or w.props[h]~=nil end,may=function() return w.may end,
        night=function(h) table.insert(w.slept,h) end,
        emit=function(q)
            if o.noplugin then return nil end
            table.insert(w.asked,q)
            if q=="loaded" then return if o.noload then "0 0" else "1 0" end
            if q=="running" then return if w.running then "1 0" else "0 0" end
            return "0 0"
        end})
    w.start=function() return w.B.start(SHIP,ME,{x=-.37,y=-2.23,z=2.02,hd=3*math.pi/2},{1.1,-2.1,2.45,1.5},1) end
    w.run=function(s) local r for _=1,math.ceil(s*20) do r=w.B.tick(.05) if r then return r end end end
    w.hit=function(id) w.press=nil w.run(.5) w.press=id local r=w.run(.1) w.press=nil return r end
    w.did=function(q) for _,a in w.asked do if string.find(a,q,1,true)==1 then return a end end end
    return w
end
local SLEEP,BACK,ALARM,GO=0xE3F63A64,0x7576AE41,0x10E20AB0,0x4C059837
do -- plaats: het lichaam komt op het matras uit, hoofd aan bakboord (de kopkant van het bed op de Dibnah)
    local s=M.spot({-1.531,-2.54,1.402},math.pi/2,{.62,1,0,-1.16,1.76})
    ok("on the mattress of the Dibnah",math.abs(s.x+.371)<.01 and math.abs(s.y+2.23)<.01 and math.abs(s.z-2.022)<.01)
    ok("looks away from the headboard",math.abs(-math.sin(s.hd)-1)<.01)
    local w=world() w.start() w.run(.1)
    local b=buffer.create(4)
    local function f(h) buffer.writeu32(b,0,tonumber(h,16)) return buffer.readf32(b,0) end
    local xy,z,_,rz=string.match(w.did("place") or "","^place (%x+) (%x+) (%x+) (%x+)$")
    local x,y,a=f(string.sub(xy,-8)),f(string.sub(xy,1,-9)),f(rz)
    local u,v=x+.31*math.cos(a)+.45*math.sin(a),y+.31*math.sin(a)-.45*math.cos(a)
    ok("no pillows: the scene puts the body in the middle",math.abs(u+.37)<.01 and math.abs(v+2.23)<.01 and math.abs(f(z)+.6-2.12)<.01)
end
do local w=world({noplugin=true}) ok("no plugin: no",w.start()==false and not w.B.busy()) end
do local w=world({noload=true}) w.start() ok("does not load: fail, nobody moved",w.run(6)=="fail" and w.moved==nil and w.solid and not w.frozen and w.did("stop")~=nil) end
do
    local w=world() w.start() w.run(7)
    ok("lying down, yacht held still",w.frozen and not w.solid and w.ids[1]==SLEEP)
    w.hit(SLEEP) ok("the alarm",w.ids[1]==ALARM and w.label=="Sleep until morning")
    w.hit(ALARM) ok("alarm one on",w.label=="Sleep until noon")
    w.may=false w.hit(GO) ok("not now: stays in bed",w.did("signal")==nil and w.ids[1]==ALARM)
    w.may=true w.hit(GO) ok("asleep",w.did("signal DB78C9B2 EEFA61FF")~=nil and #w.ids==0)
    local r=w.run(20)
    ok("one night, until noon",r=="slept" and #w.slept==1 and w.slept[1]==12)
    ok("up where you stood, yacht free",w.moved and math.abs(w.moved[1]-1.1)<.01 and w.solid and not w.frozen and w.label==nil and not w.B.busy())
end
do local w=world() w.start() w.run(7) w.hit(BACK) ok("get up without sleeping",w.did("signal DB78C9B2 0")~=nil and w.run(6)=="up" and #w.slept==0 and w.solid) end
do local w=world() w.start() w.press=SLEEP w.run(7) ok("a button held from before is no press",w.ids[1]==SLEEP) end
do local w=world() w.start() w.run(7) w.phone=true w.run(.2) local none=#w.ids==0 w.phone=false w.run(.2) local soon=#w.ids w.run(.5) ok("phone: lines away, and back a moment after it is put away",none and soon==0 and w.ids[1]==SLEEP) end
do local w=world() w.start() w.run(7) w.hit(0xA313F24D) w.run(.5) ok("Phone: takes it in hand, the lines go",w.phone and #w.ids==0 and not w.B.reach() and w.B.awake())
    w.press=BACK w.phone=false w.run(1) ok("back in the phone does not get you up",w.did("signal")==nil and w.ids[1]==SLEEP) w.press=nil end
do -- two phones: that of the scene gets a new handle with every search, as in the game, and the old one is worth nothing
    local w=world() local OWN=string.rep("\6",16) local scene={m32=77,seen=true,fresh=0}
    w.own=OWN w.props={[OWN]={m32=77,seen=true},[string.rep("\7",16)]=scene}
    w.start() w.run(7) ok("phone of the scene is there before",scene.seen)
    w.phone=true w.run(.5) ok("your own in hand: that of the scene is gone",not scene.seen and w.props[OWN].seen)
    local before=scene.fresh w.run(30) ok("long on the phone: few searches, still gone",not scene.seen and scene.fresh-before<=16)
    scene.seen=true w.run(2.2) ok("shown again by the scene: hidden again",not scene.seen)
    w.phone=false w.run(.1) w.phone=true w.run(.1) ok("no blink when your own is lost for a moment",not scene.seen)
    w.phone=false w.run(1) ok("put away: that of the scene is back",scene.seen)
    before=scene.fresh w.run(5) ok("and no more searches",scene.fresh==before)
    w.phone=true w.run(.5) ok("a second time: gone again",not scene.seen) end
do local w=world() w.dead_phone=true w.start() w.run(7) w.hit(0xA313F24D) w.run(4) ok("the phone does not come: lines back",w.ids[1]==SLEEP and w.B.reach()) end
do local w=world() w.start() w.run(7) w.dead=true ok("dies: everything undone",w.run(.2)=="gone" and w.solid and not w.frozen and w.group==w.undone) end
do local w=world({nolines=true}) w.start() ok("no lines: up again",w.run(8)=="no lines" and w.solid and not w.frozen) end
do local w=world() w.start() w.run(2) w.running=false ok("scene stops by itself",w.run(.2)=="up" and w.solid and not w.frozen) end
do local w=world() w.start() w.run(7) w.B.stop() ok("called off on reload",not w.B.busy() and w.solid and not w.frozen and w.did("stop")~=nil) end
do -- het bed zoals gemeten in het spel: kussens op .79 van het midden, een sierkussen dat aan een kant eerder begint
    local own={{.09,-.351},{.14,-.368},{.19,-.355},{.24,-.350},{.29,-.346},{.34,-.304},{.39,-.251}}
    local function bed(cushion) return function(y,up)
        local aside=-(y+2.23)
        for _,o in own do if math.abs(o[1]-up)<.02 then return -.37-(1.16+(if cushion and aside< -.12 and up<.16 then -.62 else o[2])) end end
    end end
    local function spot(w) local xy,z,_,rz=string.match(w.did("place") or "","^place (%x+) (%x+) (%x+) (%x+)$")
        local b=buffer.create(4) local function f(h) buffer.writeu32(b,0,tonumber(h,16)) return buffer.readf32(b,0) end
        local x,y,a=f(string.sub(xy,-8)),f(string.sub(xy,1,-9)),f(rz)
        return -.37-(x+.31*math.cos(a)+.45*math.sin(a)),-(y+.31*math.sin(a)-.45*math.cos(a)+2.23)
    end
    local w=world() w.bed=bed(false) w.start() local along,aside=spot(w)
    ok(string.format("back against the pillows as measured (%.3f, %.2f)",along,aside),math.abs(along-.791)<.01 and math.abs(aside)<.01)
    w=world() w.bed=bed(true) w.start() along,aside=spot(w)
    ok(string.format("a cushion at the hip: a little aside (%.3f, %.2f)",along,aside),math.abs(along-.791)<.01 and aside>.05 and aside<.16)
    local A,B,MINE=string.rep("\3",16),string.rep("\4",16),string.rep("\5",16)
    local function put(w) w.props={} for h,m in {[A]="0xE14FE2BC28149D9A",[B]="0xE14FE2BC28149D9A",[MINE]="0x22"} do w.props[h]={model=m,seen=true,solid=true} end end
    put(w) w.run(1) ok("the scene's pillows out of sight, your own things stay",not w.props[A].seen and not w.props[B].seen and w.props[MINE].seen and w.props[MINE].solid)
    w=world() put(w) w.start() w.run(1) ok("a bare bed keeps those of the scene",w.props[A].seen and w.props[B].seen)
end
print(good.." of "..all.." OK")
if good~=all then error("bed") end
