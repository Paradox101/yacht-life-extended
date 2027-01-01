-- Music aboard. The game lets no script change a station (tried in every way), only the player can, in the game's
-- own radio menu. So there is one real radio, beside the TV, that you tune; its sound goes to the speaker you are nearest
-- to (yl_extra finds the place, yl_berth moves it). That way it is the same station everywhere, Spotify too.
-- Stations by hash of their id in the game (radio_flash_fm and so on).
local R={}
R.STATIONS={[0xF3992334]={"AfroBank FM","African"},[0xF2082835]={"Back Country Radio","Country"},[0x5869FB39]={"The Chamber 106.6","Metal"},
    [0xE3D4F136]={"CircoLoco Records","Dance"},[0xA9A65866]={"Cocoteo FM","Latin"},[0xCBC02B72]={"Dirty South Classics","Hip-hop"},
    [0x6C585BEC]={"Emotion 98.3","Power ballads"},[0x89290E4E]={"Flash FM","Pop"},[0xBD3EE99F]={"Gloriana Blues Radio","Blues"},
    [0xBD4F1E73]={"Honey FM","R&B"},[0xEF31C3E4]={"Kaleidoscope FM","Synth pop"},[0x0D1D1DEF]={"Radio La Ola","Salsa"},
    [0x1E46DD6F]={"Leonida Jazz Radio","Jazz"},[0x2D31AB60]={"Radio On-U","Reggae"},[0xCBECB4F9]={"Stockyard FM","Party"},
    [0x52D5C2C4]={"Symphony FM","Classical"},[0xCBCA9AA8]={"The Wipe","Talk"},[0xA7E557A1]={"VCRR","Rap"},[0xF7AA5DA0]={"Vice City FM","80s"},
    [0xC93A6878]={"V-Rock","Rock"},[0x8AA15692]={"WKTT","Talk"},[0xACBC6409]={"WorldWide FM","World"},[0xF60CF1EA]={"Spotify","Your own music"}} -- the last one is of the mod Spotify Radio
-- What you choose on the yacht's own radio, at the helm, goes on after you get up: the game switches it off then, but it
-- keeps its station.
local LOOK,LEFT=.25,2.5
-- E: N, log
function R.new(E)
    local N=E.N
    -- master: the real radio; speakers: what the player placed, silent as long as the master is there; lead: what plays.
    local S={current=0,speakers={},master=nil,lead=nil}
    local seen,look,since,resume,muted,dead={},0,0,false,nil,{}
    local shipOn=0
    local gone,again=nil,nil -- the yacht's radio went off, and when it was switched on again
    -- A radio that was switched off here still says it plays for a moment: that is not the player.
    local still,clock={},0
    local function exists(h) if not h then return false end local ok,r=pcall(N,"ENTITY::DOES_ENTITY_EXIST","h->b",h) return ok and r==true end
    local function count() local n=N("AUDIO::GET_NUM_UNLOCKED_RADIO_STATIONS","->i32") return if type(n)=="number" then math.clamp(n,0,60) else 0 end
    local function id(n) return N("AUDIO::GET_RADIO_STATION_NAME","i32->u32",n-1) end
    local function find(hash) for n=1,count() do if id(n)==hash then return n end end return nil end
    local function name(n) local s=R.STATIONS[id(n)] return if s then s[1] else "Station "..n end
    local function volume(h,v) N("AUDIO::_SET_ENTITY_RADIO_VOLUME","h,f32,b->b",h,v,true) end
    local function off(h) seen[h]=nil still[h]=clock+1.5 pcall(N,"AUDIO::_TURN_ENTITY_RADIO_OFF","h,b->b",h,true) end
    local function state(h) return N("AUDIO::_GET_ENTITY_RADIO_IS_ON","h,b->b",h,false)==true,N("AUDIO::_GET_ENTITY_RADIO_STATION","h->u32",h) or 0 end
    local function unmute() if muted and exists(muted) then volume(muted,1) end muted=nil end
    local function lead(h,now)
        if S.lead and S.lead~=h and exists(S.lead) then off(S.lead) end
        S.lead,since,gone,again=h,now,nil,nil
        local _,plays=state(h)
        S.current=find(plays) or math.max(S.current,1)
    end
    function S.quiet()
        if S.lead and exists(S.lead) then off(S.lead) end
        S.lead,S.current,resume,gone,again=nil,0,false,nil,nil
        unmute()
    end
    function S.name() return if S.current==0 then "Off" else name(S.current) end
    function S.start(ship,now)
        if count()==0 then return "No radio stations found." end
        local h=if exists(S.master) then S.master else nil
        for _,q in S.speakers do if not h and not dead[q] and exists(q) then h=q end end
        h=h or ship
        clock=now
        seen[h],still[h]=nil,nil
        N("AUDIO::_TURN_ENTITY_RADIO_ON","h,b->b",h,true)
        volume(h,1)
        if muted==h then muted=nil end
        lead(h,now)
        return "Music: "..name(S.current).."."
    end
    -- Can this be switched on? Also when only the yacht's own radio plays: then the real one takes over.
    function S.free() return S.current==0 or S.master~=nil and S.lead~=S.master and not table.find(S.speakers,S.lead) end
    function S.play(ship,n,now)
        if n<=0 then S.quiet() return "Music off." end
        if S.current>0 then return nil end
        return S.start(ship,now)
    end
    function S.list()
        return {{"Off",if S.current==0 then "<" else "","No music.","extra_play",0},
            {"Radio",if S.current>0 then "On" else "",(if S.current>0 then S.name()..". " else "").."Choose a station at the radio: hold left.","extra_play",1}}
    end
    function S.heard(list,master)
        S.speakers=list
        if S.master~=master then S.master=master if master then seen[master]=nil end end
    end
    -- The yacht's radio cannot go on: the real one takes over, if that was playing before.
    local function back(ship,now)
        E.log("music: the yacht's radio does not go on")
        if resume and exists(S.master) then off(ship) resume=false S.start(ship,now) else S.quiet() end
    end
    -- Silent for a while without going off: the television is on here.
    local hush,hushed,again_=false,nil,0
    function S.hush(on) hush=on==true end
    local function quietly(now)
        if hush and S.current>0 and exists(S.lead) then
            if hushed~=S.lead or now>=again_ then
                if not hushed then E.log("music: silent for the TV") end
                volume(S.lead,0)
                hushed,again_=S.lead,now+1
            end
        elseif hushed then
            if exists(hushed) and hushed==S.lead then volume(hushed,1) E.log("music: back after the TV") end
            hushed=nil
        end
    end
    local turn
    -- Returns a message to show, if any.
    function S.tick(ship,now,seated)
        local said=turn(ship,now,seated)
        quietly(now)
        return said
    end
    function turn(ship,now,seated)
        clock=now
        if not ship then if S.current>0 then S.quiet() end seen={} return end
        if now<look then return end
        look=now+LOOK
        if S.lead and not exists(S.lead) then S.lead=nil S.current=0 end
        local all,said={ship},nil
        if exists(S.master) then table.insert(all,S.master) end
        for _,h in S.speakers do if exists(h) then table.insert(all,h) end end
        for _,h in all do
            if still[h] then
                if now<still[h] and h~=S.lead then continue end
                still[h]=nil
            end
            local playing,plays=state(h)
            local old=seen[h]
            seen[h]={playing,if plays~=0 then plays else old and old[2] or 0}
            if h==ship and (not playing or not old or not old[1]) then shipOn=now end
            local changed=old~=nil and playing and old[1] and plays~=0 and old[2]~=0 and plays~=old[2]
            local started=old~=nil and playing and not old[1]
            if h==S.lead then
                if gone then
                    if playing then gone=nil
                    elseif now-gone>LEFT then
                        gone=nil
                        if seated then E.log("music: switched off at the helm") S.quiet() return said end
                        E.log("music: the yacht's radio goes on after you left the helm")
                        again=now
                        N("AUDIO::_TURN_ENTITY_RADIO_ON","h,b->b",ship,true)
                        volume(ship,1)
                        seen[ship]=nil
                    end
                elseif again and now-again>LEFT then
                    local same=playing and find(plays)==S.current
                    again=nil
                    if not same then back(ship,now) return said end
                elseif again then -- settling
                elseif playing then
                    local n=find(plays)
                    if n and n~=S.current then S.current=n E.log("music: "..name(n)) end
                elseif old and old[1] then
                    if h==ship then gone=now
                    else E.log("music: switched off on the radio itself") S.quiet() end
                elseif now-since>2 then
                    if h~=ship and h~=S.master then dead[h]=true S.lead=nil S.start(ship,now)
                    else S.quiet() said="The radio does not start here." end
                end
            elseif h==ship then
                -- The yacht's own radio, at the helm: silent while there is music, unless you choose a station on it.
                if S.current>0 and playing then
                    -- Only you, at the helm, and not while it is still starting up: the captain does not choose.
                    if changed and seated and now-shipOn>1.5 then
                        E.log("music: chosen at the helm")
                        resume=S.lead==S.master or resume
                        unmute()
                        lead(ship,now)
                    elseif muted~=ship or started then volume(ship,0) muted=ship end
                elseif not playing and muted==ship then unmute() end
            elseif playing then
                if h==S.master and not old or started or changed then
                    E.log(if h==S.master then "music: radio on" else "music: speaker on by itself")
                    resume=false
                    volume(h,1)
                    lead(h,now)
                    if h~=S.master and exists(S.master) then said="This speaker now plays by itself. Choose at the radio and it plays everywhere." end
                elseif not old then off(h) end
            end
        end
        return said
    end
    return S
end
return R
