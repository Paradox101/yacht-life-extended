"""The fire table, in a small fake game. Usage: python vuur.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T=tempfile.mkdtemp()
src=open(os.path.join(root,'scripts','lib','yl_fire.luau'),encoding='utf8').read()
MOCK='''
local W={things={},me={.3,-5.5,1.33},hd=math.pi,ids={},n=0,light=0,loaded=false}
local table1={at={.3,-6.65,.33},model="prop_am_firepit_03a",live=true}
local chair={at={.3,-6,.33},model="chair",live=true}
local ship={live=true,health=1000}
local C={["ENTITY::GET_ENTITY_HEALTH"]=function(o) return o.health or 1000 end,["ENTITY::DOES_ENTITY_EXIST"]=function(o) return o.live end,["ENTITY::GET_ENTITY_MODEL"]=function(o) return o.model end,
    ["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"]=function(_,x,y,z) return x,y,z end,
    ["STREAMING::REQUEST_NAMED_PTFX_ASSET"]=function() end,["STREAMING::HAS_NAMED_PTFX_ASSET_LOADED"]=function() return W.loaded end,
    ["GRAPHICS::USE_PARTICLE_FX_ASSET"]=function() end,["GRAPHICS::STOP_PARTICLE_FX_LOOPED"]=function(i) W.ids[i]=nil end,
    ["GRAPHICS::DOES_PARTICLE_FX_LOOPED_EXIST"]=function(i) return W.ids[i]==true end,["GRAPHICS::DRAW_LIGHT_WITH_RANGE"]=function() W.light+=1 end,
    ["GRAPHICS::_START_PTFX_LOOPED_ON_ENTITY"]=function() if W.none then return 0 end W.n+=1 W.ids[W.n]=true return W.n end}
local F={offset=function(_,x,y,z) return x,y,z end,at=function(o) if o=="me" then return unpack(W.me) end return unpack(o.at) end,
    heading=function(o) return if o=="me" then W.hd else 0 end,distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end,things=function() return W.things end}
local vise={log=function() end,mm3_64=function(s) return s end,joaat=function(s) return #s end,native={handle_valid=function(o) return o~=nil end,call=function(n,_,...) return C[n](...) end}}
local function require() return F end
local X=(function()
'''
TEST='''
end)()
local fails,now=0,0
local function c(name,ok) if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..name) end
local function near() now+=1 return X.near(ship,"me",now) end
local function run(s) for _=1,s*10 do now+=.1 X.tick(ship,now) end end
local function burning() local n=0 for _ in W.ids do n+=1 end return n end
W.things={chair} c("no table: no button",near()==nil)
W.things={chair,table1} c("at the table: light it",near()=="light")
W.hd=0 c("not with your back to it",near()==nil) W.hd=math.pi
W.me={.3,-4.5,1.33} c("not from afar",near()==nil) W.me={.3,-5.5,3.8} c("not from the deck above",near()==nil) W.me={.3,-5.5,1.33}
near() X.light(now) run(2) c("waits for the effects",burning()==0 and W.light==0)
W.loaded=true run(2) c("burns, with light",burning()==1 and W.light>5) c("now: put it out",near()=="douse")
W.ids={} run(2) c("dropped by the game: lit again",burning()==1)
X.light(now) run(2) c("twice: still one fire",burning()==1)
X.douse() local l=W.light run(2) c("out: no flames, no light",burning()==0 and W.light==l and near()=="light")
near() X.light(now) run(2) X.tick({live=true},now) c("another yacht: out",burning()==0)
near() X.light(now) run(2) table1.live=false run(1) c("table gone: out",burning()==0) table1.live=true
W.none=true near() X.light(now) run(9) W.none=false run(3) c("no flames to be had: gives up",burning()==0 and near()=="light")
near() X.light(now) run(3) ship.health=986 run(2) c("the yacht loses health: out",burning()==0 and near()=="light")
near() X.light(now) run(3) c("can be lit again",burning()==1) ship.health=1000 run(2) c("repaired: burns on",burning()==1) X.douse()
W.things=nil c("game cannot look: no error",pcall(near))
if fails>0 then error(fails.." failed") end
'''
f=os.path.join(T,'t.luau'); open(f,'w',encoding='utf8').write(MOCK+src+TEST)
r=subprocess.run([sys.argv[1],f],capture_output=True,text=True); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
