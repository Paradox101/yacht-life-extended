# Vervangende partner: blijft aan boord als het spel de geparkeerde partner even kwijt is. Gebruik: python partner.py <luau.exe>
import os,sys,re,subprocess,tempfile,shutil
D=os.path.dirname(os.path.abspath(__file__)); T=tempfile.mkdtemp()
src=open(os.path.join(D,'..','scripts','lib','yl_housemate.luau'),encoding='utf8').read()
open(os.path.join(T,'m.luau'),'w',encoding='utf8').write('local vise=require("./vise")\n'+re.sub(r'require\("(?!\.)','require("./',src))
open(os.path.join(T,'w.luau'),'w').write('return {at={},model={},real="jason",visible=false,frozen=true,together=false,v=0,log={},peds={},deck=0}')
open(os.path.join(T,'vise.luau'),'w').write("""local W=require("./w")
local N={}
function N.PLAYER_PED_ID() return "me" end function N._GET_PARTNER_PED() return W.real end
function N.GET_ENTITY_MODEL(h) return W.model[h] end function N.IS_ENTITY_VISIBLE() return W.visible end function N._IS_ENTITY_FROZEN() return W.frozen end
function N.DOES_ENTITY_BELONG_TO_THIS_SCRIPT() return true end function N.DELETE_PED(b) W.peds.stand=nil W.gone=true end
function N._CREATE_PED(m,x,y,z) W.peds.stand=true W.model.stand=m W.at.stand={x,y,z} W.gone=false return 1 end
return {native={call=function(n,_,...) local f=N[string.match(n,"::(.*)")] if f then return f(...) end return nil end,handle_valid=function(h) return h~=nil end},log=function(s) table.insert(W.log,s) end}""")
S={'yl_fleet':"""{at=function(h) return unpack(W.at[h]) end,speed=function() return W.v end,distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end,
live=function(h,m) return W.model[h]==m and W.peds[h]==true end,matches=function(h,m) return W.model[h]==m end,aboard=function() return true end,heading=function() return 0 end,
offset=function(h,x,y,z) return W.at.ship[1]+x,W.at.ship[2]+y,z end,people=function() local t={} for k in W.peds do t[k]=true end return t end}""",
'yl_interior':'{layout={dibnah={guest={1,-8,2.5,0},floor=1.4}},surface=function() return true end}',
'yl_guest':'{actor=function() return W.real end,together=function() return W.together end,hold=function() end}',
'yl_seats':'{busy=function() return false end,stand=function() end,deck=function() W.deck+=1 end}'}
for f,t in S.items(): open(os.path.join(T,f+'.luau'),'w').write('local W=require("./w")\nreturn '+t)
open(os.path.join(T,'t.luau'),'w').write("""local W=require("./w") local M=require("./m") local now,bad=0,0
W.at={me={0,0,3},ship={0,0,0},jason={0,0,2500}} W.model={me="lucia",jason="J"}
local function run(s) for _=1,s*4 do now+=.25 M.tick("ship","dibnah","me","who",true,now,true) end end
local function c(n,ok) print(if ok then "OK" else "FAIL",n) if not ok then bad+=1 end end
run(3) c("comes aboard",M.get()=="stand" and W.deck==0)
W.v=13 W.real=nil run(60) c("story partner gone while sailing: stays aboard",M.get()=="stand") W.real="jason"
W.visible=true W.frozen=false W.at.jason={3000,0,5} run(60) c("real partner far away ashore: stays aboard",M.get()=="stand")
W.at.jason={20,0,3} run(6) c("real partner close by: stand-in leaves",M.get()==nil and W.gone)
W.at.jason={0,0,2500} W.visible=false W.frozen=true run(12) c("comes aboard under way, fixed at once",M.get()=="stand" and W.deck==1)
W.peds.stand=nil run(12) c("lost: comes back",M.get()=="stand")
W.together=true run(1) c("meets the real partner: leaves at once",M.get()==nil) W.together=false run(12)
W.model.me="J" run(1) c("you switch to this character: leaves at once",M.get()==nil) W.model.me="lucia" run(12)
W.at.me={200,0,3} run(13) c("you leave the yacht: leaves",M.get()==nil)
W.at.me={0,0,3} W.peds={} for _=1,60 do now+=.25 M.tick("ship","dibnah","me","who",true,now,true) if W.peds.stand then break end end
c("asked for, not here yet",W.peds.stand==true and M.get()==nil) W.peds.stand=nil M.clear() W.peds.stand=true W.gone=false
for _=1,8 do now+=.25 M.tick(nil,nil,"me","who",true,now,true) end c("yacht gone meanwhile: nobody left behind",W.gone and W.peds.stand==nil and M.get()==nil)
print(if bad==0 then "alles OK" else "NIET GOED") """)
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=30); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit('FAIL' in r.stdout or r.returncode)
