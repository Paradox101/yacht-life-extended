-- One and the same captain every time, and what he says out loud.
-- The game makes a random one of his model on each call. The first who comes aboard is remembered, face, hair and
-- uniform, and everyone after him gets that look. His lines are recorded ones from the game; which of them his voice
-- knows only shows by asking, so the ones that work are remembered as well.
local C={}
C.NONE=string.rep("\0",16)
C.LINES={
    hello={"greet_friendly","generic_greet","greet_response"},
    yes={"generic_yes","agree_friendly","yes_friendly","thanks_friendly","generic_thanks"},
    arrive={"cheer_friendly","generic_cheer",0x8A9AE125,"thanks_friendly","greet_friendly"}, -- the number: "cheer"
    bye={"goodbye_response","goodbye_friendly","generic_bye"},
}
-- A line is asked for by the hash of its name without the last mixing step (checked: generic_greet, greet_friendly).
function C.hash(s)
    if type(s)=="number" then return s end
    local h=0
    for i=1,#s do
        h=(h+string.byte(s,i))%4294967296
        h=(h+bit32.lshift(h,10))%4294967296
        h=bit32.bxor(h,bit32.rshift(h,6))
    end
    return h
end
-- The finished form of it: that is how the game reports what somebody is saying.
function C.full(s)
    local h=C.hash(s)
    h=(h+bit32.lshift(h,3))%4294967296
    h=bit32.bxor(h,bit32.rshift(h,11))
    return (h+bit32.lshift(h,15))%4294967296
end
-- The request as the game's own scripts fill it.
function C.request(context)
    local b=buffer.create(0x60)
    buffer.writeu32(b,0x10,context)
    buffer.writeu32(b,0x18,0xFFFFFFFF) -- any variation
    buffer.writeu32(b,0x1C,0xA7D938A5)
    buffer.writeu32(b,0x24,4)
    buffer.writeu32(b,0x28,2)
    buffer.writeu32(b,0x40,2)
    buffer.writeu32(b,0x44,0x00010101)
    return b
end
function C.new(E)
    local N=E.N
    local S={}
    local f,v -- getting dressed; about to say something
    local held -- his clothes stay loaded as long as he is there
    local saved=E.load("captain")
    if type(saved)~="table" or type(saved.items)~="table" or #saved.items<10 or type(saved.outfit)~="number" then saved=nil end
    local good=E.load("captainlines")
    if type(good)~="table" then good={} end
    local missed,mute,plain,look,last={},false,false,0,-99
    local function here(p) return p~=nil and E.valid(p) and N("ENTITY::DOES_ENTITY_EXIST","h->b",p)==true end
    local function items(p)
        local c=N("MISC::_REQUEST_OUTFIT_COLLECTION","->i32")
        local t={}
        local ok,err=pcall(function()
            N("MISC::_COPY_PED_OUTFIT_TO_COLLECTION","h,i32->b",p,c)
            for i=0,127 do
                local item=N("VISE::_GET_OUTFIT_COLLECTION_ITEM","i32,i32->u64",c,i)
                if type(item)~="string" or item=="0x0000000000000000" then break end
                table.insert(t,item)
            end
        end)
        N("MISC::_RELEASE_OUTFIT_COLLECTION","i32->",c)
        if not ok then error(err) end
        table.sort(t)
        return t
    end
    -- How many pieces are a head. A look without one must never go on.
    local function heads(list)
        local c=N("MISC::_REQUEST_OUTFIT_COLLECTION","->i32")
        local n=0
        local ok,err=pcall(function()
            for _,item in list do N("MISC::_INSERT_OUTFIT_COLLECTION_ITEM","i32,u64->b",c,item) end
            for _,tag in {C.full("head"),C.full("heads")} do
                for _=1,8 do
                    if N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG","i32,u32->b",c,tag)~=true then break end
                    n+=1
                end
            end
        end)
        N("MISC::_RELEASE_OUTFIT_COLLECTION","i32->",c)
        if not ok then error(err) end
        return n
    end
    local function same(a,b)
        local has,n={},0
        for _,x in a do has[x]=true end
        for _,x in b do if has[x] then n+=1 end end
        return n==#b and #a==#b,n
    end
    local function free()
        if f and f.coll then local c=f.coll f.coll=nil pcall(N,"MISC::_RELEASE_OUTFIT_COLLECTION","i32->",c) end
    end
    local function let()
        if held then local h=held held=nil pcall(N,"MISC::_RELEASE_OUTFIT_REQUEST","h->",h.request) end
    end
    local function done(text)
        free()
        f=nil
        if text then E.log("captain: "..text) end
    end
    -- Somebody new of his model has come aboard.
    function S.adopt(p,now)
        free()
        if held and held.ped~=p then let() end
        f=if plain then nil else {ped=p,at=now,phase="read"}
    end
    function S.dressing() return f~=nil and f.phase~="check" end
    -- Another one next time.
    function S.forget()
        saved=nil
        E.save("captain",false)
        E.log("captain: another one asked for")
    end
    local function dress(now)
        if not here(f.ped) then return done() end
        if now-f.at>8 then return done("his own look did not load") end
        if f.phase=="read" then
            local t=items(f.ped)
            if #t<10 or #t~=f.count then f.count=#t return end
            local outfit=N("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",f.ped)
            if not saved then
                if type(outfit)~="number" or outfit==0 then return done("this one has no outfit to remember") end
                -- The game only lists pieces that are loaded: ask for the whole outfit first.
                f.outfit,f.first=outfit,#t
                let()
                local request=N("VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",E.model,outfit)
                if request and request~=C.NONE then held={ped=f.ped,request=request} end
                f.phase="own"
                return
            end
            f.mine=t
            if same(t,saved.items) then return done("the same one, by himself") end
            local request=N("VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",E.model,saved.outfit)
            if not request or request==C.NONE then return done("the game refused his outfit") end
            let()
            held={ped=f.ped,request=request}
            f.phase="stream"
        elseif f.phase=="own" then
            if held and now-f.at<6 then
                if N("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",held.request)~=true then return end
                f.whole=f.whole or now
                if now-f.whole<.6 then return end
            end
            local t=items(f.ped)
            if #t<10 then return end
            saved={v=2,outfit=f.outfit,items=t}
            E.save("captain",saved)
            done(string.format("this one stays, outfit %08X, %d pieces (%d at first), %d of the head",f.outfit,#t,f.first,heads(t)))
        elseif f.phase=="stream" then
            if N("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",held.request)~=true then return end
            f.coll=N("MISC::_REQUEST_OUTFIT_COLLECTION","->i32")
            for _,item in saved.items do
                if N("MISC::_INSERT_OUTFIT_COLLECTION_ITEM","i32,u64->b",f.coll,item)~=true then return done("a piece of his look was refused: "..item) end
            end
            if heads(saved.items)==0 and heads(f.mine)>0 then
                E.log("captain: the remembered look has no head, this one stays instead")
                free()
                let()
                saved=nil
                f={ped=f.ped,at=now,phase="read"}
                return
            end
            if N("VISE::_LOAD_OUTFIT_COLLECTION","i32->b",f.coll)~=true then return done("his look was not taken") end
            f.phase="load"
        elseif f.phase=="load" then
            f.look=f.look or N("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION","i32->h",f.coll)
            if N("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",f.look)~=true then return end
            N("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","h,h,b->b",f.ped,f.look,false)
            free()
            f.phase,f.checkAt="check",now+1.5
        elseif now>=f.checkAt then
            local all,n=same(items(f.ped),saved.items)
            done(string.format("dressed as himself: %s, %d of %d pieces",if all then "complete" else "not complete",n,#saved.items))
        end
    end
    -- Something fitting for the moment. Says nothing when he is still talking.
    function S.speak(p,kind,now)
        if mute or not C.LINES[kind] or (now-last<4 and kind~="bye") then return end
        v={ped=p,kind=kind,at=now,list={}}
        for _,known in {true,false} do
            for _,name in C.LINES[kind] do
                if (good[tostring(name)]==true)==known and (known or (missed[name] or 0)<2) then table.insert(v.list,name) end
            end
        end
        last=now
    end
    local function talk(now)
        if not here(v.ped) or now-v.at>8 then v=nil return end
        local playing=N("AUDIO::_GET_PLAYING_SPEECH_CONTEXT","h->u32",v.ped)
        if type(playing)~="number" then playing=0 end
        if v.asked then
            if playing==C.full(v.asked) or playing==C.hash(v.asked) then
                if good[tostring(v.asked)]~=true then
                    good[tostring(v.asked)]=true
                    E.save("captainlines",good)
                    E.log("captain says out loud: "..tostring(v.asked))
                end
                v=nil
                return
            end
            if now-v.askedAt<.7 then return end
            missed[v.asked]=(missed[v.asked] or 0)+1
            v.tried=(v.tried or "")..string.format(" %s=%s/%08X",tostring(v.asked),tostring(v.answer),playing)
            v.asked=nil
        elseif playing~=0 and now-v.at<3 then return end -- let him finish first
        local name=table.remove(v.list,1)
        if not name then
            E.log("captain has nothing to say: "..v.kind..(v.tried or ", all tried before"))
            v=nil
            return
        end
        v.asked,v.askedAt=name,now
        v.answer=N("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,buf->b",v.ped,C.request(C.hash(name)))
    end
    function S.step(now)
        if now<look then return end
        look=now+.15
        if f then
            local ok,err=pcall(dress,now)
            if not ok then plain=true done("his look stays as it is, "..tostring(err)) end
        end
        if v then
            local ok,err=pcall(talk,now)
            if not ok then mute,v=true,nil E.log("captain stays silent, "..tostring(err)) end
        end
        if held and not f and not here(held.ped) then let() end
    end
    function S.clear() free() let() f,v=nil,nil end
    return S
end
return C
