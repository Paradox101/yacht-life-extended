-- Nagebootst spel. Draaien: zie test.sh
local W
local subs,logs={},{}
local function world(o)
  W={peds={},req={},press=false,tick=nil,unload=nil,speed=0,px=0,py=-3,mission=false,nodelete=false,bad={},id=0,ray=nil,frames=0}
  for k,v in o or {} do W[k]=v end
  subs,logs={},{}
end
local function H(n) return string.char(n)..string.rep("\1",15) end
local SHIP,ME=H(200),H(201)
local X0,Y0=100,50
local function ped(h) return W.peds[h] end
local f={}
f["PLAYER::PLAYER_PED_ID"]=function() return ME end
f["ENTITY::DOES_ENTITY_EXIST"]=function(h) return h==SHIP or h==ME or h==H(202) or ped(h)~=nil end
f["ENTITY::GET_ENTITY_MODEL"]=function(h) return if h==H(202) then (W.model or 4919) elseif h==SHIP then W.hull or "dibnah" else ped(h) and ped(h).model end
f["ENTITY::IS_ENTITY_DEAD"]=function(h) return ped(h)~=nil and ped(h).dead==true end
f["ENTITY::GET_ENTITY_COORDS"]=function(h) if h==SHIP then return X0,Y0,0 elseif h==ME then return X0+W.px,Y0+W.py,2.4 end local p=ped(h) return p.x,p.y,p.z end
f["ENTITY::GET_ENTITY_SPEED"]=function() return W.speed end
f["ENTITY::GET_ENTITY_HEADING"]=function() return 0 end
f["ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"]=function(_,x,y,z) return X0+x,Y0+y,z end
f["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"]=function(_,x,y,z) return x-X0,y-Y0,z end
f["VISE::_IS_MISSION_ACTIVE"]=function() return W.mission end
f["STREAMING::IS_MODEL_VALID"]=function() return true end
f["STREAMING::HAS_MODEL_LOADED"]=function() return true end
f["PED::IS_PED_IN_ANY_VEHICLE"]=function() return false end
f["PED::IS_PED_ON_SPECIFIC_VEHICLE"]=function() return true end
f["ITEMSETS::CREATE_ITEMSET"]=function() return 1 end
f["ITEMSETS::IS_ITEMSET_VALID"]=function() return true end
f["ITEMSETS::GET_ITEMSET_SIZE"]=function() return 1 end
f["ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET"]=function(i) return i end
f["MISC::_GET_VEHICLE_FROM_INDEXED_ITEM"]=function() return SHIP end
f["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"]=function(x,y,z,a,b,c) W.ray={x-X0,y-Y0,z,c} if W.stair and z~=c and z<3.3 and W.ray[1]<-.9 and W.ray[2]<-5 then W.ray[5]=true end return 1 end
f["SHAPETEST::GET_SHAPE_TEST_RESULT"]=function(_,hit,pt,_,ent)
  local u,v,z,to=W.ray[1],W.ray[2],W.ray[3],W.ray[4]
  buffer.writei32(hit,0,0) buffer.writestring(ent,0,if (W.sofa or W.part) and u>1.5 and v<-7 then H(202) else SHIP)
  if z==to then if W.rail and u>-1 and u<-.2 then buffer.writei32(hit,0,1) end if v>4.9 and v<5.1 then buffer.writei32(hit,0,1) end return 2 end -- een wand bij v=5
  -- achterdek en salon onder het bovendek, de boeg ervoor
  for _,q in (if W.nodeck then {} elseif W.hull=="yakuruna" then (if v<1 then {4.37,2.08} elseif v>3 then {2.67} else {3.4}) elseif v<-3.8 and u>1.7 and u<2.1 then {3.8,1.83,1.39} elseif v<1 then {3.8,1.39} elseif v>3 then {2.23} else {3.0}) do
    if W.ray[5] then q-=.25 end
    if q<=z and q>=to then buffer.writei32(hit,0,1) buffer.writef32(pt,8,q) break end
  end
  return 2 end
f["ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY"]=function() return W.part==true end
f["ENTITY::IS_ENTITY_A_PED"]=function() return false end
f["VISE::_CREATE_PED_TRACKED"]=function(m,x,y,z) W.id+=1 if W.nocreate then return 0 end W.req[W.id]={model=m,x=x,y=y,z=z,n=0} return W.id end
f["VISE::_CREATE_RESULT"]=function(id) local q=W.req[id] q.n+=1 if W.never or q.n<5 then return 1,string.rep("\0",16) end local h=H(id) W.peds[h]=W.peds[h] or {model=q.model,x=q.x,y=q.y,z=q.z} return 2,h end
f["VISE::_CREATE_RELEASE"]=function(id) W.req[id]=nil return true end
f["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]=function(h,x,y,z) local p=ped(h) p.x,p.y,p.z=x,y,z end
f["ENTITY::ATTACH_ENTITY_TO_ENTITY"]=function(h) ped(h).tied=true end
f["ENTITY::IS_ENTITY_ATTACHED"]=function(h) return ped(h).tied==true end
f["TASK::TASK_START_SCENARIO_IN_PLACE_HASH"]=function(h,pose) ped(h).pose=if W.bad[pose] then nil else pose end
f["TASK::CREATE_SCENARIO_POINT_HASH_ATTACHED_TO_ENTITY"]=function(_,_,pose,x,y,z) if W.nopoint then return string.rep("\0",16) end W.np=(W.np or 0)+1 local o="P"..string.char(W.np)..string.rep("\2",14) W.points=W.points or {} W.points[o]={pose=pose,x=x,y=y,z=z} return o end
f["TASK::DOES_SCENARIO_POINT_EXIST"]=function(o) return W.points~=nil and W.points[o]~=nil end
f["TASK::_SET_SCENARIO_POINT_ACTIVE"]=function(o,on) W.points[o].on=on end
f["TASK::TASK_USE_SCENARIO_POINT"]=function(h,o) local q=W.points[o] ped(h).pose=if W.bad[q.pose] then nil else q.pose ped(h).at=o end
f["PED::IS_PED_USING_ANY_SCENARIO"]=function(h) return ped(h).pose~=nil end
f["PED::IS_PED_USING_SCENARIO_HASH"]=function(h,pose) return ped(h).pose==pose end
f["ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME"]=function() return 3 end
f["ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE"]=function(h) local p=ped(h) return p.x,p.y,p.z-.87 end
f["PED::DELETE_PED"]=function(b) if not W.nodelete then W.peds[buffer.readstring(b,0,16)]=nil end end
f["ENTITY::DELETE_ENTITY"]=function(b) if not W.stuck then W.peds[buffer.readstring(b,0,16)]=nil end end
local quiet={["STREAMING::REQUEST_MODEL"]=1,["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"]=1,["STREAMING::REQUEST_COLLISION_AT_COORD"]=1,["ENTITY::SET_ENTITY_HEADING"]=1,["ENTITY::_GET_ENTITIES_NEAR_POINT"]=1,["ITEMSETS::DESTROY_ITEMSET"]=1,["TASK::CLEAR_PED_TASKS_IMMEDIATELY"]=1,["ENTITY::DETACH_ENTITY"]=1,["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"]=1,["PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS"]=1,["ENTITY::RESET_ENTITY_ALPHA"]=1}
f["ENTITY::SET_ENTITY_VISIBLE"]=function(h,on) if not on then W.hid=(W.hid or 0)+1 end ped(h).unseen=not on end
local ms=0
local vise={joaat=function(s) return s end,mm3_64=function(s) return s end,log=function(s) table.insert(logs,s) end,
 subtitle={show=function(s) table.insert(subs,s) end},perf={now_ms=function() ms+=.1 return ms end},
 input={is_down=function() return true end,just_pressed=function() local p=W.press W.press=false return p end},
 events={on=function() end,emit=function() end},
 on_tick=function(q) W.tick=q end,on_unload=function(q) W.unload=q end,
 native={handle_valid=function(h) return type(h)=="string" and h~=string.rep("\0",16) end,
  call=function(n,_,...) if f[n] then return f[n](...) end if quiet[n] then return nil end error("unknown native "..n) end}}
f["ENTITY::IS_ENTITY_ON_SCREEN"]=function() return W.looking==true end
f["CAMERA::IS_SPHERE_VISIBLE"]=function() return W.looking==true end
f["ITEMSETS::GET_ITEMSET_SIZE"]=function() return if W.kind==1 then 0 else 1 end
f["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(_,_,_,_,_,k) W.kind=k end
local function stub_seats()
  local S,on,list={},{},{}
  function S.feel(h,p,u,v,floor,dx,dy)
    if W.noseats or dx~=0 or dy~=-1 or u~=1.1 or math.abs(floor-1.39)>.01 or v>-4 then return nil end
    return {kind={kind="bench"},x=1.9,y=v,floor=floor,cushion=.44,hd=0}
  end
  function S.frame() end
  function S.fixed(x,y,floor,seat,hd) return {kind={kind="bench"},x=x,y=y,floor=floor,cushion=seat,hd=hd} end
  function S.hips() return if W.high then (if W.deep then -3.2 else .9) else .1 end
  function S.sit(h,q,s) if on[q] then return false end on[q]=s s.user=q ped(q).pose=nil return true end
  function S.leave(q) if on[q] then on[q].user=nil on[q]=nil end end
  function S.step(q) if not on[q] then return "stop" end if W.kick or W.kickall then W.kick=nil S.leave(q) return "stop" end return "busy" end
  function S.settled(q) return on[q]~=nil end
  return S
end
local P
local function load_script()
P=(function()
--PARTY--
end)()
P.detail=vise.log
end
local good,total=0,0
local function check(n,ok) total+=1 if ok then good+=1 end print((if ok then "OK   " else "FAIL ")..n) end
local function count() local n=0 for _ in W.peds do n+=1 end return n end
local function has(s) for _,l in logs do if string.find(l,s,1,true) then return true end end return false end
local function run(s,each) for _=1,s*30 do W.tick(1/30) if each then each() end end end
local function go(o,s,each) world(o) load_script() W.press=true run(s,each) end

