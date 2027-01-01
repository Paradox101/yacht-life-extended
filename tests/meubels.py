# Zitten op zelf neergezette meubels, en de telefoonmenu's. Gebruik: python meubels.py <luau.exe>
import os,sys,re,subprocess,tempfile,shutil
L=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','lib'); T=tempfile.mkdtemp()
for f in ('yl_seats','jacht_inrichten_catalogus','yl_menu','yl_places','yl_home'):
    s=open(os.path.join(L,f+'.luau'),encoding='utf8').read()
    open(os.path.join(T,f+'.luau'),'w',encoding='utf8').write('local vise=require("./vise")\n'+re.sub(r'require\("(?!\.)','require("./',s))
open(os.path.join(T,'w.luau'),'w').write('return {objs={},log={},boxes={}}')
open(os.path.join(T,'vise.luau'),'w').write('''local W=require("./w") local N={} local set,ray={},nil
function N.CREATE_ITEMSET() return 1 end function N.IS_ITEMSET_VALID() return true end
function N._GET_ENTITIES_NEAR_POINT() set={} for k in W.objs do table.insert(set,k) end end
function N.GET_ITEMSET_SIZE() return #set end function N.GET_INDEXED_ITEM_IN_ITEMSET(i) return i+1 end function N._GET_OBJECT_FROM_INDEXED_ITEM(i) return set[i] end
function N.DOES_ENTITY_EXIST(h) return W.objs[h]~=nil or h=="me" end function N.GET_ENTITY_MODEL(h) return W.objs[h].m end
function N.IS_ENTITY_VISIBLE(h) return not W.objs[h].hidden end function N.IS_ENTITY_ATTACHED_TO_ENTITY() return true end
function N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS(_,x,y,z) return x,y,z end
function N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE(x,y,z) ray={x,y,z} return 1 end
function N.GET_SHAPE_TEST_RESULT(_,hit,point) local top=1.39 for _,b in W.boxes do
  local k,m=math.cos(b.hd),math.sin(b.hd) local dx,dy=ray[1]-b.x,ray[2]-b.y local u,v=dx*k+dy*m,-dx*m+dy*k
  if u>=b[1] and u<=b[2] and v>=b[3] and v<=b[4] and b[5]<=ray[3] then top=math.max(top,b[5]) end end
  buffer.writei32(hit,0,1) buffer.writef32(point,8,top) return 2 end
return {mm3_64=function(s) return s end,joaat=function(s) return #s end,log=function(s) table.insert(W.log,s) end,storage={get=function() end,set=function() end},
 native={handle_valid=function(h) return W.objs[h]~=nil or h=="me" end,call=function(n,_,...) local f=N[string.match(n,"::(.*)")] if f then return f(...) end return nil end}}''')
open(os.path.join(T,'yl_fleet.luau'),'w').write('''local W=require("./w") return {at=function(h) local o=W.objs[h] if o then return o.x,o.y,o.z end return 0,0,2.4 end,heading=function(h) return W.objs[h] and W.objs[h].hd or 0 end,
 speed=function() return 0 end,distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end,offset=function(_,x,y,z) return x,y,z end,driver=function() end}''')
open(os.path.join(T,'t.luau'),'w').write('''local W=require("./w") local S=require("./yl_seats") local G=require("./jacht_inrichten_catalogus") local bad=0
local function c(n,ok) print(if ok then "OK  " else "FAIL",n) if not ok then bad+=1 end end
local function model(name) for _,g in G do for _,q in g[3] do if q[2]==name then return q[1] end end end end
local function look() S.changed() W.log={} local now=0 for _=1,900 do now+=.1 S.refresh("ship",now) S.scout("ship","me",now) end local t={} for _,l in W.log do local x,y=string.match(l,"added seat at (%S+) (%S+),") if x then table.insert(t,{tonumber(x),tonumber(y)}) end end return t end
-- Bank van 1,9 m, voorkant naar -y van het model (zoals de spelmeubels), en een keer andersom.
for _,flip in {0,math.pi} do for _,hd in {0,1.2} do
  W.objs={o={m=model("Sofa"),x=.6,y=-3,z=1.39,hd=hd}} local a=hd+flip
  W.boxes={{-.95,.95,-.45,.45,1.39+.44,x=.6,y=-3,hd=a},{-.95,.95,.25,.45,1.39+.85,x=.6,y=-3,hd=a}}
  local t=look() local fits=#t>=2 for _,q in t do if math.sqrt((q[1]-.6)^2+(q[2]+3)^2)>.95 then fits=false end end
  c(string.format("sofa turned %.1f, front %s: %d places",hd,if flip==0 then "usual" else "other way",#t),fits) end end
W.objs={o={m=model("Armchair"),x=.6,y=-3,z=1.39,hd=0}} W.boxes={{-.4,.4,-.4,.4,1.83,x=.6,y=-3,hd=0},{-.4,.4,.2,.4,2.2,x=.6,y=-3,hd=0}} c("armchair: one place",#look()==1)
W.objs.o.hidden=true c("hidden: no place",#look()==0)
W.objs={o={m=model("Double bed"),x=.6,y=-3,z=1.39,hd=0}} W.boxes={} S.changed() W.log={} for i=1,60 do S.refresh("ship",i*.5) end
c("double bed: two places",(function() for _,l in W.log do if string.find(l,"2 seats") then return true end end return false end)()) c("lie down there",(function() local s=S.near("ship","me") return s==nil or s.kind.kind=="lie" end)())
S.mattresses("0xBED,0.61,-1,0.00,-0.90,1.60;") W.objs={o={m=model("Double bed"),x=.6,y=-5,z=1.39,hd=0},a={m=model("Armchair"),x=-1.2,y=-9,z=1.39,hd=0}} W.boxes={{-.4,.4,-.4,.4,1.83,x=-1.2,y=-9,hd=0},{-.4,.4,.2,.4,2.2,x=-1.2,y=-9,hd=0}} look()
do local function beds() local n=0 for _=1,300 do local s=S.random("ship","q","me",5000) if s and s.bed then n+=1 end end return n end
  W.objs.q={x=4,y=9,z=2.4,hd=0} S.crew=function() return false end c("your partner may lie in the bed",beds()>0) S.crew=function(q) return q=="q" end c("the captain never does",beds()==0 and S.random("ship","q","me",5000)~=nil) S.crew=nil end
do local DAY="0x1CA166A6E165C4BF" local function look2() S.changed() for i=1,60 do S.refresh("ship",9000+i*.5) end end
  W.objs={o={m=DAY,x=.5,y=-6.2,z=2.73,hd=0}} W.boxes={} S.mattresses(DAY..",0.35,1,0.00,0.00,2.04;") local function found() for _=1,50 do local s=S.random("ship","q","me",9999) if s and s.m==DAY then return s end end end
  look2() local s=found() c("day bed: somewhere to lie, no bed by itself",s~=nil and not s.bed)
  S.sleeper(DAY) look2() s=found() c("day bed on the CB69: a bed to sleep in, but not for the bed scene",s~=nil and s.bed==true and S.mattress(s)==nil) S.sleeper(nil) end
-- Telefoon
local M=require("./yl_menu") local st={active="dibnah",home=true,boats={dibnah={}}}
local v={page="trip",focus=1,id="dibnah",captain={{"Hire captain","Free","x","captain"}},places={{x=1,y=1,n=2},{x=2,y=2,n=3}},extra={{"Music","Off","x","extra_music"}},stations={{"Off","","x","extra_play",0},{"Flash FM","On","x","extra_play",1}},decor=true}
local function rows() v.rows=M.rows(v,st) return v.rows end local function press(k) rows() return M.step(v,k,st) end
local function to(name) rows() for i,r in v.rows do if r[1]==name then v.focus=i return true end end return false end
c("phone: tour",to("Sightseeing tour") and press("A")=="captain_tour") press("DPAD_RIGHT") c("phone: places",v.page=="places" and #rows()==4)
v.home={far=1500} v.swims={{name="Ocean Beach",far=400,x=1,y=1},{name="Key Lento",far=6000,x=2,y=2}}
c("phone: swim spot",to("Swim and dive") and press("A")==nil and v.page=="swim" and to("Key Lento") and press("A")=="captain_swim" and v.pick==2) press("B") c("phone: back from swimming",v.page=="places" and to("Move home here") and press("A")=="place_home")
c("phone: a place",to("Party spot") and press("A")==nil and v.page=="place" and v.place==2) c("phone: sail here",to("Sail here") and press("A")=="place_go") press("B") c("phone: back to places",v.page=="places") c("phone: save place",to("Save this place") and press("A")=="place_add") rows() press("DPAD_LEFT") c("phone: back to the trip",v.page=="trip") c("phone: take us home",to("Take us home") and press("A")=="captain_home")
rows() M.page(v,"aboard") c("phone: music",to("Music") and press("A")==nil and v.page=="music" and #rows()==2 and v.focus==2 and press("A")=="extra_play" and v.pick==1) press("B") c("phone: music back to aboard",v.page=="aboard") c("phone: editor still there",to("Edit interior") and press("A")=="decor") rows() press("DPAD_RIGHT") c("phone: sell still there",v.page=="yacht" and to("Sell yacht") and press("A")==nil and v.page=="sell")
print(if bad==0 then "alles OK" else "NIET GOED") ''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=60); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit('alles OK' not in r.stdout)
