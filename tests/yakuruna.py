# yacht_life.py with the Yakuruna: appear, sail, vanish, and the phone. python tests/yakuruna.py path/to/luau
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
    gameui={phone={is_open=function() return false end}},events={on=function() end,emit=function() end},hot={take=function() return nil end,keep=function() end},
    on_tick=function(f) W.tick=f end,on_unload=function(f) W.unload=f end,
    native={available=function() return true end,handle_valid=function(h) return h~=nil end}}
vise.native.call=function(n,sig,...)
    local f=W.N[string.match(n,"::(.+)$")]
    if f then return f(...) end
    return def(sig)
end
return vise
'''
WORLD='return {log={},saves=0,N={},saved={v=3,active="yakuruna",home=false,boats={yakuruna={id="yakuruna",x=100,y=0,hd=0,wreck=false}}}}'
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
require("./yacht_life")
local function run(s) for _=1,s*20 do W.now+=.05 if sea.ship then sea.ship.y+=sea.v*.05 end if sea.lag then sea.lag() end W.tick(.05) end end
local function logged(s) for _,l in W.log do if string.find(l,s,1,true) then return true end end return false end
local function boat() return W.saved.boats.yakuruna end
run(8) c("yacht appears nearby",sea.spawns==1) sea.on=true
run(3) W.saves=0 sea.v=13 run(40) c("place saved while sailing",math.abs(boat().y-sea.ship.y)<260 and boat().y>200 and W.saves>=2 and W.saves<=4)
local y=sea.ship.y sea.me={x=100,y=y} sea.on=false sea.v=0 sea.ship=nil run(12)
c("vanished hull comes back, free",sea.spawns==2 and not boat().wreck and not logged("Yacht lost") and sea.ship and math.abs(sea.ship.y-y)<5)
for _=1,3 do run(3) sea.me={x=100,y=sea.ship.y} sea.ship=nil run(14) end run(3) local k=sea.spawns
c("keeps vanishing: waits, never a wreck",not boat().wreck and k<=5) run(65) c("and tries again later",sea.ship~=nil and not boat().wreck)
do local P=require("./yl_phone") local view,key,open=nil,nil,true P.poll=function(p) if not p then return false end local k=key key=nil return true,k,false end P.draw=function(v) view=v end
 sea.on=true run(1) c("phone opens on the own yacht",view~=nil and view.page=="trip" and view.title=="Yakuruna" and view.head~=nil and view.head.state~=nil)
 for _,tab in {"places","aboard","yacht","trip"} do key="DPAD_RIGHT" run(.2) c("tab "..tab,view.page==tab and #view.rows>0) end
 key="DPAD_LEFT" run(.2) for n,r in view.rows do if r[1]=="Sell yacht" then view.focus=n end end local at=view.focus key="A" run(.2) c("page sell",view.page=="sell" and view.head==nil) key="B" run(.2) c("back from sell",view.page=="yacht" and view.focus==at) end
do local I=require("./yl_interior") local old=I.relative local function at(x,y,z) I.relative=function() return x,y,z end return I.near("s","yakuruna","me") end
 c("wardrobe at the dressing table",at(-.6,-1.2,3.09)=="locker") c("not beside the bed, nor on the upper deck",at(-.4,-2.9,3.09)==nil and at(-.6,-1.2,5.4)==nil) c("swim platform as before",at(1,-13,1.5)=="ski" and at(-1,-13,1.5)=="rinse") I.relative=old end
print(string.format("%d of %d OK",n-fails,n)) for _,l in W.log do if string.find(l,"rror") or string.find(l,"attempt") then print("FAIL "..l) end end
'''
def fix(t): return re.sub(r'require\("(?!\.)','require("./',t)
for d,fs in ((S,['yacht_life.luau']),(os.path.join(S,'lib'),[f for f in os.listdir(os.path.join(S,'lib')) if (f.startswith('yl_') or f=='jacht_inrichten_catalogus.luau') and f.endswith('.luau')])):
    for f in fs: open(os.path.join(T,f),'w',encoding='utf8').write('local vise=require("./vise_mock")\n'+fix(open(os.path.join(d,f),encoding='utf8').read())+('\nreturn true\n' if f=='yacht_life.luau' else ''))
STUB={'yl_phone':'{register=function() end,lock=function() end,poll=function() return false end,close=function() end,unload=function() end,draw=function() end}','yl_marker':'{move=function() end,clear=function() end,unload=function() end}','yl_screen':'{fade=function() end}','yl_berth':'{gear=function() return true end,radio=function() return nil end,clear=function() end,tick=function() end}','yl_housemate':'{clear=function() end,tick=function() end,get=function() end}','yl_wardrobe':'{tick=function() return false end,ready=function() return false end}'}
for f,t in STUB.items(): open(os.path.join(T,f+'.luau'),'w').write('return '+t)
open(os.path.join(T,'vise_mock.luau'),'w').write(MOCK); open(os.path.join(T,'wereld.luau'),'w').write(WORLD); open(os.path.join(T,'test.luau'),'w').write(TEST)
r=subprocess.run([sys.argv[1],os.path.join(T,'test.luau')],capture_output=True,text=True,timeout=50); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit('FAIL' in r.stdout or r.returncode)
