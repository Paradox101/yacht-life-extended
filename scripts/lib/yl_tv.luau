-- The television: our channel on its screen, from the game's own broadcasts. Before we take a screen we look whose it
-- is, and it gets back what was on it, as long as it is still ours.
local Actions=require("yl_actions")
local Rest=require("yl_rest")
local I=require("yl_interior")
local F=require("yl_fleet")
local View=require("yl_view")
local Berth=require("yl_berth")
local N=vise.native.call
local TV={}
TV.channels={"TV/SHOW_BYB_CALF","TV/NEWS_NAR_WZL_BANANA","TV/SHOW_DEST_DRSS_P1","TV/SHOW_WDIH_COLD_P2"}
local IDLE=35 -- what an idle set shows
local function bare(id) return id==-1 or id==0 end

-- The set
local function at(h,station)
    local q=station.at
    return F.offset(h,q[1],q[2],q[3])
end
local function visible(o) return N("ENTITY::IS_ENTITY_VISIBLE","h->b",o)~=false end
local function exact(h,station)
    local model=station.hash or vise.mm3_64(station.model)
    local x,y,z=at(h,station)
    local slack=if F.speed(h)>.85 then .75 else .2 -- under way it is a little behind
    for _,o in F.things(x,y,z,2.1) or {} do
        if F.matches(o,model) and visible(o) then
            local a,b,c=F.at(o)
            if F.distance(x,y,a,b)<slack and math.abs(c-z)<slack then return o,model end
        end
    end
    return nil,model
end
local screens={} -- which models can show a picture
local function hasScreen(m)
    if screens[m]==nil then
        screens[m]=m==vise.mm3_64("prop_am_tv_03a") or m==vise.mm3_64("prop_am_tv_03b") or N("GRAPHICS::_GET_RENDERTARGET_NUM_OF_MODEL","u64->u32",m)==1
    end
    return screens[m]
end
-- That set, or else the nearest one that can show something.
function TV.find(h,station)
    local o,model=exact(h,station)
    if o then return o,model end
    local x,y,z=at(h,station)
    local best,far,kind=nil,1.3,nil
    for _,q in F.things(x,y,z,2.6) or {} do
        if not visible(q) then continue end
        local m=N("ENTITY::GET_ENTITY_MODEL","h->u64",q)
        if not hasScreen(m) then continue end
        local a,b,c=F.at(q)
        local d=F.distance(x,y,a,b)
        if d<far and math.abs(c-z)<.9 then best,far,kind=q,d,m end
    end
    if best and station.told~=kind then
        station.told=kind
        vise.log(string.format("[Leonida Yachts] TV: another set, %s, %.2f m from its place",if type(kind)=="number" then string.format("0x%016X",kind) else tostring(kind),far))
    end
    return best,kind
end
local function on(o) return N("HUD::_GET_ENTITY_RENDER_TARGET_ID","h,i32->i32",o,0) end
local function put(o,id) N("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY","h,i32,i32->i32",o,0,id) end -- vise-validate: ignore

-- s: h, station, obj, model, first (what was on it), ours (what we put on it, once there), movie, channel, clock
local function present(s)
    if F.matches(s.obj,s.model) then return true end
    -- On the CB69 a thing can get a new number any moment: the same set, showing what we left on it, is the same one.
    if not F.live(s.h,vise.mm3_64("calder")) then return false end
    local o,model=exact(s.h,s.station)
    if not o or model~=s.model or on(o)~=(s.ours or s.first) then return false end
    s.obj=o
    return true
end
local function off(s,last)
    if s.ours and present(s) and on(s.obj)==s.ours then
        if last and bare(s.first) then N("GRAPHICS::_REMOVE_PER_ENTITY_RENDER_TARGET","h->",s.obj)
        else
            put(s.obj,IDLE)
            s.ours=IDLE
        end
    end
    if s.movie then
        N("GRAPHICS::STOP_BINK_MOVIE","i32->",s.movie)
        N("GRAPHICS::RELEASE_BINK_MOVIE","i32->",s.movie)
    end
    s.movie,s.channel,s.playing=nil,nil,false
end
local function tune(s,n)
    off(s)
    local m=N("GRAPHICS::_SET_BINK_MOVIE_FROM_HASH","u32,b,b,i32,b,f32->i32",vise.joaat(TV.channels[n]),true,true,0,false,1)
    if not m or m<0 then return false end
    s.movie,s.channel,s.asked=m,n,s.clock
    N("GRAPHICS::PLAY_BINK_MOVIE","i32->",m)
    return true
end
-- Keeps it on the screen. False when it does not come, or somebody else took the screen.
local function picture(s)
    local is=on(s.obj)
    if s.playing then
        if is~=s.ours and is~=IDLE then return false end
        s.ours=is
        return true
    end
    if N("GRAPHICS::_GET_BINK_MOVIE_LOAD_STATE","i32->i32",s.movie)==2 then
        if not bare(is) and is~=IDLE then return false end
        if N("GRAPHICS::_UPDATE_BINK_MOVIE_ON_ENTITY","h,i32,i32->b",s.obj,0,s.movie) then
            s.ours,s.playing=on(s.obj),true
            return true
        end
    end
    return s.clock-s.asked<=4
end
function TV.stop(t)
    local s=t.tv
    if not s then return end
    Actions.clear(t)
    off(s,true)
    t.tv=nil
end
function TV.start(t,h,station,now)
    if not station then return false end
    local o,model=exact(h,station)
    if not o then return false end
    local first=on(o)
    if not bare(first) and first~=IDLE then return false end
    local s={h=h,station=station,obj=o,model=model,first=first,clock=0,last=now,armed=false}
    t.tv=s
    if station==I.layout.dibnah.tv and Berth.couch~=false then -- without a couch you watch standing
        s.couch=Rest.seat(t,h,true)
        if not s.couch then return false end
    end
    View.start(t,h,F,if s.couch then I.layout.dibnah else station)
    return t.cam~=nil and tune(s,1)
end

-- The buttons
local STAND_UP=0x3B24C470
local TAKEN={0xA65EBAB4,0xDEB34313,0x4D8FB4C1,0xFDA83190,0xD9D0E1C0,0xC7B5340A,0x156F7119,0x8FFC75D6,0x911CB09E,0x05CA7C52,0x43DBF61F}
local ALSO={}
for _,name in {"MELEE_ATTACK","MELEE_ATTACK_LIGHT","MELEE_ATTACK_HEAVY","MELEE_ALTERNATE_ATTACK","MELEE_GRAPPLE","ATTACK","ATTACK2","CONTEXT","RELOAD","JUMP","SPRINT","ENTER","DUCK","CHARACTER_WHEEL"} do
    table.insert(ALSO,vise.joaat("INPUT_"..name))
end
function TV.consume()
    for _,list in {ALSO,TAKEN} do for _,id in list do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,false) end end
end
local function any(t,q)
    for _,b in q.pad or {} do if vise.input.pad_is_down(b) then return true end end
    for _,k in q.key or {} do if vise.input.is_down(k) then return true end end
    for _,c in q.game or {} do if N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,c) then return true end end
    return q.line~=nil and Actions.pressed(t,q.line)
end
local QUIT={pad={"DPAD_DOWN","B"},key={"E","BACKSPACE"},game={0x05CA7C52,0x156F7119,0x308588E6},line=Actions.cancel}
local NEXT={pad={"Y","DPAD_RIGHT"},key={"RIGHT"},game={Actions.right},line=Actions.context}
local BACK={pad={"DPAD_LEFT"},key={"LEFT"},game={Actions.left}}
local VIEW={pad={"X"},key={"X"},line=Actions.sleep}
-- Every tick. Returns true when it is over, with a message if there is one, and true again when you get up from the couch.
function TV.step(t,now)
    local s=t.tv
    if not present(s) or not t.cam or (s.clock>.5 and not N("CAMERA::IS_CAM_ACTIVE","i32->b",t.cam)) or vise.gameui.phone.is_open() then return true end
    if s.couch then
        local sits=Rest.seated(t)
        if s.seated and not sits then return true,nil,true end
        if not s.seated and sits then s.seated,s.since=true,s.clock
        elseif not sits and s.clock>14 then return true,"Seat unavailable." end
    end
    local is=on(s.obj)
    if is~=s.ours and is~=IDLE and not bare(is) then return true end
    -- First the room, then the screen; X changes it.
    local wide=s.wide
    if wide==nil then wide=not s.since or s.clock-s.since<2.1 end
    if s.clock>.1 then View.start(t,s.h,F,if not s.couch then s.station elseif not s.seated then I.layout.dibnah elseif wide then s.couch else s.station) end
    s.clock+=math.clamp(now-s.last,0,.08)
    s.last=now
    for _,id in TAKEN do N("PAD::ENABLE_CONTROL_ACTION","i32,u32->",0,id) end
    local quit,view,nextOne,before=any(t,QUIT),any(t,VIEW),any(t,NEXT),any(t,BACK)
    N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,STAND_UP,true)
    TV.consume()
    if s.armed then
        if quit then return true,nil,s.seated end
        if nextOne or before then
            if not tune(s,(s.channel-1+(if before then -1 else 1))%#TV.channels+1) then return true,"TV unavailable." end
        elseif view and s.couch then s.wide=not wide end
    end
    s.armed=not (quit or view or nextOne or before)
    Actions.show(t,"watch",if s.couch then {{Actions.context,"Channel"},{Actions.sleep,"Camera"},{Actions.cancel,"Turn off"}} else {{Actions.context,"Channel"},{Actions.cancel,"Turn off"}})
    if not picture(s) then return true,"TV unavailable." end
    return
end
return TV
