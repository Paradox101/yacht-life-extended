"""The start screen: off until you turn it on, and how it goes with Immersive Camping. Usage: python startscherm.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); L=os.path.join(root,'scripts','lib'); T=tempfile.mkdtemp()
for n in('slaapplek_kern','slaapplek_scherm','slaapplek_huizen'): open(os.path.join(T,n+'.luau'),'w',encoding='utf8').write(open(os.path.join(L,n+'.luau'),encoding='utf8').read().replace('require("yl_','require("./yl_'))
def w(n,s): open(os.path.join(T,n+'.luau'),'w',encoding='utf8').write(s)
w('w','return {store={},on={},sent={},log={},hud={},near=false,x=0,y=0,z=5,clock=600,now=0,speed=0,faded=false}')
w('vise','''local W=require("./w") local yes={["PED::IS_PED_ON_FOOT"]=1,["CAMERA::IS_SCREEN_FADED_IN"]=1,["STREAMING::LOAD_SCENE_START_SPHERE"]=1,["STREAMING::IS_LOAD_SCENE_LOADED"]=1}
return {storage={get=function(k) return W.store[k] end,set=function(k,v) W.store[k]=v end},log=function(s) table.insert(W.log,s) end,on_tick=function(f) W.tick=f end,on_unload=function() end,gameui={phone={is_open=function() return false end}},
 events={on=function(k,f) W.on[k]=f end,emit=function(k,d) table.insert(W.sent,{k,d}) end},
 native={available=function() return true end,handle_valid=function() return true end,call=function(n,_,...) if n=="ENTITY::GET_ENTITY_COORDS" then return W.x,W.y,W.z elseif n=="ENTITY::GET_ENTITY_HEADING" then return 1 elseif n=="MISC::GET_GAME_TIMER" then return W.now*1000
  elseif n=="CLOCK::GET_CLOCK_HOURS" then return math.floor(W.clock/60)%24 elseif n=="CLOCK::GET_CLOCK_MINUTES" then return math.floor(W.clock)%60 elseif n=="ENTITY::GET_ENTITY_SPEED" then return W.speed elseif n=="CAMERA::IS_SCREEN_FADED_OUT" then return W.faded
  elseif n=="PLAYER::GET_PLAYER_WANTED_LEVEL" or n=="0xA3B96F8F322C9361" then return 0 elseif n=="ENTITY::SET_ENTITY_COORDS_NO_OFFSET" then local _,x,y,z=... W.x,W.y,W.z=x,y,z W.moved=true return end return yes[n]==1 end}}''')
w('ui_kit','local W=require("./w") return {hud=function() end,tick=function() end,close_all=function() end,draw={width=function() return 1920 end,rect=function() end}}')
w('yl_notice','local W=require("./w") return {new=function() return {show=function(s) W.said=s end} end}')
w('yl_lang','return {kit=function(u) return u end}')
w('yl_camp','local W=require("./w") return {near=function() return W.near end}')
s=open(os.path.join(root,'scripts','slaapplek.luau'),encoding='utf8').read()
for n in('slaapplek_kern','slaapplek_scherm','slaapplek_huizen','ui_kit','yl_notice','yl_camp','yl_lang'): s=s.replace('require("%s")'%n,'require("./%s")'%n)
s=s.replace('open = Scherm.open(UI,','W.list, W.sel = rij, sel open = Scherm.open(UI,').replace('Scherm.open(UI, rij','(function() W.shown = true return {} end)(UI, rij')
w('s','return function() local W=require("./w") local vise=require("./vise") '+s+'\nend')
w('t','''local W=require("./w") local start=require("./s") local bad,n=0,0 local function c(s,ok) n+=1 print((if ok then "OK   " else "FAIL ")..s) if not ok then bad+=1 end end
local function run(s) for _=1,s*10 do W.now+=.1 W.clock+=.05 W.tick(.1) end end
local function sent(k) for i=#W.sent,1,-1 do if W.sent[i][1]==k then return W.sent[i][2] end end return nil end
local function fresh(o) W.sent,W.shown,W.list,W.said,W.moved,W.near,W.x,W.y,W.z={},nil,nil,nil,nil,false,0,0,5 for k,v in o do W[k]=v end start() end
fresh({store={plek={jacht=true}}}) run(70) c("never turned on: no screen, nothing asked, nobody moved",not W.shown and not W.moved and sent("slaapplek_vraag")==nil)
W.on.slaapplek_scherm({vraag=true}) c("the app hears that it is off",sent("slaapplek_stand").aan==false)
W.on.slaapplek_scherm({zet=true}) c("turned on, and kept",sent("slaapplek_stand").aan==true and W.store.aan==true)
local function night() for i=1,100 do W.now+=.1 W.on["camp_life:scene"]({q="running 0"}) if i==50 then W.faded=true elseif i==60 then W.clock+=480 elseif i==70 then W.faded=false end W.tick(.1) end end
run(5) W.sent={} night() run(2) c("a night in the camper counts, also while the screen is black",W.store.plek.camper==true and W.store.plek.x==0 and sent("slaapplek_land").camper==true)
W.x,W.speed=2,1.5 run(1) c("still inside: not yet the place",W.store.plek.x==0) W.x=4.6 run(1) c("outside: that is the place",W.store.plek.x==4.6 and W.store.plek.camper==true)
fresh({near=true}) W.on.slaapplek_jacht_status({naam="Dibnah"}) run(5) c("at your camp: staying is the first choice, the yacht is there too",W.shown and W.list[W.sel].id=="hier" and W.list[W.sel].naam=="Your camp" and W.list[1].id=="jacht")
fresh({}) W.on.slaapplek_jacht_status({naam="Dibnah"}) run(5) c("somewhere else: the camper is the first choice",W.shown and W.list[W.sel].naam=="Your camper" and W.list[W.sel].q.x==4.6)
fresh({store={aan=false}}) run(5) W.on["camp_life:scene"]({q="running 7"}) W.tick(.1) W.clock+=480 run(5) c("the camping mod only asks for its plugin: no night",W.store.plek==nil)
fresh({store={}}) run(5) night() run(2) c("off: still remembered, without a word",W.store.plek.camper==true and W.said==nil)
print(n-bad.." of "..n.." OK") assert(bad==0)''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,encoding='utf8',cwd=T); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit(r.returncode)
