-- Living aboard together: what your partner does there, and the yacht as the place you go back to after a night in a
-- bed ashore.
local N=vise.native.call
local F=require("yl_fleet")
local I=require("yl_interior")
local G=require("yl_guest")
local Home=require("yl_home")
local Housemate=require("yl_housemate")
local Seats=require("yl_seats")
local R={}
local NOBODY=string.rep("\0",16)

-- A night ashore: lying in a bed of the game while the clock jumps. The names of the game's bed animations follow a
-- pattern: where, alone or together, who.
local BEDS={}
do
    local alone={"bed_rest_idle","stand_to_bed_rest_lf"}
    for c in string.gmatch("abcdefij",".") do table.insert(alone,"bed_rest_idle_"..c) end
    local both={"couple_rest_base","pla_rest_bud_sleep_base","a_pose_base","a_pose_alt_base","pla_join_a_pose_lf","pla_join_rest_bud_sleep_lf","pla_join_bud_rest_lf","couple_rest_to_a_pose"}
    for who,name in Home.protagonists do
        name=string.lower(name)
        local one,two={},{}
        for _,c in alone do table.insert(one,c.."_"..name) table.insert(one,c.."_phone_"..name) end
        for _,c in both do table.insert(two,c.."_"..name) end
        BEDS[who]={}
        for n=1,5 do
            local where="scripted@safehouse@bed@ch"..n.."_safehouse@"
            BEDS[who][where.."solo@"..name],BEDS[who][where.."partner@"..name]=one,two
        end
    end
end
local function inBed(p,who)
    for dict,clips in BEDS[who] or {} do
        if vise.anim.has_dict_loaded(dict) then for _,c in clips do if vise.anim.is_playing(p,dict,c) then return true end end end
    end
    return false
end
local night,nextLook=nil,0 -- {p, who, x, y, z, clock, at, last (seen in bed), jumped}
-- True once: you slept somewhere ashore, and are up again.
function R.land(p,who,h,home,now)
    if not home or not vise.anim or not vise.native.handle_valid(p) or F.aboard(h,p) or N("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")
        or N("VISE::_IS_MISSION_ACTIVE","->b") or N("ENTITY::IS_ENTITY_DEAD","h->b",p) then night=nil return end
    if now<nextLook then return end
    nextLook=now+.25
    if not night and not who then return end
    local x,y,z=F.at(p)
    local clock=N("CLOCK::GET_CLOCK_HOURS","->i32")*60+N("CLOCK::GET_CLOCK_MINUTES","->i32")
    local t=night
    if t and (t.p~=p or (who and t.who~=who) or now-t.last>24 or math.abs(z-t.z)>4 or F.distance(x,y,t.x,t.y)>6) then t,night=nil,nil end
    if t then
        if (clock-t.clock)%1440>math.max(2,(now-t.at)*2) then t.jumped=true end
        t.clock,t.at=clock,now
        if t.jumped and who then return true end
    end
    if who and (not t or now-t.last>.85) and inBed(p,who) then
        if t then t.last=now else night={p=p,who=who,x=x,y=y,z=z,clock=clock,at=now,last=now} end
    end
    return
end

-- Your partner. Only short things that can be broken off, and never somebody the story needs.
local POSES={0x240964F6,0xA98783F1,0x68AA60CB,0x65591ABB,0x966B6182,0xD9FB3C93} -- arms folded, phone, a drink, stretching
local LONG=3 -- the first ones can go on for a while
local q=nil
local pose,turn=nil,0
local till,look,arrive=0,0,nil
local function pause(now,a,b) till=now+(if b then math.random(a,b) else a) end
local function posing() return pose and q and vise.native.handle_valid(q) and N("ENTITY::DOES_ENTITY_EXIST","h->b",q) and N("PED::IS_PED_USING_SCENARIO_HASH","h,u32->b",q,pose) end
local function strike(now)
    turn=turn%#POSES+1
    pose=POSES[turn]
    N("TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",q,pose,-1,true,0,-1,false)
    pause(now,if turn>LONG then 14 else 50)
end
function R.release()
    if q and Seats.busy(q) then Seats.stand(q) end
    if posing() then N("TASK::CLEAR_PED_TASKS","h,b,b->",q,true,false) end
    q,pose,till,arrive=nil,nil,0,nil
end
function R.available(p,who,home)
    local a=G.actor(p,who)
    return if a and (home or G.together(p,a)) then a else nil
end
local function onScreen() return N("ENTITY::IS_ENTITY_ON_SCREEN","h->b",q) end
-- Somewhere else on the yacht, when nobody looks.
local function wander(p,h,now)
    if onScreen() then return false end
    local s,stands=Seats.random(h,q,p,now)
    if not s then return false end
    Seats.leave(q)
    pose=nil
    pause(now,120,300)
    if stands then return Seats.deck(h,q,POSES,now,s) end
    return Seats.sit(h,q,s,now,true)
end
-- You sat down: your partner joins you. Walking when it is near, otherwise when nobody looks.
R.NEAR=9
local join,done=nil,nil -- {seat, at, walk}; done: the time you sat down that this was for
local function joining(p,h,now)
    local since=Seats.since(p)
    if not since then join,done=nil,nil return false end
    local function stay() till=math.max(till,now+20) end
    if done~=since then
        if now-since<2.5 then return false end
        done=since
        local s=Seats.beside(h,q,p)
        if not s then return false end
        if s.user==q and Seats.busy(q) then stay() return false end -- sits there already
        join={seat=s,at=now}
    elseif not join then
        if Seats.busy(q) then stay() end
        return false
    end
    local s=join.seat
    if s.user and s.user~=q and Seats.busy(s.user) then join=nil return false end
    local x,y,z=I.relative(h,q)
    local far=F.distance(x,y,s.x,s.y)
    if far<1.15 or not onScreen() then
        join=nil
        Seats.rise(q)
        pose=nil
        pause(now,60)
        if Seats.sit(h,q,s,now,true) then vise.log("[Leonida Yachts] partner comes to sit with you") end
        return true
    end
    if F.speed(h)>.65 or far>R.NEAR or math.abs(z-1-s.floor)>.7 then -- no walking there now
        if now-join.at>45 then join=nil end
        return false
    end
    if not join.walk then
        join.walk=now
        Seats.rise(q)
        local u,v,w=F.offset(h,s.x,s.y,s.floor+1)
        N("TASK::TASK_GO_TO_COORD_ANY_MEANS","h,v3,f32,h,b,u32,f32->",q,u,v,w,1,NOBODY,false,0,0)
    elseif now-join.walk>12 then
        join=nil
        pause(now,5)
    end
    return true
end
-- Not aboard yet. Only somebody who is free: on the way with you, or near the yacht, or when you wake up together.
local function board(p,h,id,home,now,waking,aboard)
    local x,y=F.at(h)
    local u,v,w=F.at(q)
    if math.abs(w)>500 or not N("ENTITY::IS_ENTITY_VISIBLE","h->b",q) then return end
    if not waking then
        local far=F.distance(x,y,u,v)
        local with=G.together(p,q)
        if not with and far>40 then return end
        arrive=arrive or now
        if now-arrive<1.6 then return end
        if not home and (not aboard or far>35) then return end
        if not with and onScreen() then return end
    end
    local plan=I.layout[id]
    local at=plan.guest
    if not I.surface(h,p,at[1],at[2],plan.floor,.85) then return end
    local a,b=I.relative(h,p)
    if F.distance(a,b,at[1],at[2])<.85 then return end
    I.place(h,id,q,"guest")
    G.hold(q)
    arrive=nil
    pause(now,1.4)
end
function R.tick(p,who,h,id,home,now,waking)
    if not h or not who then return R.release() end
    if now<look and not waking then return end
    look=now+.45
    local a=Housemate.get() or R.available(p,who,home)
    if a~=q then R.release() q=a end
    if not q then return end
    local aboard=F.aboard(h,p) or Seats.busy(p)
    if not aboard then
        local x,y=F.at(h)
        local u,v=F.at(p)
        if not home or F.distance(x,y,u,v)>45 then return R.release() end
    end
    local there=F.aboard(h,q)
    if ((aboard and there) or Seats.busy(q)) and joining(p,h,now) then return end
    if Seats.busy(q) then
        if Seats.step(q,h,now)=="stop" then pause(now,3)
        elseif now>till and Seats.settled(q) and not wander(p,h,now) then pause(now,4) end
        return
    end
    if F.inVehicle(q) then
        if F.passenger(h)==q and F.vacant(h,q) and F.speed(h)<.65 then G.exit(h,q) end
        return
    end
    local posed=posing()
    if F.driver(h)==p or F.speed(h)>.85 then -- under way: beside the helm, in a seat, or doing something on deck
        if not there then return end
        if posed then
            local same=q
            R.release()
            q=same
            return
        end
        if not G.ready(p,q) then return end
        if not F.solo(h) and q~=Housemate.get() and G.together(p,q) and G.seat(h,q) then return end
        if now<till then return end
        pause(now,5)
        if not wander(p,h,now) then
            Seats.deck(h,q,POSES,now)
            pause(now,20,60)
        end
        return
    end
    if posed then
        if now>=till then
            R.release()
            look=now+1.5
        end
        return
    end
    if not G.ready(p,q) then return end
    if not there then return board(p,h,id,home,now,waking,aboard) end
    arrive=nil
    if now<till or wander(p,h,now) then return end
    -- Fastened to the deck, also when it lies still: then nobody is left behind when it leaves.
    if Seats.deck(h,q,POSES,now) then
        pose=nil
        pause(now,20,60)
    else strike(now) end
end
return R
