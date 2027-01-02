-- The yacht's own lamps go with the mood lights. Usage: luau tests/lampen.luau
local X=require("../scripts/lib/yl_extra")
local good,all=0,0
local function ok(n,v) all+=1 if v then good+=1 print("OK   "..n) else print("FOUT "..n) end end
local function world(lights)
    local w={hour=12,sent={},sails=false,now=0}
    local function N(name,_,...)
        local a,b=...
        if name=="CLOCK::GET_CLOCK_HOURS" then return w.hour end
        if name=="VEHICLE::SET_VEHICLE_LIGHTS" then table.insert(w.sent,a..b) end
        return nil
    end
    local R={new=function() return {tick=function() end,quiet=function() end,list=function() return {} end,current=0} end}
    setmetatable(R,{__index=function() return function() end end})
    w.S=X.new({N=N,F={offset=function() return 0,0,0 end},Radio=R,joaat=function() return 1 end,log=function() end,id=function() return "dibnah" end,
        sails=function() return w.sails end,load=function() return {lights=lights,color=1} end,save=function() end})
    function w.run(s,ship,asleep) w.sent={} for _=1,s*10 do w.now+=.1 w.S.tick(nil,ship or "a",true,w.now,asleep) end return table.concat(w.sent," ") end
    return w
end
local w=world(2)
ok("always: on at once, also by day",string.sub(w.run(.1),1,2)=="a2")
ok("at anchor: said again now and then",w.run(11)=="a2 a2")
w.sails=true ok("at the helm: the switch is the driver's",w.run(20)=="")
w.sails=false ok("a new hull gets them too",w.run(.1,"b")=="b2")
ok("out when you go to bed",w.run(8,"b",true)=="b1")
ok("on again when you get up",string.sub(w.run(1,"b"),1,2)=="b2")
w=world(1)
ok("evening: nothing by day",w.run(20)=="")
w.hour=19 ok("evening: on at dusk",w.run(1)=="a2")
w.hour=6 ok("evening: out at dawn, once",w.run(20)=="a1")
w=world(3) w.hour=23
ok("off: the game decides",w.run(20)=="" ) w.sails=true ok("off: also under way",w.run(20)=="")
w=world(2) w.hour=23 w.run(1) w.run(1,"a",true) w.sails=true
ok("never through the dark without lights",w.run(1,"a",true)=="a2")
print(good.." of "..all)
if good<all then error("lampen") end
