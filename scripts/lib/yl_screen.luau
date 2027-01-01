-- What the phone app looks like: a sea chart with a compass on which the yacht turns along, and the lists below it.
-- The pictures come from tools/app_art.py; where they are in the file stands in yl_art. Also the black of the fades.
local A=require("yl_art")
local Lang=require("yl_lang")
local Letters=require("yl_letters")
local S={}
local W,H=690,1206
local NAME="yl_chart_art"
local key=nil
local hash=vise.joaat(NAME)
local function rgb(n) return {bit32.extract(n,16,8),bit32.extract(n,8,8),bit32.extract(n,0,8)} end
local THEME={
    day={art=A.head.day,paper=rgb(0xF4F9FA),bar=rgb(0xE3EEF2),ink=rgb(0x17303F),soft=rgb(0x4F6B7A),line=rgb(0xC6D8E0),mark=rgb(0xA8246F),on=rgb(0xFFFFFF)},
    night={art=A.head.night,paper=rgb(0x0B151C),bar=rgb(0x12222D),ink=rgb(0xD3E0E6),soft=rgb(0x8AA3B0),line=rgb(0x223845),mark=rgb(0xEE74B6),on=rgb(0x1E0A16)},
}
local WHITE={255,255,255}
local LEFT,RIGHT=36,654
local TAB_Y,STRIP_Y=1092,A.head.h

-- A part of the picture (sx,sy,sw,sh) at a place on the phone.
local function put(x,y,w,h,sx,sy,sw,sh,c,a,page)
    local from,P=if page then page.hash else hash,page or A
    vise.native.call("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV","u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
        if page then page.key else key,from,(x+w/2)/W,(y+h/2)/H,w/W,h/H,0,c[1],c[2],c[3],a or 255,sx/P.W,sy/P.H,(sx+sw)/P.W,(sy+sh)/P.H)
end
local function fill(x,y,w,h,c,a) local p=A.plain put(x,y,w,h,p[1],p[2],p[3],p[4],c,a) end
local function icon(name,x,y,size,c) local i=A.icon[name] put(x,y,size,size,i[1],i[2],A.icon.size,A.icon.size,c) end
-- Rounded corners: the four corners keep their shape, the rest is stretched.
local function box(x,y,w,h,c)
    local sx,sy,size,r=A.round[1],A.round[2],A.round[3],A.round[4]
    local across={{x,r,sx,r},{x+r,w-2*r,sx+r,size-2*r},{x+w-r,r,sx+size-r,r}}
    local down={{y,r,sy,r},{y+r,h-2*r,sy+r,size-2*r},{y+h-r,r,sy+size-r,r}}
    for _,v in down do for _,u in across do put(u[1],v[1],u[2],v[2],u[3],v[3],u[4],v[4],c) end end
end
-- The letters that are not in the picture itself, for the language of now: {W, H, text, bold, key, hash}
local GROUP={fr="lat",de="lat",it="lat",es="lat",mx="lat",br="lat",pl="lat",ru="ru",ko="ko",ja="ja",zh="zh",zht="zht"}
local more,group=nil,nil
local function drop()
    if more then vise.gameui.picture_release(more.key) end
    more,group=nil,nil
end
local function letters()
    local g=GROUP[Lang.code]
    if g==group then return end
    drop()
    group=g
    local q=g and Letters[g]
    if not q then return end
    local name="yl_letters_"..g
    local got,why=vise.gameui.picture_load("lib/"..name..".png",name)
    if type(got)~="string" then vise.log("[Leonida Yachts] no letters for "..Lang.code..": "..tostring(why)) return end
    more={W=q.W,H=q.H,text=q.text,bold=q.bold,key=got,hash=vise.joaat(name)}
end
-- One letter: where it is, in which set of letters, and in which picture (nil: the one of the app).
local function glyph(f,n)
    if n>=32 and n<=126 then return f[1][n-31],f,nil end
    if n==160 or n==8239 then return f[1][1],f,nil end
    local set=more and (if f==A.bold then more.bold else more.text)
    local g=set and set[1][n]
    if g then return g,set,more end
    return f[1][32],f,nil
end
-- The numbers of the letters. By hand: the game side has no utf8 library.
local function codes(s)
    local t,i={},1
    while i<=#s do
        local b=string.byte(s,i)
        local more=if b>=240 then 3 elseif b>=224 then 2 elseif b>=192 then 1 else 0
        local n=if more==3 then b-240 elseif more==2 then b-224 elseif more==1 then b-192 else b
        for k=1,more do n=n*64+(string.byte(s,i+k) or 128)%64 end
        table.insert(t,n)
        i+=more+1
    end
    return t
end
local function wide(t,size,f)
    local n=0
    for _,q in t do n+=glyph(f,q)[4] end
    return n*size/f.size
end
-- y is the middle of the capitals. side: 0 from x on, 1 up to x, .5 around it. Too long for room: smaller.
local function text(s,x,y,size,c,f,side,room)
    f=f or A.text
    s=tostring(s)
    local own=Lang.t(s)
    letters()
    local t=codes(if more or not GROUP[Lang.code] then own else s)
    local long=wide(t,size,f)
    if room and long>room then size*=room/long long=room end
    local k=size/f.size
    x-=long*(side or 0)
    local base=y+f.cap/2*k
    for _,n in t do
        local g,set,page=glyph(f,n)
        if n~=32 and n~=160 and n~=8239 then put(x-g[5]*k,base-set.base*k,g[3]*k,set.h*k,g[1],g[2],g[3],set.h,c,nil,page) end
        x+=g[4]*k
    end
end

function S.load()
    if key then return true end
    local got,why=vise.gameui.picture_load("lib/yl_atlas.png",NAME)
    if type(got)~="string" then return false,why end
    key=got
    return true
end
-- Photos of the yachts, below each other in one picture. Only loaded once you look at the yachts for sale.
local PHOTO={W=656,H=1104,h=368,at={dibnah=0,calder=1,yakuruna=2}}
local photos=nil
local function photo(id,y)
    local n=PHOTO.at[id or ""]
    if not n or photos==false then return 0 end
    if not photos then
        local got,why=vise.gameui.picture_load("lib/yl_yachts.png","yl_yachts")
        photos=if type(got)=="string" then {W=PHOTO.W,H=PHOTO.H,key=got,hash=vise.joaat("yl_yachts")} else false
        if not photos then vise.log("[Leonida Yachts] no photos: "..tostring(why)) return 0 end
    end
    local w=RIGHT-LEFT
    local h=w*PHOTO.h/PHOTO.W
    put(LEFT,y,w,h,0,n*PHOTO.h+1,PHOTO.W,PHOTO.h-2,WHITE,nil,photos)
    return h+18
end
function S.release()
    drop()
    if photos then vise.gameui.picture_release(photos.key) end
    photos=nil
    if key then vise.gameui.picture_release(key) end
    key=nil
end
function S.fade(a)
    if a>0 and S.load() then fill(0,0,W,H,{2,8,16},math.floor(255*math.min(a,1))) end
end

-- The chart: what the yacht is doing, and which way it lies.
local function chart(v,t)
    local d=A.head
    put(0,0,d.w,d.h,t.art[1],t.art[2],d.w,d.h,WHITE)
    local h=v.head
    text(v.clock,LEFT,54,30,t.soft,A.bold)
    text(v.title,LEFT,122,30,t.mark,A.bold,0,290)
    text(h.state,LEFT,170,54,t.ink,A.bold,0,300)
    if h.detail then text(h.detail,LEFT,218,28,t.soft,nil,0,300) end
    if h.heading then
        local q=A.ship
        local n=math.floor(h.heading/(360/q.n)+.5)%q.n
        local size=188
        put(d.ring[1]-size/2,d.ring[2]-size/2,size,size,q.x+n%q.row*q.step,q.y+n//q.row*q.step,q.size,q.size,WHITE)
    end
    fill(0,STRIP_Y,W,96,t.bar)
    for i,r in {{"Speed",h.speed},{"Fuel",h.fuel and string.format("%d%%",math.floor(h.fuel*100+.5))},{"Heading",h.heading and string.format("%03d",math.floor(h.heading+.5)%360)}} do
        local x=LEFT+(i-1)*218
        text(r[1],x,STRIP_Y+27,23,t.soft,nil,0,205)
        text(r[2] or "-",x,STRIP_Y+62,36,t.ink,A.bold)
        if i==2 and h.fuel then
            fill(x+92,STRIP_Y+58,92,8,t.line)
            fill(x+92,STRIP_Y+58,92*math.clamp(h.fuel,0,1),8,t.mark)
        end
    end
    return STRIP_Y+112
end
local ROW,OPEN=78,126 -- a line, and the one you are on, with its explanation
-- Which lines fit: the one you are on is always among them, with the next one in sight.
function S.window(n,focus,room)
    local fit=math.max(1,math.floor((room-OPEN)/ROW)+1)
    local first=math.clamp(focus-fit+2,1,math.max(1,n-fit+1))
    return first,math.min(n,first+fit-1)
end
local function list(v,t,top,bottom)
    local first,last=S.window(#v.rows,v.focus,bottom-top)
    local y=top
    for i=first,last do
        local r=v.rows[i]
        local on=i==v.focus
        local ink=if on then t.on else t.ink
        if on then box(18,y,W-36,OPEN-4,t.mark) elseif i~=last and i+1~=v.focus then fill(LEFT,y+ROW-1,RIGHT-LEFT,1,t.line) end
        local mid=y+(if on then 42 else ROW/2)
        text(r[1],LEFT,mid,36,ink,if on then A.bold else A.text,0,390)
        local value=r[2] or ""
        if value==">" then icon("next",RIGHT-34,mid-19,38,if on then t.on else t.soft)
        elseif value~="<" then text(value,RIGHT,mid,32,if on then t.on else t.soft,nil,1,210) end
        if on and r[3] then text(r[3],LEFT,y+88,26,ink,nil,0,RIGHT-LEFT) end
        y+=if on then OPEN else ROW
    end
    if last-first+1<#v.rows then
        local long=bottom-top-12
        fill(W-9,top+long*(first-1)/#v.rows,4,long*(last-first+1)/#v.rows,t.soft)
    end
end
-- v: tabs, tab, title, clock, night, head (only on the first page of a tab), rows, focus, notice
function S.draw(v)
    local t=if v.night then THEME.night else THEME.day
    fill(0,0,W,H,t.paper)
    local top
    if v.head then top=chart(v,t)
    else
        text(v.clock,LEFT,54,30,t.soft,A.bold)
        text(v.title,LEFT,124,56,t.ink,A.bold,0,RIGHT-LEFT)
        fill(LEFT,178,RIGHT-LEFT,3,t.mark)
        top=200
        local row=v.rows[v.focus]
        top+=photo(if v.page=="shop" then row and row[5] elseif v.page=="buy" then v.pick else nil,top)
    end
    local bottom=if v.tabs then TAB_Y-12 else H-40
    if v.notice then
        bottom-=84
        box(18,bottom+8,W-36,70,t.ink)
        icon("note",32,bottom+22,42,t.paper)
        text(v.notice,90,bottom+43,28,t.paper,nil,0,W-36-90)
    end
    list(v,t,top,bottom)
    if v.tabs then
        fill(0,TAB_Y,W,H-TAB_Y,t.bar)
        local each=W/#v.tabs
        for i,q in v.tabs do
            local on=q[1]==v.tab
            local c=if on then t.mark else t.soft
            local x=(i-.5)*each
            if on then fill(x-each/2+14,TAB_Y,each-28,5,t.mark) end
            icon(q[1],x-23,TAB_Y+18,46,c)
            text(q[2],x,TAB_Y+84,25,c,if on then A.bold else A.text,.5,each-12)
        end
    end
end
return S
