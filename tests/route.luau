-- The captain's route planner, on a made-up sea.
local R=require("../scripts/lib/yl_route")
local good,all=0,0
local function ok(n,v) all+=1 if v then good+=1 print("OK   "..n) else print("FAIL "..n) end end
-- o: land(x,y), bridge(x,y) -> height of its underside; seen: metres that are loaded around the yacht
local function sea(o)
    local w={x=o.x or 0,y=o.y or 0,hd=0,v=0,log={},boats=o.boats or {},most=0,plans=0}
    local calls=0
    local function loaded(x,y) return math.sqrt((x-w.x)^2+(y-w.y)^2)<(o.seen or 300) end
    local G={log=function(s) table.insert(w.log,s) end}
    function G.water() calls+=1 return 0 end
    function G.bed(x,y) calls+=1 if not loaded(x,y) then return nil end return if o.land and o.land(x,y) then 1 else -20 end
    function G.hit(ax,ay,az,bx,by,bz)
        calls+=1
        for s=0,4 do local x,y,z=ax+(bx-ax)*s/4,ay+(by-ay)*s/4,az+(bz-az)*s/4
            if loaded(x,y) then local u=o.bridge and o.bridge(x,y) if u and (z>=u or bz>u and az<=u and s==4) then return u end end end
        return nil
    end
    G.bridges=o.known G.save=function(k) w.kept=k end
    w.S=R.new(G) w.S.top(9.5)
    local near=o.near or 45
    function w.plan(gx,gy) w.plans+=1 w.S.seen(w.boats) w.S.start(w.x,w.y,gx,gy,near) for k=1,4000 do calls=0 local r=w.S.step() w.most=math.max(w.most,calls) if r~=nil then w.frames=k return r end end return "slow" end
    -- Sails like the yacht: turns slowly, straight for the point.
    function w.sail(gx,gy,secs)
        local r=w.plan(gx,gy) if r~=true then return r end
        local t=0 w.hit=nil
        while t<secs do t+=.5
            if not w.S.check(w.x,w.y) or w.S.off()>45 then r=w.plan(gx,gy) if r~=true then return r end end
            local a,b,last=w.S.leg(w.x,w.y)
            local want=math.atan2(-(a-w.x),b-w.y) local d=math.atan2(math.sin(want-w.hd),math.cos(want-w.hd))
            w.hd+=math.clamp(d,-.18,.18) local v=if math.abs(d)>.5 then 4 else 9
            local g,gx_,gy_=w.S.gate(w.x,w.y) if g and g<60 then v=0 w.wait=(w.wait or 0)+.5 if o.opens and w.wait>8 then o.bridge=nil end if w.wait>25 then w.wait=0 w.S.remember(gx_,gy_,false) r=w.plan(gx,gy) if r~=true then return r end end end
            w.x-=math.sin(w.hd)*v*.5 w.y+=math.cos(w.hd)*v*.5
            for _,q in {{0,0},{0,13},{0,-13}} do local x,y=w.x-math.sin(w.hd)*q[2],w.y+math.cos(w.hd)*q[2]
                if o.land and o.land(x,y) then w.hit="land" end local u=o.bridge and o.bridge(x,y) if u and u<9.5 then w.hit="bridge" end
                for _,s in w.boats do if (s.x-x)^2+(s.y-y)^2<(s.r+4)^2 then w.hit="boat" end end end
            if math.sqrt((w.x-gx)^2+(w.y-gy)^2)<near+10 then w.t=t return true end
            if last and math.sqrt((w.x-a)^2+(w.y-b)^2)<15 then w.t=t return "near" end
        end
        return "time"
    end
    return w
end
local w=sea({}) ok("open sea: straight there",w.sail(2000,0,400)==true and w.t<260) ok("little work per frame",w.most<120) ok("found at once",w.frames<20)
w=sea({land=function(x,y) return x>200 and x<260 and math.abs(y)<300 end}) local q=w.sail(600,0,400) print("  eiland",q,w.t,w.hit,w.x,w.y,w.plans) ok("around an island",q==true and not w.hit)
local bridge=function(x,y) return if x>280 and x<295 then (if y>260 and y<340 then 25 else 7) else nil end
w=sea({bridge=bridge}) ok("bridge too low: through the high part",w.sail(700,0,500)==true and not w.hit and w.S.low()~=nil)
w=sea({bridge=function(x) return if x>280 and x<295 then 14 else nil end}) ok("bridge high enough: just under it",w.sail(700,0,200)==true and #w.log==0)
w=sea({bridge=function(x,y) return if x>280 and x<295 then 7 else nil end,land=function(x,y) return math.abs(y)>200 end}) local r=w.sail(700,0,300) print("  brug",r,w.x,w.y,w.hit,w.plans) ok("only a low bridge: stops before it",(r==false or r=="near") and w.x<275 and w.x>-700 and not w.hit and w.S.low()~=nil)
w=sea({land=function(x,y) return (x>500 and x<520 and math.abs(y)<250) or (math.abs(math.abs(y)-250)<12 and x>200 and x<520) end}) q=w.sail(900,0,900) print("  baai",q,w.t,w.hit,w.x,w.y,w.plans) ok("out of a bay again",q==true and not w.hit)
w=sea({boats={{x=200,y=0,vx=0,vy=0,r=12},{x=210,y=40,vx=0,vy=0,r=8}}}) ok("around boats that lie still",w.sail(500,0,200)==true and not w.hit)
w=sea({}) w.S.seen({{x=0,y=60,vx=0,vy=-3,r=6}}) local d,still=w.S.ahead(0,0,0,8) ok("boat coming towards us",d~=nil and d<45 and not still) w.S.seen({{x=40,y=60,vx=0,vy=0,r=6}}) ok("boat beside our way: no matter",w.S.ahead(0,0,0,8)==nil)
w.S.seen({{x=-30,y=60,vx=8,vy=0,r=6}}) ok("boat that crosses",w.S.ahead(0,0,0,8)~=nil) w.S.seen({{x=0,y=-40,vx=0,vy=0,r=6}}) ok("boat behind us: no matter",w.S.ahead(0,0,0,8)==nil)
w=sea({}) w.plan(600,0) w.S.ban(0,0,-math.pi/2) w.plan(600,0) local a,b=w.S.leg(0,0) ok("stuck: another way out",a~=nil and math.abs(b)>5)
w=sea({land=function(x,y) return x>600 end}) r=w.sail(900,0,300) print("  land",r,w.x,w.y,w.hit,w.plans) ok("waypoint on land: as near as it goes",r~=true and r~="time" and w.x>520 and w.x<600 and math.abs(w.y)<200 and not w.hit)
w=sea({land=function(x,y) return math.sqrt(x*x+y*y)>70 end}) ok("shut in: stays inside",w.sail(900,0,60)~=true and not w.hit)
w=sea({bridge=function(x,y) return if x>280 and x<295 then 7 else nil end,land=function(x,y) return math.abs(y)>200 end,opens=true}) ok("bridge that opens: waits, then through",w.sail(700,0,300)==true and not w.hit and w.kept~=nil and w.kept[1][3]>0) local k=w.kept
w=sea({known={{288,0,-3}},bridge=function(x,y) return if x>280 and x<295 and math.abs(y)<100 then 7 else nil end}) ok("known not to open: round it without waiting",w.sail(700,0,300)==true and not w.wait and not w.hit)
print(good.." of "..all.." OK")
