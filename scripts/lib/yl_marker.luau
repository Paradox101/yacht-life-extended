-- The yacht on the map: one icon that moves along. Without our own picture the game's boat icon is used.
local N=vise.native.call
local M={}
local GAME_STYLE=0xFA79D23F
local icon={tried=false,sprite=nil,style=nil}
local blip=nil -- {id, x, y}
local label,home=nil,nil
local SIZE=32
-- A white yacht from the side, on blue.
local SHAPE={{17,21,function(x,y) return x>=y-13 and x<=44-y end},{13,15,function(x) return x>=10 and x<=21 end},{8,12,function(x) return x>=15 and x<=17 end},{24,24,function(x) return x>6 and x<25 end}}
local function draw()
    local on,off=string.char(255,255,255,255),string.char(14,101,124,255)
    local pix={}
    for y=0,SIZE-1 do for x=0,SIZE-1 do
        local hit=false
        for _,q in SHAPE do hit=hit or (y>=q[1] and y<=q[2] and q[3](x,y)) end
        table.insert(pix,if hit then on else off)
    end end
    return table.concat(pix)
end
local function good(n) return type(n)=="number" and n~=0 end
local function make()
    icon.tried=true
    local map=vise.gameui.map
    if not map or not map.sprite_add then return end
    local sprite=map.sprite_add("yl_boat_icon",{rgba=draw(),width=SIZE,height=SIZE,shape="rounded",rim=7,rim_color=0xFFFFFF,fit="cover"})
    if not good(sprite) then return end
    icon.sprite=sprite
    local style=map.style_add("yl_ship",{parent=GAME_STYLE,sprite=sprite,sprite_color=0xFFFFFF,size=1.08})
    if good(style) then icon.style=style end
end
local function forget()
    if label then pcall(vise.gameui.text_key_release,label) end
    label=nil
end
function M.clear()
    if not blip then return end
    local b=buffer.create(4)
    buffer.writei32(b,0,blip.id)
    blip=nil
    pcall(N,"MAP::REMOVE_BLIP","buf->",b)
end
function M.move(x,y,isHome)
    if home~=isHome then M.clear() forget() home=isHome end
    if blip then
        local a,b=N("MAP::GET_BLIP_COORDS","i32->v3",blip.id)
        -- Not where we left it: the number is somebody else's by now.
        if math.abs(a-blip.x)+math.abs(b-blip.y)<3 then
            if math.abs(blip.x-x)+math.abs(blip.y-y)<1.5 then return end
            if N("MAP::SET_BLIP_COORDS","i32,v3->b",blip.id,x,y,1) then blip.x,blip.y=x,y return end
        end
        M.clear()
    end
    if not icon.tried then pcall(make) end
    local id=N("MAP::BLIP_ADD_FOR_COORDS","u32,v3->i32",icon.style or GAME_STYLE,x,y,1)
    if not good(id) then return end
    blip={id=id,x=x,y=y}
    label=label or vise.gameui.text_key(if isHome then "Leonida Yachts - Home" else "Leonida Yachts")
    if label then N("MAP::_BLIP_SET_TEXT_BY_HASH","i32,u32->",id,label) end
end
function M.unload()
    M.clear()
    forget()
    if icon.style then pcall(vise.gameui.map.style_remove,icon.style) end
    if icon.sprite then pcall(vise.gameui.map.sprite_remove,icon.sprite) end
end
return M
