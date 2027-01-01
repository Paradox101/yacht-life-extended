# Plaatsen van het schip: open water, en een eigen ligplaats langs een ondiepe steiger. Gebruik: python steiger.py <luau.exe>
import os,sys,subprocess,tempfile,shutil
D=os.path.dirname(os.path.abspath(__file__)); T=tempfile.mkdtemp()
def put(n,s): open(os.path.join(T,n),'w',encoding='utf8').write(s)
for f in ('yl_fleet','yl_home'): put(f+'.luau','local vise=require("./vise")\n'+open(os.path.join(D,'..','scripts','lib',f+'.luau'),encoding='utf8').read())
put('w.luau','return {water=0}')
put('vise.luau',r"""local W=require("./w") local buffer=buffer
local N={GET_WATER_HEIGHT_NO_WAVES=function(_,_,_,b) if not W.water then return false end buffer.writef32(b,0,W.water) return true end,
    GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD=function(_,_,_,b) if not W.bed then return false end buffer.writef32(b,0,W.bed) return true end,
    CREATE_ITEMSET=function() return 1 end,IS_ITEMSET_VALID=function() return true end,DESTROY_ITEMSET=function() end,
    _GET_ENTITIES_NEAR_POINT=function(_,_,_,r) W.near=r end,GET_ITEMSET_SIZE=function() return if W.near>=18 and W.other then 1 else 0 end,
    GET_INDEXED_ITEM_IN_ITEMSET=function() return 1 end,_GET_VEHICLE_FROM_INDEXED_ITEM=function() return "ander" end,DOES_ENTITY_EXIST=function() return true end,
    _CREATE_VEHICLE=function(_,x,y,z,hd) W.made={x,y,z,hd} return 1 end}
return {joaat=function(s) return s end,mm3_64=function(s) return s end,log=print,input={is_down=function() return false end},
    native={handle_valid=function() return true end,call=function(n,_,...) local f=N[string.match(n,"::(.+)$")] if f then return f(...) end end}}
""")
put('t.luau',r"""local W=require("./w") local F=require("./yl_fleet") local Home=require("./yl_home")
local ok,all=0,0
local function c(n,v) all+=1 if v then ok+=1 end print((if v then "OK " else "FAIL ")..n) end
local function try(d) W.made=nil return F.queue({model=1,x=10,y=20,hd=1,docked=d},0) end
c("open water",try(false) and W.made[1]==10 and W.made[2]==20)
W.bed=-.5
c("shallow: refused when it is no berth of the player",not try(false) and W.made==nil)
c("own berth at a dock: exactly there, same heading",try(true) and W.made[1]==10 and W.made[2]==20 and W.made[4]==1)
W.water=nil c("no water found under the hull: still there",try(true) and W.made[3]==.25) W.water=0
W.other=true c("another boat 15 m away: own berth all the same",try(true) and W.made[1]==10)
W.bed=nil c("another boat near open water: not on top of it",not try(false))
local s=Home.decode({v=3,active="dibnah",boats={dibnah={x=1,y=2,hd=3,docked=true}}})
c("dock berth survives loading",s.boats.dibnah.docked==true and s.boats.dibnah.x==1)
c("old profile without it",Home.decode({v=3,active="dibnah",boats={dibnah={x=1,y=2,hd=3}}}).boats.dibnah.docked==false)
print(ok.." of "..all.." OK")
""")
r=subprocess.run([sys.argv[1],'t.luau'],cwd=T,capture_output=True,text=True); print(r.stdout+r.stderr); shutil.rmtree(T)
