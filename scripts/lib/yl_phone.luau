-- The app on the game's own phone: a tile on its home screen, and our picture on the phone in the hand.
-- The picture goes by a render target of our own. That is hung on the phone once it has been drawn a few times, and
-- the phone's own is hung back before ours is given up. How that is done comes from the SilkPath phone.
local Screen=require("yl_screen")
local N=vise.native.call
local phone=vise.gameui.phone
local now=vise.time.clock
local P={}
local WIDE,HIGH,FORMAT=690,1206,28
local GRACE,GUARD,KEEP,DRAWN=1.5,.3,.7,3 -- wait for the hand; no new start; hold the target after closing; pictures before it shows
-- The phone's buttons as the game knows them; some have more than one name for the same thing.
local GAME={{"DPAD_UP",0x911CB09E},{"DPAD_DOWN",0x4403F97F},{"DPAD_LEFT",0xAD7FCC5B},{"DPAD_RIGHT",0x65F9EC5B},{"A",0x43DBF61F},{"B",0x308588E6}}
local OTHER={0x0DC15ADD,0x6319DB71,0xB1DA5574,0x05CA7C52,0x1AF81D9E,0xA65EBAB4,0x82A9B758,0xDEB34313,0x37933367,0xC7B5340A,
    0x22A3B800,0x156F7119,0xD596CFB0,0x771D6E13,0x7C0162C0,0x4CF871D0}
-- And the keys themselves, for when the game gives nothing.
local KEYS={B={"BACKSPACE","R"},DPAD_UP={"UP"},DPAD_DOWN={"DOWN"},DPAD_LEFT={"LEFT"},DPAD_RIGHT={"RIGHT","E"},A={"ENTER","SHIFT"}}
local ORDER={"B","DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT","A"}

local tile,art,locked=nil,nil,nil
local open=false
local since,guard=0,0
local ready=false -- the button that opened it has been let go
local pane=nil -- our target: {id, on=the phone it hangs on, old=the phone's own, hung, drawn, free=when it may go}

local function mute()
    for _,g in GAME do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,g[2],false) end
    for _,id in OTHER do N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,false) end
end
local function held()
    for _,g in GAME do
        N("PAD::ENABLE_CONTROL_ACTION","i32,u32->",0,g[2])
        local down=N("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,g[2])
        N("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,g[2],false)
        if down then return g[1] end
    end
    for _,name in ORDER do
        if vise.input.pad_is_down(name) then return name end
        for _,k in KEYS[name] do if vise.input.is_down(k) then return name end end
    end
    return nil
end
local function inHand(ped)
    local model=N("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED","h->u32",ped)
    if not model or model==0 then return nil end
    for _,side in {"RIGHT","LEFT"} do
        local o=N("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_"..side.."_HAND","h->h",ped)
        if vise.native.handle_valid(o) and N("ENTITY::GET_ENTITY_MODEL","h->u32",o)==model then return o end
    end
    return nil
end
-- What this says back is always 1; look at shown() for what really hangs there.
local function hang(o,id) N("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY","h,i32,i32->i32",o,0,id) end -- vise-validate: ignore
local function shown(o) return N("HUD::_GET_ENTITY_RENDER_TARGET_ID","h,i32->i32",o,0) end

function P.close()
    if not open then return end
    open=false
    guard=now()+GUARD
    if not pane then return end
    pane.free=now()+KEEP
    if pane.hung and vise.native.handle_valid(pane.on) then
        local is=shown(pane.on)
        if is==pane.id or is==pane.old then hang(pane.on,pane.old) end
    end
end
local function drop()
    if not pane then return end
    if pane.hung and vise.native.handle_valid(pane.on) and shown(pane.on)==pane.id then return end -- never while it still hangs there
    N("GRAPHICS::_DEALLOCATE_RENDER_TARGET","i32->",pane.id)
    pane=nil
end
function P.register()
    if tile or not vise.gameui.available() then return end
    if not art then
        -- The game refuses a changed picture under the same file name until it restarts: a new picture, a new name.
        local got,why=vise.gameui.picture_load("lib/yl_tile.png","yl_tile")
        if type(got)~="string" then error("icon: "..tostring(why)) end
        art=got
    end
    local id,why=phone.app_add("yachtlife","Leonida Yachts",art)
    if type(id)~="number" then error("tile: "..tostring(why)) end
    tile=id
    vise.log("[Leonida Yachts] phone ready")
end
-- The game's own look for an app that is not available now.
function P.lock(on)
    if on then P.close() end
    if not tile or locked==on then return end
    local ok,why=phone.app_lock(tile,on)
    if not ok then error("app lock: "..tostring(why)) end
    locked=on
    vise.log("[Leonida Yachts] App "..(if on then "locked" else "available"))
end
-- ped nil: not now. Returns whether the app is open, the button just pressed, and whether it opened just now.
function P.poll(ped)
    local t=now()
    if not open and pane and t>=pane.free then drop() end
    -- Always asked, so that a start from a moment ago does not open the app later.
    local starts=if tile then phone.app_poll(tile) else 0
    local out=phone.is_open()
    if not open and t<guard and out then mute() end
    if locked or not ped or not out then P.close() return false end
    local fresh=false
    if not open then
        if pane or t<guard or type(starts)~="number" or starts<1 then return false end
        local ok,why=Screen.load()
        if not ok then error("screen: "..tostring(why)) end
        open,ready,fresh,since=true,false,true,t
    end
    local press=held()
    mute()
    local o=inHand(ped)
    if not o and not pane and t-since<GRACE then return true,nil,fresh end
    if not o or (pane and o~=pane.on) then P.close() return false end
    if not pane then
        local id=N("GRAPHICS::_ALLOCATE_RENDER_TARGET","i32,i32,i32,b->i32",WIDE,HIGH,FORMAT,false)
        if id<=0 then error("no display surface") end
        pane={id=id,on=o,drawn=0,free=0}
    end
    if not pane.hung and pane.drawn>=DRAWN then
        local old=shown(o)
        if old<=0 or old==pane.id then error("phone screen unavailable") end
        pane.old=old
        hang(o,pane.id)
        pane.hung=true
    end
    if not press then ready=true end
    local is=if pane.hung then shown(o) else nil
    if is==nil or (is~=pane.id and is~=pane.old) then
        if t-since>2 then P.close() return false end
        return true,nil,fresh
    end
    if ready and press and t-since>.22 then ready=false return true,press,fresh end
    return true,nil,fresh
end
function P.draw(view)
    if not open or not pane then return end
    N("HUD::SET_TEXT_RENDER_ID","i32->",pane.id)
    local ok,why=pcall(Screen.draw,view)
    N("HUD::SET_TEXT_RENDER_ID","i32->",0) -- back to the screen itself, whatever happened
    if not ok then error(why) end
    pane.drawn+=1
end
function P.unload()
    P.close()
    if tile then phone.app_remove(tile) end
    if art then vise.gameui.picture_release(art) end
    Screen.release()
end
return P
