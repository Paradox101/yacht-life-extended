"""Parties on the yacht, in a fake game (party_game.luau). Usage: python feest.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
H=os.path.dirname(os.path.abspath(__file__)); L=os.path.join(H,'..','scripts','lib'); T=tempfile.mkdtemp()
rd=lambda p: open(p,encoding='utf8').read()
party=rd(os.path.join(L,'yl_party.luau')).replace('require("yl_fleet")','(function()\n'+rd(os.path.join(L,'yl_fleet.luau'))+'\nend)()').replace('require("yl_seats").another()','stub_seats()')
TEST='''
local clock,said=0,nil
local function tick(s,each) for _=1,s*30 do clock+=1/30 W.frames+=1 said=P.tick(ME,clock) or said if each then each() end end end
local function begin(kind,o,s,each) world(o) load_script() clock,said=0,nil local m=P.start(kind,SHIP,ME,clock) tick(s or 100,each) return m end
local function models() local t={} for _,p in W.peds do t[p.model]=(t[p.model] or 0)+1 end return t end
local function all(word) for m in models() do local ok=false for _,w in string.split(word," ") do if string.find(m,w,1,true) then ok=true end end if not ok then return false end end return count()>0 end
check("says they are coming",begin("swim",{})=="Your guests are on their way.") check("thirty guests, seven sit",count()==30 and has("30 guests, 7 of them sit") and said=="The party is on!" and P.on()=="swim")
check("no errors, all on places of the game",not has("error") and not has("old way")) check("all in swimwear",all("_swim_"))
do local on={} for _,p in W.peds do local z=math.round((p.z-.95)*100) on[z]=(on[z] or 0)+1 end check("over three decks",(on[139] or 0)>=2 and (on[223] or 0)>=2 and (on[380] or 0)>=2) end
check("same again: nothing",P.start("swim",SHIP,ME,clock)==nil and count()==30)
local m=P.start("luxury",SHIP,ME,clock) check("other dress code: the old guests go",m=="Your guests are on their way." and P.on()=="luxury" and count()==0) tick(45) check("new ones at once, without searching again",count()==30 and all("elegant formal refined high_00") and not has("error"))
P.start("wild",SHIP,ME,clock) tick(45) check("wild: club outfits",count()==30 and all("nightlife") and not has("error"))
check("ended from the phone",P.stop()==true and P.on()==nil and P.stop()==false) tick(4) check("all gone",count()==0 and has("everybody is gone"))
begin("luxury",{}) W.px=90 tick(10) check("a moment away is fine",P.on()~=nil) tick(15) check("away: over",P.on()==nil and said=="The party is over.") tick(3) check("and gone",count()==0)
begin("swim",{}) W.mission=true tick(3) check("a mission ends it",count()==0) check("not during a mission",P.start("swim",SHIP,ME,clock)=="Not during a mission." and P.on()==nil)
begin("swim",{}) P.clear() check("mod gone: guests gone",count()==0)
begin("swim",{},20) P.stop() tick(5) check("ended while they arrive",count()==0 and next(W.req)==nil)
begin("swim",{nodeck=true},40) check("no deck",P.on()==nil and said=="There is no room for a party here.")
begin("swim",{nocreate=true},80) check("no guests",P.on()==nil and said=="No guests available.")
begin("swim",{never=true},100) check("a guest who never comes: no endless waiting",P.on()==nil and count()==0)
begin("swim",{nopoint=true}) check("no places of the game: the old way",count()==30 and has("old way") and not has("error"))
begin("swim",{}) for _,p in W.peds do p.dead=true break end tick(60) check("a dead guest: the rest goes on",not has("error") and count()<30 and P.on()~=nil)
begin("swim",{},900) check("now and then two change places",has("gets up to dance") and has("sits down") and count()==30)
begin("swim",{looking=true},200) check("not while you look",not has("gets up") and not has("sits down"))
begin("luxury",{hull="calder"}) check("CB69",count()>5 and not has("error"))
begin("luxury",{hull="yakuruna"}) check("Yakuruna, with its seats known beforehand",has("luxury on the Yakuruna") and count()>0 and not has("error")) if count()==0 then for _,l in logs do print("  "..l) end end
begin("swim",{}) W.kickall=true tick(20) W.kickall=false check("all seats lost: goes on",count()>=20 and P.on()~=nil and not has("error"))
begin("swim",{}) W.kick=true tick(5) check("one seat lost: another",has("lost the seat") and count()==30)
do local u=0 for _,p in W.peds do if p.unseen then u+=1 end end check("who sits is seen",u==0) end
do local hit=false for i=-20,0 do if P.taken(1.9,i*.5,1.39) then hit=true end end check("their seats are taken",hit and not P.taken(1.9,-6,4)) end
begin("swim",{sofa=true},60) check("your own furniture stays free",not has("built-in seat at 1.90 -8") and has("built-in seat at 1.90 -6"))
begin("swim",{stair=true},60) do local near=false for _,p in W.peds do if math.abs(p.z-.95-1.39)<.05 and p.x-X0<.3 and p.y-Y0<-5.5 then near=true end end check("stairs stay free",not near and not has(", 0 kept free")) end
print(string.format("%d of %d",good,total)) if good<total then error("failed") end
'''
g=rd(os.path.join(H,'party_game.luau')).replace('--PARTY--',party); f=os.path.join(T,'t.luau'); open(f,'w',encoding='utf8').write(g+TEST)
r=subprocess.run([sys.argv[1],f],capture_output=True,text=True,encoding='utf8'); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
