"""Freshen up at the CB69's basin, in a small fake game. Usage: python opfrissen.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T=tempfile.mkdtemp()
src=open(os.path.join(root,'scripts','lib','yl_freshen.luau'),encoding='utf8').read()
MOCK='''
local W={me={2.8,-1.1,-.47},hd=math.pi/2,speed=0,man=true,pose=nil,works={[0x9A394245]=true},clean=0,cleared=0}
local C={["ENTITY::DOES_ENTITY_EXIST"]=function(o) return o~="dead" end,["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"]=function(_,x,y,z) return x,y,z end,
    ["PED::IS_PED_MALE"]=function() return W.man end,["PED::IS_PED_USING_SCENARIO_HASH"]=function(_,s) return W.pose==s end,
    ["TASK::TASK_START_SCENARIO_AT_POSITION"]=function(_,s) if W.works[s] then W.pose=s end end,["TASK::CLEAR_PED_TASKS"]=function() W.pose=nil W.cleared+=1 end,
    ["PED::CLEAR_PED_BLOOD_DAMAGE"]=function() W.clean+=1 end,["PED::CLEAR_PED_ENV_DIRT"]=function() end,["PED::CLEAR_PED_WETNESS"]=function() end}
local F={at=function() return unpack(W.me) end,heading=function(o) return if o=="me" then W.hd else 0 end,offset=function(_,x,y,z) return x,y,z end,speed=function() return W.speed end}
local vise={log=function() end,native={handle_valid=function(o) return o~=nil end,call=function(n,_,...) return C[n](...) end}}
local function require() return F end
local X=(function()
'''
TEST='''
end)()
local fails,now=0,0
local function c(name,ok) if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..name) end
local function run(s,leave) for _=1,s*10 do now+=.1 local m=X.tick("s","me",now,leave) if m then return m end end end
c("at the basin",X.near("s","calder","me")) c("not on another yacht",not X.near("s","dibnah","me"))
W.hd=-math.pi/2 c("not with your back to it",not X.near("s","calder","me")) W.hd=math.pi/2
W.me={2.8,.2,-.47} c("not at the door",not X.near("s","calder","me")) W.me={2.8,-1.1,-.47}
X.start("s","me",now) c("busy, no button meanwhile",X.busy() and not X.near("s","calder","me"))
c("keeps the pose a while",run(5)==nil and W.pose==0x9A394245)
c("clean, and out of the pose",run(4)=="Freshened up." and W.clean==1 and W.pose==nil and not X.busy())
X.start("s","me",now) run(1) c("walk away: over at once",run(1,true)=="Freshened up." and W.pose==nil)
W.man=false X.start("s","me",now) c("woman: the other pose when hers does not come",run(4)==nil and W.pose==0x9A394245) run(9)
W.works={} X.start("s","me",now) c("no pose at all: clean all the same",run(6)=="Freshened up.")
W.works={[0x9A394245]=true} W.man=true W.speed=6 local n=W.clean X.start("s","me",now) c("under way: clean without a pose",run(1)=="Freshened up." and W.clean==n+1 and W.pose==nil)
W.speed=0 X.start("s","me",now) run(1) X.tick("t","me",now) c("another yacht: stops",not X.busy() and W.pose==nil)
if fails>0 then error(fails.." failed") end
'''
f=os.path.join(T,'t.luau'); open(f,'w',encoding='utf8').write(MOCK+src+TEST)
r=subprocess.run([sys.argv[1],f],capture_output=True,text=True); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
