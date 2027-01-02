-- A hired captain who sails the yacht to the map waypoint while you walk around on board.
-- Without a waypoint, and after arriving, he waits at the helm until you dismiss him.
-- The game's own boat task does the steering. Everything this starts it also stops.
-- He lives aboard: he comes out of the cabin and walks to the helm, and goes back below when you dismiss him.
-- Only when walking fails is he put in the seat. He also brings the yacht to you when you are ashore (S.bring).
-- Game access comes in through E, so the logic can be tested outside the game.
local C={}
C.CRUISE,C.SLOW=13,5 -- metres per second
-- What you can ask for. He still slows down by himself near the shore and the destination.
C.SPEEDS={{"Slow",6},{"Cruise",C.CRUISE},{"Fast",22}}
C.ARRIVE,C.NEAR=45,170 -- metres; the hull itself is 28 m long
-- Where he comes from, out of sight if possible (hull coordinates, measured standing places).
C.CABIN={dibnah={{1.105,-2.16,2.45},{1.09,-4.61,2.4},{1.10,-8.2,2.55}},calder={{2.85,.66,-.36},{.42,2.77,1.61},{1.1,-5.95,1.54}},yakuruna={{.6,-7.6,3.14},{-.9,-7.6,3.14}}}
C.BROUGHT=9 -- metres from the spot, when he brings the yacht
local NONE=string.rep("\0",16)
local GOTO,STYLE,FLAGS=4,786603,7 -- go to a point; calm; stop at the end and at the shore, avoid the shore
function C.new(E)
    local N,F=E.N,E.F
    local S={}
    local t
    local below -- on his way back to the cabin
    -- Off duty he still is aboard: in the cabin, on deck or in a chair (E.rest seats him, E.duty remembers the choice).
    local mate
    local mateAt,since=0,nil
    local function duty() return E.rest~=nil and E.duty~=nil and E.duty.get()~=false end
    -- What he says out loud with a message: the first word that is found in it.
    local crew=E.crew
    local TONE={{"coming up","hello"},{"on my way","hello"},{"to the pump","yes"},{"to the marina","yes"},{"alongside","arrive"},{"arrived","arrive"},{"here she is","arrive"},{"enjoy the view","arrive"},{"that was the tour","arrive"},
        {"I'll be below","bye"},{"dismissed","bye"},{"at the helm","yes"},{"course","yes"},{"show you","yes"},{"sailing on","yes"},{"stopping","yes"},
        {"slowing","yes"},{"cruising","yes"},{"full speed","yes"},{"tour over","yes"}}
    local function voice(text)
        local p=(t and t.ped) or (below and below.ped)
        if not crew or not p or not text then return text end
        for _,q in TONE do if string.find(text,q[1],1,true) then crew.speak(p,q[2],S.now or 0) break end end
        return text
    end
    local function say(text) E.say(text) voice(text) end
    local function alive(h) return h and E.valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h) and not N("ENTITY::IS_ENTITY_DEAD","h->b",h) end
    -- A place asked for by name, or a stop of the tour, goes before the map; a new waypoint goes before that.
    local function target()
        local d=t and t.dest
        if d then
            local x,y
            if N("MAP::IS_WAYPOINT_ACTIVE","->b") then x,y=N("MAP::_GET_WAYPOINT_COORDS","->v3") end
            if type(x)=="number" and type(y)=="number" and (x~=0 or y~=0) and not (d.wx and F.distance(x,y,d.wx,d.wy)<=25) then
                t.dest,t.tour,t.dock=nil,nil,nil
            else return d.x,d.y end
        end
        if not N("MAP::IS_WAYPOINT_ACTIVE","->b") then return end
        local x,y=N("MAP::_GET_WAYPOINT_COORDS","->v3")
        if type(x)=="number" and type(y)=="number" and (x~=0 or y~=0) then return x,y end
    end
    local function gone(h,kind)
        if h and E.valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h) then
            N(if kind=="ped" then "PED::DELETE_PED" else "VEHICLE::DELETE_VEHICLE","buf->",buffer.fromstring(h))
        end
    end
    local function unload()
        if not t.loading then return end
        t.loading=nil
        N("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",E.model)
    end
    local function dismiss()
        if t.request then N("VISE::_CREATE_RELEASE","u32->b",t.request) t.request=nil end
        unload()
        gone(t.ped,"ped")
        t.ped=nil
    end
    function S.busy() return t~=nil end
    function S.is(p) return p~=nil and ((t~=nil and t.ped==p) or (mate~=nil and mate.ped==p)) end
    -- At anchor with him at the helm.
    function S.anchored() return t~=nil and t.anchored==true end
    function S.bringing() return t~=nil and t.bring~=nil end
    local function vanish()
        if below then local b=below below=nil gone(b.ped,"ped") end
        if mate then
            local m=mate
            mate=nil
            if m.request then N("VISE::_CREATE_RELEASE","u32->b",m.request) end
            if m.loading then N("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",E.model) end
            if m.ped then pcall(E.rest.rise,m.ped) gone(m.ped,"ped") end
        end
    end
    local function cabin(ship,n)
        local all=C.CABIN[E.id()] or {{0,-3,3}}
        local pt=all[n or 1] or all[1]
        return {x=pt[1],y=pt[2],floor=pt[3]-1.05}
    end
    -- Back below: from here on he is simply aboard. Without that wish he is gone once nobody looks.
    local function off(seen,now)
        local b=below
        if not duty() or b.fire then return vanish() end
        below=nil
        mate={ped=b.ped,ship=b.ship,phase="idle",at=now,move=now+math.random(60,150)}
        E.rest.settle(b.ship,b.ped,nil,now,if seen then "here" else cabin(b.ship))
    end
    -- Dismissed: up from the helm and back to the cabin. Gone once nobody sees it.
    local function retreat(now)
        local ped,ship=t.ped,t.ship
        t.ped=nil
        vanish()
        below={ped=ped,ship=ship,at=now,look=now}
        if F.driver(ship)==ped then N("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",ped,ship,0,NONE,0,0) end
    end
    local function descend(now)
        local b=below
        if now<b.look then return end
        b.look=now+.25
        if not alive(b.ped) or not alive(b.ship) then return vanish() end
        local pt=(C.CABIN[E.id()] or {{0,-3,3}})[1]
        local x,y,z=F.offset(b.ship,pt[1],pt[2],pt[3])
        local a,c,d=F.at(b.ped)
        local seen=N("ENTITY::IS_ENTITY_ON_SCREEN","h->b",b.ped)==true
        if F.driver(b.ship)==b.ped then
            if now-b.at>8 then vanish() end
            return
        end
        if (F.distance(a,c,x,y)<1.2 and math.abs(d-z)<1.4) or (now-b.at>3 and not seen) or now-b.at>30 then return off(seen,now) end
        if not b.walk or now-b.walk>6 then
            b.walk=now
            N("TASK::TASK_GO_TO_COORD_ANY_MEANS","h,v3,f32,h,b,u32,f32->",b.ped,x,y,z,1,NONE,false,0,0)
        end
    end
    function S.sailing() return t~=nil and t.phase=="sail" end
    -- With now: he walks back below. Without: gone at once (reload, yacht lost).
    function S.stop(message,now)
        if not now then vanish() if crew then crew.clear() end end
        if not t then return end
        if now and t.ped and not t.request and alive(t.ped) and alive(t.ship) and F.aboard(t.ship,t.ped) then
            local ok,err=pcall(retreat,now)
            if not ok then E.log("captain: "..tostring(err)) end
        end
        local ok,err=pcall(dismiss)
        if not ok then E.log("captain cleanup: "..tostring(err)) end
        t=nil
        if message then say(message) end
    end
    -- The next one who comes aboard is the one who stays.
    function S.another(now)
        if not crew then return end
        crew.forget()
        if t then S.stop("Captain: I'll be below.",now)
        elseif mate and mate.ped then
            local m=mate
            mate=nil
            E.rest.rise(m.ped)
            below={ped=m.ped,ship=m.ship,at=now,look=now}
        end
        if below then below.fire=true end
        return if duty() then "Someone else will report for duty." else "Call a captain: whoever comes next stays."
    end
    -- Close to him while he is off duty: ask him to sail.
    function S.idle(p)
        if t or not mate or mate.phase~="idle" or not alive(mate.ped) then return false end
        local a,b,c=F.at(p)
        local x,y,z=F.at(mate.ped)
        return F.distance(a,b,x,y)<1.9 and math.abs(c-z)<1.5
    end
    function S.stay()
        if not E.duty then return end
        E.duty.set(not duty())
        if duty() then mateAt=0 return "The captain stays aboard from now on." end
        if mate then vanish() end
        return "The captain only comes when you call."
    end
    local function serve(p,ship,now,allowed)
        if mate and (mate.ship~=ship or not duty()) then vanish() return end
        if mate and mate.ped and not alive(mate.ped) then
            E.log("captain: no longer aboard, another one comes later")
            mate.ped=nil
            vanish()
            mateAt=now+120
            return
        end
        if mate and ship then
            local x,y=F.at(ship)
            local a,b=F.at(p)
            if F.distance(x,y,a,b)>140 then return vanish() end
        end
        if not mate then
            if t or below or not allowed or not duty() or not ship or now<mateAt or not F.aboard(ship,p) or F.speed(ship)>.85 then since=nil return end
            since=since or now
            if now-since<5 then return end
            mateAt=now+30
            mate={ship=ship,phase="load",at=now,look=0,loading=true}
            N("STREAMING::REQUEST_MODEL","u64->",E.model)
            return
        end
        local m=mate
        if now<(m.look or 0) then return end
        m.look=now+.4
        if m.phase=="load" then
            if now-m.at>40 then return vanish() end
            if not N("STREAMING::HAS_MODEL_LOADED","u64->b",E.model) then return end
            -- Only where you do not see him appear.
            for n,pt in C.CABIN[E.id()] or {{0,-3,3}} do
                local x,y,z=F.offset(ship,pt[1],pt[2],pt[3])
                local a,b,c=F.at(p)
                if math.sqrt((x-a)^2+(y-b)^2+(z-c)^2)>1.5 and N("CAMERA::IS_SPHERE_VISIBLE","v3,f32->b",x,y,z,.9)~=true then
                    local id=N("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",E.model,x,y,z,F.heading(ship))
                    if type(id)~="number" or id==0 then return vanish() end
                    m.request,m.place,m.phase,m.at=id,n,"spawn",now
                    return
                end
            end
        elseif m.phase=="spawn" then
            local state,h=N("VISE::_CREATE_RESULT","u32->i32,h",m.request)
            if state==2 and E.valid(h) then
                N("VISE::_CREATE_RELEASE","u32->b",m.request)
                m.request,m.ped,m.phase=nil,h,"idle"
                N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
                m.loading=nil
                N("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",E.model)
                N("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
                N("ENTITY::RESET_ENTITY_ALPHA","h->",h)
                N("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
                if crew then crew.adopt(h,now) end
                E.rest.settle(ship,h,nil,now,cabin(ship,m.place))
                m.move=now+math.random(40,90)
                E.log("captain: aboard, off duty")
            elseif (state~=1 and state~=2) or now-m.at>30 then return vanish() end
        elseif m.phase=="idle" then
            local still=E.rest.step(m.ped,ship,now)
            local seen=N("ENTITY::IS_ENTITY_ON_SCREEN","h->b",m.ped)==true
            if not still then
                -- Lost his place: at once where he stands, or below when nobody looks.
                E.rest.settle(ship,m.ped,nil,now,if seen and F.aboard(ship,m.ped) then "here" else cabin(ship))
            elseif now>=(m.move or 0) then
                m.move=now+(if not seen and E.rest.settle(ship,m.ped,p,now) then math.random(150,360) else 6)
            end
        end
    end
    local Chart=E.chart
    -- What is left of this trip: metres, seconds, and the part of the tank that takes (nil: not known yet).
    function S.trip()
        if not t or t.phase~="sail" or t.halt or not t.left then return end
        local m=t.left
        if E.route and t.way then m=math.max(m,t.way) end
        local v=C.SPEEDS[t.gear or 2][2]
        return m,m/v+15,E.meter and E.meter.need(m)
    end
    -- For the map: the way he takes. Nil when he is not under way.
    function S.course()
        if not t or t.phase~="sail" or t.halt or not t.x or t.bring then return end
        local x,y=F.at(t.ship)
        local list=E.route and t.lx and E.route.rest(x,y)
        if not list or #list<2 then return end
        if E.route.whole() then list[#list]={t.x,t.y} end
        return list
    end
    -- What the phone shows for this row.
    function S.label()
        if not t then return "Call captain",(if mate and mate.phase=="idle" then "Aboard" else "Free"),"Takes the helm and sails to your map waypoints." end
        return "Dismiss captain",(if t.idle then "Aboard" elseif t.left then string.format("%.1f km",t.left/1000) else "Coming"),"The yacht stops and drops anchor."
    end
    local function aim() return C.SPEEDS[t.gear or 2][2] end
    -- All phone rows: label, value, description, action.
    function S.rows()
        local a,b,d=S.label()
        local rows={}
        if t and t.phase=="sail" then
            table.insert(rows,if t.tour then (if t.halt then {"Continue tour","Waiting","On to the next stop.","captain_stop"} else {"Stop here","Tour","The captain waits at anchor until you say so.","captain_stop"})
                elseif t.idle then {"Sail on","Waiting","Set a waypoint on the map and he leaves.","captain_stop"}
                elseif t.halt then {"Sail on","Stopped","The captain continues to your waypoint.","captain_stop"}
                else {"Stop here","Sailing","The captain waits at anchor until you say so.","captain_stop"})
            local m,s,need=S.trip()
            if m and Chart and not t.tour then
                local fuel=E.harbour and E.harbour()
                fuel=fuel and fuel.fuel
                rows[#rows][2]=Chart.far(m)
                rows[#rows][3]="About "..Chart.time(s).." to go."..(if need then string.format(" Takes %d%% of the tank",math.max(1,math.ceil(need*100)))..(if fuel then string.format(", %d%% left.",math.floor(fuel*100+.5)) else ".") else "")
            end
            table.insert(rows,{"Speed",C.SPEEDS[t.gear or 2][1],"Ask for slow, cruise or fast.","captain_speed"})
        end
        table.insert(rows,{a,b,d,"captain"})
        if E.rest then table.insert(rows,{"Captain on board",if duty() then "Always" else "On call","Lives aboard, also when he is not at the helm.","captain_stay"}) end
        if crew then table.insert(rows,{"Another captain",">","Not your type? Whoever comes next stays.","captain_new"}) end
        return rows
    end
    function S.state() return t~=nil and t.halt~=nil,C.SPEEDS[t and t.gear or 2][1] end
    -- At the helm, so he takes instructions from anywhere aboard.
    function S.hears() return t~=nil and t.phase=="sail" and alive(t.ped)==true end
    -- Close enough to talk to him.
    function S.near(p,reach)
        if not t or t.phase~="sail" or not alive(t.ped) then return false end
        local a,b,c=F.at(p)
        local x,y,z=F.at(t.ped)
        return F.distance(a,b,x,y)<(reach or 1.9) and math.abs(c-z)<1.5
    end
    function S.order(p,ship,now)
        if t then S.stop("Captain: I'll be below.",now) return end
        if not ship then return "Your yacht is not here." end
        if not F.aboard(ship,p) then return "Go aboard first." end
        if F.speed(ship)>.85 then return "Stop the yacht first." end
        t={ship=ship,phase="load",start=now,check=0,tries=0}
        if mate and mate.ship==ship and mate.phase=="idle" and alive(mate.ped) then
            -- He is aboard already: up from where he is, and to the helm.
            E.rest.rise(mate.ped)
            t.ped,t.phase,t.step,mate=mate.ped,"step",now+.5,nil
            voice("on my way")
        elseif below and not below.fire and below.ship==ship and alive(below.ped) then
            -- Still on his way down: he turns round.
            t.ped,t.phase,t.step,below=below.ped,"step",now+.3,nil
        else
            vanish()
            t.loading=true
            N("STREAMING::REQUEST_MODEL","u64->",E.model)
        end
        return if target() then "The captain is on the way." else "On the way. Set a waypoint to sail to."
    end
    -- From the shore: he takes the yacht, lying in open water, to this spot. He was aboard all the time.
    function S.bring(ship,x,y,now)
        if t then S.stop() end
        vanish()
        t={ship=ship,phase="load",start=now,check=0,tries=0,loading=true,bring={x,y}}
        N("STREAMING::REQUEST_MODEL","u64->",E.model)
    end
    -- The next spawn request; false when the game refuses.
    local function ask(kind,model,x,y,z,hd)
        local id=N("VISE::_CREATE_"..kind.."_TRACKED","u64,v3,f32->u32",model,x,y,z,hd)
        t.request=if type(id)=="number" and id~=0 then id else nil
        return t.request~=nil
    end
    -- "wait", "failed", or the new entity.
    local function answer(now)
        local state,h=N("VISE::_CREATE_RESULT","u32->i32,h",t.request)
        if state==2 and E.valid(h) then
            N("VISE::_CREATE_RELEASE","u32->b",t.request)
            t.request=nil
            N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
            return h
        end
        return if state==1 or state==2 then "wait" else "failed"
    end
    -- The place in the cabin that you do not see, or else the one furthest from you.
    local function man(ship,p,now)
        local best,far
        local a,b,c=F.at(p)
        for n,pt in C.CABIN[E.id()] or {{0,-3,3}} do
            local x,y,z=F.offset(ship,pt[1],pt[2],pt[3])
            local d=math.sqrt((x-a)^2+(y-b)^2+(z-c)^2)
            if d>1.5 and N("CAMERA::IS_SPHERE_VISIBLE","v3,f32->b",x,y,z,.9)~=true then best={x,y,z,d,n} break end
            if not far or d>far[4] then far={x,y,z,d,n} end
        end
        if not best and not t.bring and now-t.start<3 then return "wait" end
        best=best or far
        t.place=best[5]
        t.phase="spawn"
        return ask("PED",E.model,best[1],best[2],best[3],F.heading(ship))
    end
    local function enter(ship,now)
        N("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.ped,ship,30000,-1,1,0)
        t.phase,t.start,t.walked="board",now,nil
    end
    -- How far he still is from the helm; nil when nobody knows yet where it is.
    local function toHelm(ship)
        local q=E.helm and E.helm(ship)
        if not q then return end
        local x,y,z=F.offset(ship,q[1],q[2],q[3])
        local a,b,d=F.at(t.ped)
        return F.distance(x,y,a,b),math.abs((d or 0)-(z or 0)),x,y,z
    end
    -- Asked to take a seat from further away, the game now and then simply puts him in it: first walk there.
    local function walk(ship,now)
        local d,up,x,y,z=toHelm(ship)
        if not d or (d<1.9 and up<1.4) then return enter(ship,now) end
        N("TASK::TASK_GO_TO_COORD_ANY_MEANS","h,v3,f32,h,b,u32,f32->",t.ped,x,y,z,1,NONE,false,0,0)
        t.phase,t.start,t.go="cross",now,{at=now,best=d+up*2,since=now,from=d}
    end
    local route=E.route
    -- The last bit into a berth, and coming to you on the shore, are straight lines that were looked at already.
    local function routed() return route~=nil and not t.bring and not (t.dock and t.dock.phase=="in") end
    local function sail(now)
        local x,y,reach=t.x,t.y,if t.bring then 4 else C.ARRIVE*.5
        if routed() then
            if not t.lx then return end
            x,y=t.lx,t.ly
            if not t.last then reach=4 end
        end
        N("TASK::TASK_BOAT_MISSION","h,h,h,h,v3,i32,f32,u32,f32,i32->",t.ped,t.ship,NONE,NONE,x,y,0,GOTO,t.speed,STYLE,reach,FLAGS)
        t.still=now
    end
    -- Off to t.x, t.y: along a way round land, low bridges and other boats when he can look for one.
    local function plot(now)
        t.still=now
        if not routed() then return sail(now) end
        local x,y=F.at(t.ship)
        t.planned=now
        route.start(x,y,t.x,t.y,if t.dock then (if t.dock.phase=="line" or t.dock.phase=="calm" then 12 else 200) else C.ARRIVE*.8)
    end
    local function pace(v)
        if routed() and not t.lx then return end -- no course yet, nothing to slow down
        if t.speed==v then return end
        t.speed=v
        N("TASK::SET_DRIVE_TASK_CRUISE_SPEED","h,f32->",t.ped,v)
    end
    -- A waypoint worth leaving for: not where we are, and not the one he just gave up on.
    local function wish(ship)
        local x,y=target()
        if not x then return end
        local a,b=F.at(ship)
        if F.distance(a,b,x,y)<C.ARRIVE+30 then return end
        if t.skip and F.distance(x,y,t.skip[1],t.skip[2])<=25 then return end
        return x,y
    end
    -- No destination: stay at the helm, at anchor, until there is one.
    local function wait(now,message)
        t.idle,t.halt,t.anchored,t.left,t.dock=true,now,nil,nil,nil
        t.lx,t.gate,t.back,t.swim,t.offer=nil,nil,nil,nil,nil
        if t.speed then pace(0) end -- without a trip there is no task to slow down
        if message then say(message) end
    end
    local function depart(now)
        t.idle,t.halt,t.anchored,t.skip=nil,nil,nil,nil
        F.hold(t.ship,false)
        N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",t.ship,true,true,false)
        t.speed,t.best,t.bestAt,t.tries=aim(),math.huge,now,0
        t.lx,t.gate,t.back,t.aside=nil,nil,nil,nil
        plot(now)
    end
    function S.speed()
        if not t or t.phase~="sail" then return "The captain is not at the helm yet." end
        t.gear=(t.gear or 2)%#C.SPEEDS+1
        return voice("Captain: "..({"slowing down.","cruising speed.","full speed ahead."})[t.gear])
    end
    local nextStop
    function S.halt(now)
        if not t or t.phase~="sail" then return "The captain is not at the helm yet." end
        t.check=0
        if t.tour and t.idle then return nextStop(now) end
        if t.halt then
            if t.dock then depart(now) return voice("Captain: sailing on.") end
            t.skip=nil -- asked for: try a place he gave up on once more
            local x,y=wish(t.ship)
            if x then t.x,t.y=x,y
            elseif t.idle or not t.x then
                t.idle=true
                return "Captain: set a waypoint on the map first."
            end
            depart(now)
            return voice("Captain: sailing on.")
        end
        t.halt=now
        pace(0)
        return voice("Captain: stopping here.")
    end
    local function aimAt(x,y)
        local a,b
        if N("MAP::IS_WAYPOINT_ACTIVE","->b") then a,b=N("MAP::_GET_WAYPOINT_COORDS","->v3") end
        t.dest={x=x,y=y,wx=a,wy=b}
        t.x,t.y,t.skip=x,y,nil
    end
    -- To one of your own places. Hires a captain first when there is none.
    function S.go(p,ship,x,y,name,now)
        local message
        if not t then
            message=S.order(p,ship,now)
            if not t then return message end
        end
        t.tour,t.dock=nil,nil
        local a,b=F.at(ship)
        if F.distance(a,b,x,y)<C.ARRIVE+30 then return "You are already at "..name.."." end
        aimAt(x,y)
        if t.phase~="sail" then return "The captain will take you to "..name.."." end
        depart(now)
        return "Captain: setting course for "..name.."."
    end
    -- How far the water is clear in a straight line, up to "far" metres.
    local function clearWay(x,y,dx,dy,far)
        local d=50
        while d<=far do
            local a,b=x+dx*d,y+dy*d
            local bed=F.ground(a,b)
            if not F.water(a,b) or (bed and bed>-2.5) then return d-50 end
            d+=50
        end
        return far
    end
    -- One leg of the tour: along open water, preferably towards a coast to look at, and not back where we came from.
    local function stop(x,y,seen)
        local best,score
        local turn=math.random()*math.pi*2
        for i=0,11 do
            local a=turn+i*math.pi/6
            local dx,dy=math.cos(a),math.sin(a)
            local far=clearWay(x,y,dx,dy,1000)
            local go=math.min(far-130,800)
            if go>=250 then
                local u,v=x+dx*go,y+dy*go
                local k=go/800+(if far<1000 then 1 else 0)
                for _,q in seen do if F.distance(u,v,q[1],q[2])<350 then k-=2 end end
                -- Room for the hull to both sides as well.
                if clearWay(x-dy*22,y+dx*22,dx,dy,go)>=go-50 and clearWay(x+dy*22,y-dx*22,dx,dy,go)>=go-50 and (not score or k>score) then best,score={u,v},k end
            end
        end
        return best
    end
    nextStop=function(now)
        local r=t.tour
        local x,y=F.at(t.ship)
        r.pause=nil
        local to
        if r.n<3 then
            to=stop(x,y,r.seen)
            if to then r.n+=1 table.insert(r.seen,to) else r.n=3 end
        end
        if not to then
            -- Home: straight when the water allows, otherwise back past the stops.
            local h=r.seen[1]
            local d=F.distance(x,y,h[1],h[2])
            if d<C.ARRIVE+30 then
                t.tour,t.dest,t.idle,t.skip=nil,nil,true,nil
                return voice("Captain: that was the tour. We are back where we started.")
            end
            if #r.seen<=2 or clearWay(x,y,(h[1]-x)/d,(h[2]-y)/d,d)>=d-50 then to=h
            else
                while #r.seen>2 and F.distance(x,y,r.seen[#r.seen][1],r.seen[#r.seen][2])<C.ARRIVE+30 do table.remove(r.seen) end
                to=r.seen[#r.seen]
            end
        end
        aimAt(to[1],to[2])
        depart(now)
        return if r.n>=3 and to==r.seen[1] then "Captain: heading back." else "Captain: on to the next view."
    end
    function S.tour(p,ship,now)
        if t and t.tour then t.tour,t.dest=nil,nil wait(now) return voice("Captain: tour over. We stay here.") end
        if not t then
            local message=S.order(p,ship,now)
            if not t then return message end
        end
        local x,y=F.at(ship)
        t.dest,t.dock=nil,nil
        t.tour={n=0,seen={{x,y}}}
        if t.phase~="sail" then return "The captain will show you around." end
        if not t.idle then wait(now) end
        t.tour.pause=now+2
        return "Captain: sit back, I'll show you around."
    end
    -- To the nearest marina: he looks for a free berth with a clear way in, and lies still there. For fuel close to the pump.
    C.LOOK,C.HOSE=260,32
    local function course(k,name) return if k=="home" then "Captain: setting course for home." elseif k=="swim" and name then "Captain: setting course for "..name.."." elseif k=="fuel" then "Captain: to the pump." else "Captain: to the marina." end
    local function approach(now)
        aimAt(t.dock.x,t.dock.y)
        depart(now)
    end
    function S.dock(p,ship,kind,now,q)
        q=q or (E.harbour and E.harbour())
        if not q then return "No marina known yet. Sail past a boat pump and it is on your map." end
        if kind=="fuel" and q.fuel and q.fuel>.97 then return "The tank is full." end
        if not t then
            local message=S.order(p,ship,now)
            if not t then return message end
        end
        t.tour,t.dest,t.dock,t.resume=nil,nil,{x=q.x,y=q.y,kind=kind,name=q.name,phase="go",home=if kind=="home" then q else nil},nil
        E.log(string.format("captain: to %.0f %.0f for %s",q.x,q.y,kind))
        if t.phase~="sail" then return if kind=="home" then "The captain will take us home." elseif kind=="swim" then "The captain will take us to "..q.name.."." elseif kind=="fuel" then "The captain will take us to the pump." else "The captain will take us to the marina." end
        local x,y=F.at(ship)
        if kind=="fuel" and F.distance(x,y,q.x,q.y)<=C.HOSE+6 then
            aimAt(x,y) -- the waypoint that is set now waits until later
            t.dock=nil
            if not t.halt or not t.idle then wait(now) end
            t.pump=now
            return voice("Captain: alongside the pump already.")
        end
        approach(now)
        return voice(course(kind,q.name))
    end
    function S.docking() return t~=nil and t.dock~=nil end
    -- Every frame while he looks for a berth.
    local function search(now)
        local k=t.dock
        t.still=now
        if k.kind=="swim" then
            local q=E.berth.swimming()
            if q==nil and now-k.at<60 then return end
            if not q then
                E.log("captain: no swimming water found there")
                return wait(now,"Captain: no good water for a swim here. We stay at anchor.")
            end
            E.log(string.format("captain: anchorage at %.0f %.0f, %.0f m deep",q.x,q.y,q.depth))
            k.q,k.phase=q,"calm"
            aimAt(q.x,q.y)
            return depart(now)
        end
        local q
        if k.home and not k.again then
            q=E.berth.straight(k.home,t.ship)
            if not q then
                -- Our own place is taken or shut: another one close by.
                k.again,k.home=0,nil
                E.log("captain: no way into our own berth, looks for another")
                E.berth.start(k.x,k.y,nil,t.ship)
                return
            end
        else q=E.berth.step() end
        if q==nil and now-k.at<60 then return end
        if not q then
            E.berth.stop()
            local fuel=k.kind=="fuel"
            E.log("captain: no berth found there")
            return wait(now,if fuel then "Captain: I can't get close enough to that pump." else "Captain: no room for us here. We stay outside.")
        end
        E.log(string.format("captain: berth at %.0f %.0f, in from %.0f %.0f",q.x,q.y,q.sx,q.sy))
        k.q,k.phase=q,"line"
        aimAt(q.sx,q.sy)
        depart(now)
    end
    -- Returns the speed he should do now, or nil when there is nothing more to do this time.
    local function berthing(now,left)
        local k=t.dock
        if k.phase=="go" then
            local swim=k.kind=="swim"
            if left>(if swim then 320 else C.LOOK) and not k.ended then return aim() end
            k.phase,k.at="look",now
            if swim then local x,y=F.at(t.ship) E.berth.anchorage(x,y,k.x,k.y,t.ship)
            elseif not k.home then E.berth.start(k.x,k.y,if k.kind=="fuel" then C.HOSE else nil,t.ship) end
            return C.SLOW
        elseif k.phase=="look" then return if left<120 then 0 else C.SLOW
        elseif k.phase=="line" then
            if left>22 then return if left>130 then C.CRUISE else C.SLOW end
            if not (if k.q.home then E.berth.straight(k.home,t.ship)~=nil else E.berth.check(k.q,t.ship)) then
                k.home=nil
                k.again=(k.again or 0)+1
                if k.again>2 then wait(now,"Captain: that berth is taken. We stay here.") return end
                E.log("captain: berth no longer free, looks for another")
                k.phase,k.at="look",now
                E.berth.start(k.x,k.y,if k.kind=="fuel" then C.HOSE else nil,t.ship)
                return 0
            end
            k.phase="in"
            aimAt(k.q.x,k.q.y)
            depart(now)
            return 4
        end
        if k.phase=="calm" then
            if left<16 then
                wait(now,string.format("Captain: good water for a swim, %d metres deep.",math.floor(k.q.depth+.5)))
                t.swim=true
                if E.tender then E.tender() end
                return
            end
            return if left<130 then C.SLOW else aim()
        end
        if left<C.BROUGHT or (k.home and left<C.BROUGHT+5) then
            local fuel=k.kind=="fuel"
            if E.moor and not fuel then
                -- The last metres: straight along the quay.
                pace(0)
                k.phase,k.at,k.q="edge",now,nil
                if k.home then k.phase,k.q="glide",k.home
                else local x,y=F.at(t.ship) E.moor.start(x,y,F.heading(t.ship)) end
                return
            end
            wait(now,if fuel then "Captain: alongside the pump." else "Captain: we are alongside. Welcome ashore.")
            if fuel then t.pump=now end
            return
        end
        return if left<45 then 2.5 else 4
    end
    function S.touring() return t~=nil and t.tour~=nil end
    -- Water too shallow just ahead of the bow.
    -- Every frame during those last metres.
    local function alongside(now)
        local k=t.dock
        t.still=now
        local function done(why)
            E.log("captain: "..why)
            wait(now,if k.home then "Captain: home again. We are alongside." else "Captain: we are alongside. Welcome ashore.")
        end
        if k.phase=="edge" then
            local q,why=E.moor.step()
            if q==nil and now-k.at<8 then return end
            if not q and k.last then return done("alongside") end
            if not q then return done("not along a quay: "..tostring(why or "took too long")) end
            E.log(string.format("captain: quay %.1f m off, alongside at %.1f %.1f",q.off,q.x,q.y))
            k.q,k.phase,k.at=q,"glide",now
        end
        local x,y=F.at(t.ship)
        local u,v,w,there=E.moor.glide(x,y,F.heading(t.ship),k.q)
        local d=F.distance(x,y,k.q.x,k.q.y)
        if there and not k.home and not k.twice then
            -- Now that we lie alongside the edge can be felt better: once more, for the last bit.
            k.twice,k.phase,k.at,k.near,k.last=true,"edge",now,nil,k.q
            E.moor.start(x,y,F.heading(t.ship))
            return
        end
        if there or now-k.at>50 then return done(string.format("alongside, %.1f m from the spot after %.0f s",d,now-k.at)) end
        -- Something in between: this is where we lie then.
        if not k.near or d<k.near-.15 then k.near,k.nearAt=d,now end
        if now-k.nearAt>9 and math.abs(w)<.02 then return done(string.format("stays %.1f m from the spot",d)) end
        E.push(t.ship,u,v,w)
    end
    local function shoal(x,y,hd)
        for _,d in (if aim()>C.CRUISE then {30,55,95} else {30,55}) do
            local a,b=x-math.sin(hd)*d,y+math.cos(hd)*d
            local bed=F.ground(a,b)
            if bed and bed>-2.2 then return true end
        end
        return false
    end
    local fuelWatch
    local function giveUp(now,message)
        t.skip={t.x,t.y}
        if t.tour then t.tour.pause=now+10 end
        wait(now,message)
    end
    -- Every frame under way, while he looks at the chart. False: he gave up.
    local function chart(now)
        if not route.busy() then return true end
        local r=route.step()
        if r==nil then
            if not t.lx then t.still=now end
            return true
        end
        if r==false then
            E.log("captain: no way found")
            local left=F.distance(t.x,t.y,F.at(t.ship))
            giveUp(now,if route.low() then "Captain: we don't fit under that bridge, and I see no other way." elseif left<400 then "Captain: this is as close as I can get." else "Captain: I can't find a way there.")
            return false
        end
        t.check,t.leg=0,nil
        return true
    end
    -- Along the way that was found. Returns the most speed that is wise here, or nil when he stops.
    local function follow(now,x,y,ship)
        if t.back then
            t.still=now
            if now<t.back then
                -- The game does not always reverse a boat by itself: then a gentle push astern.
                if now>t.back-4 and F.speed(ship)<1 then N("VEHICLE::SET_VEHICLE_FORWARD_SPEED","h,f32,b->",ship,-2.5,false) end
                return 0
            end
            t.back,t.lx=nil,nil
            plot(now)
        end
        local hd,v=F.heading(ship),F.speed(ship)
        local cap=math.huge
        if E.boats and now>=(t.boatsAt or 0) then t.boatsAt=now+1 route.seen(E.boats(x,y,170)) end
        if not route.busy() and now-(t.planned or 0)>1.5 and (not route.check(x,y) or route.off()>45) then plot(now) end
        local a,b,last=route.leg(x,y)
        if not a then return C.SLOW end
        local off,still,meets=route.ahead(x,y,hd,v)
        if off and meets and not t.aside then
            local u,w=route.dodge(x,y,hd)
            if u then t.aside={u,w,now+9} E.log("captain: a boat comes towards us, keeping clear") end
        end
        if t.aside then
            if now>t.aside[3] or F.distance(x,y,t.aside[1],t.aside[2])<18 then t.aside=nil plot(now)
            else a,b,last=t.aside[1],t.aside[2],false end
        end
        if not t.lx or F.distance(a,b,t.lx,t.ly)>6 or last~=t.last then
            t.lx,t.ly,t.last=a,b,last
            sail(now)
        end
        if last and not route.whole() and F.distance(a,b,x,y)<24 and t.dock and t.dock.phase=="go" then t.dock.ended=true end
        if last and not route.whole() and F.distance(a,b,x,y)<24 and not t.dock then
            giveUp(now,"Captain: this is as close as I can get.")
            return
        end
        local want=math.atan2(-(a-x),b-y)
        local turn=math.abs(math.atan2(math.sin(want-hd),math.cos(want-hd)))
        if t.aside or turn>.5 then cap=C.SLOW elseif not last and F.distance(a,b,x,y)<v*6 then cap=C.SLOW+2 end
        -- A bridge that is too low for us: many of them open for a boat that waits.
        local d,gx,gy=route.gate(x,y)
        if d and not route.busy() then
            cap=math.min(cap,C.SLOW)
            local late=t.gate and now-t.gate or 0
            if d<(if late>14 then 44 else 64) then
                cap=0
                if not t.gate then t.gate=now E.say("Captain: waiting for the bridge.") end
            end
            if t.gate then t.still,t.bestAt=now,now end
            if late>40 then
                t.gate=nil
                route.remember(gx,gy,false)
                plot(now)
            end
        elseif not d then t.gate=nil end
        if off and not (t.aside and off>4) then
            cap=math.min(cap,if off<8 then 0 elseif off<35 then 3 else C.SLOW)
            -- For one that sails we wait a while; for one that lies there we have to go round.
            if cap==0 and not still then t.yield=t.yield or now if now-t.yield<25 then t.still=now end end
        else t.yield=nil end
        return cap
    end
    -- Not enough in the tank for this trip, or nearly empty: he asks once whether to call at the pump first.
    function fuelWatch(now,x,y)
        local q=E.harbour and E.harbour()
        local f=q and q.fuel
        if E.meter then E.meter.feed(x,y,f) end
        if not f then return end
        if f>.5 then t.asked=nil end
        if t.asked or t.tour or t.dock or t.bring then return end
        local m=S.trip()
        local need=E.meter and m and E.meter.need(m)
        if f<.12 or (need and need>f-.03) then
            t.asked,t.offer=true,now+30
            say(if need and need>f then string.format("Captain: we won't make it on this tank, %d%% left. Refuel first?",math.floor(f*100+.5))
                else string.format("Captain: fuel is at %d%%. Shall I call at the pump first?",math.floor(f*100+.5)))
        end
    end
    function S.offer(now) return t~=nil and t.phase=="sail" and t.offer~=nil and now<t.offer and not t.dock and not t.halt end
    function S.refuel(p,now)
        if not S.offer(now) then return end
        local x,y=t.x,t.y
        t.offer=nil
        local message=S.dock(p,t.ship,"fuel",now)
        if t and (t.dock or t.pump) then t.resume={x=x,y=y} end
        return message
    end
    -- Held up: back off, and not that way again.
    local function backOff(now,x,y,ship,left)
        E.log(string.format("captain: held up at %.0f %.0f, %.0f m left: back and another way",x,y,left))
        route.ban(x,y,F.heading(ship))
        N("TASK::TASK_VEHICLE_TEMP_ACTION","h,h,i32,i32->",t.ped,ship,28,5000)
        t.back,t.still=now+5.5,now
    end
    function S.tick(p,ship,now,allowed)
        S.now=now
        if E.learn and ship then E.learn(ship,now) end
        if crew then crew.step(now) end
        if below then descend(now) end
        if E.rest then serve(p,ship,now,allowed) end
        if not t then return end
        if ship~=t.ship then return S.stop() end
        if t.phase=="sail" and t.dock and t.dock.phase=="look" and not t.halt and alive(t.ped) then
            search(now)
            if not t then return end
        end
        if t.phase=="sail" and t.dock and (t.dock.phase=="edge" or t.dock.phase=="glide") and not t.halt and alive(t.ped) and F.driver(ship)==t.ped then
            return alongside(now)
        end
        if t.phase=="sail" and routed() and not t.halt and t.x and alive(t.ped) and not chart(now) then return end
        if now<t.check then return end
        t.check=now+(if t.phase=="sail" then .5 else .1)
        if t.phase=="load" then
            if now-t.start>12 then return S.stop("No captain available.") end
            if not N("STREAMING::HAS_MODEL_LOADED","u64->b",E.model) then return end
            if not man(ship,p,now) then return S.stop("No captain available.") end
        elseif t.phase=="spawn" then
            local h=answer(now)
            if h=="wait" and now-t.start<=30 then return end
            if h=="wait" or h=="failed" then return S.stop("No captain available.") end
            t.ped=h
            unload()
            if crew then crew.adopt(h,now) end
            N("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
            N("ENTITY::RESET_ENTITY_ALPHA","h->",h)
            N("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
            -- The yacht drifted on while he was being made: the place itself, as it lies now.
            local pt=(C.CABIN[E.id()] or {{0,-3,3}})[t.place or 1]
            if pt and not t.bring then
                local x,y,z=F.offset(ship,pt[1],pt[2],pt[3])
                F.move(h,x,y,z,F.heading(ship))
            end
            t.phase,t.start,t.step="step",now,now+1
            if t.bring then t.phase="seat" else say("Captain: coming up.") end
        elseif t.phase=="step" then
            if now<t.step or (crew and crew.dressing() and now-t.start<6) then return end -- first his own face
            if not alive(t.ped) then return S.stop("Your captain did not make it.") end
            if F.aboard(ship,t.ped) then walk(ship,now)
            elseif (t.moved or 0)<2 and #(C.CABIN[E.id()] or {})>1 then
                -- No floor under his feet there: another place below.
                local all=C.CABIN[E.id()]
                t.moved,t.place,t.step=(t.moved or 0)+1,(t.place or 1)%#all+1,now+1
                local pt=all[t.place]
                local x,y,z=F.offset(ship,pt[1],pt[2],pt[3])
                F.move(t.ped,x,y,z,F.heading(ship))
            else
                E.log("captain did not get his footing in the cabin")
                t.phase,t.start="seat",now
            end
        elseif t.phase=="cross" then
            if not alive(t.ped) then return S.stop("Your captain did not make it.") end
            local g=t.go
            local d,up,x,y,z=toHelm(ship)
            if F.driver(ship)==p then t.phase,t.start="seat",now return end
            if not d or (d<1.9 and up<1.4) then
                E.log(string.format("captain: crossed the deck in %.0f s, %.1f m",now-t.start,g.from))
                return enter(ship,now)
            end
            if d+up*2<g.best-.3 then g.best,g.since=d+up*2,now end
            if now-g.since>5 or now-t.start>45 then
                -- He finds no way over the deck: then the rest unseen, when you look elsewhere.
                if not g.lost then g.lost=now E.log(string.format("captain: no way over the deck, still %.1f m and %.1f m up from the helm",d,up)) end
                if N("ENTITY::IS_ENTITY_ON_SCREEN","h->b",t.ped)~=true or now-g.lost>10 then return enter(ship,now) end
            elseif now-g.at>6 then
                g.at=now
                N("TASK::TASK_GO_TO_COORD_ANY_MEANS","h,v3,f32,h,b,u32,f32->",t.ped,x,y,z,1,NONE,false,0,0)
            end
        elseif t.phase=="board" then
            if not alive(t.ped) then return S.stop("Your captain did not make it.") end
            local driver=F.driver(ship)
            if driver==t.ped then
                E.log(string.format("captain takes the helm after %.0f s",now-t.start))
                t.phase,t.start="seat",now
            elseif driver==p then t.phase,t.start="seat",now -- asks for the helm there
            elseif now-t.start>32 then
                local x,y=F.at(ship)
                local a,b=F.at(t.ped)
                E.log(string.format("captain did not reach the helm, %.1f m from the middle",F.distance(x,y,a,b)))
                t.phase,t.start="seat",now
            end
        elseif t.phase=="seat" then
            if not alive(t.ped) then return S.stop("No captain available.") end
            if F.driver(ship)==t.ped then
                N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",ship,true,true,false)
                t.phase="sail"
                if t.bring then
                    aimAt(t.bring[1],t.bring[2])
                    depart(now)
                    return
                end
                if t.dock then
                    approach(now)
                    E.say(course(t.dock.kind,t.dock.name))
                    return
                end
                if t.tour then
                    wait(now,"Captain: sit back, I'll show you around.")
                    t.tour.pause=now+3
                    return
                end
                local x,y=wish(ship)
                if x then
                    t.x,t.y=x,y
                    depart(now)
                    say("Captain: setting course.")
                else wait(now,"Captain: at the helm. Set a waypoint and we'll go.") end
            elseif N("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",ship,-1) then
                N("PED::SET_PED_INTO_VEHICLE","h,h,i32->",t.ped,ship,-1)
                if now-t.start>40 then return S.stop("The captain could not take the helm.") end
            elseif F.driver(ship)==p then
                if not t.told then t.told=true say("Captain: leave the helm and I'll take over.") end
                if now-t.start>40 then return S.stop("Captain dismissed.",now) end
            else return S.stop("The helm is taken.") end
        else
            if not alive(t.ped) then return S.stop("You lost your captain.") end
            if F.driver(ship)~=t.ped then return S.stop(if F.driver(ship)==p then "You have the helm." else "The captain left the helm.",now) end
            if F.aboard(ship,p) then
                t.gone=nil
                if t.bring then
                    -- You are aboard: from here on the usual way, but not off at once to a waypoint that was already set.
                    local d=t.dest
                    t.bring,t.dest=nil,nil
                    if not t.idle then wait(now) end
                    if d and d.wx then t.skip={d.wx,d.wy} end
                end
            elseif t.bring and not t.anchored then
                -- You watch from the shore.
                local a,b=F.at(p)
                if F.distance(a,b,t.bring[1],t.bring[2])>600 then return S.stop() end
            elseif t.anchored then
                -- At anchor you can go for a swim; he waits.
                local x,y=F.at(ship)
                local a,b=F.at(p)
                if F.distance(x,y,a,b)>(if t.bring then 350 elseif t.swim then 500 else 150) then return S.stop("Captain: I'll be below.",now) end
            else
                t.gone=t.gone or now
                if now-t.gone>3 then return S.stop("Captain: man overboard! Dropping anchor.",now) end
            end
            local x,y=F.at(ship)
            local a,b=target()
            if t.halt then
                if t.idle and t.tour then
                    target() -- a new waypoint ends the tour
                    if t.tour and t.tour.pause and now>=t.tour.pause then
                        local message=nextStop(now)
                        if message then say(message) end
                        return
                    end
                elseif t.idle then
                    -- Filled up: on to where we were going.
                    local r=t.resume
                    if r and t.anchored and not t.pump then
                        r.at=r.at or now
                        local h=E.harbour and E.harbour()
                        if (h and h.fuel and h.fuel>.95 and now-r.at>3) or now-r.at>90 then
                            t.resume,t.asked=nil,nil
                            aimAt(r.x,r.y)
                            depart(now)
                            say("Captain: fuelled up. Sailing on.")
                            return
                        end
                    end
                    local u,v=wish(ship)
                    if u then
                        t.resume=nil
                        t.x,t.y=u,v
                        depart(now)
                        say("Captain: setting course.")
                        return
                    end
                else
                    if a then t.x,t.y=a,b end
                    t.left=F.distance(x,y,t.x,t.y)
                end
                if t.pump and t.anchored then t.pump=nil if E.fill then E.fill(ship) end end
                -- Slow down first, then drop the anchor. Engine off: waiting should not cost fuel.
                if not t.anchored and (F.speed(ship)<1.5 or now-t.halt>10) then
                    t.anchored=true
                    F.hold(ship,true)
                    N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",ship,false,true,false)
                    if t.pump then t.pump=nil if E.fill then E.fill(ship) end end
                end
                return
            end
            if a and F.distance(a,b,t.x,t.y)>25 then
                t.x,t.y,t.best,t.bestAt,t.tries=a,b,math.huge,now,0
                t.gate=nil
                plot(now)
                say("Captain: changing course.")
            end
            local left=F.distance(x,y,t.x,t.y)
            t.left=left
            if route and routed() and t.lx and not route.busy() then
                local list,sum=route.rest(x,y),0
                if list then for n=2,#list do sum+=F.distance(list[n][1],list[n][2],list[n-1][1],list[n-1][2]) end end
                t.way=sum
            else t.way=nil end
            fuelWatch(now,x,y)
            local cap=math.huge
            if routed() then
                cap=follow(now,x,y,ship)
                if not cap then return end
            end
            if t.dock then
                local v=berthing(now,left)
                if not v then return end
                v=math.min(v,cap)
                left=F.distance(x,y,t.x,t.y)
                if left<t.best-10 then t.best,t.bestAt=left,now end
                if shoal(x,y,F.heading(ship)) then v=math.min(v,C.SLOW) end
                pace(v)
                if v==0 or F.speed(ship)>.6 then t.still=now end
                if now-t.still>14 then
                    t.tries+=1
                    if t.tries>2 then
                        local fuel=t.dock.kind=="fuel"
                        wait(now,"Captain: this is as close as I can get.")
                        if fuel then t.pump=now end
                        return
                    end
                    if routed() then backOff(now,x,y,ship,left) else sail(now) end
                elseif now-t.bestAt>200 then return wait(now,"Captain: I can't find a way there.") end
                return
            end
            if left<C.ARRIVE and t.tour then
                wait(now,if #t.tour.seen>1 and F.distance(x,y,t.tour.seen[1][1],t.tour.seen[1][2])>C.ARRIVE+30 then "Captain: enjoy the view." else nil)
                t.tour.pause=now+25
                return
            end
            if t.bring and left<C.BROUGHT then
                E.log("yacht brought")
                return wait(now,string.format("Captain: here she is, %d m from you.",math.floor(F.distance(x,y,F.at(p))+.5)))
            end
            if left<C.ARRIVE and not t.bring then return wait(now,"Captain: we have arrived.") end
            if left<t.best-10 then t.best,t.bestAt=left,now end
            pace(math.min(cap,if t.bring and left<45 then 3 elseif left<(if aim()>C.CRUISE then 260 else C.NEAR) or shoal(x,y,F.heading(ship)) then C.SLOW else aim()))
            if F.speed(ship)>1 then t.still=now end
            if now-t.still>12 then
                t.tries+=1
                if t.tries>(if routed() then 4 else 2) then t.skip={t.x,t.y} if t.tour then t.tour.pause=now+10 end return wait(now,"Captain: this is as close as I can get.") end
                if routed() then return backOff(now,x,y,ship,left) end
                E.log(string.format("captain: no movement, %.0f m left, trying again",left))
                sail(now)
            elseif now-t.bestAt>180 then t.skip={t.x,t.y} if t.tour then t.tour.pause=now+10 end return wait(now,"Captain: I can't find a way there.") end
        end
    end
    return S
end
return C
