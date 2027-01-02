-- Leonida Yachts | GTA VI story mode | VISE Luau
-- This script holds it together: what you own, where it is, what you are doing aboard, and every tick in order.
local N=vise.native.call
local F=require("yl_fleet")
local Home=require("yl_home")
local Bank=require("yl_accounts")
local I=require("yl_interior")
local G=require("yl_guest")
local Berth=require("yl_berth")
local Housemate=require("yl_housemate")
local Resident=require("yl_residence")
local Rest=require("yl_rest")
local Lounge=require("yl_lounge")
local TV=require("yl_tv")
local W=require("yl_wardrobe")
local View=require("yl_view")
local Screen=require("yl_screen")
local Phone=require("yl_phone")
local Menu=require("yl_menu")
local Marker=require("yl_marker")
local Actions=require("yl_actions")
local Prompt=require("yl_prompt")
-- From before a reload: the boats that are in the world.
local previous=vise.hot and vise.hot.take()
local fleet,refund=Home.decode(vise.storage.get("berth"))
local data=fleet.boats[fleet.active] -- your yacht as it is saved; ship is the one in the world
local ship,ski=nil,previous and previous.ski
if data and previous then ship=(previous.active==fleet.active and previous.ship) or (previous.parked and previous.parked[data.id]) end
-- A line as subtitle, for when the game cannot show a button.
local subtitle={id=nil,text=nil,till=0}
local quietUntil=0 -- a message is on the screen: no buttons
local function hint(text,now)
    if text==subtitle.text and (not text or now<subtitle.till) then return end
    if subtitle.id then vise.subtitle.clear(subtitle.id) end
    subtitle={id=if text then vise.subtitle.show(require("yl_lang").plain(text),12000) else nil,text=text,till=if text then now+11.7 else 0}
end
local auto=not previous and data and fleet.home and not data.wreck -- start the game aboard
local job,view=nil,nil -- what you are doing; what the phone shows
local moored,slowSince,unsafeSince,savePending=nil,nil,nil,nil
local lastX,lastY
local lastError,freeSince,firstReady
local nextPay,nextMarker,nextPhone,nextSpawn,alpha=0,0,0,0,0
local ASTERN={dibnah=-15.85,calder=-13.6,yakuruna=-17.1} -- open water behind the platform, for the SeaShark
local function model() return data and vise.mm3_64(data.id) end
local function log(s) vise.log("[Leonida Yachts] "..s) end
local phoneState
local ROLL=2.5 -- Zoveel m/s kan het jacht op golven deinen; dat is geen varen
local say
local Seats=require("yl_seats") -- Stoelen
local Washroom=require("yl_washroom")
local Fire=require("yl_fire")
local Freshen=require("yl_freshen")
local Mirror=require("yl_mirror")
local Party=require("yl_party")
local Repair=require("yl_repair")
Seats.others=Party.taken -- no seat where a guest sits
local Talk=require("yl_talk") -- Praten met de kapitein
-- Wie vastzit aan een stoel telt voor de kapitein ook als aan boord.
local crewF=setmetatable({aboard=function(h,p) return Seats.busy(p) or F.aboard(h,p) end},{__index=F})
local crewPoses={0x240964F6,0xA98783F1,0x68AA60CB,0x65591ABB}
local pumpInfo=nil -- Van jacht_tanken.luau, brandstof en de dichtstbijzijnde pomp
-- De kaart van de kapitein (yl_route), en waar op dit schip het roer is: onthouden zodra er iemand vaart.
local Notice=require("yl_notice").new()
local Sea=require("yl_route").game(N,F,function(s) vise.log("[Leonida Yachts] "..s) end)
do
    local keep=vise.storage.get("bridges")
    Sea.bridges={}
    if type(keep)=="table" then for _,q in keep do if type(q)=="table" and type(q[1])=="number" and type(q[2])=="number" and type(q[3])=="number" then table.insert(Sea.bridges,q) end end end
    Sea.save=function(k) pcall(vise.storage.set,"bridges",k) end
end
local Route=require("yl_route").new(Sea)
local helms=vise.storage.get("helms")
if type(helms)~="table" then helms={} end
local helmLook,measured=0,nil
local function learnHelm(h,now)
    if now<helmLook then return end
    helmLook=now+2
    if measured~=h then
        measured=h
        Sea.own(h)
        local z=Sea.height(h)
        Route.reset()
        Route.top(z+.9)
        vise.log(string.format("[Leonida Yachts] captain: this yacht is %.1f m high",z))
    end
    if not data then return end
    local q=F.driver(h)
    if not q or not vise.native.handle_valid(q) or F.speed(h)>6 then return end
    local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,F.at(q))
    local k=helms[data.id]
    if type(x)~="number" or (k and math.abs(k[1]-x)+math.abs(k[2]-y)+math.abs(k[3]-z)<.6) then return end
    helms[data.id]={x,y,z}
    pcall(vise.storage.set,"helms",helms)
    vise.log(string.format("[Leonida Yachts] helm of this yacht at %.1f %.1f %.1f",x,y,z))
end
-- Homestead bewaart elke boot die je bij een van zijn steigers achterlaat, en zet hem later zelf nog eens
-- neer. Een boot die niet te besturen is slaat het over (nagelezen in Homestead 0.5.5). Zolang niemand aan het roer
-- zit is dit jacht dat dus niet; wie gaat zitten, vaart meteen. Je laatste voertuig laten vergeten kan niet:
-- RESET_PED_LAST_VEHICLE en CLEAR_LAST_DRIVEN_VEHICLE doen hier niets (gemeten 2026-12-29).
local barOf,barred,barAt=nil,nil,0
local function bar(h,now)
    if h~=barOf then barOf,barred=h,nil end -- een verkocht jacht blijft dus dicht
    if not h then return end
    if vise.native.handle_valid(F.driver(h)) then
        if barred==false then return end
        N("VEHICLE::SET_VEHICLE_UNDRIVEABLE","h,b->",h,false)
        if barred then
            N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",h,true,true,false)
            vise.log("[Leonida Yachts] helm taken: the yacht can sail")
        end
        barred=false
    elseif not barred or now>=barAt then -- nu en dan opnieuw, als het spel het terugzet
        if not barred then vise.log("[Leonida Yachts] nobody at the helm: other mods leave this yacht alone") end
        barred,barAt=true,now+1
        if N("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",h,true,true)~=false then N("VEHICLE::SET_VEHICLE_UNDRIVEABLE","h,b->",h,true) end
    end
end
local function unbar()
    if barred and F.matches(barOf,model()) then N("VEHICLE::SET_VEHICLE_UNDRIVEABLE","h,b->",barOf,false) end
    barOf,barred=nil,nil
end
-- De koers op de kaart, het aanleggen langs een kade, en de SeaShark die de kapitein laat zakken.
local Course=require("yl_chart")
local chart=Course.new({N=N,map=vise.gameui.map,key=function(s) return vise.gameui.text_key(s) end,free=function(k) vise.gameui.text_key_release(k) end,log=function(s) vise.log("[Leonida Yachts] "..s) end})
local nextCourse=0
local Moor=require("yl_moor")
local Quay=Moor.new({
    top=function(x,y) local w=F.water(x,y) or 0 local z=Sea.hit(x,y,w+6,x,y,w+.35) return if z then z-w else nil end,
    deep=function(x,y) local w=F.water(x,y) local bed=F.ground(x,y) return w~=nil and not (bed and bed>w-1.7) end,
    free=function(x,y,hd)
        for _,b in Sea.boats(x,y,45) do
            local dx,dy=b.x-x,b.y-y
            local a=math.clamp(dy*math.cos(hd)-dx*math.sin(hd),-Moor.LONG,Moor.LONG)
            if F.distance(b.x,b.y,x-math.sin(hd)*a,y+math.cos(hd)*a)<Moor.SIDE+math.min(b.r,3)+.5 then return false end
        end
        return true
    end})
local tender=nil
local captain=require("yl_captain").new({N=N,F=crewF,
    rest={step=function(q,h,now) return Seats.busy(q) and Seats.step(q,h,now)~="stop" end,rise=function(q) Seats.rise(q) end,
        settle=function(h,q,p,now,at)
            if at=="here" then Seats.rise(q) return Seats.deck(h,q,crewPoses,now) end
            local s,stand=at,true
            if not s then s,stand=Seats.random(h,q,p,now) end
            if not s then return false end
            Seats.rise(q)
            if stand then return Seats.deck(h,q,crewPoses,now,s) end
            return Seats.sit(h,q,s,now,true)
        end},
    duty={get=function() return vise.storage.get("captainstays") end,set=function(v) pcall(vise.storage.set,"captainstays",v) end},
    route=Route,boats=function(x,y,r) return Sea.boats(x,y,r) end,
    helm=function() return data and helms[data.id] end,learn=function(h,now) learnHelm(h,now) end,
    chart=Course,meter=Course.meter({load=function() return vise.storage.get("fuelrate") end,save=function(k) pcall(vise.storage.set,"fuelrate",k) end}),
    moor={start=Quay.start,step=Quay.step,glide=Moor.glide},tender=function() tender={} end,
    push=function(h,x,y,w)
        local _,_,z=N("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",h,-1)
        N("ENTITY::SET_ENTITY_VELOCITY","h,v3->",h,x,y,math.clamp(z or 0,-1,1))
        N("ENTITY::SET_ENTITY_ANGULAR_VELOCITY","h,v3->",h,0,0,w)
    end,
    berth=require("yl_bring").new(F),harbour=function() return pumpInfo end,
    fill=function(h) vise.events.emit("jacht_tank_vul",{schip=(string.gsub(h,".",function(c) return string.format("%02x",string.byte(c)) end))}) end,
    valid=vise.native.handle_valid,model=vise.mm3_64("s_m_x_aa_yachtcaptainmid_00"),id=function() return data and data.id end,
    say=function(text) say(text) end,log=function(text) vise.log("[Leonida Yachts] "..text) end,
    crew=require("yl_crew").new({N=N,valid=vise.native.handle_valid,model=vise.mm3_64("s_m_x_aa_yachtcaptainmid_00"),log=function(text) vise.log("[Leonida Yachts] "..text) end,
        load=function(k) return vise.storage.get(k) end,save=function(k,q) pcall(vise.storage.set,k,q) end})}) -- Kapitein
local homeBerth=nil
local function lower(now)
    local t=tender
    if not t then return end
    t.since=t.since or now
    if not t.at and now-t.since>60 then tender=nil return end
    if not ship or not captain.anchored() or (t.at and now-t.at>20) then
        if t.at then vise.log("[Leonida Yachts] SeaShark not lowered") end
        if not ship or t.at or not captain.busy() then tender=nil end
        return
    end
    if ski and F.live(ski,F.ski) then
        local a,b=F.at(ski)
        local x,y=F.at(ship)
        if not F.empty(ski) or F.distance(a,b,x,y)<30 then tender=nil return end
        F.retire(ski,F.ski)
    end
    if not t.at then
        t.at,ski=now,nil
        t.x,t.y=F.offset(ship,3.2,ASTERN[data.id],0)
        t.hd,t.model=F.heading(ship)+math.pi,F.ski
        N("STREAMING::REQUEST_MODEL","u64->",t.model)
    end
    if not N("STREAMING::HAS_MODEL_LOADED","u64->b",t.model) then return end
    if not t.requested then
        if not F.queue(t,now) then tender=nil vise.log("[Leonida Yachts] no room for the SeaShark") end
        return
    end
    local h=F.collect(t)
    if h then
        ski,tender=h,nil
        N("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",F.ski)
        vise.log("[Leonida Yachts] SeaShark lowered")
        say("The SeaShark is ready, behind the yacht.")
    end
end
local bringer=require("yl_bring").new(F) -- Het jacht naar je toe
local bring,pin=nil,nil -- Onderweg naar jou; anker op verzoek
local lastHd,nextSave,savedX,savedY,vanished=nil,0,nil,nil,{} -- Plek onderweg, verdwenen romp
local Places=require("yl_places")
local places=Places.clean(vise.storage.get("places"))
homeBerth=Places.home(vise.storage.get("homeberth"))
local Cook=require("yl_cook")
local cook -- Koken en drinken
Seats.crew=captain.is
local extra=require("yl_extra").new({N=N,F=F,Radio=require("yl_radio"),joaat=vise.joaat,id=function() return data and data.id end,sails=function(h) return vise.native.handle_valid(F.driver(h)) end,log=function(s) vise.log("[Leonida Yachts] "..s) end,
    load=function() return vise.storage.get("onboard") end,save=function(s) pcall(vise.storage.set,"onboard",s) end})
local TVset=require("yl_tvset").new({N=N,F=F,valid=vise.native.handle_valid,joaat=vise.joaat,find=function(h,q) return TV.find(h,q) end,channels=require("yl_tvset").CHANNELS,
    log=function(s) vise.log("[Leonida Yachts] "..s) end}) -- De tv die gewoon aan staat
local decorating=false -- Jacht_inrichten.luau is open
local landSleep,toYacht,inCamper=false,false,false -- zie het blok boven on_tick
function say(s)
    hint(nil)
    if s then quietUntil=N("MISC::GET_GAME_TIMER","->i32")/1000+3.8 end
    Notice.show(s)
    if s then log(s) end
end
local function save() return Bank.write(fleet) end
-- Docked = stilgelegd en geankerd. Dan ligt het schip daar aantoonbaar, ook al is het er langs een steiger
-- te ondiep voor de dieptecontrole; die weigerde zulke plekken zonder iets te zeggen.
local function remember(docked)
    if not ship or not data then return false end
    local x,y,z=F.at(ship)
    local hd=F.heading(ship)
    if math.abs(z)>3 then return false end
    local deep=F.deep(x,y,hd,true)~=nil
    if not deep and not docked then return false end
    local a,b,c,d=data.x,data.y,data.hd,data.docked
    data.x,data.y,data.hd,data.docked=x,y,hd,docked==true
    if docked then log(string.format("berth kept: %.1f %.1f, %s",x,y,if deep then "open water" else "at a dock or in shallow water")) end
    if save() then return true end
    data.x,data.y,data.hd,data.docked=a,b,c,d
    return false
end
local function close()
    view=nil
    Phone.close()
end
local function align() N("CAMERA::_CUT_GAMEPLAY_CAM_TO_RELATIVE_HEADING_AND_PITCH","f32,f32->",0,-.13) end -- look ahead
local safe
local Bed=require("yl_bed") -- Slapen met de bedscene van het spel, zie yl_bed
local night,saveAt
local tvRelease=0
-- Ends what you are doing, wherever it was, and gives back everything that was asked for it.
local function finish(message)
    local t=job
    job=nil
    Prompt.clear()
    if t then
        if t.kind=="locker" and not t.opens then W.cool() end
        if night.busy() then pcall(night.stop) end
        Actions.clear(t)
        if t.berth then
            local up=t.berth.pose and safe(t.p)==t.who
            pcall(Rest.stop,t)
            if up then align() end
        end
        if t.sat or t.tv then tvRelease=N("MISC::GET_GAME_TIMER","->i32")/1000+.38 end
        pcall(TV.stop,t)
        if t.focus then pcall(N,"STREAMING::CLEAR_FOCUS","->") end
        if t.loading then pcall(N,"STREAMING::LOAD_SCENE_STOP","->") end
        if t.request then pcall(N,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.model) end
        pcall(View.stop,t)
    end
    if message then say(message) end
end
-- Whom you play, or nil while you cannot do anything: a mission, a switch, a fight, the police.
function safe(p)
    if not vise.native.handle_valid(p) or N("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b") then return nil end
    local player=N("PLAYER::GET_PLAYER_INDEX","->i32")
    local who=N("PLAYER::_GET_PLAYER_CHARACTER_HASH","i32->u32",player)
    if not Home.protagonists[who] or not N("PLAYER::IS_PLAYER_PLAYING","i32->b",player) then return nil end
    for _,name in {"ENTITY::IS_ENTITY_DEAD","PED::IS_PED_SHOOTING","PED::IS_PED_IN_MELEE_COMBAT","PED::IS_PED_RAGDOLL"} do if N(name,"h->b",p) then return nil end end
    for _,name in {"ANIMSCENE::_IS_CUTSCENE_PLAYING","CAMERA::IS_SCREEN_FADED_OUT","VISE::_IS_MISSION_ACTIVE"} do if N(name,"->b") then return nil end end
    if N("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",p)~=0 or N("PLAYER::IS_PLAYER_BEING_ARRESTED","h,b->b",p,true) then return nil end
    local bag=N("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED","h->i32",p) -- not there while the game still loads
    return if bag~=0 and bag~=-1 and N("INVENTORY::_INVENTORY_GET_INVENTORY_IS_VALID","i32->b",bag) then who else nil
end

-- Buying, selling, restoring. Returns what to say about it.
local function trade(action,id,p)
    local def=Home.models[id]
    if not def then return "Unknown yacht." end
    local cost
    if action=="buy" then
        if data then return "Sell your current yacht first." end
        cost=def.price
    elseif not data or data.id~=id then return "Ownership changed."
    elseif action=="restore" then
        if ship or not data.wreck then return "Your yacht is available." end
        cost=def.price/10
    elseif action~="sell" then return
    else
        if F.inVehicle(p) or N("PED::IS_PED_SWIMMING","h->b",p) or F.aboard(ship,p) then return "Sell from shore." end
        captain.stop() -- also one who is off duty aboard
        if ship and (F.speed(ship)>.85 or not F.empty(ship)) then return "Yacht is occupied." end
        cost=-Home.worth(id)
    end
    local after=Home.decode(nil)
    if action~="sell" then
        after.active,after.boats[id]=id,Home.new(id)
        after.home=action=="restore" and fleet.home
    end
    local ok,why=Bank.transaction(after,cost)
    if not ok then return why or "Could not save your yacht." end
    fleet,data=after,after.boats[after.active]
    auto,moored,slowSince,unsafeSince,savePending,lastX,lastY=false,nil,nil,nil,nil,nil,nil
    nextSpawn,nextMarker=0,0
    captain.stop()
    Resident.release()
    Housemate.clear()
    Berth.clear()
    Marker.clear()
    if ship then F.retire(ship,vise.mm3_64(id)) end
    if ski then F.retire(ski,F.ski) end
    ship,ski=nil,nil
    Menu.home(view,fleet)
    if action=="sell" then return "Sold for $"..(-cost).."." end
    return (if action=="buy" then "Purchased." else "Restored.").." See yacht map icon."
end

-- Waar je ligt in de bedscene van het spel; nil als die hier niet kan. Dan gaat het op de oude manier.
local function bedSpot(action,p)
    if not ship or captain.busy() or F.speed(ship)>.85 or vise.native.handle_valid(F.driver(ship)) then return end -- een lege stoel is geen nil
    if action=="rest" and data.id=="dibnah" and I.layout.dibnah.bed then
        local b=Berth.double
        return Bed.spot(b.at,b.yaw,b.mattress)
    elseif action=="lie" then
        local s=Seats.near(ship,p)
        local m=Seats.mattress(s)
        return if m then {x=s.x,y=s.y,z=s.floor+m[1],hd=s.hd} else nil
    end
end
local function begin(action,p,who,now)
    local t={kind=action,p=p,who=who,start=now,wake=7,limit=now+29}
    local spot=bedSpot(action,p)
    if spot then
        F.anchor(ship,true) -- lukt dat niet: de bedscene zet het jacht zelf vast
        local x,y,z=I.relative(ship,p)
        local hour,wake=N("CLOCK::GET_CLOCK_HOURS","->i32"),1
        for i,w in Home.wakes do if w>=hour+4 then wake=i break end end
        if night.start(ship,p,spot,{x,y,z,F.heading(p)-F.heading(ship)},wake) then t.native=action t.kind="rest" else log("bed: the scene is not available, the old way") end
    end
    if action=="lie" and not t.native then return Seats.sit(ship,p,Seats.near(ship,p),now) and nil end
    if action=="screen" then -- Een zelf neergezette tv
        t.station=extra.screen(ship,p)
        if not t.station then return end
        t.kind="tv"
    end
    if action=="locker" then
        -- Het kledingscherm staat stil in de wereld; een varend jacht vaart eronder vandaan, en jij ligt in zee.
        if captain.busy() or F.speed(ship)>.85 then return "Stop the yacht first." end
        if not W.ready(p,now) then return end
        W.waitOutside(p,who,ship,data.id)
        local room=I.layout[data.id]
        t.hd=F.heading(ship)+(Home.protagonists[who]=="Jason" and room.jasonAngle or room.closet[4])
        t.limit=now+3.8
        N("TASK::TASK_ACHIEVE_HEADING","h,f32,i32->",p,t.hd,1900)
    elseif action=="ski" then
        if ski and not F.empty(ski) then return "The SeaShark is in use." end
        if ski then F.retire(ski,F.ski) end
        ski=nil
        local q=G.partner(p,who)
        if q and F.aboard(ship,q) then t.guest=q end
        t.x,t.y=F.offset(ship,0,ASTERN[data.id],0) -- behind it: beside it can be a narrow gap to another boat
        t.hd,t.model=F.heading(ship)+math.pi,F.ski
    end
    if (action=="rest" or action=="sleep" or action=="tv" or action=="ski") and not captain.busy() then Resident.release() end
    say(nil)
    job=t
    log("Started "..action)
end
local function heal(p,amount)
    local has,most=N("ENTITY::GET_ENTITY_HEALTH","h->i32",p),N("ENTITY::GET_ENTITY_MAX_HEALTH","h,b->i32",p,false)
    if most<=0 or most>=10000 or has>=most then return end
    N("ENTITY::SET_ENTITY_HEALTH","h,i32,h,b,b->",p,math.min(most,has+amount),p,false,false)
end
-- A night aboard, however you lay: the clock to that hour, both of you rested, and the yacht is where you live.
local function slept(p,who,wake,partner)
    local minutes=Home.untilWake(N("CLOCK::GET_CLOCK_HOURS","->i32"),N("CLOCK::GET_CLOCK_MINUTES","->i32"),wake)
    N("CLOCK::ADD_TO_CLOCK_TIME","i32,i32,i32->",math.floor(minutes/60),minutes%60,0)
    if p then
        heal(p,10000)
        local q=partner or G.partner(p,who)
        if q and (partner or F.aboard(ship,q)) then heal(q,10000) end
    end
    fleet.home=true
    pcall(vise.events.emit,"slaapplek_jacht",{jacht=true})
    if not remember() and not save() then savePending=true end
end
do -- De bedscene
    local said
    pcall(function() vise.events.on("yacht_bed_says",function(d) said=if type(d)=="table" then d.r else nil end) end)
    night=Bed.new({N=N,hand=vise.joaat("SKEL_R_Hand"),wakes=Home.wakes,offset=F.offset,heading=F.heading,move=F.move,log=log,
        emit=function(q) said=nil pcall(vise.events.emit,"yacht_bed",{q=q}) return said end,
        read=function(at,n) local ok,b=pcall(function() return vise.memory.read(at,n) end) return if ok then b else nil end,
        phone=function() return vise.gameui.phone.is_open()==true end,
        exists=function(h) return h~=nil and vise.native.handle_valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true end,
        may=function()
            if N("VISE::_IS_MISSION_ACTIVE","->b") then say("Not during a mission.") return false end
            if N("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",N("PLAYER::PLAYER_PED_ID","->h"))~=0 then say("Lose the police first.") return false end
            return true
        end,
        night=function(wake)
            local t=job
            if t then t.wake=wake end
            slept(t and t.p,t and t.who,wake)
        end})
end
-- Een nacht in bed bewaart het spel, net als in een huis.
local function keepGame(who,now)
    if not saveAt or now<saveAt then return end
    saveAt=nil
    if who and not N("VISE::_IS_MISSION_ACTIVE","->b") then log("save asked for: "..tostring(N("MISC::_REQUEST_SCRIPT_SAVE","->b"))) end
end
local function bedtime(t,p,now,dt)
    if p~=t.p or not ship or N("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b") then return finish() end
    local why=night.tick(dt)
    if not why then return end
    local lie=t.native=="lie"
    t.native=nil
    if why=="fail" then -- de scene kwam niet: de oude manier
        if lie then finish() Seats.sit(ship,p,Seats.near(ship,p),now) return end
        t.start,t.limit=now,now+29
        return
    end
    align()
    if why=="slept" then saveAt=now+3 end
    finish(if why=="slept" then string.format("Rested aboard. %02d:00",t.wake) else nil)
end
cook=Cook.new({Seats=Seats,relative=function(h,p) return I.relative(h,p) end,heading=function(h,p) return F.heading(p)-F.heading(h) end,
    heal=function(k) heal(N("PLAYER::PLAYER_PED_ID","->h"),k) end,log=function(s) vise.log("[Leonida Yachts] "..s) end})
-- Sailing away under it, or too rough: then it stops. With a captain aboard the yacht may sail on (t.sailing).
local function rough(t) return not ship or (F.speed(ship)>ROLL and not t.sailing) end
local function room() return I.layout[data.id] end
-- Asleep in the old way: lie down (t.lie), lying (t.bedside), the night (t.rest), up again.
local function sleep(t,now)
    if not t.lie and t.berth then log(string.format("sleep: pose %s, yacht %.1f m/s",tostring(Rest.seated(t)),F.speed(ship))) end
    if rough(t) or F.inVehicle(t.p) then return finish("Rest interrupted.") end
    if not t.lie then
        if not (t.berth or F.aboard(ship,t.p)) or not Rest.start(t,ship,data.id,G.partner(t.p,t.who)) then
            return finish(if room().bed then "Bed unavailable." else "No clear couch on this yacht.")
        end
        t.lie=now
        return
    end
    if t.rest then
        if now-t.rest<(if t.sat then 3.65 else 2.5) then return end
        View.start(t,ship,F,room())
        if not Rest.rise(t,now) then finish() end
        return
    end
    local lies=Rest.ready(t)
    if not t.bedside then
        if now-t.lie>12 then
            Rest.stop(t)
            return finish("Couldn't settle down.")
        end
        if lies and now-t.lie>.65 then
            t.bedside=now
            View.start(t,ship,F,room())
        end
    elseif not lies then
        Rest.stop(t)
        finish("Rest interrupted.")
    elseif now-t.bedside>=3.6 then
        View.start(t,ship,F)
        slept(t.p,t.who,t.wake,t.berth.q)
        t.rest=now
    end
end
local function television(t,now)
    if rough(t) or not (t.berth or F.aboard(ship,t.p)) then return finish() end
    if not t.tv then
        TVset.stop()
        if not TV.start(t,ship,t.station or room()[t.kind],now) then return finish("TV unavailable.") end
        t.limit=now+1800
    end
    local done,message,up=TV.step(t,now)
    if up and Rest.rise(t,now) then
        TV.stop(t)
        View.start(t,ship,F,room())
    elseif done then finish(message) end
end
-- The small things: done at once, if you still stand there.
local function service(t)
    local what=if rough(t) or not F.aboard(ship,t.p) then nil else I.near(ship,data.id,t.p)
    if what~=t.kind then return finish() end
    if what=="rinse" then
        N("PED::CLEAR_PED_BLOOD_DAMAGE","h,b->",t.p,false)
        N("PED::CLEAR_PED_ENV_DIRT","h->",t.p)
        N("PED::CLEAR_PED_WETNESS","h->",t.p)
        return finish("Rinsed off.")
    end
    finish()
end
-- Brings a boat into the world: the place loaded when it is far off, then the model, then the boat itself.
-- True when there is nothing (left) to bring.
local function stream(t,now)
    local x,y=F.at(t.p)
    if not t.background and not t.loading and F.distance(t.x,t.y,x,y)>110 then
        if N("STREAMING::IS_LOAD_SCENE_ACTIVE","->b") then return false end
        t.loading=N("STREAMING::LOAD_SCENE_START_SPHERE","v3,f32,i32->b",t.x,t.y,2,70,0)
        if not t.loading then return false end
        if t.kind=="wake" then -- you go there at once: then the ground must be solid too
            N("STREAMING::SET_FOCUS_POS_AND_VEL","v3,v3->",t.x,t.y,2,0,0,0)
            t.focus=true
        end
    end
    N("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",t.x,t.y,2)
    if t.model and not t.request then
        t.request=true
        N("STREAMING::REQUEST_MODEL","u64->",t.model)
    end
    if t.loading and not N("STREAMING::IS_LOAD_SCENE_LOADED","->b") then return false end
    if not t.model then return true end
    if not N("STREAMING::HAS_MODEL_LOADED","u64->b",t.model) then return false end
    if not t.requested then
        if not F.queue(t,now) then finish(if t.background then nil else "Berth blocked. Try again in a moment.") end
        return false
    end
    local h=F.collect(t)
    if not h then return false end
    local small=t.model==F.ski
    if small then ski=h else ship=h end
    t.modelLoaded,t.settle=true,now+.85
    log("Claimed "..(if small then "SeaShark" else Home.models[data.id].title))
    return false
end

-- What you are doing, one function each: (t, p, who, now)
local DO={}
-- Turning to the wardrobe, and then it opens.
function DO.locker(t,p,who,now)
    local why=if not ship then "no yacht" elseif captain.busy() or F.speed(ship)>ROLL then "the yacht sails" elseif not F.aboard(ship,p) then "not aboard"
        elseif I.near(ship,data.id,p)~="locker" then "walked away" elseif vise.input.pad_is_down("B") or vise.input.just_pressed("BACKSPACE") then "called off" else nil
    if why then log("wardrobe: stopped, "..why) return finish() end
    local age=now-t.start
    W.warm(now)
    if age<.36 then return end
    local facing=math.cos(F.heading(p)-t.hd)
    local good=facing>.996 or (t.retry and now-t.retry>.6 and facing>.986)
    if not good and age>1 and facing>.9 then
        N("ENTITY::SET_ENTITY_HEADING","h,f32->",p,t.hd) -- stopped a few degrees short: the last bit ourselves
        good=true
    elseif not good and age>3.1 then log(string.format("wardrobe: stopped, does not turn to it (%.3f)",facing)) return finish() end
    if good then
        t.opens=true
        finish()
        W.open(p,now,ship,data.id,who)
    elseif not t.retry and age>1.25 then
        t.retry=now
        N("TASK::TASK_ACHIEVE_HEADING","h,f32,i32->",p,t.hd,1400)
    end
end
function DO.rest(t,_,_,now)
    if t.confirmed then
        if now-t.confirmed>=.43 then t.kind,t.start="sleep",now end
        return
    end
    local over=Lounge.step(t,ship,now)
    if not over then return end
    log(string.format("rest ends: %s after %.1f s, yacht %.1f m/s, %s",tostring(over),now-t.start,if ship then F.speed(ship) else 0,Rest.why(t)))
    if over=="rise" and Rest.rise(t,now) then
        Actions.clear(t)
        View.start(t,ship,F,room())
    else finish(if over=="unavailable" then "Rest unavailable." else nil) end
end
function DO.sleep(t,_,_,now) sleep(t,now) end
function DO.tv(t,_,_,now) television(t,now) end
DO.upper=DO.tv
-- A boat that has to come; then what it came for.
local function arrived(t,now)
    if not t.modelLoaded and not stream(t,now) then return false end
    return job==t and not (t.settle and now<t.settle)
end
function DO.ski(t,p,who,now)
    if not arrived(t,now) then return end
    if not ship or not ski or not F.aboard(ship,p) or F.speed(ship)>.85 then return finish("Launch cancelled.") end
    if t.guest and (t.guest~=G.partner(p,who) or not G.seat(ski,t.guest)) then return finish("Wait for your partner before launch.") end
    finish(if F.helm(ski,p) then "SeaShark ready." else "Could not board the SeaShark.")
end
function DO.spawn(t,_,_,now) if arrived(t,now) then finish() end end
-- The game starts aboard.
function DO.wake(t,p,who,now)
    if not arrived(t,now) then return end
    if not ship or t.background then return finish() end
    if t.landed then
        if now-t.landed<1.4 then return end
        if F.aboard(ship,p) then
            Resident.tick(p,who,ship,data.id,true,now,true)
            return finish()
        end
        F.move(p,t.origin[1],t.origin[2],t.origin[3],t.origin[4])
        return finish("Home unavailable.")
    end
    if not fleet.home or F.speed(ship)>.8 or not F.vacant(ship) or not F.unlocked(ship) then return end
    local plan=room()
    local at=plan.cabin
    local x,y,z=F.offset(ship,at[1],at[2],plan.floor)
    N("STREAMING::REQUEST_ADDITIONAL_COLLISION_AT_COORD","v3->",x,y,z)
    if not I.surface(ship,p,at[1],at[2],plan.floor,.82) then t.floored=nil return end
    t.floored=t.floored or now
    if now-t.floored<.3 then return end -- the floor is there, and stays there
    local a,b,c=F.at(p)
    t.origin,t.landed={a,b,c,F.heading(p)},now
    I.place(ship,data.id,p,"cabin")
end
-- Getting up, and the moment after.
local function rising(t,now)
    if t.rising then
        if rough(t) or not t.berth then return finish() end
        TV.consume()
        if not Rest.standing(t,now) then return end
        Rest.stop(t)
        View.stop(t)
        if not t.rest then
            align()
            return finish()
        end
        Resident.tick(t.p,t.who,ship,data.id,true,now,true)
        t.rising,t.woke=nil,now
    elseif now-t.woke>=.26 then
        align()
        finish(string.format("Rested aboard. %02d:00",t.wake))
    end
end
local function update(t,p,who,now,dt)
    if t.native then return bedtime(t,p,now,dt) end
    if not t.background and captain.busy() then t.sailing=true end
    if ship then
        local looks=t.kind=="rest" and t.lounging and not t.rising
        if looks then View.look(t,now) end
        if looks or t.sailing then View.follow(t,ship,F) end
    end
    if who==nil or who~=t.who or p~=t.p then
        if t.kind=="locker" then log("wardrobe: stopped, "..(if who then "somebody else" else "you are not free")) end
        return finish()
    end
    if now>t.limit then return finish(if t.background or t.tv or t.sat then nil else "Yacht unavailable.") end
    if F.inVehicle(p) and not t.background then return finish() end
    if t.kind~="locker" and not t.background and now-t.start<.55 then return end
    if t.rising or t.woke then return rising(t,now) end
    local fn=DO[t.kind]
    if fn then fn(t,p,who,now) else service(t) end
end
-- Anker op verzoek. Drijft het schip toch weg, dan wordt het vastgezet op zijn plek.
local function weigh()
    if not pin then return end
    if pin.fixed and F.live(pin.ship,model()) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",pin.ship,false) end
    pin,moored,slowSince=nil,false,nil
end
local function anchor(now)
    if pin then weigh() return "Anchor up." end
    if F.speed(ship)>1.5 or (captain.sailing() and not captain.anchored()) then return "Stop the yacht first." end
    pin={ship=ship,at=now}
    N("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",ship,false,true,false)
    return "Anchor down. The yacht stays here."
end
local function pinned(p,driver,powered,now)
    if pin.ship~=ship then pin=nil return false end
    if (captain.sailing() and not captain.anchored()) or (driver~=p and vise.native.handle_valid(driver) and not captain.sailing()) then weigh() return false end
    pin.gas=if powered then pin.gas or now else nil
    if pin.gas and now-pin.gas>1.2 then weigh() say("Anchor up.") return false end
    if not N("VEHICLE::IS_BOAT_ANCHORED","h->b",ship) then F.hold(ship,true) end
    if moored~=true then moored=true remember(true) end
    local x,y=F.at(ship)
    if not pin.x then if F.speed(ship)<.5 or now-pin.at>4 then pin.x,pin.y=x,y end
    elseif not pin.fixed and F.distance(x,y,pin.x,pin.y)>1.2 then
        pin.fixed=true
        log("the anchor slips, yacht held still")
    end
    if pin.fixed and not N("ENTITY::_IS_ENTITY_FROZEN","h->b",ship) then N("ENTITY::FREEZE_ENTITY_POSITION","h,b->",ship,true) end
    return true
end
-- Het jacht naar je toe laten varen. Het begint op open water, een eind uit de kust.
local function fetch(now)
    local b=bring
    if not b then return end
    if b.phase=="spawn" and not ship and not job and (view or vise.gameui.phone.is_open()) then b.at=now end -- she comes when the phone is away
    if not data or data.wreck or now-b.at>60 then
        bring=nil
        bringer.stop()
        local o=b.old
        if o and not ship and data==o.data and not data.wreck then
            data.x,data.y,data.hd,data.docked=o.x,o.y,o.hd,o.docked -- she never left
            log("the yacht did not come, her berth stays as it was")
            return say("Berth blocked. Try again in a moment.")
        end
        return
    end
    if b.phase=="look" then
        local q=bringer.step()
        if q==nil then return end
        if not q then bring=nil log(string.format("no water for the yacht near %.0f %.0f: %s",b.x or 0,b.y or 0,bringer.why())) return say("No deep water near you. Go closer to the coast.") end
        b.q,b.phase=q,"put"
        log(string.format("yacht comes to %.0f %.0f from %.0f %.0f",q.x,q.y,q.sx,q.sy))
    elseif b.phase=="put" then
        if job then return end
        local q=b.q
        if ship then
            local x,y,z=F.at(ship)
            if F.distance(x,y,q.x,q.y)<40 then bring=nil return say("Your yacht is already here.") end
            captain.stop()
            weigh()
            Seats.clear()
            Resident.release()
            Housemate.clear()
            F.hold(ship,false)
            F.move(ship,q.sx,q.sy,z,q.hd)
            b.phase,b.wait="sail",now+1.5
        else
            -- Kept only once she is there and sails (remember); until then the old berth is the one on file.
            b.old={data=data,x=data.x,y=data.y,hd=data.hd,docked=data.docked}
            data.x,data.y,data.hd,data.docked=q.sx,q.sy,q.hd,false
            nextSpawn,b.phase=0,"spawn"
        end
    elseif b.phase=="spawn" then
        if ship and not job then b.phase,b.wait="sail",now+2 end
    elseif now>=b.wait then
        bring=nil
        if ship then captain.bring(ship,b.q.x,b.q.y,now) say("Captain: on my way to you.") end
    end
end
-- What the app shows: what there is to choose follows from this, and the chart at the top.
local startScreen=nil -- on or off; nil without that script
local function facts(v,p)
    v.start=startScreen
    local on=ship~=nil and crewF.aboard(ship,p)
    local busy=captain.busy()
    v.captain=if on or busy then captain.rows() else nil
    v.anchor=if not ship then nil elseif pin then "down" else "up"
    v.bring=data~=nil and not on and not bring
    v.decor=ship~=nil and not busy
    v.touring=captain.touring()
    v.places,v.extra,v.swims,v.home,v.pump,v.stations,v.party=nil,nil,nil,nil,nil,nil,nil
    local speed=if ship then F.speed(ship) else 0
    if ship then
        local x,y=F.at(ship)
        v.places,v.extra,v.swims=places,extra.rows(),Places.swims(x,y,5)
        if homeBerth then v.home={far=F.distance(homeBerth.x,homeBerth.y,x,y)} end
        if pumpInfo then v.pump={F.distance(pumpInfo.x,pumpInfo.y,x,y),pumpInfo.fuel} end
        v.party=Party.on() or false
        if v.page=="aboard" or v.page=="music" then v.stations=extra.radio.list() end
    end
    v.rows=Menu.rows(v,fleet)
    v.focus=math.min(v.focus,#v.rows)
    local hour,minute=N("CLOCK::GET_CLOCK_HOURS","->i32"),N("CLOCK::GET_CLOCK_MINUTES","->i32")
    v.clock=string.format("%02d:%02d",hour,minute)
    v.night=hour<6 or hour>=19
    v.head=nil
    if not v.top then return end
    local far,time=captain.trip()
    local state,detail
    if data and data.wreck then state,detail="Lost","Restore it to sail again"
    elseif bring then state,detail="On its way","Coming to you"
    elseif not ship then state="Out of sight"
    elseif captain.docking() then state="Mooring"
    elseif far then state,detail="Under way",Course.far(far)..", about "..Course.time(time)
    elseif speed>.85 then state="Under way"
    elseif pin or captain.anchored() then state="At anchor"
    else state="Lying still" end
    v.head={state=state,detail=detail,fuel=pumpInfo and ship and pumpInfo.fuel or nil,
        speed=if ship then string.format("%.0f kn",speed*1.944) else nil,
        heading=if ship then -math.deg(F.heading(ship))%360 else nil}
end
-- What a choice in the app does. Returns the answer, and true when the app closes.
local function choose(v,action,p,now,inBed)
    local wait=if inBed then "Get up first." else "Preparing the yacht..."
    local function free(fn) if job then return wait end return fn() end
    local place=places[v.place or 0]
    local does={
        start_screen=function()
            vise.events.emit("slaapplek_scherm",{zet=not startScreen})
            return if startScreen then "You choose where you begin next time." else "The game starts where you left it."
        end,
        captain=function() return free(function() return captain.order(p,ship,now) end) end,
        captain_new=function() return captain.another(now) end,
        captain_stay=function() return captain.stay() end,
        captain_speed=function() return captain.speed() end,
        captain_stop=function() return captain.halt(now) end,
        captain_tour=function() return free(function() return captain.tour(p,ship,now) end) end,
        captain_dock=function() return free(function() return captain.dock(p,ship,"berth",now) end) end,
        captain_fuel=function() return free(function() return captain.dock(p,ship,"fuel",now) end) end,
        captain_home=function() return free(function()
            if not homeBerth then return "You have no home berth yet." end
            if F.distance(homeBerth.x,homeBerth.y,F.at(ship))<12 then return "You are home already." end
            return captain.dock(p,ship,"home",now,homeBerth)
        end) end,
        captain_swim=function() return free(function()
            local q=v.swims and v.swims[v.pick or 0]
            return q and captain.dock(p,ship,"swim",now,q) or nil
        end) end,
        anchor=function() if inBed then return wait end if ship then return anchor(now) end return "Your yacht is not here." end,
        bring=function() return free(function()
            local x,y=F.at(p) -- not passed on directly: the height would become the search distance
            bringer.start(x,y)
            bring={at=now,phase="look",x=x,y=y}
            return "Captain: looking for water near you."
        end) end,
        place_home=function()
            if F.speed(ship)>.85 then return "Stop the yacht first." end
            local x,y=F.at(ship)
            homeBerth={x=x,y=y,hd=F.heading(ship)}
            pcall(vise.storage.set,"homeberth",homeBerth)
            return "This is home now."
        end,
        place_add=function()
            if F.speed(ship)>.85 then return "Stop the yacht first." end
            local x,y=F.at(ship)
            local said=Places.add(places,x,y)
            pcall(vise.storage.set,"places",places)
            return said
        end,
        place_go=function() return free(function() return place and captain.go(p,ship,place.x,place.y,Places.name(place),now) or nil end) end,
        place_name=function() if place then Places.rename(place) pcall(vise.storage.set,"places",places) end return nil end,
        place_drop=function()
            if place then table.remove(places,v.place) pcall(vise.storage.set,"places",places) end
            Menu.page(v,"places")
            return nil
        end,
        decor=function()
            if job then return wait end
            if not ship or not F.aboard(ship,p) or Seats.busy(p) then return "Stand on your yacht first." end
            if F.speed(ship)>.85 or captain.busy() then return "Stop the yacht first." end
            if Party.on() then return "End the party first." end
            vise.events.emit("jacht_inrichten_open",{id=data.id})
            return nil,true
        end,
    }
    if action=="buy" or action=="sell" or action=="restore" then return free(function() return trade(action,if action=="buy" then v.pick else v.id,p) end) end
    if string.sub(action,1,6)=="extra_" then
        if inBed and action=="extra_fish" then return wait end
        if not ship or not (inBed or F.aboard(ship,p)) then return "Go aboard first." end
        return extra.act(action,p,ship,now,v.pick)
    end
    if action=="party_stop" then return if Party.stop() then "The party is over." else nil end
    if action=="party_start" then
        if inBed then return wait end
        if not ship or not F.aboard(ship,p) then return "Go aboard first." end
        local said=Party.start(v.pick,ship,p,now)
        if Party.on()==v.pick and extra.radio.current==0 then extra.music(ship,now) end -- no party without music
        return said
    end
    local fn=does[action]
    if not fn then return nil end
    if string.sub(action,1,6)=="place_" and not ship then return "Your yacht is not here." end
    return fn()
end
local function display(p,who,now)
    -- In bed the app works too; whatever makes the yacht sail waits until you are up.
    local inBed=job~=nil and job.native~=nil and night.awake()
    local available=inBed or who and (not job or job.background)
    if (who or inBed) and now>=nextPhone then
        nextPhone=now+3
        Phone.register()
    end
    Phone.lock(not available)
    local active,key,opened=Phone.poll(if available then p else nil)
    if not active then view=nil return end
    if opened or not view then view=Menu.open(fleet) end
    local v=view
    facts(v,p)
    if key then
        v.notice=nil
        local action=Menu.step(v,key,fleet)
        if action=="close" then return close() end
        if action then
            local said,shut=choose(v,action,p,now,inBed)
            if shut then return close() end
            v.notice=said
        end
        if not view then return end
        facts(v,p)
    end
    Phone.draw(v)
end
local snooze -- Slapen in een bed dat je zelf hebt neergezet
-- Black in front of it, while something must not be seen: 1 or 0.
local function dark(t,now)
    if not t or t.background or t.kind=="locker" or t.landed or t.tv or t.woke or t.lounging or t.rising then return 0 end
    local function yes(b) return if b then 1 else 0 end
    if t.rest then
        local age=now-t.rest
        return yes(if t.sat then age<1.15 or age>=3.15 else age>=2) -- light again in between, for the eye to get used to the sun
    elseif t.bedside then return yes(now-t.bedside>=3.12)
    elseif t.confirmed then return 1
    elseif t.kind=="rest" or t.kind=="sleep" or t.kind=="tv" or t.kind=="upper" then return 0 end
    return yes(now-t.start<3.6)
end
local function shade(now,dt)
    local want=if snooze and not (snooze.done and now-snooze.done>1.2) then 1 else dark(job,now)
    alpha+=math.clamp(want-alpha,-dt*2,dt*2.7)
    if alpha>0 then Screen.fade(alpha) end
end

-- Sunk. It stays yours, as a wreck that can be restored.
local function lost()
    if job then finish() end
    captain.stop()
    Seats.clear()
    Resident.release()
    Housemate.clear()
    Berth.clear()
    Marker.clear()
    F.release(ship,model())
    ship,moored,auto=nil,nil,false
    data.wreck=true
    if not save() then savePending=true end
    if view then Menu.home(view,fleet) end
    say("Yacht lost. Restore it in the yacht app.")
end
-- Zijwaarts schuiven aan het roer, met 1 en 2.
local thrust,wash
do
    local Thrust=require("yl_thrust")
    local hit,point,normal,entity=buffer.create(32),buffer.create(64),buffer.create(64),buffer.create(32)
    -- Anders dan Sea.hit telt hier alles wat er ligt, ook boten en zwemmers.
    local function ray(ax,ay,az,bx,by,bz)
        local r=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",ax,ay,az,bx,by,bz,-1,ship,4)
        if N("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",r,hit,point,normal,entity,false)~=2 or buffer.readi32(hit,0)==0 then return nil end
        return buffer.readf32(point,0),buffer.readf32(point,4)
    end
    thrust=Thrust.new({heading=F.heading,velocity=function(h) local x,y=N("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",h,-1) return x,y end,
        steer=function()
            local k=(if vise.input.is_down("D") then 1 else 0)-(if vise.input.is_down("A") then 1 else 0)
            if k~=0 then return k end
            local x=vise.input.pad_axis("LX") or 0
            return if math.abs(x)>.2 then x else 0
        end,
        push=function(h,x,y,turn)
            local _,_,z=N("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",h,-1)
            N("ENTITY::SET_ENTITY_VELOCITY","h,v3->",h,x,y,math.clamp(z or 0,-1,1))
            N("ENTITY::SET_ENTITY_ANGULAR_VELOCITY","h,v3->",h,0,0,turn)
        end,
        room=function(h,side,half,long)
            local x,y=F.at(h)
            return Thrust.feel(ray,x,y,F.water(x,y) or 0,F.heading(h),side,half,long)
        end,
        say=function(s) say(s) end,log=log})
    local Audio=vise.audio
    local heard=type(Audio)=="table" and type(Audio.play_at)=="function"
    local function key(s) local u=vise.joaat(s) return if u>=2147483648 then u-4294967296 else u end
    wash=require("yl_wash").new({log=log,
        at=function(h) local x,y,z=N("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true) return x,y,z end,
        play=function(file,x,y,z) return if heard then Audio.play_at(file,x,y,z,{near=14,far=90,volume=.8}) else nil end,
        move=function(id,x,y,z) Audio.move(id,x,y,z) end,
        quiet=function(id) Audio.stop(id) end,
        ears=function()
            if not heard then return end
            local x,y,z=N("CAMERA::GET_GAMEPLAY_CAM_COORD","->v3")
            local _,_,yaw=N("CAMERA::GET_GAMEPLAY_CAM_ROT","i32->v3",2)
            Audio.listener(x,y,z,yaw)
        end,
        low=function(h) local x,y,z=N("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true) return (F.water(x,y) or z)-z end,
        foam=function(h,name,x,y,z,turn,size)
            N("STREAMING::REQUEST_NAMED_PTFX_ASSET","u32->",vise.joaat("core"))
            if not N("STREAMING::HAS_NAMED_PTFX_ASSET_LOADED","u32->b",vise.joaat("core")) then return nil end
            N("GRAPHICS::USE_PARTICLE_FX_ASSET","u32->",vise.joaat("core"))
            local id=N("GRAPHICS::_START_PTFX_LOOPED_ON_ENTITY","i32,h,v3,v3,f32,b,b,b,b,i32->i32",key(name),h,x,y,z,0,0,turn,size,false,false,false,false,0)
            if type(id)~="number" or id==0 then return nil end
            for _,e in {"speed","size","strength","power","depth","throttle","velocity"} do N("GRAPHICS::SET_PARTICLE_FX_LOOPED_EVOLUTION","i32,i32,f32->",id,key(e),1) end
            return id
        end,
        alive=function(id) return N("GRAPHICS::DOES_PARTICLE_FX_LOOPED_EXIST","i32->b",id)==true end,
        still=function(id) N("GRAPHICS::STOP_PARTICLE_FX_LOOPED","i32->",id) end})
    local keys={vise.joaat("INPUT_SELECT_WEAPON"),vise.joaat("INPUT_VEH_HANDBRAKE")} -- wat 1, 2, LB en RB anders ook doen
    function thrust.tick(p,now,dt,free)
        local at=free and ship~=nil and F.driver(ship)==p
        local want=0
        if at then
            local a=vise.input.is_down("1") or vise.input.pad_is_down("LB")
            local b=vise.input.is_down("2") or vise.input.pad_is_down("RB")
            if a or b then for _,k in keys do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,k,false) end end
            if a~=b then want=if a then -1 else 1 end
        end
        if at and pin and want~=0 then weigh() say("Anchor up.") end
        if at and want~=0 and N("VEHICLE::IS_BOAT_ANCHORED","h->b",ship) then F.hold(ship,false) moored=false end
        thrust.step(ship,data and data.id,at,want,now,dt)
        if thrust.active then
            local ok,err=pcall(wash.step,ship,thrust.side,Thrust.SIZE[data and data.id] or Thrust.SIZE.calder,now)
            if not ok and not thrust.broken then thrust.broken=true log("thrusters: no sound or foam: "..tostring(err)) end
        else wash.stop() end
    end
end
local function hold(p,now)
    local driver=F.driver(ship)
    local powered=driver==p and (F.thrust() or thrust.active)
    if pin and pinned(p,driver,powered,now) then return end
    if captain.anchored() then -- Hij wacht achter het stuur, het anker blijft uit
        if not N("VEHICLE::IS_BOAT_ANCHORED","h->b",ship) then F.hold(ship,true) end
        if moored~=true then moored=true remember(true) end
        slowSince=nil
        return
    end
    local anchored=N("VEHICLE::IS_BOAT_ANCHORED","h->b",ship)
    if powered or (driver~=p and vise.native.handle_valid(driver)) then -- somebody sails
        if anchored or moored~=false then F.hold(ship,false) end
        moored,slowSince=false,nil
    elseif moored then
        slowSince=nil
        if not anchored then F.hold(ship,true) end
    elseif F.speed(ship)>=.68 then slowSince=nil
    else -- nearly still for a moment: then the anchor
        slowSince=slowSince or now
        if now-slowSince>=.75 and F.hold(ship,true) then
            moored=true
            remember(true)
        end
    end
end
-- It is gone. Dead or sunk is a wreck; taken away by the game while you were near it is not, and then it comes back free.
-- Far off the game simply puts it away.
local function missing(p,who,now)
    if F.matches(ship,model()) then return lost() end
    local x,y=F.at(p)
    if who and not job and data and moored~=nil and lastX and F.distance(x,y,lastX,lastY)<60 then
        if unsafeSince then return lost() end
        vanished={at=now,n=if vanished.at and now-vanished.at<90 then vanished.n+1 else 1}
        if lastHd and F.deep(lastX,lastY,lastHd) then
            data.x,data.y,data.hd,data.docked=lastX,lastY,lastHd,false
            if not save() then savePending=true end
        end
        say("Bringing your yacht back...")
    end
    captain.stop()
    Seats.clear()
    ship,moored,slowSince,lastX,lastY,unsafeSince=nil,nil,nil,nil,nil,nil
    nextSpawn=now+(if vanished.at==now and vanished.n>3 then 60 else 4) -- not over and over
    if job then finish() end
end
local function tend(p,who,now)
    if ski and not F.live(ski,F.ski) then ski=nil end
    if ship and not F.live(ship,model()) then
        missing(p,who,now)
        if data and data.wreck then return end
    end
    if ship then
        if N("ENTITY::IS_ENTITY_UPSIDEDOWN","h->b",ship) or N("ENTITY::GET_ENTITY_SUBMERGED_LEVEL","h->f32",ship)>.86 then
            unsafeSince=unsafeSince or now
            if now-unsafeSince>12 then return lost() end
        else
            unsafeSince=nil
            hold(p,now)
        end
    end
    local id=data and data.id
    Housemate.tick(ship,id,p,who,fleet.home,now,not job or job.woke)
    if not job or job.sailing or (job.tv and not job.berth) then Resident.tick(p,who,ship,id,fleet.home,now,false) end
    -- From here on not every tick
    if now<nextMarker then return end
    nextMarker=now+.55
    if savePending and save() then savePending=nil end
    if not data or data.wreck then return end
    local x,y=data.x,data.y
    if ship then
        if who and not F.unlocked(ship) then F.unlock(ship) end
        x,y=F.at(ship)
        lastX,lastY,lastHd=x,y,F.heading(ship)
        if now>=nextSave and F.speed(ship)>.85 then -- the place is kept under way too
            nextSave=now+15
            if (not savedX or F.distance(x,y,savedX,savedY)>60) and remember() then savedX,savedY=x,y end
        end
    end
    if not who or (job and job.berth) or F.aboard(ship,p) then Marker.clear() else Marker.move(x,y,fleet.home) end
    if not who or ship or job or view or vise.gameui.phone.is_open() then return end
    local a,b=F.at(p)
    local called=bring~=nil and bring.phase=="spawn" -- then she may start further off: that water was just looked at
    if not auto and (now<=nextSpawn or (not called and F.distance(a,b,x,y)>=165)) then return end
    job={kind=if auto then "wake" else "spawn",background=not auto,limit=now+(if auto then 18 else 10),start=now,p=p,who=who,
        model=model(),x=x,y=y,hd=data.hd,docked=data.docked}
    nextSpawn,auto=now+12,false
end
local cookFace
local labels={quit="Stop",cook="Cook a meal",grill="Grill burgers",drink="Have a drink",locker="Wardrobe",rest="Rest",ski="Launch SeaShark",talk="Talk to captain",hail="Ask captain to sail",sit="Sit down",bench="Sit down",lie="Lie down",stand="Stand up",sleep="Sleep on couch until 07:00",
    music="Radio on",fish="Take fishing rod",tv="Watch TV",screen="Watch TV",upper="Watch TV",rinse="Rinse off",freshen="Freshen up"}
local PLAIN={sleep=true,ski=true,upper=true,rinse=true,snooze=true} -- with the simple prompt
local holdStart,armed,near
local sofa,asleep,call,telly,hearth={},{},{},{},{}
-- Alle tv's aan boord: die van het jacht zelf en wat je hebt neergezet.
local function sets()
    local t={}
    local own=I.layout[data.id]
    if own.tv and (data.id~="dibnah" or Berth.screen or Berth.couch~=false) then table.insert(t,own.tv) end
    if own.upper then table.insert(t,own.upper) end
    for _,i in extra.screens do table.insert(t,{hash=i.m,at={i.x,i.y,i.z}}) end
    return t
end
local tvPress
local function watching(p,now,inBed)
    local q=ship and data and not F.inVehicle(p) and (inBed or Seats.busy(p) or F.aboard(ship,p)) and now>=quietUntil
        and not vise.input.pad_is_down("DPAD_RIGHT") and not vise.input.pad_is_down("DPAD_DOWN") and TVset.near(ship,p,sets(),inBed or Seats.settled(p)) or nil
    if not q then Actions.clear(telly) TVset.button(ship,nil,false,now) return end
    -- Een geblokkeerde toets krijgt van het spel geen knop in beeld: dus alleen blokkeren terwijl die ingedrukt is.
    local down=vise.input.is_down("F") or vise.input.pad_is_down("Y")
    if down then
        tvPress=now
        for _,id in {"INPUT_ENTER","INPUT_ENTER_VEHICLE"} do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,vise.joaat(id),false) end
    end
    if tvPress and now-tvPress<1.5 and N("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",p)==true then N("TASK::CLEAR_PED_TASKS","h,b,b->",p,true,false) end
    if not inBed and TVset.same(q) and vise.input.just_pressed("RIGHT") then return TVset.next(now) end
    local text=TVset.text(q)
    Actions.show(telly,text,{[8]={0xCEFD9220,text}})
    return TVset.button(ship,q,down,now)
end
-- De kapitein luistert vanaf het hele schip, ook als je zit of ligt.
local function hears(p) return ship~=nil and captain.hears() and not F.inVehicle(p) and (Seats.busy(p) or F.aboard(ship,p)) end
local moveUD,moveLR=vise.joaat("INPUT_MOVE_UD"),vise.joaat("INPUT_MOVE_LR")
local function walking()
    for _,k in {"W","A","S","D"} do if vise.input.is_down(k) then return true end end
    for _,id in {moveUD,moveLR} do
        local v=N("PAD::GET_CONTROL_NORMAL","i32,u32->f32",0,id)
        if type(v)=="number" and math.abs(v)>.6 then return true end
    end
    return false
end
local function context(p,who,now)
    local action,fire
    if who and ship and not F.inVehicle(p) and (F.speed(ship)<(if vise.native.handle_valid(F.driver(ship)) then .85 else ROLL) or captain.sailing()) then
        if F.aboard(ship,p) then action=if Freshen.near(ship,data.id,p) then "freshen" else I.near(ship,data.id,p) end
        -- De vaste bank is weggehaald. Rusten kan daar dan niet, wel op wat er nu staat.
        if data.id=="dibnah" and Berth.couch==false and (action=="sleep" or action=="tv" and (not Berth.screen or Seats.near(ship,p))) then action=nil end
        if action=="tv" or action=="upper" or action=="screen" then action=nil end -- De tv gaat met F (Y), zie watching
        do -- De vaste radio naast de tv. Wie daar voor staat bedient de muziek, een stap opzij de tv.
            local own,at=nil,nil
            if Berth.radio then own,at=Berth.radio() end
            if own then
                local x,y,z=I.relative(ship,p)
                if (at[4] or x>.3) and F.distance(x,y,at[1]+(if at[4] then .6 else -.6),at[2]+.1)<(if data.id=="dibnah" then .55 elseif at[4] then .45 else .38) and math.abs(z-1-I.layout[data.id].floor)<.6 then action="music" end
            end
        end
        if action=="ski" and F.speed(ship)>=0.85 then action=nil end -- Niet afstappen op volle zee
        if action=="ski" and Berth.gear() then -- vlak bij het duikspul: daar is de knop van het spel zelf
            local d=I.layout[data.id].dive
            local u,v=I.relative(ship,p)
            if d and F.distance(u,v,d[1],d[2])<.8 then action=nil end
        end
    end
    -- Stoelen werken ook tijdens het varen; opstaan met dezelfde knop.
    local seated=Seats.busy(p)
    if cook.busy() then action="quit"
    elseif seated then action=if Seats.leaving(p) then nil else "stand"
    elseif not action and who and ship and not F.inVehicle(p) and F.aboard(ship,p) then
        local s=Seats.near(ship,p) or Seats.bench(ship,p,now)
        -- De tas met duikspullen heeft een eigen knop van het spel: daar geen zitknop overheen.
        local d=I.layout[data.id].dive
        local u,v,w=I.relative(ship,p)
        if d and Berth.gear() and F.distance(u,v,d[1],d[2])<1.1 and math.abs(w-1-d[3])<.7 then s=nil end
        local kitchen
        kitchen,cookFace=cook.near(ship,data.id,p,extra.items)
        fire=if kitchen then nil else Fire.near(ship,p,now)
        action=if kitchen then kitchen elseif captain.near(p) then "talk" elseif captain.idle(p) then "hail" else s and s.kind.kind
        if not action then action=extra.near(ship,p) end
    end
    if action=="sleep" and data.id=="dibnah" then action="rest" end
    -- Niets anders te doen op deze plek: E is praten. Anders X, en in bed (X is slapen) Enter of A.
    local hear=who~=nil and now>=quietUntil and hears(p)
    if hear and captain.offer(now) and not cook.busy() then -- Hij vroeg of hij eerst zal tanken
        Actions.clear(asleep) Actions.clear(sofa)
        if Actions.show(call,"refuel",{[7]={Actions.sleep,"Refuel first"}}) and (vise.input.just_pressed("X") or Actions.pressed(call,Actions.sleep)) then Actions.clear(call) return "refuel" end
        hear=false
    elseif call.actions and call.actions.name=="refuel" then Actions.clear(call) end
    local offered=call.actions~=nil and call.actions.name=="refuel"
    if hear and not action and not seated then action="talk" end
    local free=hear and action~=nil and action~="talk"
    -- Op een slaapbank blijft E rusten; X is gewoon zitten.
    if who and seated and Seats.bed(p) and now>=quietUntil and Actions.show(asleep,if hear then "snooze2" else "snooze",{[5]={Actions.sleep,"Sleep until 07:00"},[6]=if hear then {Actions.accept,"Talk to captain"} else nil}) then
        free=false
        if hear and (vise.input.just_pressed("ENTER") or Actions.pressed(asleep,Actions.accept)) then Actions.clear(asleep) return "talk" end
        if vise.input.just_pressed("X") or Actions.pressed(asleep,Actions.sleep) then Actions.clear(asleep) return "snooze" end
    else Actions.clear(asleep) end
    if action~="music" or extra.radio.current==0 then
    local couch=(action=="rest" or action=="sleep") and now>=quietUntil and Seats.bench(ship,p,now)
    if couch and Actions.show(sofa,"sofa",{[5]={Actions.sleep,"Sit down"}}) then
        free=false
        if vise.input.just_pressed("X") or Actions.pressed(sofa,Actions.sleep) then Actions.clear(sofa) return "bench" end
    else Actions.clear(sofa) end
    end
    if action=="music" and extra.radio.current>0 then
        free=false
        Actions.show(sofa,"radio",{[5]={Actions.sleep,"Music off"}})
        if vise.input.just_pressed("X") or Actions.pressed(sofa,Actions.sleep) then Actions.clear(sofa) return "silence" end
    end
    if action=="freshen" and Mirror.ready(ship,now) then fire="mirror" end
    if fire and now>=quietUntil and not offered and Actions.show(hearth,fire,{[9]={Actions.sleep,if fire=="mirror" then "Use mirror" elseif fire=="light" then "Light fire" else "Put out fire"}}) then
        free=false
        if vise.input.just_pressed("X") or Actions.pressed(hearth,Actions.sleep) then Actions.clear(hearth) return fire end
    else Actions.clear(hearth) end
    if free and Actions.show(call,"captain",{[7]={Actions.sleep,"Talk to captain"}}) then
        if vise.input.just_pressed("X") or Actions.pressed(call,Actions.sleep) then Actions.clear(call) return "talk" end
    elseif not offered then Actions.clear(call) end
    if action=="locker" and not W.ready(p,now) then action=nil end
    if action~=near then near,holdStart,armed=action,nil,false end
    -- D-pad right and down belong to the game: another character, and its own menu.
    if who and (vise.input.pad_is_down("DPAD_RIGHT") or vise.input.pad_is_down("DPAD_DOWN")) then
        Prompt.clear()
        hint(nil,now)
        return nil
    end
    if action=="locker" then for _,id in {"INPUT_ENTER","INPUT_ENTER_VEHICLE"} do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,vise.joaat(id),false) end end
    local text=if now<quietUntil or (action=="music" and not extra.radio.free()) then nil else labels[action or ""] -- stations you choose at the radio itself
    local shown,pressed=Prompt.poll(text,action~=nil and not PLAIN[action])
    hint(if text and not shown then text.."   -   E or hold D-pad left" else nil,now)
    if not action then return nil end
    if pressed or vise.input.just_pressed("E") then return action end
    -- Or hold left for a moment; what was down already does not count.
    if not (N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,Actions.left) or vise.input.pad_is_down("DPAD_LEFT")) then
        holdStart,armed=nil,true
        return nil
    end
    if not armed then return nil end
    holdStart=holdStart or now
    if now-holdStart<.55 then return nil end
    holdStart,armed=nil,false
    return action
end
-- Money for the yachts of an older version, before anything else. True when that is done.
local function settle(who,now)
    if refund<=0 then return true end
    if not who or now<nextPay then return false end
    local ok,why=Bank.transaction(fleet,-refund)
    if not ok then
        nextPay=now+10
        say(why)
        return false
    end
    for id,h in previous and previous.parked or {} do if id~=fleet.active and Home.models[id] then F.retire(h,vise.mm3_64(id)) end end
    say(string.format("Kept %s. Credited $%d for the other yacht.",Home.models[data.id].title,refund))
    refund=0
    return true
end
-- Going aboard at the start of the game: once you have been free for five seconds. False while it waits.
local function startAboard(p,who,now)
    if not auto then return true end
    if who and not F.inVehicle(p) and N("PED::IS_PED_ON_FOOT","h->b",p) then
        firstReady,freeSince=firstReady or now,freeSince or now
        if vise.gameui.phone.is_open() or now-firstReady>40 then auto=false return true end -- you are busy already
    else freeSince=nil end
    -- The game put you down at your camp: then you stay there, or it is packed up behind you.
    if freeSince and now-freeSince>=5 and require("yl_camp").near(F.at(p)) then
        auto=false
        log("you are at your camp: no start aboard")
        return true
    end
    return freeSince~=nil and now-freeSince>=5 and N("CAMERA::IS_SCREEN_FADED_IN","->b")
end
local function tick(dt)
    if not vise.native.available() then return end
    local now=N("MISC::GET_GAME_TIMER","->i32")/1000
    local p=N("PLAYER::PLAYER_PED_ID","->h")
    if W.tick(p,now,ship) then return end
    local who=safe(p)
    if who and now<tvRelease then TV.consume() end
    if not settle(who,now) then return end
    if toYacht then
        toYacht=false
        if data and not data.wreck and not job then
            fleet.home,auto,firstReady,freeSince=true,true,nil,nil
            if not save() then savePending=true end
        end
    end
    local ashore=landSleep and fleet.home
    if not ashore then inCamper=false end
    landSleep=false
    if not (job and job.native) and Resident.land(p,who,ship,fleet.home,now) or ashore then
        fleet.home,auto=false,false
        if not save() then savePending=true end
        Resident.release()
        say(if inCamper then "Your camper is home now." else "Your house is home again.")
        inCamper=false
    end
    if not startAboard(p,who,now) then return end
    bar(ship,now)
    thrust.tick(p,now,dt or .03,who~=nil and not job and not view and not decorating and not bring and not captain.busy() and not vise.gameui.phone.is_open())
    tend(p,who,now)
    captain.tick(p,ship,now,who~=nil and not job and not decorating and not bring)
    if who then fetch(now) end
    if ship and (Seats.busy(p) or F.aboard(ship,p)) then Seats.refresh(ship,now) Seats.scout(ship,p,now) end
    Seats.sailing=captain.busy()
    Seats.keep=job~=nil and job.berth~=nil and not job.berth.afloat
    Seats.frame(now)
    -- Wat gebeurt er met de telefoon terwijl je zit? Alleen kijken en opschrijven.
    if Seats.busy(p) then
        local open=vise.gameui.phone.is_open()==true
        local pressed=N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,0x4CF871D0)==true or vise.input.pad_is_down("DPAD_UP") or vise.input.is_down("UP")
        local task=N("PED::IS_PED_RUNNING_MOBILE_PHONE_TASK","h,b->b",p,false)==true
        local state=string.format("open %s, button %s, phone task %s, pose %s",tostring(open),tostring(pressed),tostring(task),tostring(N("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",p,true)==true))
        if state~=phoneState and (open or pressed or task or phoneState) then log("seated, phone: "..state) end
        phoneState=if open or pressed or task then state else nil
    end
    if Seats.busy(p) and (not who or (job and not (job.berth and job.berth.afloat)) or Seats.step(p,ship,now)=="stop") then Seats.stand(p) end
    do -- Muziek, sfeerlicht en hengel
        local near=false
        if ship then
            local a,b=F.at(p)
            local x,y=F.at(ship)
            near=F.distance(a,b,x,y)<90
        end
        do -- Het geluid van de radio gaat mee naar de speaker waar je het dichtst bij bent.
            local own,at=nil,nil
            if Berth.radio then own,at=Berth.radio() end
            if own~=extra.radio.master then extra.radio.heard(extra.radio.speakers,own) end
            if own and at and ship and Berth.place and near then Berth.place(extra.spot(ship,p,at,now)) end
        end
        extra.radio.hush(TVset.hears(ship,p)) -- de muziek zwijgt waar de tv aan staat
        Washroom.tick(ship,data and data.id,p,now)
        Repair.tick(ship,data and data.id,now)
        Fire.tick(ship,now)
        do
            if Party.on() and (Party.ship()~=ship or snooze or (job and job.kind=="sleep" and job.confirmed)) then Party.stop(if Party.ship()~=ship then "another yacht" else "you go to sleep") end
            local said=Party.tick(p,now)
            if said then say(said) end
            extra.wild=Party.on()=="wild"
        end
        if Mirror.busy() then
            local said=Mirror.tick(ship,p,now)
            if said then say(said) end
            quietUntil=math.max(quietUntil,now+.6)
        end
        if Freshen.busy() then
            local said=Freshen.tick(ship,p,now,walking())
            if said then say(said) end
        end
        local message=extra.tick(p,ship,near,now,snooze~=nil or Seats.bed(p))
        if message then say(message) end
    end
    if snooze then
        if not who or not ship or not Seats.busy(p) then snooze=nil
        elseif not snooze.done then
            if now-snooze.at>.9 then
                snooze.done=now
                slept(p,who,7)
            end
        elseif now-snooze.done>1.8 then snooze=nil say("Rested aboard. 07:00") end
    end
    lower(now)
    if now>=nextCourse then nextCourse=now+2 chart.show(captain.course()) end
    do
        local shown=cook.tick(ship,p,now)
        if shown then say(shown) end
    end
    Berth.sailing=captain.sailing()
    Berth.tick(ship,p,now,who and (not job or job.landed),data and data.id)
    if Berth.changed then Berth.changed=nil Seats.mattresses(Berth.mattress) Seats.sleeper(Berth.sleeper) Seats.changed() end -- Het bed op de Yakuruna
    if job then update(job,p,who,now,dt or .03) end
    night.dress(dt or .03) keepGame(who,now)
    display(p,who,now)
    if Talk.active() then
        if not who or job or view or vise.gameui.phone.is_open() then Talk.stop() else
            local message=Talk.step(p,captain,now,hears(p))
            if message then say(message) end
        end
        if not Talk.active() then quietUntil=math.max(quietUntil,now+.6) end
        context(p,nil,now)
    elseif who and now>=tvRelease and not job and not snooze and not view and not decorating and not Freshen.busy() and not Mirror.busy() and not vise.gameui.phone.is_open() then
        local shown=watching(p,now)
        if shown then say(shown) end
        local action=context(p,who,now)
        -- Wie zit of ligt en wil lopen, staat op.
        if not action and Seats.busy(p) and not Seats.settled(p) and walking() then Seats.cancel(p,now) end
        if not action and Seats.settled(p) and not Seats.leaving(p) and walking() then Seats.walk(p,now) end
        if action then
            Prompt.clear()
            local message
            if action=="quit" then cook.stop()
            elseif action=="cook" or action=="grill" or action=="drink" then cook.start(action,ship,p,cookFace,now)
            elseif action=="refuel" then message=captain.refuel(p,now) quietUntil=now+.5
            elseif action=="stand" then Seats.stand(p,now)
            elseif action=="snooze" then snooze={at=now}
            elseif action=="talk" then Talk.start(now)
            elseif action=="hail" then message=captain.order(p,ship,now)
            elseif action=="silence" then extra.radio.quiet() message="Music off." quietUntil=now+.5
            elseif action=="music" then message=extra.music(ship,now) quietUntil=now+.5
            elseif action=="fish" then message=extra.fish(p,now) quietUntil=now+2
            elseif action=="freshen" then Freshen.start(ship,p,now) quietUntil=now+.8
            elseif action=="mirror" then Mirror.start(ship,p,now) quietUntil=now+.8
            elseif action=="light" then Fire.light(now) quietUntil=now+.8
            elseif action=="douse" then Fire.douse() quietUntil=now+.8
            elseif action=="lie" and bedSpot(action,p) then message=begin(action,p,who,now)
            elseif action=="sit" or action=="lie" or action=="bench" then Seats.sit(ship,p,Seats.near(ship,p) or Seats.bench(ship,p,now),now)
            else message=begin(action,p,who,now) end
            if message then say(message) end
        end
    else
        context(p,nil,now)
        -- Ook vanuit bed is de tv te bedienen. Pijltje rechts is daar van de wekker.
        if job and job.native and night.reach() and not vise.gameui.phone.is_open() then
            local shown=watching(p,now,true)
            if shown then say(shown) end
        else Actions.clear(telly) TVset.button(ship,nil,false,now) end
    end
    do
        local shown=TVset.tick(ship,p,now)
        if shown then say(shown) end
    end
    shade(now,math.clamp(dt or .03,0,.12))
end
if vise.hot then
    vise.hot.keep(function() return {active=fleet.active,ship=ship,ski=ski} end)
end
-- Slaapplek.luau kiest waar je begint. Het startscherm vraagt eerst of er een jacht is en
-- houdt daarmee de eigen verplaatsing hierboven tegen; zonder slaapplek.luau werkt alles als vanouds.
pcall(function()
    vise.events.on("slaapplek_vraag",function()
        auto=false
        if data and not data.wreck then vise.events.emit("slaapplek_jacht_status",{naam=Home.models[data.id].title}) end
    end)
    vise.events.on("slaapplek_naar_jacht",function() toYacht=true end)
    vise.events.on("slaapplek_land",function(d) landSleep,inCamper=true,type(d)=="table" and d.camper==true end)
    vise.events.on("slaapplek_stand",function(d) if type(d)=="table" then startScreen=d.aan==true end end)
    vise.events.emit("slaapplek_scherm",{vraag=true})
end)
-- Jacht_tanken.luau onthoudt de tank en vraagt daarvoor welk schip nu van de speler is.
pcall(function()
    vise.events.on("jacht_inrichten_status",function(d) decorating=type(d)=="table" and d.open==true end)
    vise.events.on("jacht_meubels",function(d) if type(d)=="table" then local X=require("yl_extra") extra.items=X.read(d.lijst) end end)
    vise.events.on("jacht_apparaten",function(d) if type(d)=="table" then local X=require("yl_extra") local loud=X.unpack(d.luid) extra.radio.heard(loud,(Berth.radio())) extra.screens=X.readScreens(d.tv) Seats.mattresses(d.bed) end end)
    vise.events.on("jacht_tank_stand",function(d)
        if type(d)~="table" then return end
        pumpInfo=if d.pomp==true and type(d.x)=="number" and type(d.y)=="number" then {x=d.x,y=d.y,fuel=if type(d.deel)=="number" and d.deel>=0 then d.deel else nil} else nil
    end)
    vise.events.on("jacht_inrichten_klaar",function() Seats.changed() end)
    vise.events.on("jacht_tank_vraag",function()
        local owned={}
        for id in fleet.boats do table.insert(owned,id) end
        local hex=if ship then string.gsub(ship,".",function(c) return string.format("%02x",string.byte(c)) end) else ""
        vise.events.emit("jacht_tank_schip",{id=data and data.id,schip=hex,boten=owned})
    end)
end)
local meter,ran=require("yl_meter").new(vise.perf,function(text) vise.log("[Leonida Yachts] "..text) end),0
vise.on_tick(function(dt)
    ran+=dt
    meter(ran)
    local ok,err=pcall(tick,dt)
    if not ok then
        pcall(captain.stop)
        pcall(Talk.stop)
        pcall(TVset.stop)
        pcall(Seats.clear)
        pcall(finish)
        pcall(close)
        alpha=0
        if err~=lastError then log("Error "..tostring(err)) end
        lastError=err
    end
end)
vise.on_unload(function(reason)
    if reason=="shutdown" then return end
    pcall(unbar)
    pcall(extra.quiet)
    pcall(wash.stop)
    pcall(cook.stop)
    chart.unload()
    captain.stop()
    pcall(weigh)
    Talk.stop()
    Actions.clear(sofa)
    Actions.clear(telly)
    Actions.clear(hearth)
    TVset.stop()
    pcall(Washroom.clear)
    pcall(Fire.clear)
    pcall(Freshen.clear)
    pcall(Mirror.clear)
    pcall(Party.clear)
    Seats.clear()
    finish()
    close()
    Marker.unload()
    Phone.unload()
    Prompt.clear()
    Resident.release()
    Housemate.clear()
    Berth.clear()
    hint(nil)
    if reason~="reload" then
        F.release(ship,model())
        F.release(ski,F.ski)
    end
end)
log("1.1.0 loaded")
