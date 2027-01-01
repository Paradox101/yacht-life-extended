--!nonstrict
local C=require("../scripts/lib/yl_captain")
local fails,n=0,0
local function c(name,ok) n+=1 if not ok then fails+=1 end print((if ok then "OK   " else "FAIL ")..name) end
-- A small sea: boats go straight to their task point at the task speed.
local function world(o)
    local w={now=0,said={},ents={},way={2000,0},models=true,refuse={},land=function() return false end,wp=true,req={},id=0,calls=0,max=0}
    for k,v in o or {} do w[k]=v end
    w.ents.ship={x=0,y=0,hd=0,v=0,kind="boat",anchored=true} w.ents.me={x=0,y=0,on="ship",kind="ped"}
    local function put(kind,x,y,hd) w.id+=1 local h="e"..w.id local s=w.ents.ship w.ents[h]={x=x,y=y,hd=hd,v=0,kind=kind,on=if kind=="ped" and math.abs(x-s.x)<14 and math.abs(y-s.y)<14 then "ship" else nil} return h end
    local F={ski="ski",distance=function(x,y,a,b) return math.sqrt((x-a)^2+(y-b)^2) end}
    function F.at(h) local e=w.ents[h] if e.seat then e=w.ents[e.seat] end return e.x,e.y,0 end
    function F.speed(h) return w.ents[h].v end
    function F.heading(h) return w.ents[h].hd end
    function F.aboard(h,p) return w.ents[p].on==h or w.ents[p].seat==h end
    function F.driver(h) return w.ents[h].driver end
    function F.hold(h,on) w.ents[h].anchored=on return true end
    function F.offset(h,x,y,z) local e=w.ents[h] local s,k=math.sin(e.hd),math.cos(e.hd) return e.x+k*x-s*y,e.y+s*x+k*y,z end
    function F.ground(x,y) return if w.land(x,y) then 1 else nil end
    function F.water(x,y) return if w.land(x,y) then nil else 0 end
    function F.move(p,x,y) local e=w.ents[p] if e.seat then w.ents[e.seat].driver=nil e.seat=nil end e.x,e.y=x,y w.stepFrom=w.stepFrom or true if not w.miss then e.on="ship" end end
    w.F=F
    local E={F=F,model="cap",id=function() return "dibnah" end,valid=function(h) return h~=nil end,say=function(s) table.insert(w.said,s) end,log=function() end}
    E.N=function(name,_,...)
        local a,b,x,d,e,f,g,h_,i=... w.calls+=1
        local s=string.match(name,"::(.+)$")
        if s=="DOES_ENTITY_EXIST" then return w.ents[a]~=nil elseif s=="IS_ENTITY_DEAD" then return w.ents[a].dead==true
        elseif s=="IS_WAYPOINT_ACTIVE" then return w.wp elseif s=="_GET_WAYPOINT_COORDS" then return w.way[1],w.way[2],0
        elseif s=="HAS_MODEL_LOADED" then return w.models
        elseif s=="_CREATE_VEHICLE_TRACKED" or s=="_CREATE_PED_TRACKED" then
            local k=if s=="_CREATE_PED_TRACKED" then "ped" else "boat" if w.refuse[k] then return 0 end
            w.id+=1 w.req[w.id]={kind=k,x=b,y=x,hd=e,at=w.now+.5} return w.id
        elseif s=="_CREATE_RESULT" then local q=w.req[a] if not q then return 0 end if q.fail then return 3 end if w.now<q.at then return 1 end q.h=q.h or put(q.kind,q.x,q.y,q.hd) return 2,q.h
        elseif s=="_CREATE_RELEASE" then w.req[a]=nil
        elseif s=="IS_VEHICLE_SEAT_FREE" then return w.ents[a].driver==nil
        elseif s=="SET_PED_INTO_VEHICLE" then w.ents[a].seat=b w.ents[b].driver=a
        elseif s=="TASK_ENTER_VEHICLE" then w.enter={ped=a,at=w.now+6} w.entered=(w.entered or 0)+1
        elseif s=="DELETE_PED" or s=="DELETE_VEHICLE" then local h=buffer.tostring(a) for _,q in w.ents do if q.driver==h then q.driver=nil end end w.ents[h]=nil
        elseif s=="TASK_BOAT_MISSION" then w.ents[b].task={x=e,y=f,v=i} w.last={e,f,i}
        elseif s=="SET_DRIVE_TASK_CRUISE_SPEED" then w.ents[w.ents[a].seat].task.v=b w.pace=b end
    end
    w.E=E
    w.S=C.new(E)
    function w.run(s) for _=1,s*20 do w.now+=.05
        for h,q in w.ents do if q.kind=="boat" then q.v=0 if q.task and q.driver and not q.anchored and not w.stuck then
            local dx,dy=q.task.x-q.x,q.task.y-q.y local d=math.sqrt(dx*dx+dy*dy) if d>1 then q.hd=math.atan2(-dx,dy) q.v=q.task.v q.x+=dx/d*q.v*.05 q.y+=dy/d*q.v*.05 end end end end
        if w.enter and w.now>=w.enter.at and not w.lost then local e,q=w.ents[w.enter.ped],w.ents.ship if e and not q.driver then e.seat,q.driver="ship",w.enter.ped end w.enter=nil end
        w.calls=0 w.S.tick("me","ship",w.now) w.max=math.max(w.max,w.calls) end end
    function w.count() local k=0 for _ in w.ents do k+=1 end return k end
    return w
end
local function said(w,s) for _,x in w.said do if string.find(x,s,1,true) then return true end end return false end
do -- Geen vloer onder de voeten op de eerste plek: een andere plek binnen, en dan gewoon lopen.
    local w=world() local n,go=0,w.F and w.F.move
    if go then w.F.move=function(p,x,y,...) go(p,x,y,...) if p~="me" then n+=1 w.ents[p].on=if n>=2 then "ship" else nil end end end
    w.S.order("me","ship",0) w.run(7) c("no footing: another place in the cabin, then walks",n==2 and w.entered==1 and w.ents.ship.driver==nil)
end
local w=world()
c("ordered",string.find(w.S.order("me","ship",0),"on the way") and w.S.busy()) w.run(4)
c("comes up from the cabin, already aboard",said(w,"coming up") and w.count()==3 and w.ents.ship.driver==nil and w.ents.ship.anchored and w.S.busy()) do local a for h,q in w.ents do if q.kind=="ped" and h~="me" then a=q end end c("starts in the cabin",a.on=="ship" and math.abs(a.x-1.105)<.01 and math.abs(a.y+2.16)<.01) end
w.run(3) c("walks, does not jump to the helm",w.entered==1 and w.ents.ship.driver==nil and w.ents.ship.anchored)
w.run(9) local cap=w.ents.ship.driver c("takes the helm",cap and w.ents[cap].kind=="ped" and not w.ents.ship.anchored) w.run(8) c("SeaShark gone when far away",w.count()==3) c("sails",w.ents.ship.x>20)
w.run(60) c("full speed at sea",w.pace==nil or w.pace==C.CRUISE) w.run(100) w.run(12) c("arrives, stays at the helm at anchor",said(w,"arrived") and w.S.busy() and w.ents.ship.driver~=nil and w.ents.ship.anchored and math.abs(w.ents.ship.x-2000)<60)
c("few calls per tick",w.max<40)
w=world() w.S.order("me","ship",0) w.run(40) w.way={0,1500} w.run(2) c("follows a moved waypoint",said(w,"changing course") and w.last[2]==1500) w.wp=false w.run(5) c("waypoint cleared: keeps sailing",w.S.busy())
c("dismiss",w.S.order("me","ship",w.now)==nil and not w.S.busy() and w.count()==3 and said(w,"be below")) w.ents.me.x=w.ents.ship.x w.run(35) c("gone below",w.count()==2)
w=world() w.S.order("me","ship",0) w.run(40) w.ents.me.on=nil w.run(5) c("overboard: stops",not w.S.busy() and said(w,"overboard"))
w=world() w.S.order("me","ship",0) w.run(40) w.ents[w.ents.ship.driver].dead=true w.run(1) c("captain dies: stops",not w.S.busy() and w.count()==2)
w=world() w.S.order("me","ship",0) w.run(40) w.stuck=true w.run(60) c("blocked: gives up, stays aboard",w.S.busy() and said(w,"as close")) w.stuck=false w.run(20) c("does not try the same place by himself",w.ents.ship.anchored)
w.S.halt(w.now) w.run(10) c("asked to: tries again",not w.ents.ship.anchored and w.ents.ship.v>1)
w=world({land=function(x,y) return math.abs(x)>15 or math.abs(y)>18 end}) w.S.order("me","ship",0) w.run(10) c("no open water: straight aboard",w.ents.ship.driver~=nil and not said(w,"on my way"))
w=world({refuse={boat=true}}) w.S.order("me","ship",0) w.run(10) c("no SeaShark: straight aboard",w.ents.ship.driver~=nil)
w=world({refuse={ped=true}}) w.S.order("me","ship",0) w.run(6) c("no captain: all cleaned up",not w.S.busy() and w.count()==2 and next(w.req)==nil)
w=world({models=false}) w.S.order("me","ship",0) w.run(14) c("model missing: gives up",not w.S.busy())
w=world({stuck=true}) w.S.order("me","ship",0) w.run(75) c("held up on the way: boards anyway",w.ents.ship.driver~=nil)
w=world() w.S.order("me","ship",0) w.ents.me.seat="ship" w.ents.ship.driver="me" w.run(30) c("asks for the helm",said(w,"leave the helm") and w.S.busy()) w.ents.ship.driver=nil w.ents.me.seat=nil w.run(2) c("then sails",w.ents.ship.driver~=nil and w.ents.ship.driver~="me")
w=world({lost=true}) w.S.order("me","ship",0) w.run(75) c("cannot find the way: seat as a last resort",w.ents.ship.driver~=nil)
w=world({miss=true}) w.S.order("me","ship",0) w.run(40) c("misses the platform: still sails",w.ents.ship.driver~=nil)
w=world() w.S.order("me","ship",0) w.run(3) w.S.stop() c("stop halfway cleans up",w.count()==2 and next(w.req)==nil)
w=world() w.wp=false c("no waypoint: comes anyway",string.find(w.S.order("me","ship",0),"waypoint") and w.S.busy()) w.S.stop() w.wp=true w.ents.me.on=nil c("not aboard",string.find(w.S.order("me","ship",0),"aboard")~=nil) w.ents.me.on="ship" w.ents.ship.v=5 c("moving",string.find(w.S.order("me","ship",0),"Stop")~=nil)
w=world() w.S.order("me","ship",0) c("no speed or stop before he sails",#w.S.rows()==1 and string.find(w.S.halt(0),"not at the helm")~=nil) w.run(40)
c("phone shows stop and speed",#w.S.rows()==3) w.S.speed() w.run(3) c("faster",w.pace==C.SPEEDS[3][2]) w.S.speed() w.run(3) c("slower",w.pace==C.SPEEDS[1][2])
w.S.halt(w.now) w.run(15) local sx=w.ents.ship.x c("stops at anchor, captain stays",w.ents.ship.anchored and w.S.busy() and w.ents.ship.driver~=nil) w.run(300) c("waits as long as needed",w.S.busy() and w.ents.ship.x==sx)
w.ents.me.x,w.ents.me.y=w.ents.ship.x,w.ents.ship.y c("close enough to talk",w.S.near("me") and w.S.state()==true) w.ents.me.on=nil w.run(10) c("a swim is fine at anchor",w.S.busy()) w.ents.me.on="ship" w.way={0,1800} w.run(2) c("no moving off while stopped",w.ents.ship.anchored)
w.S.halt(w.now) w.run(10) c("sails on, to the new waypoint, same speed",not w.ents.ship.anchored and w.last[2]==1800 and w.ents.ship.v==C.SPEEDS[1][2]) w.run(400) c("and arrives",said(w,"arrived") and w.S.busy())
w=world() w.S.order("me","ship",0) w.run(40) w.S.halt(w.now) w.run(12) w.ents.me.on=nil w.ents.me.x=w.ents.ship.x+400 w.run(2) c("far away at anchor: he goes below",not w.S.busy()) w.run(35) c("and is gone",w.count()==2)
w=world() w.wp=false w.S.order("me","ship",0) w.run(50) c("without waypoint: waits at the helm, at anchor",w.ents.ship.driver~=nil and w.ents.ship.anchored and w.ents.ship.x==0 and said(w,"Set a waypoint"))
local r1=w.S.rows() c("phone: waiting",r1[1][2]=="Waiting" and r1[3][2]=="Aboard") c("sail on without waypoint: asks for one",string.find(w.S.halt(w.now),"set a waypoint")~=nil) w.run(3) c("and keeps waiting",w.ents.ship.anchored)
w.wp=true w.way={40,0} w.run(5) c("waypoint next to the yacht: stays",w.ents.ship.anchored) w.way={800,0} w.run(5) c("waypoint set: sails",not w.ents.ship.anchored and w.ents.ship.v>1 and said(w,"setting course"))
w.run(130) c("second harbour: arrived, waits again",w.ents.ship.anchored and w.S.busy()) w.run(60) c("old waypoint does not make him leave again",w.ents.ship.anchored) w.way={800,900} w.run(120) c("next trip without hiring again",w.ents.ship.y>700 and w.S.busy())
c("dismiss while waiting",w.S.order("me","ship",w.now)==nil and not w.S.busy() and w.count()==3) w.S.order("me","ship",w.now) c("called back on his way down: the same man",w.S.busy() and w.count()==3) w.run(20) c("and at the helm again",w.ents.ship.driver~=nil)
-- Eigen plekken en de rondvaart.
w=world() w.wp=false c("own place without captain: he is hired",string.find(w.S.go("me","ship",900,0,"Beach",0),"Beach")~=nil and w.S.busy()) w.run(120) c("and sails there",math.abs(w.ents.ship.x-900)<60 and w.ents.ship.anchored and said(w,"arrived"))
w.run(60) c("stays there",w.ents.ship.anchored) c("already there",string.find(w.S.go("me","ship",900,0,"Beach",w.now),"already")~=nil) w.S.go("me","ship",0,600,"Home bay",w.now) w.run(4) c("next place at once",w.last[1]==0 and w.last[2]==600)
w.wp=true w.way={3000,0} w.run(3) c("a new waypoint goes first",w.last[1]==3000)
w=world() w.S.go("me","ship",900,300,"Beach",0) w.run(60) c("an old waypoint does not take over",w.last[1]==900 and w.last[2]==300)
for k=1,4 do w=world({land=if k>2 then function(x,y) return x>700 or x<-900 or y>800 end else nil}) w.wp=false w.S.tour("me","ship",0) local far,views,home=0,0,false
 for _=1,900 do w.run(1) local s=w.ents.ship far=math.max(far,math.sqrt(s.x^2+s.y^2)) assert(not w.land(s.x,s.y),"on land") if said(w,"that was the tour") then home=true break end end
 for _,s in w.said do if s=="Captain: enjoy the view." then views+=1 end end
 c("tour "..k..": views and back ("..views..")",home and views>=1 and far>200 and math.sqrt(w.ents.ship.x^2+w.ents.ship.y^2)<80 and not w.S.touring() and w.S.busy()) end
w=world() w.wp=false w.S.tour("me","ship",0) w.run(60) c("tour under way",w.S.touring() and #w.S.rows()==3) w.wp=true w.way={2500,0} w.run(40) c("waypoint ends the tour",not w.S.touring() and w.last[1]==2500)
w=world() w.wp=false w.S.tour("me","ship",0) w.run(60) w.S.tour("me","ship",w.now) w.run(20) c("tour stopped: lies still, captain stays",not w.S.touring() and w.S.busy() and w.ents.ship.anchored)
w=world() w.wp=false w.S.tour("me","ship",0) w.run(60) w.S.halt(w.now) w.run(15) c("pause on the tour",w.ents.ship.anchored and w.S.touring()) w.S.halt(w.now) w.run(300) c("and on again",#w.said>3)
w=world({land=function(x,y) return math.sqrt(x*x+y*y)>220 end}) w.wp=false w.S.tour("me","ship",0) w.run(80) c("no room: tour ends politely",said(w,"that was the tour") and w.S.busy())
do local P=require("../scripts/lib/yl_places") local l=P.clean({{x=1,y=2,n=99},{x="a",y=1},{x=500,y=2}}) c("places: bad ones dropped",#l==2 and P.name(l[1])~=nil)
 c("places: not twice",string.find(P.add(l,10,2),"already")~=nil and #l==2) for i=1,9 do P.add(l,i*1000,0) end c("places: six at most, own names",#l==P.MAX) local seen,own={},true for i=3,#l do if seen[l[i].n] then own=false end seen[l[i].n]=true end c("places: names differ",own) end
-- Van de kant af: hij brengt het jacht.
w=world() w.wp=false w.ents.me.on=nil w.ents.me.x=330 w.S.bring("ship",300,0,0) w.run(8) c("bring: leaves without you, no man overboard",w.S.sailing() and not w.ents.ship.anchored and not said(w,"overboard"))
w.run(120) c("bring: lies by the shore at anchor",math.abs(w.ents.ship.x-300)<12 and w.ents.ship.anchored and w.S.anchored() and said(w,"here she is"))
w.way={2500,0} w.wp=true w.ents.me.on="ship" w.run(10) c("aboard: a new waypoint, and off he goes",w.ents.ship.x>320)
w=world() w.way={2500,0} w.ents.me.on=nil w.S.bring("ship",300,0,0) w.run(130) w.ents.me.on="ship" w.run(15) c("aboard: does not leave for an old waypoint",math.abs(w.ents.ship.x-300)<12 and w.S.busy())
do local B=require("../scripts/lib/yl_bring") local function sea(land,wet) return {ground=function(x,y) return if land(x,y) then 1 else -20 end,water=function(x,y) return if wet and not wet(x,y) then nil else 0 end,deep=function(x,y) return if land(x,y) then nil else 0 end} end
 local function look(f,x,y) local b=B.new(f) b.start(x,y) for _=1,4000 do local q=b.step() if q~=nil then return q end end end
 local q=look(sea(function(x) return x<20 end),0,0) c("bring: nearest water, straight in from sea",q and q.x>=26 and q.x<60 and q.sx>q.x+80 and math.abs(-math.sin(q.hd)*(q.x-q.sx)+math.cos(q.hd)*(q.y-q.sy)-math.sqrt((q.x-q.sx)^2+(q.y-q.sy)^2))<1)
 c("bring: inland, nothing",look(sea(function(x) return x<900 end),0,0)==false) end
-- Vaste bemanning, aanmeren en tanken.
local function crewed(o)
    local w=world(o) w.keep={} w.seat={} w.filled=0 w.screen=false
    local E=w.E
    local raw=E.N E.N=function(name,sig,a,...) if string.find(name,'TASK_LEAVE_VEHICLE') then local q=w.ents[a] w.ents.ship.driver=nil q.seat=nil q.x,q.y,q.on=w.ents.ship.x,w.ents.ship.y,'ship' return end return raw(name,sig,a,...) end
    E.duty={get=function() return w.keep.stay end,set=function(v) w.keep.stay=v end}
    E.rest={rise=function(q) w.seat[q]=nil end,step=function(q) return w.seat[q]~=nil end,settle=function(h,q,p,now,at) w.seat[q]=at or "random" w.ents[q].on="ship" return true end}
    E.harbour=function() return w.pump end E.fill=function() w.filled+=1 end
    w.F.vessels=function(x,y,z,r) local t={} for h,q in w.ents do if q.kind=="boat" and math.sqrt((q.x-x)^2+(q.y-y)^2)<r then t[h]=true end end return t end
    w.F.ground=function(x,y) return if w.land(x,y) then 1 else -20 end w.F.deep=function(x,y) return if w.land(x,y) then nil else 0 end
    E.berth=require("../scripts/lib/yl_bring").new(w.F)
    w.S=C.new(E)
    local tick=w.S.tick w.S.tick=function(p,ship,now) return tick(p,ship,now,not w.no) end
    function w.mates() local k,h=0,nil for e,q in w.ents do if q.kind=="ped" and e~="me" then k+=1 h=e end end return k,h end
    return w
end
w=crewed() w.wp=false w.run(3) c("crew: not at once",w.mates()==0) w.run(12) local _,mate=w.mates() c("crew: aboard by himself, off duty",w.mates()==1 and not w.S.busy() and w.seat[mate]~=nil and not said(w,"coming up"))
w.run(120) c("crew: finds other places",w.mates()==1 and w.seat[mate]=="random") w.ents.me.x,w.ents.me.y=w.ents[mate].x,w.ents[mate].y c("crew: ask him when close",w.S.idle("me"))
w.S.order("me","ship",w.now) w.run(12) c("crew: the same man takes the helm",w.ents.ship.driver==mate and w.mates()==1 and not w.S.idle("me"))
w.S.order("me","ship",w.now) w.run(40) c("crew: dismissed, still aboard",not w.S.busy() and w.mates()==1 and w.ents[mate]~=nil and w.seat[mate]~=nil and w.ents.ship.driver==nil)
w.S.stay() w.run(20) c("crew: on call, gone",w.mates()==0 and w.keep.stay==false) w.S.stay() w.run(20) c("crew: always again",w.mates()==1)
w.ents.me.x+=400 w.ents.me.on=nil w.run(5) c("crew: you leave, he is put away",w.mates()==0) w.S.stop() c("crew: nothing left behind",w.count()==2 and next(w.req)==nil)
w=crewed() w.run(3) w.run(6) w.S.stop() c("crew: stopped halfway, all cleaned up",w.mates()==0 and next(w.req)==nil)
w=crewed({refuse={ped=true}}) w.run(60) c("crew: game refuses, no fuss",w.mates()==0 and not w.S.busy())
w=crewed({land=function(x,y) return x>900 end}) w.wp=false w.keep.stay=false c("dock: unknown marina",string.find(w.S.dock("me","ship","berth",0),"No marina")~=nil and not w.S.busy())
w.pump={x=905,y=0,fuel=.5} w.S.dock("me","ship","berth",0) w.run(500)
c("dock: lies near the marina at anchor",w.ents.ship.anchored and w.ents.ship.x>850 and w.ents.ship.x<900 and said(w,"alongside") and not w.S.docking() and w.filled==0)
w=crewed({land=function(x,y) return x>900 end}) w.wp=false w.keep.stay=false w.pump={x=905,y=0,fuel=.5} w.S.dock("me","ship","fuel",0) w.run(500)
c("fuel: at the pump, fills once",w.filled==1 and w.ents.ship.anchored and math.sqrt((w.ents.ship.x-905)^2+w.ents.ship.y^2)<44) c("fuel: already there, fills again",string.find(w.S.dock("me","ship","fuel",w.now),"already")~=nil) w.run(5) c("fuel: twice now",w.filled==2)
w.pump.fuel=.99 c("fuel: full tank",string.find(w.S.dock("me","ship","fuel",w.now),"full")~=nil)
w=crewed({land=function(x,y) return x>900 end}) w.wp=false w.keep.stay=false w.pump={x=905,y=0,fuel=.5} w.ents.other={x=880,y=0,kind="boat",hd=0,v=0,anchored=true} w.S.dock("me","ship","berth",0) w.run(500)
c("dock: keeps clear of another boat",w.ents.ship.anchored and math.sqrt((w.ents.ship.x-880)^2+w.ents.ship.y^2)>14 and said(w,"alongside"))
w=crewed({land=function(x,y) return x>650 end}) w.wp=false w.keep.stay=false w.pump={x=905,y=0,fuel=.5} w.S.dock("me","ship","fuel",0) w.run(500) c("fuel: pump out of reach, says so and waits",w.S.busy() and w.filled==0 and (said(w,"close enough") or said(w,"close as I can")))
w=crewed() w.keep.stay=false w.pump={x=1500,y=0,fuel=.5} w.wp=true w.way={0,900} w.S.dock("me","ship","berth",0) w.run(40) w.way={0,1500} w.run(3) c("dock: a new waypoint goes first",not w.S.docking() and w.last[2]==1500)
w=crewed() w.keep.stay=false w.wp=false w.pump={x=1500,y=0,fuel=.5} w.S.dock("me","ship","berth",0) w.run(40) w.S.halt(w.now) w.run(10) c("dock: stop on the way",w.ents.ship.anchored and w.S.docking()) w.S.halt(w.now) w.run(10) c("dock: and on again",not w.ents.ship.anchored and w.last[1]==1500)
-- Met de routeplanner: om bruggen, land en boten heen, en lopen naar het roer.
local Route=require("../scripts/lib/yl_route")
local function pilot(o)
    local w=crewed(o) w.keep.stay=false
    local G={log=function(s) table.insert(w.said,s) end,bridges=w.bridges or {}}
    G.water=w.F.water G.bed=w.F.ground
    function G.hit(ax,ay,az,bx,by,bz) for k=0,4 do local x,y=ax+(bx-ax)*k/4,ay+(by-ay)*k/4 local u=w.over and w.over(x,y) if u and math.max(az,bz)>=u then return u end end return nil end
    w.E.route=Route.new(G) w.E.route.top(9.5) w.E.boats=function() return w.traffic or {} end w.E.helm=function() return w.helm end
    local n=w.E.N
    w.E.N=function(name,q,...) local a,b,x,y=...
        if string.find(name,"GO_TO_COORD_ANY_MEANS") then w.walks=(w.walks or 0)+1 if not w.nopath then w.walk={a,b,x} end return
        elseif string.find(name,"IS_ENTITY_ON_SCREEN") then return true
        elseif string.find(name,"VEHICLE_TEMP_ACTION") then w.backs=(w.backs or 0)+1 return
        elseif string.find(name,"TASK_ENTER_VEHICLE") then local e,s=w.ents[a],w.ents.ship w.enteredFrom=math.sqrt((e.x-s.x)^2+(e.y-s.y)^2) end
        return n(name,q,...) end
    w.S=C.new(w.E)
    local run=w.run
    function w.run(s) for _=1,s*2 do run(.5) if w.walk then local e=w.ents[w.walk[1]] if e then local dx,dy=w.walk[2]-e.x,w.walk[3]-e.y local d=math.sqrt(dx*dx+dy*dy) if d>.6 then e.x+=dx/d*.6 e.y+=dy/d*.6 end end end
        local s_=w.ents.ship if w.land(s_.x,s_.y) then w.bad="land" end local u=w.over and w.over(s_.x,s_.y) if u and u<9.5 then w.bad="bridge" end
        for _,b in w.traffic or {} do b.x+=b.vx*.5 b.y+=b.vy*.5 if (b.x-s_.x)^2+(b.y-s_.y)^2<(b.r+5)^2 then w.bad="boat" end end end end
    return w
end
w=pilot() w.way={1500,0} w.S.order("me","ship",0) w.run(400) c("route: arrives over open sea",said(w,"arrived") and math.abs(w.ents.ship.x-1500)<70)
w=pilot({over=function(x,y) return if x>600 and x<616 and math.abs(y)<200 then 7 else nil end}) w.way={1200,0} w.S.order("me","ship",0) w.run(600) c("route: round a bridge that is too low",said(w,"arrived") and not w.bad)
w=pilot({land=function(x,y) return math.abs(y)>150 end}) w.over=function(x) return if x>600 and x<616 and not w.open then 7 else nil end w.way={1200,0} w.S.order("me","ship",0)
for _=1,300 do w.run(1) if said(w,"waiting for the bridge") and not w.at then w.at=w.now end if w.at and w.now>w.at+20 then w.open=true end end c("route: waits for a bridge that opens, then under it",w.at~=nil and said(w,"arrived") and not w.bad and said(w,"opens"))
w=pilot({land=function(x,y) return math.abs(y)>150 end,over=function(x) return if x>600 and x<616 then 7 else nil end}) w.way={1200,0} w.S.order("me","ship",0) w.run(700) c("route: stays shut and no other way: says so, at anchor",not w.bad and w.ents.ship.anchored and w.ents.ship.x<600 and said(w,"under that bridge"))
w=pilot({traffic={{x=500,y=0,vx=0,vy=0,r=10}}}) w.way={1200,0} w.S.order("me","ship",0) w.run(400) c("route: round a boat that lies still",said(w,"arrived") and not w.bad)
w=pilot({traffic={{x=700,y=0,vx=-4,vy=0,r=8}}}) w.way={1200,0} w.S.order("me","ship",0) w.run(400) c("route: oncoming boat",said(w,"arrived") and not w.bad)
w=pilot() w.way={1500,0} w.S.order("me","ship",0) w.run(50) w.stuck=true w.run(20) w.stuck=false w.run(5) c("route: held up: backs off",(w.backs or 0)>=1) w.run(400) c("route: and gets there after all",said(w,"arrived"))
w=pilot({helm={0,9,0}}) w.S.order("me","ship",0) w.run(60) c("walks to the helm first, then takes it",(w.walks or 0)>=1 and w.enteredFrom~=nil and w.enteredFrom>7 and w.ents.ship.driver~=nil)
w=pilot({helm={0,9,0},nopath=true}) w.S.order("me","ship",0) w.run(60) c("no way over the deck: gets there all the same",w.ents.ship.driver~=nil)
do local M=require("../scripts/lib/yl_notice") c("messages: what you hear needs no words",M.quiet("Music: Jazz.") and M.quiet("Music off.") and not M.quiet("Tank full.")) end
-- Thuishaven, zwemmen, tanken onderweg en de kaart.
local Chart=require("../scripts/lib/yl_chart") local Moor=require("../scripts/lib/yl_moor") local Bring=require("../scripts/lib/yl_bring")
local function skipper(o)
    local w=pilot(o) w.quay=w.quay or function() return nil end
    w.F.vessels=function() return {} end w.F.deep=function(x,y) return if w.land(x,y) then nil else 0 end
    w.F.ground=function(x,y) return if w.land(x,y) then 1 else -(w.depth or 9) end
    w.E.chart=Chart w.E.berth=Bring.new(w.F)
    w.E.meter=Chart.meter({load=function() return w.rate end,save=function(k) w.rate=k end})
    local q=Moor.new({top=function(x,y) w.felt=(w.felt or 0)+1 return w.quay(x,y) end,deep=function(x,y) return not w.land(x,y) end,free=function() return true end})
    w.E.moor={start=q.start,step=q.step,glide=Moor.glide}
    w.E.push=function(h,x,y,r) local e=w.ents[h] e.x+=x*.05 e.y+=y*.05 e.hd+=r*.05 w.pushed=true end
    w.E.tender=function() w.lowered=true end
    w.E.harbour=function() return w.pump end w.E.fill=function() w.filled=(w.filled or 0)+1 if w.pump then w.pump.fuel=1 end end
    w.S=C.new(w.E) w.wp=false
    return w
end
local function turned(a,b) return math.abs(math.atan2(math.sin(a-b),math.cos(a-b))) end
w=skipper() w.S.dock("me","ship","home",0,{x=900,y=0,hd=.4}) w.run(300) c("home: exactly in our own berth",math.abs(w.ents.ship.x-900)<.6 and math.abs(w.ents.ship.y)<.6 and turned(w.ents.ship.hd,.4)<.06 and w.ents.ship.anchored and said(w,"home again"))
local pier=function(x,y) return x>912 and x<930 and math.abs(y)<60 end
w=skipper({land=pier}) w.quay=function(x,y) return if pier(x,y) then 1.2 else nil end w.pump={x=905,y=0,fuel=.8} w.S.dock("me","ship","berth",0) w.run(400)
c("marina: straight along the quay",w.pushed and w.ents.ship.anchored and math.min(turned(w.ents.ship.hd,0),turned(w.ents.ship.hd,math.pi))<.08 and w.ents.ship.x<907 and w.ents.ship.x>904 and said(w,"alongside"))
w=skipper() w.pump={x=905,y=0,fuel=.8} w.S.dock("me","ship","berth",0) w.run(400) c("marina without a quay: lies where the berth is",w.ents.ship.anchored and said(w,"alongside"))
w=skipper({land=function(x) return x>1000 end}) w.S.dock("me","ship","swim",0,{x=1080,y=0,name="Beach"}) w.run(400) c("swim: anchors off the beach, SeaShark lowered",w.lowered and w.ents.ship.anchored and w.ents.ship.x>700 and w.ents.ship.x<980 and said(w,"good water"))
w.ents.me.on=nil w.ents.me.x=w.ents.ship.x-300 w.run(20) c("swim: he waits while you are away on it",w.S.busy())
w=skipper({land=function(x) return x>1000 end,depth=2}) w.S.dock("me","ship","swim",0,{x=1080,y=0,name="Beach"}) w.run(400) c("swim: too shallow: says so",not w.lowered and w.S.busy() and w.ents.ship.anchored)
w=skipper() w.wp=true w.way={3000,0} w.pump={x=600,y=300,fuel=.08} w.S.order("me","ship",0) w.run(20) c("low on fuel: asks",said(w,"at the pump") and w.S.offer(w.now)) w.S.refuel("me",w.now) w.run(300)
c("then to the pump first",w.filled==1) w.run(400) c("and on to the waypoint",said(w,"fuelled up") or said(w,"Fuelled up")) c("arrives there",math.abs(w.ents.ship.x-3000)<80)
w=skipper({rate=.0002}) w.wp=true w.way={3000,0} w.pump={x=600,y=300,fuel=.4} w.S.order("me","ship",0) w.run(40) c("tank too small for the trip: says so",said(w,"won't make it")) w.run(40) c("no answer: sails on, offer gone",not w.S.offer(w.now) and not w.ents.ship.anchored)
w=skipper() w.wp=true w.way={3000,0} w.pump={x=600,y=300,fuel=.9} w.S.order("me","ship",0) w.run(60) local list=w.S.course() c("course for the map",list~=nil and #list>=2 and math.abs(list[#list][1]-3000)<1 and #Chart.dots(list)<=Chart.MAX and not said(w,"fuel"))
c("phone: how far and how long",string.find(w.S.rows()[1][2],"km")~=nil and string.find(w.S.rows()[1][3],"min")~=nil) w.S.halt(w.now) w.run(3) c("no course while he waits",w.S.course()==nil)
do local m=Chart.meter({load=function() end,save=function() end}) for k=0,60 do m.feed(k*50,0,1-k*50*.0001) end c("learns what a metre takes",m.need(1000)~=nil and math.abs(m.need(1000)-.1)<.02)
 local a=Chart.dots({{0,0},{1000,0}}) local b=Chart.dots({{35,0},{1000,0}}) c("dots stay where they are",a[1][1]==1000 and b[3][1]==a[3][1]) end
do -- Koken.
 local K=require("../scripts/lib/yl_cook") local busy,poses,fit=false,{},0 local at={-1.28,1.7,2.8} local face=0
 local k=K.new({Seats={busy=function() return busy end,rise=function() busy=false end,deck=function(_,_,q) busy=true table.insert(poses,q[1]) return true end},relative=function() return at[1],at[2],at[3] end,heading=function() return face end,heal=function(n) fit=n end,log=function() end})
 at={-1.5,-1.6,1.35} face=math.pi/2 c("cook: on the CB69, facing port",k.near("s","calder","me",{})=="cook") face=-math.pi/2 c("cook: there not facing the gangway",k.near("s","calder","me",{})==nil) at={-1.28,1.7,2.8} face=0
 c("cook: at the hob, facing it",k.near("s","dibnah","me",{})=="cook") face=math.pi c("cook: not with your back to it",k.near("s","dibnah","me",{})==nil) at={0,-6,2.3} face=0 c("grill and bar",k.near("s","dibnah","me",{{k="G",x=0,y=-5,z=1.4}})=="grill" and k.near("s","calder","me",{{k="B",x=0,y=-5,z=1.4}})=="drink" and k.near("s","calder","me",{{k="L",x=0,y=-5,z=1.4}})==nil)
 k.start("cook","s","me",0,0) local m for n=1,80 do m=k.tick("s","me",n*.5) or m end c("cook: chop, bake, eat, fit again",#poses==3 and fit==10000 and m~=nil and not k.busy() and not busy)
 k.start("cook","s","me",0,100) busy=false fit=0 k.tick("s","me",102) c("cook: walked off, no meal",not k.busy() and fit==0) end
print(string.format("%d of %d OK",n-fails,n))
