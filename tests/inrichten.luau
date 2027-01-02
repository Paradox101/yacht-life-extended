-- Interieur bewaren en bewerken, met een nagemaakt jacht. Draaien: luau.exe tests/inrichten.luau
local K=require("../scripts/lib/jacht_inrichten_kern")
local Scherm=require("../scripts/lib/jacht_inrichten_scherm")
local ok,all=0,0
local function c(n,v) all+=1 if v then ok+=1 end print((if v then "OK   " else "FAIL ")..n) end
local W={ents={},n=0,reqs={},refuse={},deleted=0,log={}}
local function ent(t) W.n+=1 local h=string.format("%016d",W.n) t.vis,t.att,t.col=true,true,true W.ents[h]=t return h end
local N={DOES_ENTITY_EXIST=function(o) return W.ents[o]~=nil end,GET_ENTITY_COORDS=function(o) local e=W.ents[o] return e.x,e.y,e.z end,
 GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS=function(_,x,y,z) return x,y,z end,GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS=function(_,x,y,z) return x,y,z end,
 GET_ENTITY_SPEED=function() return W.speed or 0 end,IS_VEHICLE_WINDOW_INTACT=function() return true end,ARE_ALL_VEHICLE_WINDOWS_INTACT=function() return true end,_GET_VEHICLE_WINDOW_TINT=function() return 1 end,GET_ENTITY_HEADING=function(o) return W.ents[o].h or 0 end,GET_ENTITY_MODEL=function(o) return W.ents[o].m end,
 ATTACH_ENTITY_TO_ENTITY=function(o,_,_,x,y,z,_,_,h) local e=W.ents[o] e.x,e.y,e.z,e.h,e.att=x,y,z,h,true end,
 SET_ENTITY_VISIBLE=function(o,v) W.ents[o].vis=v end,_SET_ENTITY_COLLIDES_WHEN_ATTACHED=function(o,v) W.ents[o].col=v end,
 IS_ENTITY_VISIBLE=function(o) return W.ents[o].vis end,IS_ENTITY_A_MISSION_ENTITY=function(o) return W.ents[o].own==true end,IS_ENTITY_ATTACHED_TO_ENTITY=function(o) return W.ents[o].att end,
 SET_ENTITY_COLLISION=function(o,v) assert(v and W.ents[o].own,"collision of a factory piece touched") end,GET_ENTITY_COLLISION_DISABLED=function() return false end,
 START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function() return 1 end,GET_SHAPE_TEST_RESULT=function() return 0 end,PLAYER_PED_ID=function() return "me" end,
 FREEZE_ENTITY_POSITION=function(o,v) assert(W.ents[o].own,"factory piece frozen") W.ents[o].froze=v end,_INIT_OBJECT_PHYSICS=function() return true end,_OBJECT_FORCE_PHYSICS_INSTANCE=function() return true end,
 CREATE_ITEMSET=function() return 1 end,IS_ITEMSET_VALID=function() return true end,DESTROY_ITEMSET=function() end,
 _GET_ENTITIES_NEAR_POINT=function() W.set={} for h,e in W.ents do if e.m then table.insert(W.set,h) end end end,
 GET_ITEMSET_SIZE=function() return #W.set end,GET_INDEXED_ITEM_IN_ITEMSET=function(i) return i+1 end,_GET_OBJECT_FROM_INDEXED_ITEM=function(i) return W.set[i] end,
 _CREATE_OBJECT_TRACKED=function(m,x,y,z) W.n+=1 W.reqs[W.n]={m=m,x=x,y=y,z=z,wait=2} return W.n end,
 _CREATE_RESULT=function(r) local q=W.reqs[r] if not q then return 0 end if W.refuse[q.m] then return 3 end q.wait-=1 if q.wait>0 then return 1 end q.made=q.made or ent({m=q.m,x=q.x,y=q.y,z=q.z,h=0,own=true}) return 2,q.made end,
 _CREATE_RELEASE=function(r) W.reqs[r]=nil end,DETACH_ENTITY=function(o) W.ents[o].att=false end,
 DELETE_OBJECT=function(b) local h=buffer.tostring(b) assert(W.ents[h].own,"factory object deleted") W.ents[h]=nil W.deleted+=1 end}
local E={valid=function(h) return h~=nil end,log=function(s) table.insert(W.log,s) end,N=function(n,_,...) local f=N[string.match(n,"::(.+)$")] or error("native "..n) return f(...) end}
local function hull(list) W.ents={} local s=ent({x=0,y=0,z=0}) W.ents[s].m=nil for _,i in list do ent({m=i[1],x=i[2],y=i[3],z=i[4],h=i[5] or 0}) end return s end
local now=0 local D=K.new(E) local function run(s,e) for _=1,s*10 do now+=.1 D.tick(now,e) end end
local function see(m) local t={} for _,e in W.ents do if e.m==m and e.vis then table.insert(t,e) end end return t end
local SOFA,TABLE,LAMP,VASE,BAR="0xA1","0xB2","0xC3","0xD4","0xE5"
local first={{SOFA,-1,-3.6,1.39,1.57},{TABLE,.3,-3.7,1.39},{LAMP,1.8,-3.6,2.29},{LAMP,-1.4,.9,2.69}}
D.take(hull(first),nil) run(4)
c("known, nothing changed",D.ready and #D.items==4 and #see(SOFA)==1 and W.n==5)
local S=K.editor(D,K.levels.dibnah,now)
S.x,S.y=-1,-3.5 c("picks the nearest piece",S.pick() and S.held.m==SOFA)
S.move(.5,0) S.turn(.5) S.lift(.1) S.release()
c("moved, turned, raised",math.abs(see(SOFA)[1].x+.5)<.001 and math.abs(see(SOFA)[1].h-2.07)<.001 and math.abs(see(SOFA)[1].z-1.49)<.001)
S.x,S.y=.3,-3.7 c("removed: hidden and out of the way, not deleted",S.remove() and #see(TABLE)==0 and W.deleted==0)
S.x,S.y=1.8,-3.6 c("copied",S.copy(now)) run(1,true) c("copy stands beside it",#see(LAMP)==3)
S.x,S.y=1.8,-3.6 S.pick() S.move(-1,-1) S.undo() c("undo puts it back",#see(LAMP)==3 and (function() for _,e in see(LAMP) do if math.abs(e.x-1.8)<.001 and math.abs(e.y+3.6)<.001 then return true end end return false end)())
S.x,S.y=-3,-12 c("nothing there: nothing happens",not S.pick() and not S.remove())
local save=K.clean(D.list())
do local n,at=W.n,see(SOFA)[1].x D.keep() run(12) c("after saving nothing jumps back and nothing is made again",W.n==n and see(SOFA)[1].x==at and #see(TABLE)==0 and #see(LAMP)==3)
 for h,e in W.ents do if e.own and e.m==LAMP then W.ents[h]=nil break end end run(8) c("after saving: vanished copy comes back",#see(LAMP)==3) end
c("saved without the removed piece",#save==4)
-- Een nieuwe romp met heel ander interieur.
local h2=hull({{TABLE,.3,-3.7,1.39},{VASE,1,1,2},{SOFA,-.9,-4.6,1.39,0},{BAR,1.4,-9,1.97}})
D.fresh=nil D.take(h2,save) run(8) c("tells the seats to look again",D.fresh==true)
c("new hull: my sofa in my place",#see(SOFA)==1 and math.abs(see(SOFA)[1].x+.5)<.001 and math.abs(see(SOFA)[1].y+3.6)<.001)
c("new hull: three lamps made",#see(LAMP)==3) c("new hull: other furniture out of sight",#see(VASE)==0 and #see(BAR)==0 and #see(TABLE)==0)
for _,e in W.ents do if e.m==VASE then assert(not e.col) end end
local n=W.n run(30) c("then it is quiet: nothing made again",W.n==n)
ent({m=VASE,x=1,y=1,z=2,h=0}) run(6) c("piece the game adds later: also out of sight",#see(VASE)==0)
for h,e in W.ents do if e.m==LAMP then W.ents[h]=nil break end end run(8) c("vanished piece comes back",#see(LAMP)==3)
D.reset() c("script stops: everything as the game made it",#see(VASE)==2 and #see(BAR)==1 and #see(LAMP)==0 and math.abs(see(SOFA)[1].x+.9)<.001)
W.refuse[LAMP]=true D.take(h2,save) n=W.n run(30) c("model that cannot be made: tried once, no loop",W.n-n<=3 and #see(SOFA)==1)
c("bad save is ignored",K.clean({{m="x",x=1,y=1,z=1,h=0},{m="0xA1",x=0/0,y=1,z=1,h=0}})==nil and K.clean("x")==nil)
c("no save: factory interior",(function() D.take(h2,nil) run(4) return #see(VASE)==2 and #see(BAR)==1 end)())
-- Scherm: tekent en luistert zonder fouten.
local press={} local drawn=0 local view
local UI={draw=setmetatable({width=function() return 1920 end,height=function() return 1080 end},{__index=function() return function() drawn+=1 return 0,0 end end}),
 input={pressed=function(a) return press[a]==true end,held=function(a) return press["h"..a]==true end,device=function() return "pad" end},focus=function(v) view=v end}
S=K.editor(D,K.levels.dibnah,now) S.cx,S.cy=S.x,S.y local result
Scherm.open(UI,{state=S,now=function() return now end,items=function() return D.items end,closed=function() return result~=nil end,save=function() result="save" end,discard=function() result="discard" end,factory=function() result="factory" end})
local function key(k) press={[k]=true} view:update(.05) press={} view:update(.05) view:draw() end
for _=1,10 do view:update(.05) end view:draw()
S.x,S.y=-.9,-4.6 key("accept") c("screen: picked up",S.held~=nil) for _=1,20 do press={hright=true} view:update(.05) end press={} key("extra") key("accept")
c("screen: moved and placed",S.held==nil and S.dirty and math.abs(see(SOFA)[1].x+.0)<.05)
key("tab_right") c("screen: other deck",S.level==2) key("back") c("screen: asks first",S.asking and result==nil) key("accept") c("screen: saves",result=="save" and drawn>50)
local x,y=Scherm.spot(1920,1080,S,S.cx,S.cy,2) c("screen: middle is the middle",x==960 and y==540)
-- Meubels toevoegen.
local G=require("../scripts/lib/jacht_inrichten_catalogus")
do local seen,good={},#G<=13 for _,g in G do good=good and #g[3]>0 and #g[3]<=24 for _,q in g[3] do good=good and #q[1]==18 and string.match(q[1],"^0x%x+$")~=nil and not seen[q[1]] seen[q[1]]=true end end c("catalogue: every piece once, at most 24 in a group",good) end
W.refuse={} D.take(hull(first),nil) run(4) result=nil
S=K.editor(D,K.levels.dibnah,now) S.cx,S.cy=S.x,S.y
Scherm.open(UI,{state=S,now=function() return now end,items=function() return D.items end,closed=function() return result~=nil end,catalogue={{"Sofas",0,{{"0xF1","A",1},{"0xF2","B",2}},1},{"Wall",1.3,{{"0xF3","C",1}},2}},save=function() result="save" end,discard=function() result="discard" end,factory=function() end})
for _=1,10 do view:update(.05) end
key("extra") c("catalogue opens",view.catalogue.open) key("back") c("back closes only the catalogue",not view.catalogue.open and result==nil)
key("extra") key("right") key("accept") run(1,true)
c("new piece in your hand",S.held~=nil and #see("0xF2")==1 and not view.catalogue.open)
for _=1,20 do press={hup=true} view:update(.05) end press={} key("accept") run(1,true)
c("new piece placed where you put it",S.held==nil and math.abs(see("0xF2")[1].y+4.1)<.05 and math.abs(see("0xF2")[1].z-1.39)<.001 and see("0xF2")[1].col)
key("extra") key("tab_right") key("accept") run(2,true) c("wall piece starts higher",math.abs(see("0xF3")[1].z-2.69)<.001) key("back") c("backspace puts it away again",#see("0xF3")==0 and S.held==nil)
W.refuse["0xF1"]=true key("extra") key("tab_right") key("accept") run(1,true) view:update(.05) c("piece that cannot be made: hands empty again",S.held==nil) W.refuse={}
S.x,S.y=-1,-3.5 key("extra") key("extra") run(1,true) c("copy from the catalogue",#see(SOFA)==2)
local mine=K.clean(D.list()) D.keep() run(6) D.take(hull({{VASE,1,1,2}}),mine) run(8) c("new hull: added piece is there too",#see("0xF2")==1 and #see(SOFA)==2 and #see(VASE)==0)
-- Opslaan terwijl nog niet alles terug is.
do local many={} for n=1,9 do table.insert(many,{m="0xF7",x=0,y=n,z=2.7,h=0}) end table.insert(many,{m="0xF8",x=1,y=1,z=2.7,h=0}) W.refuse["0xF8"]=true
 D.take(hull(first),many) for _=1,60 do now+=.1 D.tick(now,false) if #D.items>4 then break end end
 c("saved before all is back: nothing lost",#see("0xF7")<9 and #K.clean(D.list())==10)
 D.keep() c("and still so after saving",#K.clean(D.list())==10) run(10) c("the rest still comes",#see("0xF7")==9 and #K.clean(D.list())==10)
 local S=K.editor(D,K.levels.dibnah,now) S.x,S.y=0,9 S.level=1 S.remove() c("removed: not in the save",#K.clean(D.list())==9)
 for h,e in W.ents do if e.m=="0xF7" and not e.vis then W.ents[h]=nil end end run(1,true) c("removed and then lost by the game: stays away",#K.clean(D.list())==9) D.keep() run(6) c("also after saving",#see("0xF7")==8) W.refuse={} end
-- Het spel haalt stukken weg.
D.take(hull(first),nil) run(4) for h,e in W.ents do if e.m==TABLE or e.m==SOFA then W.ents[h]=nil end end run(6)
c("game took two away: still in the save",#D.items==2 and #D.lost==2 and #K.clean(D.list())==4)
c("editor puts them back",D.restore(now)==2) run(1,true) c("they stand there",#see(TABLE)==1 and #see(SOFA)==1 and #D.lost==0)
ent({m=TABLE,x=.3,y=-3.7,z=1.39,h=0}) run(6) c("the real one returns: no double",#see(TABLE)==1 and not see(TABLE)[1].own)
-- Het spel tekent hooguit 360 stukjes per beeld (letters tellen mee).
do local n=0 local d=UI.draw local cost={rect=1,image=1,round_rect=7} setmetatable(d,{__index=function(_,k) return function(...) if k=="text" then n+=#(string.gsub((...),"%s","")) else n+=cost[k] or 0 end return {} end end})
 local many={} for i=1,150 do table.insert(many,{x=(i%10)*.3-1.5,y=-5+(i//10)*.3,z=1.5,o=1}) end
 S=K.editor(D,K.levels.dibnah,now) S.cx,S.cy=S.x,S.y local full={} for i=1,24 do table.insert(full,{"0xF1","Chest of drawers",i}) end
 Scherm.open(UI,{state=S,now=function() return now end,items=function() return many end,closed=function() return false end,catalogue={{"Rugs and cushions",0,full,1}}})
 for _=1,10 do view:update(.05) end n=0 view:draw() c("150 pieces aboard fit in a frame ("..n..")",n<360)
 press={extra=true} view:update(.05) press={} n=0 view:draw() c("full catalogue fits in a frame ("..n..")",view.catalogue.open and n<360) end
-- Muis, vaste draaistappen en neerzetten op wat eronder is.
do D.take(hull({{SOFA,-1,-3.6,1.39,.1},{TABLE,1,-3.6,1.39}}),nil) run(4)
 local m={0,0,false,false} S=K.editor(D,K.levels.dibnah,now) S.cx,S.cy=S.x,S.y
 Scherm.open(UI,{state=S,now=function() return now end,items=function() return D.items end,closed=function() return false end,catalogue={},mouse=function() return m[1],m[2],m[3],m[4] end})
 for _=1,10 do view:update(.05) end S.x,S.y=-1,-3.6
 m[3]=true view:update(.05) c("mouse: click picks up",S.held~=nil and S.held.m==SOFA) view:update(.05) c("mouse: holding the button does not place",S.held~=nil) m[3]=false view:update(.05)
 m[1]=1 view:update(.05) m[1]=0 c("mouse: moves the piece right",math.abs(see(SOFA)[1].x+.75)<.001) m[2]=-1 view:update(.05) m[2]=0 c("mouse: up is forward",see(SOFA)[1].y>-3.6)
 m[4]=true m[1]=-1 view:update(.05) m[1]=0 m[4]=false c("mouse: right button turns",see(SOFA)[1].h>.2)
 press={tab_left=true,htab_left=true} view:update(.05) press={} view:update(.05) local st=math.pi/12 local q=see(SOFA)[1].h/st c("tap: to the next 15 degrees",math.abs(q-math.floor(q+.5))<.001 and see(SOFA)[1].h>.25)
 press={tab_right=true,htab_right=true} local h0=see(SOFA)[1].h view:update(.05) press={} view:update(.05) c("other way: one step back",math.abs(h0-see(SOFA)[1].h-st)<.001)
 N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function(_,_,z,_,_,z2,_,skip) W.ray={z,z2,skip} return 1 end
 N.GET_SHAPE_TEST_RESULT=function(_,hit,point) buffer.writei32(hit,0,1) buffer.writef32(point,8,1.84) return 2 end
 key("extra") press={alt=true} view:update(.05) press={} c("on the surface: on the table under it, itself ignored",math.abs(see(SOFA)[1].z-1.84)<.001 and W.ents[W.ray[3]].m==SOFA and W.ray[1]>W.ray[2] and S.held~=nil)
 m[3]=true view:update(.05) c("mouse: click places",S.held==nil) end
-- Sfeer: het berichtje tussen de scripts.
do local X=require("../scripts/lib/yl_extra") local s=X.write({{k="L",x=1.234,y=-9.5,z=1.39},{k="M",x=0,y=2,z=2.2}}) local r=X.read(s)
 c("lamps message there and back",#r==2 and r[1].k=="L" and math.abs(r[1].x-1.23)<.001 and r[1].y==-9.5 and r[2].k=="M") c("bad message ignored",#X.read("rubbish;;")==0 and #X.read(nil)==0)
 local calls={} local hour,got,on=20,false,true local save
 local nn=function(n,_,...) n=string.match(n,"::(.+)$") calls[n]=(calls[n] or 0)+1 if n=="GET_NUM_UNLOCKED_RADIO_STATIONS" then return 2 elseif n=="GET_RADIO_STATION_NAME" then return 77 elseif n=="GET_CLOCK_HOURS" then return hour
  elseif n=="HAS_PED_GOT_WEAPON" then return got elseif n=="_GIVE_ITEM_TO_PED" then calls.fit=select(4,...) return 1 elseif n=="_GET_ENTITY_RADIO_IS_ON" then return on elseif n=="GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS" then return select(2,...) end return 0 end
 local e=X.new({N=nn,Radio=require("../scripts/lib/yl_radio"),F={offset=function(_,x,y,z) return x,y,z end,at=function() return 0,2,3 end,distance=function(a,b,x,y) return math.sqrt((a-x)^2+(b-y)^2) end},joaat=function() return 5 end,log=function() end,load=function() return {lights=9} end,save=function(v) save=v end})
 e.items=r local at=0 local function lit(s) for _=1,s*10 do at+=.1 calls.DRAW_LIGHT_WITH_RANGE=0 e.tick("me","ship",true,at) end return calls.DRAW_LIGHT_WITH_RANGE end
 c("evening: lamp lit, only lamps",lit(8)==1) hour=12 c("day: not lit",lit(8)==0)
 e.lights() c("always: lit",lit(8)==1 and save.lights==2) for _=1,3 do e.color() end c("party colours",lit(1)==1)
 c("at the DJ deck",e.near("ship","me")=="music")
 e.fish("me",10) got=true c("rod: put away first, then in hand",calls.fit==3 and string.find(e.tick("me","ship",true,12.1) or "","in hand")~=nil and calls.SET_CURRENT_PED_WEAPON==1) end
-- Muziek: zenders, luidsprekers, en een spel dat niet elke manier aanneemt.
do local X=require("../scripts/lib/yl_extra") local R=require("../scripts/lib/yl_radio") c("speaker handles as text",(function() local h="\0\1\255abcdefghijklm" local q=X.unpack(X.pack({h,h})) local many={} for _=1,12 do table.insert(many,h) end return #X.unpack(X.pack(many))==8 and #q==2 and q[1]==h and #X.unpack(nil)==0 end)())
 c("televisions as text",(function() local q=X.readScreens(X.writeScreens({{m="0x5E8929157760868E",x=-1.5,y=2,z=1.39,h=.5}})) return #q==1 and q[1].x==-1.5 and q[1].m=="0x5E8929157760868E" end)())
 local ids={0xF3992334,0xF2082835,0x89290E4E,0x1234} local dev,log
 local function nn(n,_,...) n=string.match(n,"::(.+)$") local h,a=... if n=="DOES_ENTITY_EXIST" then return dev[h]~=nil elseif n=="GET_NUM_UNLOCKED_RADIO_STATIONS" then return #ids elseif n=="GET_RADIO_STATION_NAME" then return ids[h+1]
  elseif n=="_TURN_ENTITY_RADIO_ON" then if not dev[h].dumb then dev[h].on=true end elseif n=="_TURN_ENTITY_RADIO_OFF" then dev[h].on=false elseif n=="_SET_ENTITY_RADIO_VOLUME" then dev[h].vol=a
  elseif n=="_GET_ENTITY_RADIO_IS_ON" then return dev[h].on==true elseif n=="_GET_ENTITY_RADIO_STATION" then return dev[h].id end return 0 end
 local clock,sit=0,false
 local function new(d,list,m) dev,log=d,{} local r=R.new({N=nn,log=function(s) table.insert(log,s) end}) r.heard(list or {},m) return r end
 local function wait(r,s) local said for k=1,s*10 do clock+=.1 said=r.tick("ship",clock,sit) or said end return said end
 -- The real radio, two speakers of the player.
 local r=new({ship={id=0},m={id=0xF2082835},s1={id=0x89290E4E},s2={id=0x1234}},{"s1","s2"},"m") wait(r,1)
 c("music: starts the real radio only",r.start("ship",clock)=="Music: Back Country Radio." and dev.m.on and not dev.s1.on and not dev.s2.on and not dev.ship.on) wait(r,3)
 dev.m.id=0x89290E4E wait(r,1) c("chosen on it: name follows",r.name()=="Flash FM" and #r.list()==2 and r.list()[2][2]=="On")
 dev.ship.on=true dev.ship.id=0 wait(r,1) dev.ship.id=0x1234 wait(r,1) c("helm radio comes on by itself: silent, music goes on",dev.ship.vol==0 and dev.m.on and r.name()=="Flash FM")
 wait(r,2) dev.ship.id=0xF2082835 wait(r,1) c("changes by itself, nobody at the helm: not a choice",dev.m.on and dev.ship.vol==0) sit=true dev.ship.id=0xF3992334 wait(r,1) sit=false c("chosen at the helm: that one, the other off",dev.ship.vol==1 and not dev.m.on and r.name()=="AfroBank FM")
 dev.ship.on=false wait(r,2) c("up from the helm: not yet",not dev.ship.on) wait(r,6) c("the yacht's station goes on, inside too",dev.ship.on and dev.ship.vol==1 and not dev.m.on and r.name()=="AfroBank FM")
 do -- radios go off a moment later than asked
  local late={} local q=R.new({log=function(s) table.insert(log,s) end,N=function(n,g,h,...) if string.find(n,"RADIO_OFF",1,true) then late[h]=clock+.6 return true end return nn(n,g,h,...) end}) q.heard({},"m") local keep=dev
  dev={ship={id=0x1234},m={id=0x89290E4E}} local function go(s) for k=1,s*10 do clock+=.1 for h,t in late do if clock>=t then dev[h].on=false late[h]=nil end end q.tick("ship",clock,true) end end
  q.start("ship",clock) go(3) dev.ship.on=true go(2) dev.ship.id=0xF3992334 go(4) c("goes off late: helm's choice stays",dev.ship.on and not dev.m.on and q.name()=="AfroBank FM" and q.lead=="ship")
  q.quiet() go(4) c("goes off late: off stays off",not dev.ship.on and not dev.m.on and q.current==0) dev=keep end
 c("beside the TV: E takes over again",r.free() and r.start("ship",clock)~=nil and dev.m.on and not dev.ship.on and not r.free()) wait(r,3) sit=true dev.ship.on=true dev.ship.id=0x1234 wait(r,2) dev.ship.id=0xF3992334 wait(r,1)
 sit=true dev.ship.on=false wait(r,4) c("switched off while at the helm: off",r.current==0 and not dev.ship.on and not dev.m.on) sit=false
 r.start("ship",clock) wait(r,3) sit=true dev.ship.on=true wait(r,2) dev.ship.id=0x1234 wait(r,1) sit=false dev.ship.on=false dev.ship.dumb=true wait(r,8) c("yacht's radio stays off: the real one takes over",dev.m.on and r.name()=="Flash FM") dev.ship.dumb=nil
 dev.s1.on=true local m=wait(r,1) c("a speaker's own radio: only that, says so",dev.s1.on and not dev.m.on and string.find(m or "","at the radio")~=nil)
 r.quiet() c("off: everything",not dev.s1.on and not dev.m.on and r.current==0) wait(r,1) c("menu turns it on",r.play("ship",1,clock)~=nil and dev.m.on) c("and off",r.play("ship",0,clock)=="Music off." and not dev.m.on)
 r.start("ship",clock) wait(r,3) dev.m.on=false wait(r,1) c("switched off on the radio: off",r.current==0)
 dev.m.on=true wait(r,1) c("switched on there: on",r.current>0 and r.lead=="m") r.tick(nil,clock) c("yacht gone: off",r.current==0 and not dev.m.on)
 r=new({ship={id=0},m={id=0xF2082835,on=true},s1={id=0,on=true}},{"s1"},"m") wait(r,1) c("after a reload: radio goes on, speakers silent",r.lead=="m" and not dev.s1.on and dev.m.on)
 r=new({ship={id=0xF2082835},s1={id=0,dumb=true}},{"s1"}) r.start("ship",clock) wait(r,4) c("no real radio, dumb speaker: the yacht itself",r.lead=="ship" and dev.ship.on and r.name()=="Back Country Radio")
 -- Where the sound goes.
 do local at,drive={1.2,-2.6,2.3},false dev={ship={id=0},m={id=0xF2082835}} local home={1.82,-2.68,2.29}
  local e=X.new({N=function(n,g,h,...) if string.find(n,"GIVEN_WORLD",1,true) then return at[1],at[2],at[3] end return nn(n,g,h,...) end,Radio=R,joaat=function() return 1 end,log=function() end,load=function() end,save=function() end,
   F={at=function() return 0,0,0 end,inVehicle=function() return drive end,distance=function(a,b,x,y) return math.sqrt((a-x)^2+(b-y)^2) end}})
  e.items={{k="S",x=0,y=7,z=2.2},{k="S",x=0,y=-8,z=2.2},{k="L",x=1,y=1,z=2}} e.radio.heard({},"m") local t=0 local function go(x,y,z) at={x,y,z or 2.9} t+=1 return e.spot("ship","me",home,t) end
  c("music off: stays home",go(0,7)==nil) e.radio.start("ship",0) c("beside the TV: home",go(1.2,-2.6)==nil) local q=go(.2,6.5) c("on the foredeck: that speaker",q and q[2]==7) q=go(0,2.3) c("half way: does not hop",q and q[2]==7) c("back inside: home",go(1.2,-2)==nil) q=go(0,-7.5) c("aft: the other speaker",q and q[2]==-8)
  drive=true q=go(.5,3,4) c("at the helm: with you",q and q[2]==3 and q[3]==4) drive=false q=go(0,-7.5) c("up again: nearest speaker",q and q[2]==-8 and not q.helm) end end
-- Vast: een neergezet meubel houdt je tegen, wat je vasthoudt niet.
do local real=N.ATTACH_ENTITY_TO_ENTITY local solid={} N.ATTACH_ENTITY_TO_ENTITY=function(o,...) local a={...} solid[o]=a[#a-2] return real(o,...) end
 D.take(hull({{SOFA,-1,-3.6,1.39,.1}}),nil) run(4) S=K.editor(D,K.levels.dibnah,now) S.x,S.y=-1,-3.6 local o=see(SOFA)[1] local i=D.nearest(-1,-3.6,1.39)
 S.pick() S.move(.1,0) c("in your hands: loose",solid[i.o]==false) S.release() c("put down: solid",solid[i.o]==true) S.undo() c("undone: solid",solid[i.o]==true)
 S.add(TABLE,0,now) run(1) local n=S.held c("new piece in your hands: loose",n~=nil and n.o~=nil and solid[n.o]==false) S.release() c("new piece put down: solid",solid[n.o]==true) N.ATTACH_ENTITY_TO_ENTITY=real end
-- Een spel waarin alleen de derde manier een vastgezet meubel massief maakt: opmeten, zoeken, onthouden.
do local att,det,st,gt=N.ATTACH_ENTITY_TO_ENTITY,N.DETACH_ENTITY,N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE,N.GET_SHAPE_TEST_RESULT local ray local good,B0=true,-.8
 N.ATTACH_ENTITY_TO_ENTITY=function(o,...) local a={...} W.ents[o].firm=good and a[#a-4]==true and a[#a-3]==false and a[#a-2]==true return att(o,...) end
 N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function(x,y,z,_,_,z2) ray={x,y,z,z2} return 1 end
 N.GET_SHAPE_TEST_RESULT=function(_,hit,point,_,ent) local best for o,e in W.ents do if e.own and e.firm~=false then local dx,dy=ray[1]-e.x,ray[2]-e.y local k,m=math.cos(e.h or 0),math.sin(e.h or 0) local u,v=dx*k+dy*m,-dx*m+dy*k-B0
   local top=if math.abs(u)<.9 and math.abs(v)<1 then e.z+(if v<-.9 then 1.1 else .58) else nil if top and top<=ray[3] and top>=ray[4] and (not best or top>best[1]) then best={top,o} end end end
  if not best then return 2 end buffer.writei32(hit,0,1) buffer.writef32(point,8,best[1]) buffer.writestring(ent,0,best[2]) return 2 end
 local E2=K.new(E) E2.take(hull({{SOFA,-1,-3.6,1.39}}),{{m=SOFA,x=-1,y=-3.6,z=1.39,h=0},{m="0xBED",x=1,y=3,z=2.2,h=.7}}) W.log={} for _=1,90 do now+=.1 E2.tick(now,false) end
 local s=E2.shapes["0xBED"] c("bed measured before it is fixed",s~=nil and math.abs(s.top-.58)<.01 and s.head==-1 and math.abs(s.y1-B0+1)<.21 and math.abs(s.y2-B0-1)<.21 and math.abs(s.x2-s.x1-1.8)<.15) c("third way found: solid",E2.learnt==3 and (function() for _,e in W.ents do if e.m=="0xBED" then return e.firm and e.att and e.froze==false end end end)())
 E2.make("0xBED",-1,4,2.2,0,now) W.log={} for _=1,30 do now+=.1 E2.tick(now,true) end c("next one at once the right way",#W.log==0 and (function() local n=0 for _,e in W.ents do if e.m=="0xBED" and e.firm then n+=1 end end return n==2 end)())
 good=false local E3=K.new(E) E3.take(hull({{SOFA,-1,-3.6,1.39}}),{{m=SOFA,x=-1,y=-3.6,z=1.39,h=0},{m="0xBED",x=1,y=3,z=2.2,h=.7}}) for _=1,120 do now+=.1 E3.tick(now,false) end c("no way works: stops trying, furniture still there",E3.unsolid==true and (function() for _,e in W.ents do if e.m=="0xBED" then return e.att and e.vis end end end)())
 do good=true local E4,cover,real=K.new(E),false,N.GET_SHAPE_TEST_RESULT N.GET_SHAPE_TEST_RESULT=function(a,hit,point,b,ent) local r=real(a,hit,point,b,ent) if cover and buffer.readi32(hit,0)==1 then buffer.writef32(point,8,buffer.readf32(point,8)+.2) buffer.writestring(ent,0,string.rep("z",16)) end return r end
  E4.take(hull({{SOFA,-1,-3.6,1.39}}),{{m=SOFA,x=-1,y=-3.6,z=1.39,h=0},{m="0xBED",x=1,y=3,z=2.2,h=.7}}) W.log={} for _=1,400 do now+=.1 if E4.shapes["0xBED"] then cover=true end E4.tick(now,false) end
  local s=table.concat(W.log,"|") c("somebody on it: not judged, not refitted",string.find(s,"cannot tell, covered",1,true)~=nil and string.find(W.log[#W.log],"cannot tell",1,true)~=nil and E4.learnt==nil)
  cover=false for _=1,300 do now+=.1 E4.tick(now,false) end c("free again: judged after all",E4.learnt~=nil) N.GET_SHAPE_TEST_RESULT=real
  do -- a cushion of three centimetres on it: the piece below is found, no other ways tried
   local E5,real5=K.new(E),N.GET_SHAPE_TEST_RESULT local thin=false N.GET_SHAPE_TEST_RESULT=function(a,hit,point,b,ent) local z=ray[3] local r=real(a,hit,point,b,ent) if thin and buffer.readi32(hit,0)==1 and buffer.readf32(point,8)+.03<=z then buffer.writef32(point,8,buffer.readf32(point,8)+.03) buffer.writestring(ent,0,string.rep("z",16)) end return r end
   E5.take(hull({{SOFA,-1,-3.6,1.39}}),{{m=SOFA,x=-1,y=-3.6,z=1.39,h=0},{m="0xBED",x=1,y=3,z=2.2,h=.7}}) W.log={} for _=1,400 do now+=.1 if E5.shapes["0xBED"] then thin=true end E5.tick(now,false) end
   c("cushion on it: found solid below",E5.learnt~=nil and not E5.unsolid) N.GET_SHAPE_TEST_RESULT=real5 end
 end
 N.ATTACH_ENTITY_TO_ENTITY,N.DETACH_ENTITY,N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE,N.GET_SHAPE_TEST_RESULT=att,det,st,gt end
-- Losse kussens, en het fornuis.
do
 local L=require("../scripts/lib/jacht_los_kern") local CUSHION,HOB="0x500BCC19E5D5DD0A","0xHOB"
 local oldRay,oldResult,oldAttach=N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE,N.GET_SHAPE_TEST_RESULT,N.ATTACH_ENTITY_TO_ENTITY local shot
 -- A sofa is .5 high and 2 by 2; the deck is at 1.39.
 N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function(x,y,a,_,_,b,_,skip) shot={x=x,y=y,a=a,b=b,skip=skip} return 1 end
 N.GET_SHAPE_TEST_RESULT=function(_,hit,point,_,entity) local z,o=1.39,W.hull if shot.quay then return 0 end
  for h,e in W.ents do if e.m==SOFA and e.col and h~=shot.skip and math.abs(e.x-shot.x)<1 and math.abs(e.y-shot.y)<1 and e.z+.5<=shot.a and e.z+.5>z then z,o=e.z+.5,h end end
  if math.abs(shot.x)>3 or z<shot.b or z>shot.a then return 2 end buffer.writei32(hit,0,1) buffer.writef32(point,8,z) buffer.writestring(entity,0,o) return 2 end
 N.IS_ENTITY_ATTACHED=function(o) return W.ents[o].att end N.GET_ENTITY_ROTATION=function() return 0,0,0 end
 local saveL local function fresh(list,plan,id) W.hull=hull(list) D=K.new(E) local Z=L.new({N=E.N,valid=E.valid,log=E.log,D=D,levels=K.levels,load=function() return saveL end,save=function(t) saveL=t end}) D.take(W.hull,plan,id) Z.take(W.hull,"dibnah") return Z end
 local function go(Z,s) for _=1,s*10 do now+=.1 Z.tick(now) D.tick(now) end end
 local function loose(m,x,y,z) local h=ent({m=m,x=x,y=y,z=z,h=0}) W.ents[h].att=false return W.ents[h],h end
 local Z=fresh({{SOFA,-1,-3.6,1.39}},nil,"dibnah") local k=loose(CUSHION,-1.2,-3.5,1.97) local q=loose(CUSHION,3.1,-3,1.97) go(Z,6)
 c("cushion on the sofa: fixed where it lies",k.att and math.abs(k.x+1.2)<.01 and math.abs(k.z-1.97)<.01) c("cushion beside the yacht: not ours",not q.att) c("not taken for furniture",#D.items==1)
 local sofa=D.items[1] D.put(sofa,0,-3.6,1.39,0) go(Z,1) c("sofa moved: cushion goes along",math.abs(k.x+.2)<.01)
 -- Another hull, your interior without that sofa: the cushion lies on the floor.
 Z=fresh({{SOFA,-1,-3.6,1.39}},{{m=SOFA,x=1,y=-6,z=1.39,h=0}},"dibnah") k=loose(CUSHION,.2,-3.5,1.45) go(Z,8) c("cushion on the floor: back on the sofa",k.att and k.vis and k.z>1.9 and math.abs(k.x-1)<1 and math.abs(k.y+6)<1)
 Z=fresh({{TABLE,1,1,1.39}},{{m=TABLE,x=1,y=1,z=1.39,h=0}},"dibnah") k=loose(CUSHION,.2,-3.5,1.45) go(Z,12) c("no seat anywhere: put away, not on the floor",not k.vis)
 Z.stop() c("script stops: visible again",k.vis)
 Z=fresh({{SOFA,-1,-3.6,1.39}},{{m=TABLE,x=1,y=5,z=1.39,h=0}},"dibnah") k=loose(CUSHION,-1.2,-3.5,1.97) go(Z,12) c("sofa put out of sight: cushion does not float",k.vis==false or k.z>1.9 and false)
 do local probes=0 local old=N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE local X=K.new(E) W.speed=5 X.take(W.hull,{{m="0xF1",x=0,y=3,z=1.39,h=0}}) X.shapes["0xF1"]={at={0,0,.5},top=.5,n=9}
  for _=1,60 do now+=.1 X.tick(now) end N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=function(...) probes+=1 return old(...) end for _=1,60 do now+=.1 X.tick(now) end local under=probes W.speed=0 for _=1,60 do now+=.1 X.tick(now) end
  c("under way: furniture not judged, lying still it is",under==0 and probes>0) N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE=old X.reset() end
 local n0=0 for _ in Z.items do n0+=1 end local Z2=L.new({N=E.N,valid=E.valid,log=E.log,D=D,levels=K.levels,load=function() return saveL end,save=function(t) saveL=t end}) D.loose={} Z2.take(W.hull,"dibnah") c("reload: known again",n0==1 and next(Z2.items)~=nil)
 do local P={{m=SOFA,x=-1,y=-3.6,z=1.39,h=0}} Z=fresh({{SOFA,-1,-3.6,1.39}},P,"dibnah") k=loose(CUSHION,-1.2,-3.5,1.97) for _=1,20 do now+=.1 Z.tick(now) end D.take(W.hull,P,"dibnah") Z.take(W.hull,"dibnah") go(Z,8) end c("yacht announced twice: cushion stays, not taken for furniture",k.vis and k.att)
 Z=fresh({{HOB,.6,.9,2.69},{VASE,1,1,1.5}},{{m=TABLE,x=1,y=5,z=1.39,h=0}},"dibnah") go(Z,6) c("hob stays in the counter",#see(HOB)==1 and #see(VASE)==0)
  do local SINK="0xB709221DAC1B9B2C" Z=fresh({{SINK,-1.28,2.39,2.69},{SINK,1.5,-3,1.39}},{{m=TABLE,x=1,y=5,z=1.39,h=0}},"dibnah") for _,e in W.ents do if e.m==SINK then e.vis=false end end go(Z,6)
  c("sink an older version hid: back in the front counter, one elsewhere is left alone",#see(SINK)==1) end
 local b,h=loose("0xB0",.5,-8,1.45) for _=1,30 do b.x+=.1 if b.x>2 then b.x=.5 end now+=.1 Z.tick(now) end c("something on the move: left alone",not b.att)
 N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE,N.GET_SHAPE_TEST_RESULT=oldRay,oldResult
end
print(ok.." of "..all.." OK") if ok<all then for _,l in W.log do print(l) end end
