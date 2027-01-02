"""The CB69 repairs herself, in a small fake game. Usage: python reparatie.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T=tempfile.mkdtemp()
src=open(os.path.join(root,'scripts','lib','yl_repair.luau'),encoding='utf8').read()
MOCK='''
local W={health=1000,engine=1,body=1,sinks=false,fixed=0,fuel=.4,live=true,noread=false}
local C={["ENTITY::GET_ENTITY_HEALTH"]=function() if W.noread then error("no") end return W.health end,["VEHICLE::GET_VEHICLE_ENGINE_HEALTH"]=function() return W.engine end,
    ["VEHICLE::GET_VEHICLE_BODY_HEALTH"]=function() return W.body end,["VEHICLE::_IS_BOAT_SINKING"]=function() return W.sinks end,
    ["VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL"]=function(_,a,b) buffer.writef32(a,0,100) buffer.writef32(b,0,W.fuel*100) end,
    ["VEHICLE::_SET_PETROL_LEVEL_FRACTION"]=function(_,f) W.fuel=f end,
    ["VEHICLE::SET_VEHICLE_FIXED"]=function() W.fixed+=1 if not W.stays then W.health,W.engine,W.body,W.sinks=1000,1,1,false end W.fuel=1 end}
local vise={mm3_64=function(s) return s end,log=function() end,native={call=function(n,_,...) return C[n](...) end}}
local function require() return {live=function() return W.live end,speed=function() return 0 end} end
local R=(function()
'''
TEST='''
end)()
local fails,now=0,0
local function c(n,ok) if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..n) end
local function run(s,id) for _=1,s*20 do now+=.05 R.tick("s",id or "calder",now) end end
run(5) c("whole: nothing",W.fixed==0)
W.health=737 run(2) c("damaged: repaired once",W.fixed==1 and W.health==1000) c("the fuel stays as it was",math.abs(W.fuel-.4)<.001)
run(6) W.sinks=true run(2) c("sinking: repaired",W.fixed==2 and not W.sinks)
run(6) W.health,W.stays=500,true run(10) c("no more than once in five seconds",W.fixed>=3 and W.fixed<=5)
W.stays=false run(6) local n=W.fixed W.health=500 run(6,"dibnah") c("not the others",W.fixed==n)
W.live=false run(3) c("not a wreck",W.fixed==n) W.live,W.health,W.noread=true,1000,true run(3) c("not known: nothing",W.fixed==n)
R.tick(nil,"calder",now+9) c("no yacht: nothing",W.fixed==n)
if fails>0 then error("failed") end
'''
f=os.path.join(T,'t.luau'); open(f,'w',encoding='utf8').write(MOCK+src+TEST)
r=subprocess.run([sys.argv[1],f],capture_output=True,text=True); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
