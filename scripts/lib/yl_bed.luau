-- To bed aboard with the game's own scene, as in a safehouse: lying down, the alarm, the night, getting up.
-- Only on a real bed and with the yacht lying still. The plugin yacht-bed.asi plays the scene; without it, or when the
-- scene does not load, everything says no and Leonida Yachts's own way of resting is used.
-- How the scene is driven was worked out by Zlizz3R for Immersive Camping (MIT), after an idea of sjackp.
local M={}
local SCENE,ROLE=0xA3D28A62,0x257E5BAC -- Lucia gets this part too: the one named after her only lies beside him
local GO_ON,SLEEP,LEAVE=0xDB78C9B2,0xEEFA61FF,0x11EFB101
-- The game's lines at a bed (they also say the button), and its words.
local L_SLEEP,L_BACK,L_ALARM,L_GO,L_PHONE=0xE3F63A64,0x7576AE41,0x10E20AB0,0x4C059837,0xA313F24D
local T_SLEEP,T_UP,T_ALARM,T_BACK,T_UNTIL=0x07782097,0x881E7C2F,0xEBAAD40A,0x847AFB8A,0x6C32BEEA
local T_PHONE=0x594C3290 -- a label of our own
-- Taking the phone: its button is held for RAISE_S, and it comes within COMES_S. Put away, the lines are back after AWAY_S:
-- "back" in an app would be "get up" too.
local PHONE,RAISE_S,COMES_S,AWAY_S=0x4CF871D0,.15,2.5,.4
local GROUP,LOOKS=0xAF7C55A7,{0xC1F3CFA4,0x64BC5360,0x0176E28B}
-- The alarm is on the d-pad, where the phone is as well.
local DPAD={0x4CF871D0,0x0F39B3D4,0x972F8D1E,0xE8342FF2,0x580C4473,0xF1301666,0xAC4BD4F1}
-- Where the body lies, seen from the scene: across, along (the head is further along), above its floor.
local LIES={x=.31,y=-.45,z=.60}
-- The scene brings two pillows of its own. Where the bed has pillows you lie against those, and they stay out of sight.
local PILLOW,LOOK_S,LOOKS_MAX="0xE14FE2BC28149D9A",.15,25
-- Where the front of the scene's pillow is, and so your back: height above the mattress, and how far from the body towards
-- the head. Measured in the game. The first two are below that pillow: there your hips are.
local BACK={{.09,-.02},{.14,-.01},{.19,-.004},{.24,-.003},{.29,.013},{.34,.065},{.39,.117}}
M.UP=.10 -- the body above the mattress
M.ACROSS=LIES.x -- from the middle of the bed
local LOAD_S,LINES_S,NIGHT_S,DRESS_S,UP_S,LEAVE_S,OVER_S=4,5.6,5,12,15.5,4.2,40
M.NAMES={"Sleep until morning","Sleep until noon","Sleep until evening","Sleep until night"}

-- A handle is 16 bytes; the plugin wants it as two numbers.
function M.handle(h)
    if type(h)~="string" or #h~=16 then return nil end
    local a,b,c,d=string.unpack("<I4I4I4I4",h)
    return string.format("%X%08X %X%08X",b,a,d,c)
end
-- E: N, hand (bone), emit(q) -> answer or nil, wakes, exists(h), heading(h), offset(h,x,y,z), log, may() -> bool, night(wake)
function M.new(E)
    local B={}
    local now=nil
    local function try(...)
        local r=table.pack(pcall(E.N,...))
        if not r[1] then return nil end
        return table.unpack(r,2,r.n)
    end
    local function ask(q) local r=E.emit(q) return if type(r)=="string" and r~="no" then r else nil end
    local function yes(q)
        local r=ask(q)
        return r~=nil and string.find(r,"^0*[1-9A-Fa-f]")~=nil
    end
    local cell=buffer.create(4)
    local function bits(v) buffer.writef32(cell,0,v) return buffer.readu32(cell,0) end
    local function two(a,b) return string.format("%X%08X",bits(b),bits(a)) end

    -- the lines at the lower right
    local function shut(n)
        local l=n.lines
        n.lines=nil
        if not l then return end
        for _,one in l.list do try("PLAYER::_CLEAR_PLAYER_ACTION_LABEL_FOR_HASH","i32->",one.id) end
        try("PLAYER::_UNREGISTER_INTERACTION_GROUP","i32->",l.group)
    end
    local function lines(n,list)
        shut(n)
        local group=try("PLAYER::_REGISTER_INTERACTION_GROUP","u32,i32,i32,h,i32,i32,i32,i32,i32,i32,i32->i32",GROUP,0,0,n.p,0,0,1,0,0,0,0)
        if type(group)~="number" or group<=0 then return false end
        local l={group=group,list={},down=true}
        n.lines=l
        for i,one in list do
            local id=try("PLAYER::_ADD_INTERACTION_OPTION","i32,u32->i32",group,one[1])
            if type(id)~="number" or id<=0 then continue end
            if i<#list then for _,f in LOOKS do try("PLAYER::_ADD_INTERACTION_OPTION_FLAG","i32,u32->",id,f) end end
            try("PLAYER::_GRANT_INTERACTION","i32->",id)
            local text=try("HUD::_CREATE_LOCALIZED_TEXT","i32,u32,u64->u64",0,one[2],0)
            if text then try("PLAYER::_SET_PLAYER_ACTION_PROMPT_LABEL_TEXT","i32,u64->",id,text) end
            table.insert(l.list,{id=id,fn=one[3]})
        end
        if #l.list==#list then return true end
        shut(n)
        return false
    end
    -- The one just pressed. What was down when the lines came does not count until it was let go.
    local function pressed(l)
        local which=nil
        for _,one in l.list do
            if try("PLAYER::_IS_INTERACTION_DISABLED","i32->u32",one.id)==1 or try("PLAYER::_GET_HAS_INTERACTION_BEEN_COMPLETED","i32->u32",one.id)==1 then which=one end
        end
        local new=which~=nil and not l.down
        l.down=which~=nil
        return if new then which else nil
    end
    local function phoneLabel(on)
        if on then try("VISE::_SET_TEXT_LABEL","u32,str->b",T_PHONE,"Phone") else try("VISE::_CLEAR_TEXT_LABEL","u32->b",T_PHONE) end
    end
    local function words(text)
        if text then try("VISE::_SET_TEXT_LABEL","u32,str->b",T_UNTIL,text) else try("VISE::_CLEAR_TEXT_LABEL","u32->b",T_UNTIL) end
    end

    -- Clothes: the scene undresses you and leaves it at that. An outfit is the list of worn pieces.
    local function pieces(coll,all)
        local out=buffer.create(64)
        if try("MISC::_GET_ELEMENTS_OF_OUTFIT","i32,buf,i32->b",coll,out,if all then 1 else 0)~=true then return nil end
        local at=buffer.readu32(out,0)+buffer.readu32(out,4)*4294967296
        local head=if at~=0 then E.read(at,0x28) else nil
        if not head then return nil end
        local n=buffer.readu32(head,8)
        if n<1 or n>100 then return nil end
        local raw=E.read(at+0x28,n*8)
        if not raw then return nil end
        local list={}
        for i=0,n-1 do table.insert(list,string.format("0x%08X%08X",buffer.readu32(raw,i*8+4),buffer.readu32(raw,i*8))) end
        return list
    end
    local function release(coll) try("MISC::_RELEASE_OUTFIT_COLLECTION","i32->",coll) end
    local function worn(p)
        local coll=try("MISC::_REQUEST_OUTFIT_COLLECTION","->i32")
        if type(coll)~="number" then return nil end
        local clothes,all
        if try("MISC::_COPY_PED_OUTFIT_TO_COLLECTION","h,i32->b",p,coll)==true then clothes,all=pieces(coll,false),pieces(coll,true) end
        release(coll)
        if not clothes or not all then return nil end
        local rest={}
        for _,k in all do if not table.find(clothes,k) then table.insert(rest,k) end end
        return clothes,rest
    end
    local dressing=nil
    local function dress(n)
        if dressing or not n.clothes then return end
        local is,rest=worn(n.p)
        if not is or #rest==0 then return end
        local same=#is==#n.clothes
        for _,k in n.clothes do same=same and table.find(is,k)~=nil end
        if same then return end
        local coll=try("MISC::_REQUEST_OUTFIT_COLLECTION","->i32")
        if type(coll)~="number" then return end
        for _,k in rest do try("MISC::_INSERT_OUTFIT_COLLECTION_ITEM","i32,u64->b",coll,k) end
        for _,k in n.clothes do try("MISC::_INSERT_OUTFIT_COLLECTION_ITEM","i32,u64->b",coll,k) end
        if try("VISE::_LOAD_OUTFIT_COLLECTION","i32->b",coll)~=true then release(coll) E.log("bed: your clothes did not load") return end
        dressing={coll=coll,p=n.p,t=0,hold=true}
    end
    -- Goes on for a moment after the night: call it every tick.
    function B.dress(dt)
        local d=dressing
        if not d then return end
        d.t+=dt
        if not E.exists(d.p) then release(d.coll) dressing=nil return end
        d.req=d.req or try("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION","i32->h",d.coll)
        if d.req and try("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",d.req)==true then
            if d.hold then return end
            try("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","h,h,b->b",d.p,d.req,false)
            E.log("bed: dressed again")
        elseif d.hold or d.t<20 then return
        else E.log("bed: your clothes did not load") end
        release(d.coll)
        dressing=nil
    end

    -- spot: x,y,z on top of the mattress and hd the way a sleeper looks (the head is behind), all seen from the yacht.
    local function put(n)
        local s,h=n.spot,n.h
        local a=s.hd+math.pi
        local c,d=math.cos(a),math.sin(a)
        local x,y,z=E.offset(h,s.x-(LIES.x*c-LIES.y*d),s.y-(LIES.x*d+LIES.y*c),s.z+M.UP-LIES.z)
        local p,r,w=try("ENTITY::GET_ENTITY_ROTATION","h,i32->v3",h,2)
        if type(w)~="number" then p,r,w=0,0,E.heading(h) end
        ask(string.format("place %s %X %s %X",two(x,y),bits(z),two(p*c+r*d,r*c-p*d),bits(w+a)))
    end
    -- Seen from the yacht: the first thing from a to b that is no person, as a point.
    local function first_hit(h,p,a,b)
        local x,y,z=E.offset(h,a[1],a[2],a[3])
        local u,v,w=E.offset(h,b[1],b[2],b[3])
        local id=try("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",x,y,z,u,v,w,-1,p,4)
        if type(id)~="number" or id==0 then return nil end
        local hit,at,normal,what=buffer.create(32),buffer.create(32),buffer.create(32),buffer.create(32)
        if try("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",id,hit,at,normal,what,false)~=2 or buffer.readi32(hit,0)==0 then return nil end
        local o=buffer.readstring(what,0,16)
        if E.exists(o) and try("ENTITY::IS_ENTITY_A_PED","h->b",o)==true then return nil end
        return try("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,buffer.readf32(at,0),buffer.readf32(at,4),buffer.readf32(at,8))
    end
    -- Felt with rays where the pillows of this bed begin: how far towards the head your back touches them, and whether a
    -- little to the side goes better (a cushion in the way). nil when there is nothing to lean on.
    local function fit(h,p,s)
        local k,l=math.sin(s.hd),math.cos(s.hd)
        local function point(along,aside,up) return {s.x+k*along+l*aside,s.y-l*along+k*aside,s.z+up} end
        local room={}
        for i=-7,7 do
            local least=nil
            for _,b in BACK do
                local x,y=first_hit(h,p,point(-.3,i*.05,b[1]),point(1.4,i*.05,b[1]))
                if x then
                    local d=(x-s.x)*k-(y-s.y)*l-b[2]
                    if not least or d<least then least=d end
                end
            end
            room[i]=least
        end
        local function flat(aside)
            local _,_,z=first_hit(h,p,point(0,aside,.5),point(0,aside,-.3))
            return z~=nil and math.abs(z-s.z)<.12
        end
        local best,side=nil,0
        for _,c in {0,1,-1,2,-2,3,-3} do
            local least=nil
            for i=c-4,c+4 do local d=room[i] if d and (not least or d<least) then least=d end end
            if least and (c==0 or flat(c*.05+(if c>0 then .3 else -.3))) and (not best or least>best+.03) then best,side=least,c*.05 end
        end
        if not best or best<0 or best>1.2 then return nil end
        return best,side
    end
    local function around(x,y,z,r)
        local list={}
        local set=try("ITEMSETS::CREATE_ITEMSET","b->i32",true)
        if type(set)~="number" then return list end
        try("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",x,y,z,r,set,3)
        for i=0,(try("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set) or 0)-1 do
            local o=try("MISC::_GET_OBJECT_FROM_INDEXED_ITEM","i32->h",try("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->i32",i,set))
            if o and E.exists(o) then table.insert(list,o) end
        end
        try("ITEMSETS::DESTROY_ITEMSET","i32->",set)
        return list
    end
    local function pillows(n,dt)
        if not n.fits then return end -- a bare bed: those of the scene stay
        for _,o in n.pillows do if E.exists(o) then try("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,false) end end
        n.look=(n.look or 0)-dt
        if #n.pillows>=2 or n.look>0 or (n.looks or 0)>=LOOKS_MAX then return end
        n.look,n.looks=LOOK_S,(n.looks or 0)+1
        local x,y,z=E.offset(n.h,n.spot.x,n.spot.y,n.spot.z)
        for _,o in around(x,y,z,1.3) do
            if not table.find(n.pillows,o) and string.upper(tostring(try("ENTITY::GET_ENTITY_MODEL","h->u64",o)))==string.upper(PILLOW) then
                table.insert(n.pillows,o)
                try("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,false)
                try("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",o,false,false,false)
            end
        end
        if #n.pillows>=2 then E.log("bed: both pillows of the scene out of sight") end
    end
    -- The scene puts a phone in your hand, and your own comes in the same place: two screens through each other. So that of
    -- the scene is out of sight while yours is there. The handle from a search soon runs out while the thing itself stays,
    -- so it is not kept: looked for again to show it, and now and then to see that it is still hidden.
    local function twoPhones(n,dt)
        local model=try("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED","h->u32",n.p)
        if type(model)~="number" or model==0 then return end
        local mine=nil
        for _,getter in {"ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND","ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND"} do
            local o=try(getter,"h->h",n.p)
            if o and E.exists(o) and try("ENTITY::GET_ENTITY_MODEL","h->u32",o)==model then mine=o break end
        end
        if (mine~=nil)~=(n.mine==true) then n.mine,n.seek,n.seeks=mine~=nil,if mine then 0 else .3,0 end
        n.seek=(n.seek or 0)-dt
        if n.seek>0 or (not mine and (not n.hidden or n.seeks>=10)) then return end
        n.seeks+=1
        n.seek=if mine and (n.hidden or n.seeks>20) then 2 else .1
        local x,y,z
        if mine then x,y,z=try("ENTITY::GET_ENTITY_COORDS","h,b->v3",mine,true)
        else
            local hand=try("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",n.p,E.hand)
            if type(hand)=="number" and hand>=0 then x,y,z=try("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",n.p,hand) end
        end
        if not x then return end
        for _,o in around(x,y,z,.4) do
            if o==mine or try("ENTITY::GET_ENTITY_MODEL","h->u32",o)~=model then continue end
            if mine and (not n.hidden or try("ENTITY::IS_ENTITY_VISIBLE","h->b",o)==true) then
                E.log("bed: the phone of the scene out of sight"..(if n.hidden then " again" else ""))
                try("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,false)
                n.hidden=true
            elseif not mine then
                try("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,true)
                E.log("bed: the phone of the scene is back")
                n.hidden=false
            end
        end
    end
    local function collide(n,on) try("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",n.p,on,on,false) end
    local function over(why)
        local n=now
        if not n then return why end
        now=nil
        shut(n)
        words(nil)
        phoneLabel(false)
        ask("stop")
        E.log("bed: "..why)
        if n.fixed and E.exists(n.h) then try("ENTITY::FREEZE_ENTITY_POSITION","h,b->",n.h,false) end
        if E.exists(n.p) then
            if n.lying and E.exists(n.h) then
                local f=n.from
                local x,y,z=E.offset(n.h,f[1],f[2],f[3])
                if x then E.move(n.p,x,y,z+.03,E.heading(n.h)+f[4]) end
            end
            collide(n,true)
            if n.lying and n.slept then dress(n) end
        end
        if dressing then dressing.hold=false dressing.t=0 B.dress(0) end
        return why
    end
    local first
    local function second(n)
        n.state="alarm"
        words(M.NAMES[n.wake])
        return lines(n,{
            {L_ALARM,T_ALARM,function()
                if n.t-(n.turned or -1)<.4 then return end
                n.wake,n.turned=n.wake%#E.wakes+1,n.t
                second(n)
            end},
            {L_GO,T_UNTIL,function()
                if not E.may() then return end
                shut(n)
                n.state,n.t="night",0
                local h=try("CLOCK::GET_CLOCK_HOURS","->i32") or 0
                local m=try("CLOCK::GET_CLOCK_MINUTES","->i32") or 0
                for _,q in {"flag 4CF23D14 1","number F38368D8 0","number 936926B9 0",string.format("number BD98E064 %X",h),string.format("number 15ED268 %X",m),
                    "flag 8EBF78A5 0","flag 485859D3 1","flag 53C9C31 1",string.format("signal %X %X",GO_ON,SLEEP)} do ask(q) end
            end},
            {L_BACK,T_BACK,function() words(nil) first(n) end},
        })
    end
    function first(n)
        n.state="awake"
        phoneLabel(true)
        return lines(n,{
            {L_SLEEP,T_SLEEP,function() second(n) end},
            {L_PHONE,T_PHONE,function() shut(n) n.raise,n.pressed=0,0 end},
            {L_BACK,T_UP,function()
                shut(n)
                n.state,n.t="leaving",0
                ask(string.format("flag %X 1",LEAVE))
                ask(string.format("signal %X 0",GO_ON))
            end},
        })
    end
    function B.busy() return now~=nil end
    -- Lying there with time to watch television.
    function B.reach() return now~=nil and now.lines~=nil and B.awake() end -- and no phone in your hand
    function B.awake() return now~=nil and (now.state=="awake" or now.state=="alarm") end
    -- from: where you stand, seen from the yacht, and the way you look: there you get up again.
    function B.start(h,p,spot,from,wake)
        local who=M.handle(p)
        if now or not who or not ask(string.format("make %X",SCENE)) then return false end
        local ok,along,aside=pcall(fit,h,p,spot)
        local fits=ok and along~=nil
        if fits then
            local k,l=math.sin(spot.hd),math.cos(spot.hd)
            spot={x=spot.x+k*along+l*aside,y=spot.y-l*along+k*aside,z=spot.z,hd=spot.hd}
            E.log(string.format("bed: back against the pillows, %.2f up from the middle, %.2f aside",along,aside))
        else E.log("bed: no pillows felt"..(if ok then "" else ": "..tostring(along))) end
        now={h=h,p=p,who=who,spot=spot,from=from,wake=wake,state="loading",t=0,pillows={},fits=fits}
        put(now)
        ask(string.format("role %X %s",ROLE,who))
        ask("load")
        return true
    end
    function B.stop() over("called off") end
    -- nil while it goes on; "fail" when the scene never began, otherwise why it ended.
    function B.tick(dt)
        local n=now
        if not n then return "gone" end
        n.t+=dt
        if not E.exists(n.p) or not E.exists(n.h) or try("ENTITY::IS_ENTITY_DEAD","h->b",n.p)==true then return over("gone") end
        if n.state=="loading" then
            if yes("loaded") then
                n.clothes=worn(n.p)
                n.lying=true
                collide(n,false) -- or the furniture pushes you off
                if try("ENTITY::_IS_ENTITY_FROZEN","h->b",n.h)~=true then try("ENTITY::FREEZE_ENTITY_POSITION","h,b->",n.h,true) n.fixed=true end
                put(n)
                ask(string.format("role %X %s",ROLE,n.who))
                ask("start")
                n.state,n.t="lying",0
                E.log("bed: the game's own scene begins")
            elseif n.t>LOAD_S then over("the scene does not load") return "fail" end
            return nil
        end
        pillows(n,dt)
        twoPhones(n,dt)
        if n.state=="alarm" then for _,a in DPAD do try("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,a,true) end end
        if n.t>.6 and not yes("running") then return over(if n.slept then "slept" else "up") end
        if n.state=="lying" and n.t>LINES_S then
            -- No lines, no way to choose: then up again, never stuck.
            if not first(n) then return over("no lines") end
        elseif n.state=="awake" or n.state=="alarm" then
            local out=E.phone()
            if n.raise then
                -- The line lies on the same button and would take the press, so it is gone first.
                n.raise+=dt
                if out or n.raise>COMES_S then
                    if not out then E.log("bed: the phone did not come") end
                    n.raise,n.away=nil,0
                elseif n.raise>.1 and (n.pressed<6 or n.raise<.1+RAISE_S) then
                    n.pressed+=1
                    try("PAD::SET_CONTROL_VALUE_NEXT_FRAME","i32,u32,f32->b",0,PHONE,1)
                end
            end
            if out then shut(n) words(nil) n.away=0 return nil end -- its buttons are the same ones
            if n.raise then return nil end
            if not n.lines then
                n.away=(n.away or 0)+dt
                if n.away>AWAY_S and not first(n) then return over("no lines") end
                return nil
            end
            local one=pressed(n.lines)
            if one then one.fn() end
        elseif n.state=="night" then
            if not n.slept and n.t>NIGHT_S then n.slept=true E.night(E.wakes[n.wake]) end
            if not n.dressed and n.t>DRESS_S then n.dressed=true dress(n) end
            if n.t>UP_S then return over("slept") end
        elseif n.state=="leaving" and n.t>LEAVE_S then return over("up")
        elseif n.t>OVER_S then return over("too long") end
        return nil
    end
    return B
end
-- The middle of a bed, its width across and the side to lie on, for a prop whose own numbers are known.
function M.spot(at,yaw,mattress)
    local k,l=math.cos(yaw),math.sin(yaw)
    local x,y=mattress[3],mattress[4]
    local u,v=at[1]+x*k-y*l,at[2]+x*l+y*k
    local hd=yaw+math.pi
    local a=hd+math.pi
    return {x=u+math.cos(a)*M.ACROSS,y=v+math.sin(a)*M.ACROSS,z=at[3]+mattress[1],hd=hd}
end
return M
