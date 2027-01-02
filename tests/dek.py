"""Standing on deck: the right floor, and the old way when the game's own place does not hold. Usage: python dek.py <path to luau.exe>"""
import os,re,shutil,subprocess,sys,tempfile
H=os.path.dirname(os.path.abspath(__file__)); T=tempfile.mkdtemp()
src=open(sys.argv[2] if len(sys.argv)>2 else os.path.join(H,'..','scripts','lib','yl_seats.luau'),encoding='utf8').read()
def put(n,t): open(os.path.join(T,n+'.luau'),'w',encoding='utf8').write(t)
put('yl_seats','local vise=require("./vise")\n'+re.sub(r'require\("(?!\.)','require("./',src))
shutil.copy(os.path.join(H,'..','scripts','lib','jacht_inrichten_catalogus.luau'),T)
put('w','return {log={},now=0}')
put('yl_fleet','''local W=require("./w") local F={}
function F.at(h) return W[h].x,W[h].y,W[h].z end function F.heading(h) return W[h].hd or 0 end function F.speed() return W.v or 0 end
function F.distance(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end function F.offset(_,x,y,z) return x,y,z end
function F.move(h,x,y,z) W[h].x,W[h].y,W[h].z=x,y,z W[h].tied=false end function F.driver() return string.rep("\\0",16) end function F.anchor() return true end
return F''')
put('vise','''local W=require("./w") local N={} local ray
function N.GET_GAME_TIMER() return W.now*1000 end function N.DOES_ENTITY_EXIST(h) return W[h]~=nil end function N.IS_ENTITY_DEAD() return false end
function N.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS(_,x,y,z) return x,y,z end
function N.IS_PED_RAGDOLL() return false end function N.IS_ENTITY_A_PED() return false end
function N.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE(x,y,z,_,_,c) ray={z,c} return 1 end
function N.GET_SHAPE_TEST_RESULT(_,hit,point) buffer.writei32(hit,0,0) for _,g in {3.8,1.39} do if g<=ray[1] and g>=ray[2] then buffer.writei32(hit,0,1) buffer.writef32(point,8,g) break end end return 2 end
function N.IS_PED_USING_SCENARIO_HASH(p,k) return W[p].pose==k end function N.IS_PED_USING_ANY_SCENARIO(p) return W[p].pose~=nil end function N.IS_PED_ACTIVE_IN_SCENARIO(p) return W[p].pose~=nil end
function N.CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY(_,_,k,x,y,z) return {k=k,x=x,y=y,z=z} end function N.DOES_SCENARIO_POINT_EXIST(o) return type(o)=="table" end
function N._SCENARIO_POINT_GET_COORDS(o) return o.x,o.y,o.z end
function N.TASK_USE_SCENARIO_POINT(p,o) W.points+=1 W[p].pose,W[p].point=o.k,true W[p].x,W[p].y,W[p].z=o.x,o.y,o.z end
function N.TASK_START_SCENARIO_AT_POSITION(p,k,x,y,z) W.old+=1 W[p].pose,W[p].point=k,false W[p].x,W[p].y,W[p].z=x,y,z end
function N.GET_ENTITY_BONE_INDEX_BY_NAME() return -1 end function N._IS_ENTITY_FROZEN() return false end
return {native={call=function(n,_,...) local f=N[string.match(n,"::(.*)")] if f then return f(...) end return nil end,handle_valid=function(h) return h~=nil and h~=string.rep("\\0",16) end},
log=function(s) table.insert(W.log,s) end,joaat=function() return 1 end,mm3_64=function(s) return s end,storage={get=function() return nil end,set=function() end},anim={}}''')
put('t','''local W=require("./w") local S=require("./yl_seats") local bad=0
local function c(n,ok) print((if ok then "OK   " else "FAIL ")..n) if not ok then bad+=1 end end
local POSES={1,2,3}
local function fresh(z) W.points,W.old,W.log=0,0,{} W.ship={x=0,y=0,z=0} W.cap={x=1.1,y=-2.2,z=z} S.renew() end
local function run(s,each) for _=1,s*30 do W.now+=1/30 if each then each(W.cap) end S.frame(W.now) if S.busy("cap") then S.step("cap","ship",W.now) end end end
fresh(2.69) S.deck("ship","cap",POSES,W.now) c("halfway up from a seat: feet on the deck, not .35 above it",math.abs(W.cap.z-2.34)<.1) S.stand("cap")
fresh(2.34) S.deck("ship","cap",POSES,W.now) run(5) c("stands on the game's own place",W.points==1 and W.old==0 and S.busy("cap")) S.stand("cap")
fresh(2.34) S.deck("ship","cap",POSES,W.now) run(25,function(q) if q.point then q.y-=1/30 end end)
c("walks off it: the old way, the same spot",W.old>=1 and W.points<=2 and S.busy("cap") and math.abs(W.cap.y+2.2)<.3) S.stand("cap")
fresh(2.34) S.deck("ship","cap",POSES,W.now) local on=0 run(30,function(q) if q.point and q.pose then on+=1 if on>60 then on,q.pose=0,nil end end end)
c("the pose ends again and again: the old way",W.old>=1 and W.points<=3 and S.busy("cap") and W.cap.pose~=nil)
if bad>0 then error("failed") end''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=60); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
