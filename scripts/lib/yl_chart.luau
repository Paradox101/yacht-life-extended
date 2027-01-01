-- The captain's course as a line of dots on the map, and how far, how long and how much fuel it takes.
local C={}
C.MAX,C.GAP=26,70 -- dots at most, metres between them at least
-- Dots at even distances, counted back from the end, so they stay where they are while the yacht sails on.
function C.dots(list)
    local total=0
    for n=2,#list do total+=math.sqrt((list[n][1]-list[n-1][1])^2+(list[n][2]-list[n-1][2])^2) end
    local gap=C.GAP
    while total/gap>C.MAX-1 do gap*=2 end
    local out,want,gone={},0,0
    for n=#list,2,-1 do
        local a,b=list[n],list[n-1]
        local d=math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2)
        while d>0 and want<=gone+d and #out<C.MAX do
            local k=(want-gone)/d
            table.insert(out,{a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k})
            want+=gap
        end
        gone+=d
    end
    return out,total
end
function C.far(m) return if m<995 then string.format("%d m",math.floor(m/10+.5)*10) else string.format("%.1f km",m/1000) end
function C.time(s) return if s<75 then "1 min" else string.format("%d min",math.floor(s/60+.5)) end
-- What the engine uses per metre, learned under way. E: load(), save(rate).
function C.meter(E)
    local S={}
    local rate=E.load()
    if type(rate)~="number" or rate~=rate or rate<=0 or rate>.01 then rate=nil end
    local from,x0,y0,way
    function S.feed(x,y,fuel)
        if not fuel then from=nil return end
        if not from or fuel>from+.001 then from,x0,y0,way=fuel,x,y,0 return end
        local d=math.sqrt((x-x0)^2+(y-y0)^2)
        if d>400 then from=nil return end -- jumped, that was no sailing
        x0,y0,way=x,y,way+d
        if way>500 and from-fuel>.004 then
            local now=(from-fuel)/way
            rate=if rate then rate*.6+now*.4 else now
            from,way=fuel,0
            E.save(rate)
        end
    end
    -- The part of the tank this distance takes; nil when not known yet.
    function S.need(m) return if rate then rate*m else nil end
    return S
end
-- On the map. E: N, map (vise.gameui.map), key(text), free(key), log
function C.new(E)
    local N=E.N
    local S={}
    local ids,places={},{}
    local style,sprite,label,tried
    local function init()
        tried=true
        if not E.map or not E.map.sprite_add then return end
        local pix={}
        for y=0,15 do for x=0,15 do
            local d=math.sqrt((x-7.5)^2+(y-7.5)^2)
            table.insert(pix,if d<4.6 then string.char(120,225,245,255) elseif d<6.4 then string.char(8,60,78,255) else string.char(0,0,0,0))
        end end
        sprite=E.map.sprite_add("yl_course_dot",{rgba=table.concat(pix),width=16,height=16,fit="cover"})
        if type(sprite)~="number" or sprite==0 then sprite=nil return end
        style=E.map.style_add("yl_course",{parent=0xFA79D23F,sprite=sprite,sprite_color=0xFFFFFF,size=.42})
        if type(style)~="number" or style==0 then style=nil end
    end
    local function drop(n)
        if ids[n] then
            local b=buffer.create(4)
            buffer.writei32(b,0,ids[n])
            pcall(N,"MAP::REMOVE_BLIP","buf->",b)
        end
        ids[n],places[n]=nil,nil
    end
    function S.clear() for n=1,C.MAX do drop(n) end end
    -- list: the way still to go, from the yacht on; nil: nothing under way.
    function S.show(list)
        if not list or #list<2 then return S.clear() end
        if not tried then local ok,why=pcall(init) if not ok then E.log("course: "..tostring(why)) end end
        if not style then return end -- without a dot of our own the map would fill up with houses
        local dots=C.dots(list)
        for n=1,C.MAX do
            local q=dots[n]
            if not q then drop(n) continue end
            if ids[n] and (places[n][1]-q[1])^2+(places[n][2]-q[2])^2<16 then continue end
            if ids[n] and not N("MAP::SET_BLIP_COORDS","i32,v3->b",ids[n],q[1],q[2],1) then drop(n) end
            if not ids[n] then
                local id=N("MAP::BLIP_ADD_FOR_COORDS","u32,v3->i32",style,q[1],q[2],1)
                if not id or id==0 then return end
                ids[n]=id
                label=label or E.key("Leonida Yachts - Course")
                if label then N("MAP::_BLIP_SET_TEXT_BY_HASH","i32,u32->",id,label) end
            end
            places[n]=q
        end
    end
    function S.unload()
        S.clear()
        if label then pcall(E.free,label) end
        if style then pcall(E.map.style_remove,style) end
        if sprite then pcall(E.map.sprite_remove,sprite) end
        label,style,sprite,tried=nil,nil,nil,nil
    end
    return S
end
return C
