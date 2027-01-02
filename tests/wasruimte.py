"""The door of the CB69's washroom, in a small fake game. Usage: python wasruimte.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T=tempfile.mkdtemp()
src=open(os.path.join(root,'scripts','lib','yl_washroom.luau'),encoding='utf8').read()
MOCK='''
local W={things={},looks=0,me={0,0}}
local C={["ENTITY::DOES_ENTITY_EXIST"]=function(o) return o.live end,["ENTITY::IS_ENTITY_VISIBLE"]=function(o) return o.seen end,
    ["ENTITY::GET_ENTITY_MODEL"]=function(o) return o.model end,["ENTITY::SET_ENTITY_VISIBLE"]=function(o,on) o.seen=on end,
    ["VISE::_CREATE_OBJECT_TRACKED"]=function() W.made=(W.made or 0)+1 return 7 end,["VISE::_CREATE_RELEASE"]=function() end,
    ["VISE::_CREATE_RESULT"]=function() if W.slow then return 1 end if W.fail then return 3 end W.block={live=true,seen=true} return 2,W.block end,
    ["ENTITY::ATTACH_ENTITY_TO_ENTITY"]=function(o,h) o.on=h end,["ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED"]=function(o,a) o.hard=a end,
    ["ENTITY::DETACH_ENTITY"]=function() end,["OBJECT::DELETE_OBJECT"]=function(b) b.live=false end,
    ["ENTITY::SET_ENTITY_COLLISION"]=function(o,a) o.solid=a end}
local F={offset=function(_,x,y,z) return x,y,z end,at=function() return W.me[1],W.me[2],0 end,
    distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end,things=function() W.looks+=1 return W.things end}
local string={format=function(_,v) return v end}
local vise={log=function() end,native={handle_valid=function(o) return o~=nil end,call=function(n,_,...) return C[n](...) end}}
local buffer={fromstring=function(o) return o end}
local function require() return F end
local R=(function()
'''
TEST='''
end)()
local fails=0
local function c(name,ok) if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..name) end
local function thing(m) return {model=m,seen=true,solid=true,live=true} end
local door,wall=thing("B6D94635D9249000"),thing("134FEE6B168E8700")
W.things={wall,door}
R.tick("s","dibnah","me",1) c("other yachts: nothing",W.looks==0 and door.seen)
R.tick(nil,"calder","me",2) c("no yacht: nothing",W.looks==0)
W.me={90,0} R.tick("s","calder","me",3) c("far away: nothing",W.looks==0 and door.seen)
W.me={2.8,.7} W.slow=true R.tick("s","calder","me",5) R.tick("s","calder","me",5.3) c("basin not solid yet: door stays shut",door.seen and door.solid)
W.slow=false R.tick("s","calder","me",6) c("basin solid, unseen, on the yacht",W.block.hard and not W.block.seen and W.block.on=="s")
c("door out of the way",not door.seen and not door.solid)
c("the wall stays",wall.seen and wall.solid)
local n=W.looks for i=1,20 do R.tick("s","calder","me",6+i*3) end c("then no more searching",W.looks==n)
door.seen,door.solid=true,true R.tick("s","calder","me",90) c("back after a repair: away again",not door.seen and not door.solid)
door.live=false local new=thing("B6D94635D9249000") W.things={new} R.tick("s","calder","me",95) c("yacht loaded again: the new leaf too",not new.seen)
R.clear() c("mod gone: the door is back",new.seen and new.solid)
c("and the block is gone",not W.block.live)
W.things={new} R.tick("s","calder","me",100) R.tick("s","calder","me",101) local old=W.block R.tick("t","dibnah","me",102) c("another yacht: block gone",not old.live)
R.clear() W.fail,W.made=true,0 for i=1,60 do R.tick("s","calder","me",110+i) end c("block cannot be made: gives up, door shut",W.made==3 and new.seen and new.solid) R.tick("u","calder","me",180) c("another CB69: a new chance",W.made==4)
R.clear() W.fail=false R.tick("s","calder","me",200) R.tick("s","calder","me",201) c("open again",not new.seen)
W.block.live=false W.slow=true R.tick("s","calder","me",205) c("block lost: door shut",new.seen and new.solid) W.slow=false
W.things=nil c("game cannot look: no error",pcall(R.tick,"s","calder","me",120))
if fails>0 then error(fails.." failed") end
'''
f=os.path.join(T,'t.luau'); open(f,'w',encoding='utf8').write(MOCK+src+TEST)
r=subprocess.run([sys.argv[1],f],capture_output=True,text=True); print(r.stdout+r.stderr); shutil.rmtree(T,True); sys.exit(r.returncode)
