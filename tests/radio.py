# De vaste radio: plaatsen, geluid naar een speaker verhuizen en terug, met de echte yl_berth. Gebruik: python radio.py <luau.exe>
import os,sys,subprocess,tempfile,shutil,re
L=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','lib'); T=tempfile.mkdtemp()
w=lambda n,s: open(os.path.join(T,n+'.luau'),'w',encoding='utf8').write(s)
w('yl_berth','local vise=require("./vise")\n'+re.sub(r'require\("(?!\.)','require("./',open(os.path.join(L,'yl_berth.luau'),encoding='utf8').read()))
w('w','return {objs={},log={},n=0}')
w('vise','''local W=require("./w") local N={}
local function key() W.n+=1 return "obj"..string.rep("0",12-#tostring(W.n))..W.n.."\\0" end
function N.HAS_MODEL_LOADED() return true end function N.IS_MODEL_VALID() return true end function N.IS_ITEMSET_VALID() return true end function N.CREATE_ITEMSET() return 1 end
N["_GET_ENTITIES_NEAR_POINT"]=function() W.set={} for k in W.objs do table.insert(W.set,k) end end function N.GET_ITEMSET_SIZE() return #W.set end
function N.GET_INDEXED_ITEM_IN_ITEMSET(i) return i+1 end N["_GET_OBJECT_FROM_INDEXED_ITEM"]=function(i) return W.set[i] end N["_GET_RENDERTARGET_NUM_OF_MODEL"]=function() return 0 end
function N.DOES_ENTITY_EXIST(h) return W.objs[h]~=nil end function N.GET_ENTITY_MODEL(h) return W.objs[h].m end function N.IS_ENTITY_VISIBLE(h) return W.objs[h].vis end
function N.IS_ENTITY_ATTACHED_TO_ENTITY(o) return W.objs[o]~=nil and W.objs[o].att==true end function N.DOES_ENTITY_BELONG_TO_THIS_SCRIPT() return true end
N["_CREATE_OBJECT"]=function(m,x,y,z) W.objs[key()]={m=m,x=x,y=y,z=z,vis=true} return 1 end
function N.GET_CLOSEST_OBJECT_OF_TYPE(x,y,z,r,m) for k,o in W.objs do if o.m==m and math.sqrt((o.x-x)^2+(o.y-y)^2+(o.z-z)^2)<=r then return k end end return nil end
function N.ATTACH_ENTITY_TO_ENTITY(o,_,_,x,y,z) local q=W.objs[o] q.x,q.y,q.z,q.att=x,y,z,true end function N.SET_ENTITY_VISIBLE(o,v) W.objs[o].vis=v end
function N.DELETE_OBJECT(b) W.objs[buffer.tostring(b)]=nil end
return {mm3_64=function(s) return s end,log=function(s) table.insert(W.log,s) end,native={handle_valid=function(h) return h~=nil and W.objs[h]~=nil end,call=function(n,_,...) local f=N[string.match(n,"::(.*)")] if f then return f(...) end return nil end}}''')
w('yl_fleet','''local W=require("./w") return {at=function(h) local o=W.objs[h] if o then return o.x,o.y,o.z end return 0,0,2.4 end,matches=function(o,m) return o~=nil and W.objs[o]~=nil and W.objs[o].m==m end,speed=function() return 0 end,
 distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end,offset=function(_,x,y,z) return x,y,z end,aboard=function() return true end,things=function(x,y,z,r) local l={} for h,o in W.objs do if math.sqrt((o.x-x)^2+(o.y-y)^2+(o.z-z)^2)<=r then table.insert(l,h) end end return l end}''')
w('yl_interior','''local W=require("./w") return {layout={dibnah={tv={model="tv",at={1.8,-3.4,2.29}},dive={0,-7,2}},yakuruna={dive={1,-7,2}}},relative=function(_,o) local q=W.objs[o] if q then return q.x,q.y,q.z end return 0,0,2.4 end,
 surface=function(_,_,x,y) for _,o in W.objs do if o.att and o.vis and math.abs(o.x-x)<.1 and math.abs(o.y-y)<.1 then return false end end return true end}''')
w('yl_galley','return {clear=function() end,next=function() end,mask=function() end,ready=function() return true end}')
w('t','''local W=require("./w") local B=require("./yl_berth") local bad=0 local function c(n,ok) print(if ok then "OK  " else "FAIL",n) if not ok then bad+=1 end end
local now=0 local function run(s) for _=1,s*10 do now+=.1 B.tick("ship","me",now,true,"dibnah") end end
local function logged(s) local n=0 for _,l in W.log do if string.find(l,s,1,true) then n+=1 end end return n end
local function radios() local t={} for k,o in W.objs do if o.m=="0xCFB4AD68C80E22A4" then table.insert(t,{k,o}) end end return t end
run(60) local own,at=B.radio() c("radio and its double",own~=nil and #radios()==2 and logged("Radio fitted")==1 and logged("can reach the speakers")==1)
local twin for _,q in radios() do if q[1]~=own then twin=q[2] end end local r=W.objs[own]
c("beside the TV: the real one shown, the double not",r.vis and not twin.vis and r.y==at[2] and twin.y==at[2])
c("to a speaker",B.place({0,7,2.2}) and r.x==0 and r.y==7 and not r.vis and twin.vis) run(10) c("stays there, no third one",r.y==7 and #radios()==2 and B.radio()==own)
c("other speaker",B.place({0,-8,2.2}) and r.y==-8) c("home",B.place(nil) and r.y==at[2] and r.vis and not twin.vis)
B.place({0,7,2.2}) for k,o in W.objs do if o==twin then W.objs[k]=nil end end run(.2) c("double gone: the real one back at once",r.vis and r.y==at[2]) run(20) c("new double",#radios()==2)
B.place({0,7,2.2}) W.objs[own]=nil run(40) local o2=B.radio() c("real one gone: both new, at home",o2~=nil and o2~=own and #radios()==2 and W.objs[o2].vis and W.objs[o2].y==at[2])
B.clear() c("cleared: nothing left",#radios()==0) B.clear() for k in W.objs do W.objs[k]=nil end W.log={} for _=1,900 do now+=.1 B.tick("yak","me",now,true,"yakuruna") end
do local o,a=B.radio() c("Yakuruna: radio on the counter, with its double",o~=nil and a[1]==1.8 and a[3]==2.982 and #radios()==2) end
print(if bad==0 then "alles OK" else bad.." fout")''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=60); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit('FAIL' in r.stdout or r.returncode!=0)
