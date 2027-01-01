-- A television that simply is on. Face one and press F (Y): it plays in the room while you walk, sit or sail.
-- Works for the TV in the saloon and for every one you placed. Again (or arrow right): next channel. Hold: off.
-- The five channels of the game; every number is a programme (the hash of its name), on from one to the next.
-- E: N, F, find(ship,station) -> object,model; channels (names); valid; joaat; log
local T={REACH=3.4,SEATED=6.5,HOLD=.6}
T.CHANNELS={
    {way=0,0x8C2A6659,0x484A4209,0x0233319E,0xBAA4AA91,0x214E77E3,0xC1DED857,0x698127A1,0x4F5FF544,0xB5D22481,0x5BF914DA,0x6A56B1A1,0x0D1D60CE,0xAA8F64FC,0x3F135710,0x3C00FEEB},
    {way=1,0xE86DF2A0,0x760F0DF4,0x8349A869,0xB18FA7B2,0x9FCE042F,0x2CFC62E0,0x1C5AC19D,0xD5B4344D},
    {way=0,0x3FC3768F,0x35D3A37A,0x1616DFBD,0x8520C8F7},
    {way=0,0x4C1D06AE,0x03DACD82,0x95E30088,0x28B415EC,0x9C71CC79,0xE0382ECA,0xF1799DE7,0x4DD8B941,0x7E34C9CA},
    {way=0,0x3ED84019,0x84214FB7,0x27195725},
}
function T.new(E)
    local N,F=E.N,E.F
    local S={}
    local s -- what is on
    local clips={} -- where every channel is
    local function target(o) return N("HUD::_GET_ENTITY_RENDER_TARGET_ID","h,i32->i32",o,0) end
    local function there(o) return o and E.valid(o) and N("ENTITY::DOES_ENTITY_EXIST","h->b",o)==true end
    local function silence()
        if s and s.movie then
            pcall(N,"GRAPHICS::SET_BINK_MOVIE_VOLUME","i32,f32->",s.movie,0)
            N("GRAPHICS::STOP_BINK_MOVIE","i32->",s.movie)
            N("GRAPHICS::RELEASE_BINK_MOVIE","i32->",s.movie)
            s.movie=nil
        end
    end
    function S.on() return s~=nil end
    -- Near enough to hear it, on the same deck.
    function S.hears(ship,p)
        if not s or not s.bound or ship~=s.ship or not p then return false end
        local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ship,F.at(p))
        return F.distance(x,y,s.station.at[1],s.station.at[2])<8 and math.abs(z-s.station.at[3])<1.7
    end
    function S.stop()
        if not s then return end
        pcall(function()
            if s.bound and there(s.obj) and target(s.obj)==s.bound then N("GRAPHICS::_REMOVE_PER_ENTITY_RENDER_TARGET","h->",s.obj) end
        end)
        pcall(silence)
        s=nil
    end
    local function tune(n,now)
        silence()
        local list=E.channels[n]
        -- Another channel goes on where it was, the same one with its next programme.
        clips[n]=if clips[n] and s.channel~=n then clips[n] else (clips[n] or math.random(#list)-1)%#list+1
        s.channel,s.at,s.bound,s.state,s.playing=n,now,nil,nil,nil
        local m=N("GRAPHICS::_SET_BINK_MOVIE_FROM_HASH","u32,b,b,i32,b,f32->i32",list[clips[n]],true,false,list.way or 0,false,0)
        if type(m)~="number" or m<0 then return false end
        s.movie=m
        return true
    end
    -- Picture and sound on the set itself, the way the game wants it: without the last three there is no sound.
    local function show()
        if not N("GRAPHICS::_UPDATE_BINK_MOVIE_ON_ENTITY","h,i32,i32->b",s.obj,0,s.movie) then return false end
        local ok,err=pcall(function()
            N("GRAPHICS::_ATTACH_BINK_MOVIE_TO_ENTITY","i32,h->",s.movie,s.obj)
            N("GRAPHICS::_ATTACH_BINK_MOVIE_TO_ENTITY_RENDER_TARGET","i32,h,i32->",s.movie,s.obj,0x05D79562)
            N("GRAPHICS::_SET_ENTITY_BINK_MOVIE_AUDIO","i32,h,f32,b->",s.movie,s.obj,0,true)
            N("GRAPHICS::SET_BINK_MOVIE_VOLUME","i32,f32->",s.movie,1)
        end)
        if not ok and not s.mute then s.mute=true E.log("TV: no sound: "..tostring(err)) end
        s.bound=target(s.obj)
        return true
    end
    -- The television you look at, from this list of stations ({at={x,y,z},...} on the hull).
    -- settled: you sit or lie. Then it works from further off and whichever way you face, the one before you first.
    function S.near(ship,p,stations,settled)
        local x,y,z=N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ship,F.at(p))
        local hd=F.heading(p)-F.heading(ship)
        local fx,fy=-math.sin(hd),math.cos(hd)
        local best,far
        for _,q in stations do
            local dx,dy=q.at[1]-x,q.at[2]-y
            local d=math.sqrt(dx*dx+dy*dy)
            local faces=d<.5 or (dx*fx+dy*fy)/d>.6
            local reach=if settled then math.max(q.reach or 0,T.SEATED) else q.reach or T.REACH
            local cost=if faces then d else d+T.SEATED
            if d<reach and math.abs(z-q.at[3])<1.7 and (faces or settled) and (not far or cost<far) then best,far=q,cost end
        end
        return best
    end
    local function same(q) return s~=nil and F.distance(s.station.at[1],s.station.at[2],q.at[1],q.at[2])<.4 and math.abs(s.station.at[3]-q.at[3])<.4 end
    function S.text(q) return if same(q) then string.format("Next channel (%d of %d, hold: off)",s.channel,#E.channels) else "Turn on TV" end
    function S.next(now)
        if not s then return end
        s.tries=0
        for k=1,#E.channels do if tune((s.channel)%#E.channels+1,now) then return end end
        S.stop()
        return "TV unavailable."
    end
    function S.same(q) return q~=nil and same(q) end
    -- held: the button is down. Returns a message to show, if any.
    local pressed
    function S.button(ship,q,held,now)
        if not held then
            local t=pressed
            pressed=nil
            if not t or t.done or not q then return end
            if same(q) then
                return S.next(now)
            end
            S.stop()
            local obj,model=E.find(ship,q)
            if not obj then E.log("TV: not found at its place") return "TV unavailable." end
            s={ship=ship,station=q,obj=obj,model=model,look=0,tries=0}
            if not tune(S.last or 1,now) then S.stop() return "TV unavailable." end
            E.log(string.format("TV on, channel %d, target %s",s.channel,tostring(target(obj))))
            return
        end
        pressed=pressed or {at=now}
        if not pressed.done and q and same(q) and now-pressed.at>T.HOLD then pressed.done=true S.stop() end
        return
    end
    -- Every frame; keeps the picture on the screen.
    function S.tick(ship,p,now)
        if not s then return end
        if ship~=s.ship or not p then return S.stop() end
        if now<s.look then return end
        s.look=now+.2
        local x,y=F.at(ship)
        local a,b=F.at(p)
        if F.distance(x,y,a,b)>45 then return S.stop() end
        if not there(s.obj) then
            local obj=E.find(ship,s.station)
            if not obj then
                s.lost=s.lost or now
                if now-s.lost>6 then
                    -- The game clears the cabin away when you are not near: it goes on when the set is back.
                    if s.movie then silence() E.log("TV: its set is out of sight, waits") end
                    s.look=now+1
                end
                return
            end
            s.obj,s.bound=obj,nil
        end
        s.lost=nil
        if not s.movie then
            if not tune(s.channel,now) then S.stop() end
            return
        end
        local state=N("GRAPHICS::_GET_BINK_MOVIE_LOAD_STATE","i32->i32",s.movie)
        if state~=s.state then
            -- What it reports at the end of a programme is not written down anywhere: keep a note.
            if s.state then E.log(string.format("TV: programme %d went from state %s to %s after %.0f s",s.channel,tostring(s.state),tostring(state),now-s.at)) end
            s.state=state
        end
        if state==2 then
            local current=target(s.obj)
            if (not s.bound or current~=s.bound) and show() then
                if not s.playing then
                    s.playing=true
                    N("GRAPHICS::SET_BINK_MOVIE_TIME","i32,f32->",s.movie,0)
                    N("GRAPHICS::SET_BINK_MOVIE_AUDIO_FRONTEND","i32,b->",s.movie,false)
                    N("GRAPHICS::PLAY_BINK_MOVIE","i32->",s.movie)
                    show()
                    E.log(string.format("TV: channel %d, programme %d plays, target %s, sound %s",s.channel,clips[s.channel],tostring(s.bound),if s.mute then "no" else "from the set"))
                end
                S.last,s.tries=s.channel,0
            end
        end
        -- A programme that is over, or does not come: the next one.
        if (s.bound and state~=2) or (not s.bound and now-s.at>5) or now-s.at>1800 then
            s.tries+=1
            if s.tries>6 or not tune(if s.tries>2 then s.channel%#E.channels+1 else s.channel,now) then
                E.log("TV: no programme would play")
                S.stop()
                return "TV unavailable."
            end
        end
        return
    end
    return S
end
return T
