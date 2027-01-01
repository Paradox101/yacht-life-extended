-- The permanent captain: same look every time, and lines that really play.
local C=require("../scripts/lib/yl_crew")
local good,all=0,0
local function ok(name,v) all+=1 if v then good+=1 print("OK   "..name) else print("FOUT "..name) end end
local function look(seed) local t={} for i=1,20 do t[i]=string.format("0x%08X%08X",seed,i) end return t end
local function world(store)
    local w={now=0,store=store or {},log={},looks={},colls={},open=0,reqs=0,id=0,knows={},asked={},playing=0,till=0,stream=true}
    local E={model="m",valid=function(h) return h~=nil end,log=function(s) table.insert(w.log,s) end,
        load=function(k) return w.store[k] end,save=function(k,q) w.store[k]=q end}
    E.N=function(name,_,...)
        local a,b,c=...
        local s=string.match(name,"::(.+)$")
        if w.broken==s then error("broken "..s) end
        if s=="DOES_ENTITY_EXIST" then return w.looks[a]~=nil
        elseif s=="_REQUEST_OUTFIT_COLLECTION" then w.id+=1 w.open+=1 w.colls[w.id]={} return w.id
        elseif s=="_RELEASE_OUTFIT_COLLECTION" then assert(w.colls[a],"released twice") w.colls[a]=nil w.open-=1
        elseif s=="_COPY_PED_OUTFIT_TO_COLLECTION" then w.colls[b]=table.clone(w.looks[a]) if w.part and w.reqs==0 then for _=1,8 do table.remove(w.colls[b]) end end return true
        elseif s=="_GET_OUTFIT_COLLECTION_ITEM" then return w.colls[a][b+1] or "0x0000000000000000"
        elseif s=="_GET_EQUIPPED_OUTFIT_FOR_PED" then return 77
        elseif s=="_REQUEST_MODEL_OUTFIT" then if w.refuse then return C.NONE end w.reqs+=1 return "req"
        elseif s=="_RELEASE_OUTFIT_REQUEST" then w.reqs-=1
        elseif s=="_HAS_OUTFIT_REQUEST_LOADED" then return w.stream
        elseif s=="_INSERT_OUTFIT_COLLECTION_ITEM" then table.insert(w.colls[a],b) return not w.piece
        elseif s=="_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG" then
            for i,x in w.colls[a] do if b==C.full("head") and string.sub(x,-8)=="00000001" then table.remove(w.colls[a],i) return true end end
            return false
        elseif s=="_LOAD_OUTFIT_COLLECTION" then return true
        elseif s=="_GET_APPEARANCE_OF_OUTFIT_COLLECTION" then w.pending=table.clone(w.colls[a]) return "look"
        elseif s=="_APPLY_INVENTORY_ITEM_TO_PED" then w.looks[a]=w.pending
        elseif s=="_GET_PLAYING_SPEECH_CONTEXT" then return if w.now<w.till then w.playing else (w.idle or 0)
        elseif s=="PLAY_PED_AMBIENT_SPEECH_NATIVE" then
            local h=buffer.readu32(b,0x10) table.insert(w.asked,h)
            for _,q in C.LINES do for _,s in q do if C.hash(s)==h and w.knows[h] then w.playing,w.till=C.full(s),w.now+2 end end end
            return true
        end
    end
    w.S=C.new(E)
    function w.run(s) for _=1,s*20 do w.now+=.05 w.S.step(w.now) end end
    function w.has(s) for _,l in w.log do if string.find(l,s,1,true) then return true end end return false end
    return w
end
ok("what the game reported in play",C.full("greet_friendly")==0x3A81408A and C.full("agree_friendly")==0xBB38017F)
ok("line names give the known codes",C.hash("generic_greet")==0x9C023ECA and C.hash("greet_friendly")==0x9123729A and C.hash("thanks_friendly")==0x697B520F and C.hash("goodbye_response")==0x9AE2B3FC and C.hash(5)==5)
do local b=C.request(9) ok("request as the game fills it",buffer.readu32(b,0x10)==9 and buffer.readu32(b,0x18)==0xFFFFFFFF and buffer.readu32(b,0x1C)==0xA7D938A5 and buffer.readu32(b,0x24)==4 and buffer.readu32(b,0x28)==2 and buffer.readu32(b,0x40)==2 and buffer.readu32(b,0x44)==0x00010101) end
local store={}
do
    local w=world(store) w.looks.a=look(1) w.S.adopt("a",0) ok("dressing at first",w.S.dressing()) w.run(2)
    ok("the first one is remembered",store.captain and store.captain.outfit==77 and #store.captain.items==20 and not w.S.dressing())
    w.looks.a=nil w.looks.b=look(2) w.S.adopt("b",w.now) w.run(4)
    ok("the next one gets the same look",w.looks.b[1]==look(1)[1] and #w.looks.b==20 and w.has("complete"))
    ok("clothes stay loaded while he is there",w.reqs==1 and w.open==0)
    w.looks.b=nil w.run(1) ok("everything let go after him",w.reqs==0 and w.open==0)
end
do local w=world(store) w.looks.c=look(3) w.S.adopt("c",0) w.run(4) ok("same one after a restart",w.looks.c[1]==look(1)[1])
    w.S.forget() w.looks.c=nil w.looks.d=look(4) w.S.adopt("d",w.now) w.run(3) ok("another captain on request",w.looks.d[1]==look(4)[1] and w.store.captain.items[1]==look(4)[1]) end
do local w=world() w.part=true w.looks.a=look(1) w.S.adopt("a",0) w.run(3) ok("whole look remembered, not only the loaded pieces",#w.store.captain.items==20 and w.has("12 at first")) end
do local bald=look(1) table.remove(bald,1) local w=world({captain={v=1,outfit=77,items=bald}}) w.looks.a=look(5) w.S.adopt("a",0) w.run(5)
    ok("a look without a head never goes on",w.looks.a[1]==look(5)[1] and #w.looks.a==20 and w.store.captain.items[1]==look(5)[1] and w.open==0 and w.reqs==1) end
for _,q in {{"refuse","refused"},{"piece","refused"}} do local w=world({captain={v=1,outfit=77,items=look(1)}}) w[q[1]]=true w.looks.a=look(5) w.S.adopt("a",0) w.run(3)
    ok("refusal leaves him as he is: "..q[1],w.looks.a[1]==look(5)[1] and not w.S.dressing() and w.open==0 and w.has(q[2])) end
do local w=world({captain={v=1,outfit=77,items=look(1)}}) w.stream=false w.looks.a=look(5) w.S.adopt("a",0) w.run(10) ok("gives up when it does not load",not w.S.dressing() and w.open==0)
    w.S.clear() ok("clear lets go",w.reqs==0) end
do local w=world() w.broken="_GET_OUTFIT_COLLECTION_ITEM" w.looks.a=look(1) w.S.adopt("a",0) w.run(2) ok("a broken call leaves nothing open",w.open==0 and not w.S.dressing()) end
do
    local w=world() w.looks.a=look(1) w.knows[C.hash("greet_response")]=true
    w.S.speak("a","hello",0) w.run(5)
    ok("tries until a line plays",w.asked[#w.asked]==C.hash("greet_response") and #w.asked==3 and w.store.captainlines.greet_response==true)
    table.clear(w.asked) w.S.speak("a","hello",w.now) w.run(5) ok("next time the right one at once",#w.asked==1 and w.asked[1]==C.hash("greet_response"))
    table.clear(w.asked) w.S.speak("a","yes",w.now+5) w.now+=5 w.S.speak("a","yes",w.now) w.run(1) ok("not twice in a row",#w.asked<=2)
end
do local w=world() w.looks.a=look(1) for _=1,4 do w.S.speak("a","bye",w.now) w.run(6) end ok("unknown lines are asked at most twice",#w.asked==2*#C.LINES.bye and w.has("nothing to say"))
    w.S.speak("a","hello",w.now) w.looks.a=nil w.run(1) ok("gone means silent",w.open==0) end
do local w=world() w.looks.a=look(1) w.broken="PLAY_PED_AMBIENT_SPEECH_NATIVE" w.S.speak("a","hello",0) w.run(2) w.broken=nil w.S.speak("a","hello",w.now+9) w.run(2) ok("an error silences him, no more",#w.asked==0 and w.has("stays silent")) end
do local w=world() w.looks.a=look(1) w.idle=0xFFFFFFFF w.knows[C.hash("generic_greet")]=true w.S.speak("a","hello",0) w.run(8)
    ok("also when silence is not reported as 0",w.store.captainlines.generic_greet==true and not w.store.captainlines.greet_friendly) end
do
    local out,resets={},0
    local m=require("../scripts/lib/yl_meter").new({reset=function() resets+=1 end,stats=function() return {scripts={{name="a",max_ms=3,avg_ms=1},{name="b",max_ms=20,avg_ms=.5},{name="c",max_ms=30,avg_ms=.1}}} end},function(s) table.insert(out,s) end)
    for i=0,400 do m(i) end ok("peaks per script, highest first",#out==2 and string.find(out[1],"c 30",1,true)<string.find(out[1],"b 20",1,true) and not string.find(out[1],"a 3",1,true) and resets==3)
    local n=0 local q=require("../scripts/lib/yl_meter").new({reset=function() end,stats=function() error("x") end},function() n+=1 end) for i=0,900 do q(i) end ok("broken times: said once",n==1)
    require("../scripts/lib/yl_meter").new(nil,print)(1) ok("without times nothing happens",true)
end
print(good.." of "..all.." OK")
