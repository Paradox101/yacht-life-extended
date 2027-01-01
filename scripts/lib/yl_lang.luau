-- The language of the texts: that of the game. Everything is written in English and put over where it reaches the
-- screen; the words are in yl_words. What is not in there stays English.
local Words=require("yl_words")
local T={code="en"}
-- The game answers with the joaat of a language code. Only "en" has been seen; of the others every usual form is here.
local CODES={
    en={"en","en-us","en-gb","us","american","english"},
    fr={"fr","fr-fr","fr-ca","french"},
    de={"de","de-de","german"},
    it={"it","it-it","italian"},
    es={"es","es-es","spanish"},
    mx={"mx","es-mx","es-419","es-la","es-us","mexican"},
    br={"br","pt","pt-br","pt-pt","brazilian","portuguese"},
    pl={"pl","pl-pl","polish"},
    ru={"ru","ru-ru","russian"},
    ko={"ko","ko-kr","kr","korean"},
    ja={"ja","ja-jp","jp","japanese"},
    zh={"zh","zh-cn","zh-sg","zh-hans","zh-hans-cn","cn","sc","zhs","chs","chinesesimp","chinesesimplified","chinese"},
    zht={"zht","zh-tw","zh-hk","zh-hant","zh-hant-tw","tw","tc","cht","chinesetrad","chinesetraditional"},
}
local OLD={[0]="en","fr","de","it","es","br","pl","ru","ko","zht","ja","mx","zh"} -- should it be a number: the order of GTA V
local NOFONT={ja=true,zh=true,zht=true,ko=true} -- not in the letters VISE draws with (measured)
local byHash
function T.named(v)
    if type(v)~="number" then return nil end
    if v>=0 and v<32 then return OLD[v] end
    if not byHash then
        byHash={}
        for code,names in CODES do
            for _,n in names do
                byHash[vise.joaat(n)%4294967296]=code
                byHash[vise.joaat((string.gsub(n,"-","_")))%4294967296]=code
            end
        end
    end
    return byHash[v%4294967296]
end
local known,many={},0
local function forget() known,many={},0 end
function T.set(code)
    if T.code~=code then T.code=code forget() end
end
local nextAsk,said=0,nil
-- With every text; asks the game now and then, for the language can be changed while playing.
function T.tick(now)
    if now<nextAsk and nextAsk-now<10 then return end
    nextAsk=now+4
    local ok,v=pcall(vise.native.call,"LOCALIZATION::GET_CURRENT_LANGUAGE","->u32")
    local says=tostring(v)
    if says==said then return end
    said=says
    local code=ok and T.named(v) or nil
    T.set(code or "en")
    vise.log(string.format("[Leonida Yachts] language: %s (the game says %s%s)",T.code,says,if code then "" else ", unknown"))
end

-- The lines with something filled in, the longest first: {pattern, line, which value is which}
local forms
local function prepare()
    forms={}
    for line in Words do
        if not string.find(line,"{%d}") then continue end
        local order={}
        local p=string.gsub(line,"[%^%$%(%)%%%.%[%]%*%+%-%?]","%%%0")
        p=string.gsub(p,"{(%d)}",function(n) table.insert(order,n) return "(.-)" end)
        table.insert(forms,{"^"..p.."$",line,order})
    end
    table.sort(forms,function(a,b) return if #a[2]~=#b[2] then #a[2]>#b[2] else a[2]<b[2] end)
end
local function word(s)
    local w=Words[s]
    return w and (w[T.code] or (T.code=="mx" and w.es)) or nil
end
local function over(s,deep)
    local w=word(s)
    if w then return w end
    local told=string.match(s,"^Captain: (.+)$")
    if told and deep<3 then return (word("Captain") or "Captain")..": "..over(told,deep+1) end
    if deep<3 then
        for _,f in forms do
            local got={string.match(s,f[1])}
            if got[1]==nil then continue end
            local to=word(f[2])
            if not to then return s end
            local value={}
            for i,n in f[3] do value[n]=over(got[i],deep+1) end
            return (string.gsub(to,"{(%d)}",value))
        end
    end
    -- A row of keys with what they do, kept apart by wide spaces.
    if string.find(s,"%S  +%S") then
        return (string.gsub(s.."  ","(.-)(  +)",function(a,gap) return (if a=="" then a else word(a) or a)..gap end):sub(1,-3))
    end
    return s
end
function T.t(s)
    if vise.time and type(s)=="string" then T.tick(vise.time.clock()) end
    if T.code=="en" or type(s)~="string" or s=="" then return s end
    local got=known[s]
    if got then return got end
    if not forms then prepare() end
    got=over(s,0)
    if many>=600 then forget() end -- numbers that count on
    known[s]=got
    many+=1
    return got
end
-- For text that VISE itself draws.
function T.plain(s) return if NOFONT[T.code] then s else T.t(s) end
-- The same drawing, with the texts put over.
function T.drawing(D)
    return setmetatable({
        text=function(s,...) return D.text(T.plain(s),...) end,
        measure=function(s,...) return D.measure(T.plain(s),...) end,
    },{__index=D})
end
-- ui_kit with that drawing.
function T.kit(U) return setmetatable({draw=T.drawing(U.draw)},{__index=U}) end
return T
