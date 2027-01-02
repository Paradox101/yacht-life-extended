-- Life on board. Music from the yacht, mood lights at the lamps you placed, and a fishing rod.
local X={}
local HOUR_ON,HOUR_OFF=19,6
X.LIGHTS={"Evening","Always","Off"}
X.COLORS={{"Warm",{255,190,120}},{"Sunset",{255,120,70}},{"Ocean",{70,170,255}},{"Party"}}
local ROD,ROD_ITEM=0,0xCCCA787D -- weaponspec_sports_fishingrod_default
-- "L1.20,-3.50,1.90;" : a kind and a place on the hull. Short, for a message between scripts may not be long.
function X.read(s)
    local t={}
    if type(s)=="string" then
        for k,x,y,z in string.gmatch(s,"(%u)(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+);") do
            x,y,z=tonumber(x),tonumber(y),tonumber(z)
            if x and y and z and #t<40 then table.insert(t,{k=k,x=x,y=y,z=z}) end
        end
    end
    return t
end
function X.write(list)
    local s=""
    for n,i in list do if n<=40 then s..=string.format("%s%.2f,%.2f,%.2f;",i.k,i.x,i.y,i.z) end end
    return s
end
-- Televisions: "0xMODEL,x,y,z,heading;"
function X.writeScreens(list)
    local s=""
    for n,i in list do if n<=4 then s..=string.format("%s,%.2f,%.2f,%.2f,%.2f;",i.m,i.x,i.y,i.z,i.h) end end
    return s
end
function X.readScreens(s)
    local t={}
    if type(s)=="string" then
        for m,x,y,z,h in string.gmatch(s,"(0x%x+),(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+);") do
            x,y,z,h=tonumber(x),tonumber(y),tonumber(z),tonumber(h)
            if x and y and z and h and #t<4 then table.insert(t,{m=m,x=x,y=y,z=z,h=h}) end
        end
    end
    return t
end
-- Handles of speakers, as text. So many can play together, all over the yacht.
X.LOUD=8
function X.pack(list)
    local t={}
    for n,h in list do if n<=X.LOUD and type(h)=="string" then table.insert(t,(string.gsub(h,".",function(c) return string.format("%02x",string.byte(c)) end))) end end
    return table.concat(t,";")
end
function X.unpack(s)
    local t={}
    if type(s)=="string" then for w in string.gmatch(s,"%x+") do if #w%2==0 and #t<X.LOUD then table.insert(t,(string.gsub(w,"%x%x",function(c) return string.char(tonumber(c,16)) end))) end end end
    return t
end
-- E: N, F, Radio (yl_radio), joaat, log, load(), save(t)
function X.new(E)
    local N,F=E.N,E.F
    ROD=E.joaat("weapon_sports_fishingrod")
    local raw=E.load()
    local set={lights=1,color=1}
    if type(raw)=="table" then
        if X.LIGHTS[raw.lights] then set.lights=raw.lights end
        if X.COLORS[raw.color] then set.color=raw.color end
    end
    local S={items={},screens={}}
    local radio=E.Radio.new({N=N,log=E.log})
    local rod,tries=nil,0
    S.radio,S.quiet=radio,radio.quiet
    function S.music(ship,now) return if radio.free() then radio.start(ship,now) else nil end
    function S.lights() set.lights=set.lights%#X.LIGHTS+1 E.save(set) end
    function S.color() set.color=set.color%#X.COLORS+1 E.save(set) end
    local function lamps() local n=0 for _,i in S.items do if i.k=="L" then n+=1 end end return n end
    -- The game knows it by the weapon or by the item, depending on how it was given.
    local function owned(p)
        for _,h in {ROD,ROD_ITEM} do if N("WEAPON::HAS_PED_GOT_WEAPON","h,u32,i32,b->b",p,h,0,false) then return h end end
        return nil
    end
    function S.fish(p,now)
        local h=owned(p)
        if h then
            E.log(string.format("fishing rod in hand, as %08X",h))
            N("WEAPON::SET_CURRENT_PED_WEAPON","h,u32,b,i32,b,b,i32->",p,h,true,0,false,false,0)
            return "Fishing rod in hand. Cast it from the edge of the deck."
        end
        -- 3: put away, so nothing you carry is dropped or replaced.
        if N("VISE::_GIVE_ITEM_TO_PED","h,u32,i32,i32->i32",p,ROD_ITEM,1,3)~=1 then return "No fishing rod available." end
        rod,tries=now+2,1
        return "Getting the fishing rod..."
    end
    function S.rows()
        return {{"Music",radio.name(),if radio.master then "Goes with you to the speakers you placed." else "From the yacht itself.","extra_music"},
            {"Mood lights",X.LIGHTS[set.lights],if lamps()>0 then "At the "..lamps().." lamps you placed." else "Soft light on the decks. Off when you go to bed.","extra_lights"},
            {"Light color",X.COLORS[set.color][1],"Warm, sunset, ocean or party.","extra_color"},
            {"Fishing rod","Take","Fish from your own deck.","extra_fish"}}
    end
    function S.act(action,p,ship,now,pick)
        if action=="extra_play" then return radio.play(ship,pick or 0,now)
        elseif action=="extra_lights" then S.lights()
        elseif action=="extra_color" then S.color()
        elseif action=="extra_fish" then return S.fish(p,now) end
        return nil
    end
    -- Standing at a DJ deck or speaker, or at fishing gear.
    function S.near(ship,p)
        if #S.items==0 then return end
        local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ship,F.at(p))
        for _,i in S.items do
            if i.k~="L" and i.k~="G" and i.k~="B" and F.distance(x,y,i.x,i.y)<1.25 and math.abs(z-.6-i.z)<1.1 then return if i.k=="M" or i.k=="S" then "music" else "fish" end
        end
        return
    end
    -- Which speaker is nearest: the sound goes there. nil: beside the TV. At the helm it sits with you.
    local spot,moved=nil,0
    function S.spot(ship,p,home,now)
        if radio.current==0 or not radio.master or radio.lead~=radio.master then spot=nil return nil end
        if now<moved then return spot end
        moved=now+.3
        local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ship,F.at(p))
        if F.inVehicle and F.inVehicle(p) then
            if not spot or not spot.helm then spot={x,y,z,helm=true} end
            return spot
        end
        local function far(q) return math.sqrt((q[1]-x)^2+(q[2]-y)^2+((q[3]-z+.6)*1.6)^2) end -- another deck counts as further
        local best,d=nil,far(home)
        for _,i in S.items do
            if i.k=="S" then
                local q={i.x,i.y,i.z}
                if far(q)<d then best,d=q,far(q) end
            end
        end
        -- Only when it is clearly nearer, not to and fro in between.
        local same=if spot and best then best[1]==spot[1] and best[2]==spot[2] and best[3]==spot[3] else spot==best
        if not same and (spot and spot.helm or d<far(spot or home)-1) then
            spot=best
            E.log(if spot then string.format("music: to the speaker at %.1f %.1f",spot[1],spot[2]) else "music: back to the radio")
        end
        return spot
    end
    -- A television you placed: a place to look from, in front of it. These models face their own -y.
    function S.screen(ship,p)
        if #S.screens==0 then return end
        local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ship,F.at(p))
        for _,i in S.screens do
            local a,b=math.sin(i.h),-math.cos(i.h)
            if F.distance(x,y,i.x+a*1.1,i.y+b*1.1)<1.1 and math.abs(z-.8-i.z)<1.3 then
                return {hash=i.m,at={i.x,i.y,i.z},eye={i.x+a*1.05,i.y+b*1.05,i.z+.4},aim={i.x,i.y,i.z+.38},fov=60}
            end
        end
        return
    end
    -- Without lamps of your own: a few soft ones over the decks (hull coordinates; floors measured at 1.39, 2.23 and 3.8).
    local own={
        dibnah={{k="L",x=.9,y=-3.4,z=2.75},{k="L",x=0,y=-7.6,z=2.7},{k="L",x=0,y=5.6,z=3.4},{k="L",x=0,y=-3,z=5.1}},
        yakuruna={{k="L",x=0,y=-3.2,z=3.44},{k="L",x=0,y=-7.8,z=3.39},{k="L",x=0,y=5.4,z=4.3},{k="L",x=0,y=-4.6,z=5.67}},
        calder={{k="L",x=.2,y=2.9,z=1.9},{k="L",x=0,y=-5.9,z=1.75},{k="L",x=-1.1,y=-1.9,z=4.45}},
    }
    -- The yacht's own lamps (ceilings, decks, navigation) go with the mood lights. A yacht that was just made has them
    -- off, and they need no engine (measured). 2 is on, 1 is off; the game knows no way back to "by itself".
    local hull,lit,again=nil,nil,0
    local function shipLamps(ship,want,dark,now)
        if ship~=hull then hull,lit,again=ship,nil,0 end
        local sails=E.sails~=nil and E.sails(ship)
        want=want or (sails and dark and lit~=nil) -- never through the dark without lights because of us
        if want==(lit==true) and (not want or sails or now<again) then return end
        lit,again=want,now+5 -- at anchor once more now and then, in case the game or somebody at the helm put them out
        pcall(N,"VEHICLE::SET_VEHICLE_LIGHTS","h,i32->",ship,if want then 2 else 1)
    end
    local glow,last=0,nil
    -- Slowly on at dusk, slowly off at dawn and when you go to bed.
    local function light(ship,now,asleep)
        local want=if set.lights==3 or asleep then 0 else 1
        local h=N("CLOCK::GET_CLOCK_HOURS","->i32")
        local dark=h>=HOUR_ON or h<HOUR_OFF
        if set.lights==1 and not dark then want=0 end
        if S.wild and not asleep then want=1 end -- the lights of a wild party
        shipLamps(ship,want==1,dark,now)
        local dt=math.clamp(now-(last or now),0,.2)
        last=now
        glow=if want>glow then math.min(want,glow+dt/6) else math.max(want,glow-dt/3)
        if glow<=0 then return end
        local n=0
        for k,i in (if lamps()>0 then S.items else own[E.id and E.id() or ""] or {}) do
            if i.k=="L" and n<16 then
                n+=1
                local c=if S.wild then nil else X.COLORS[set.color][2]
                if not c then
                    local a=now*(if S.wild then 2.2 else .7)+k*1.3
                    c={math.floor(140+115*math.sin(a)),math.floor(110+90*math.sin(a+2.1)),math.floor(150+105*math.sin(a+4.2))}
                end
                local x,y,z=F.offset(ship,i.x,i.y,i.z+.35)
                N("GRAPHICS::DRAW_LIGHT_WITH_RANGE","v3,i32,i32,i32,f32,f32->",x,y,z,c[1],c[2],c[3],3.2,1.4*glow)
            end
        end
    end
    -- Every frame; returns a message to show, if any.
    function S.tick(p,ship,near,now,asleep)
        local said=radio.tick(ship,now,F.inVehicle~=nil and p~=nil and F.inVehicle(p)==true)
        if said then return said end
        if not ship then return end
        if near then light(ship,now,asleep) else last=nil end
        if rod and now>=rod then
            rod=nil
            if owned(p) then return S.fish(p,now) end
            -- Not put away; in hand then, but only if that takes nobody's place (0).
            tries+=1
            if tries==2 and N("VISE::_GIVE_ITEM_TO_PED","h,u32,i32,i32->i32",p,ROD_ITEM,1,0)==1 then rod=now+2.5 return end
            E.log("fishing rod not received")
            return "You cannot carry a fishing rod right now."
        end
        return
    end
    return S
end
return X
