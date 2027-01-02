# The phone menu and the three yachts. python tests/menu.py path/to/luau
import os,re,shutil,subprocess,sys,tempfile
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','lib'); T=tempfile.mkdtemp()
for f in ('yl_menu','yl_places','yl_home','yl_interior','yl_screen','yl_art','yl_lang','yl_words','yl_letters'):
    s=open(os.path.join(B,f+'.luau'),encoding='utf-8').read()
    s=re.sub(r'require\("(\w+)"\)',r'require("./\1")',s)
    open(os.path.join(T,f+'.luau'),'w',encoding='utf-8').write('local vise=require("./vise")\n'+s)
open(os.path.join(T,'vise.luau'),'w').write('local W=require("./w") return {mm3_64=function(s) return s end,joaat=function(s) return s end,log=function() end,storage={get=function() end,set=function() end},native={handle_valid=function() return true end,call=function(n,_,h,a,b,c) if string.find(n,"GIVEN_WORLD",1,true) then return W.x,W.y,W.z end return 0,0,0 end}}')
open(os.path.join(T,'w.luau'),'w').write('return {x=0,y=0,z=0}')
open(os.path.join(T,'yl_fleet.luau'),'w').write('return {at=function() return 0,0,0 end,distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end}')
open(os.path.join(T,'t.luau'),'w').write('''local M,H,I,W=require("./yl_menu"),require("./yl_home"),require("./yl_interior"),require("./w") local bad,n=0,0
local function c(name,ok) n+=1 print((if ok then "OK   " else "FAIL ")..name) if not ok then bad+=1 end end
local st={active="dibnah",home=true,boats={dibnah={id="dibnah"}}}
local CAPTAIN={{"Stop here","Sailing","","captain_stop"},{"Speed","Cruise","","captain_speed"},{"Dismiss captain","","","captain"},{"Captain on board","Always","","captain_stay"},{"Another captain",">","","captain_new"}}
local function fresh() local v=M.open(st) v.anchor,v.decor,v.captain,v.extra,v.stations,v.places="up",true,CAPTAIN,{{"Music","Off","","extra_music"},{"Mood lights","Evening","","extra_lights"}},{{"Off","","","extra_play",0},{"Radio","On","","extra_play",1}},{{x=1,y=1,n=2}} v.swims={{name="Ocean Beach",far=900},{name="Key Lento",far=4100}} return v end
local v=fresh()
local function rows() v.rows=M.rows(v,st) v.focus=math.min(v.focus,#v.rows) return v.rows end
local function has(name) for i,r in rows() do if r[1]==name then return i end end return nil end
local function press(k) rows() return M.step(v,k,st) end
local function go(name) local i=has(name) if not i then return "?" end v.focus=i return M.step(v,"A",st) end
c("opens on the trip",v.page=="trip" and has("Stop here")==1 and has("Drop anchor")~=nil)
c("captain himself and selling are not there",not has("Another captain") and not has("Captain on board") and not has("Sell yacht"))
press("DPAD_RIGHT") c("right: places",v.page=="places" and has("Sunset spot")==1) press("DPAD_RIGHT") c("aboard",v.page=="aboard" and go("Edit interior")=="decor") press("DPAD_RIGHT")
c("the yacht",v.page=="yacht" and go("Another captain")=="captain_new" and go("Captain on board")=="captain_stay") press("DPAD_RIGHT") c("round again",v.page=="trip") press("DPAD_LEFT") c("left: other way",v.page=="yacht")
go("Sell yacht") rows() c("selling asks first",v.page=="sell" and v.focus==1 and v.top==false and v.tab=="yacht") c("for 80% of the price",string.gsub(rows()[2][2],"%D","")=="340000")
c("cancel: nothing happens, same row",press("A")==nil and v.page=="yacht" and rows()[v.focus][1]=="Sell yacht") go("Sell yacht") c("sold",go("Sell yacht")=="sell") press("DPAD_LEFT") c("left goes back below a tab",v.page=="yacht")
go("Other yachts") c("three yachts",v.page=="shop" and #rows()==3 and rows()[3][1]=="Yakuruna" and rows()[3][2]=="$360,000") c("one at a time",go("Yakuruna")==nil and v.page=="shop" and v.notice~=nil) press("DPAD_DOWN") c("message goes when you move on",v.notice==nil)
press("B") c("back to the yacht",v.page=="yacht") c("B on a tab closes",press("B")=="close")
v=fresh() M.page(v,"aboard") go("Music") c("music: on the one that plays",v.page=="music" and v.focus==2 and go("Off")=="extra_play" and v.pick==0) press("B") c("back lands on the row you came from",v.page=="aboard" and rows()[v.focus][1]=="Music")
M.page(v,"places") go("Sunset spot") rows() c("a place",v.page=="place" and v.title=="Sunset spot" and go("Sail here")=="place_go" and go("Remove")=="place_drop" and v.place==1) v.places={} c("place gone: no empty page",rows()[1][4]=="none" and press("A")==nil) v=fresh() M.page(v,"places")
go("Swim and dive") c("swimming",v.page=="swim" and go("Key Lento")=="captain_swim" and v.pick==2)
v.captain,v.anchor,v.places,v.extra=nil,nil,nil,nil M.home(v,st) for _,q in M.TABS do M.page(v,q[1]) c("yacht away, never empty: "..q[1],#rows()>0) end
v=fresh() v.party=false M.page(v,"aboard") c("party: choose a dress code",go("Throw a party")==nil and v.page=="party" and #rows()==3 and go("Luxury party")=="party_start" and v.pick=="luxury")
v.party="luxury" c("on: switch or end",#rows()==4 and go("Luxury party")==nil and go("Wild & Free")=="party_start" and v.pick=="wild" and go("End the party")=="party_stop") press("B") c("party: back to aboard",v.page=="aboard" and rows()[v.focus][1]=="Throw a party")
v.page,v.party="party",nil c("party, yacht away: no empty page",#rows()>0)
v=fresh() st.boats.dibnah.wreck=true c("lost: only restoring",#rows()==1 and go("Restore yacht")==nil and v.page=="restore" and go("Restore yacht")=="restore") M.home(v,st) for _,q in M.TABS do M.page(v,q[1]) c("lost, never empty: "..q[1],#rows()>0) end st.boats.dibnah.wreck=nil
st={active="",boats={}} v=M.open(st) c("nothing owned: the shop, no tabs",v.page=="shop" and #rows()==3 and v.tabs==nil and press("DPAD_RIGHT")==nil and v.page=="shop") c("back closes",press("B")=="close") go("Yakuruna") rows() c("buying",v.page=="buy" and v.title=="Yakuruna" and go("Buy yacht")=="buy" and v.pick=="yakuruna") press("B") c("back to the list",v.page=="shop")
do local S=require("./yl_screen") local good=true for n=1,14 do for f=1,n do for _,room in {320,520,780} do local a,b=S.window(n,f,room) if a<1 or b>n or f<a or f>b or (f<n and f==b and b-a>1) then good=false end end end end c("the row you are on is always in sight",good) end
for _,id in H.order do local b=H.new(id) local s=H.decode({v=3,active=id,boats={[id]=b},home=true}) c("saved and read back: "..id,s.active==id and s.boats[id].x==b.x and s.home)
  local q=I.layout[id] c("places to stand: "..id,q.floor~=nil and q.cabin~=nil and q.guest~=nil and math.abs(q.cabin[3]-q.floor-1.1)<.25 and math.abs(q.guest[3]-q.floor-1.2)<.15) end
W.x,W.y,W.z=1,-13,1.5 c("Yakuruna: SeaShark at the platform",I.near("s","yakuruna","me")=="ski") W.x=-1 c("Yakuruna: shower",I.near("s","yakuruna","me")=="rinse") W.x,W.y,W.z=0,-7,3.1 c("Yakuruna: nothing on the aft deck",I.near("s","yakuruna","me")==nil)
print(string.format("%d of %d OK",n-bad,n)) if bad>0 then error("failed") end''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=60); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit(r.returncode)
