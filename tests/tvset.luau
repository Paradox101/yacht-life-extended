-- The television that stays on, and the evening lights.
local T=require("../scripts/lib/yl_tvset")
local X=require("../scripts/lib/yl_extra")
local good,all=0,0
local function ok(n,v) all+=1 if v then good+=1 print("OK   "..n) else print("FOUT "..n) end end
local w={now=0,at={me={0,0,2.6},ship={0,0,0}},hd=0,rt={},movies=0,state=0,log={},obj=true,played={}}
local F={at=function(h) return unpack(w.at[h]) end,heading=function(h) return if h=="me" then w.hd else 0 end,distance=function(a,b,c,d) return math.sqrt((a-c)^2+(b-d)^2) end}
local n=0
local function N(name,_,...)
    local a,b,c=... local s=string.match(name,"::(.+)$")
    if s=="GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS" then return b,c,(select(4,...))
    elseif s=="DOES_ENTITY_EXIST" then return w.obj elseif s=="_GET_ENTITY_RENDER_TARGET_ID" then return w.rt[a] or -1
    elseif s=="_SET_BINK_MOVIE_FROM_HASH" then if w.none then return -1 end n+=1 w.movies+=1 w.state=1 w.loaded=w.now+.5 table.insert(w.played,a) return n
    elseif s=="SET_BINK_MOVIE_VOLUME" then w.vol=b elseif s=="_SET_ENTITY_BINK_MOVIE_AUDIO" then w.voice=b elseif s=="PLAY_BINK_MOVIE" then assert(w.now>w.loaded and w.vol==1) w.plays=(w.plays or 0)+1
    elseif s=="RELEASE_BINK_MOVIE" then w.movies-=1 elseif s=="_GET_BINK_MOVIE_LOAD_STATE" then return if w.over then 3 elseif w.now>w.loaded and not w.stuck then 2 else 1
    elseif s=="_UPDATE_BINK_MOVIE_ON_ENTITY" then w.rt[a]=100+c return true elseif s=="_REMOVE_PER_ENTITY_RENDER_TARGET" then w.rt[a]=nil end
end
local S=T.new({N=N,F=F,valid=function(h) return h~=nil end,joaat=function(s) return s end,channels={{"A"},{"B1","B2"},{"C"}},find=function() if w.obj then return "tv","m" end end,log=function(s) table.insert(w.log,s) end})
local tv={{at={0,2,2.6}},{at={8,2,2.6}}}
local function run(s,held) local m for _=1,s*20 do w.now+=.05 m=S.button("ship",S.near("ship","me",tv),held==true,w.now) or S.tick("ship","me",w.now) or m end return m end
ok("in front of you",S.near("ship","me",tv)==tv[1] and S.text(tv[1])=="Turn on TV") w.hd=math.pi ok("not behind your back",S.near("ship","me",tv)==nil) w.hd=0 w.at.me={0,0,6} ok("not on another deck",S.near("ship","me",tv)==nil) w.at.me={0,0,2.6}
w.hd=math.pi ok("seated or in bed: whichever way you face",S.near("ship","me",tv,true)==tv[1]) w.at.me={0,-3.5,2.6} ok("from a seat further off, not on foot",S.near("ship","me",tv,true)==tv[1] and S.near("ship","me",tv)==nil) w.at.me={0,0,6} ok("seated on another deck: no",S.near("ship","me",tv,true)==nil) w.at.me={0,0,2.6} w.hd=0
run(.1,true) run(2) ok("on, with a picture",S.on() and w.rt.tv~=nil and w.movies==1 and w.played[1]=="A") run(100) ok("stays on",S.on() and w.movies==1) ok("sound from the set, played once",w.vol==1 and w.voice=="tv" and w.plays==1)
ok("music silent beside it",S.hears("ship","me")) w.at.me={0,-9,2.6} ok("music on elsewhere aboard",not S.hears("ship","me")) w.at.me={0,0,6} ok("and on another deck",not S.hears("ship","me")) w.at.me={0,-9,2.6} run(20) ok("also when you walk off",S.on()) w.at.me={0,0,2.6} run(.1,true) run(2) ok("next channel",string.sub(w.played[#w.played],1,1)=="B" and w.vol==1 and w.movies==1 and string.find(S.text(tv[1]),"2 of 3")~=nil)
w.rt.tv=nil run(1) ok("picture lost: put back",w.rt.tv~=nil) w.over=true run(.3) w.over=false run(1.5) ok("programme over: the next one on this channel",w.played[#w.played]~=w.played[#w.played-1] and string.sub(w.played[#w.played],1,1)=="B" and w.movies==1) S.next(w.now) run(1.5) ok("arrow right: channel 3",w.played[#w.played]=="C" and w.rt.tv~=nil) S.next(w.now) run(1.5) ok("and round to the first",w.played[#w.played]=="A") S.next(w.now) S.next(w.now) run(1.5)
ok("hold: off, silent",run(1,true)==nil and w.vol==0 and not S.on() and w.movies==0 and w.rt.tv==nil) run(1) ok("letting go does not switch it on again",not S.on())
run(.1,true) run(2) ok("remembers the channel",w.played[#w.played]=="C") w.obj=false run(8) ok("set gone: waits, silent",S.on() and w.movies==0) w.obj=true w.rt.tv=nil run(3) ok("set back: goes on",w.movies==1 and w.rt.tv~=nil) run(1,true) run(.2)
run(.1,true) run(1) w.at.me={99,0,0} run(1) ok("far away: off",not S.on() and w.movies==0) w.at.me={0,0,2.6} w.stuck=true run(.1,true) run(40) ok("nothing plays: gives up",not S.on() and w.movies==0) w.stuck=false w.none=true run(.1,true) run(.2) ok("no film: nothing left open",not S.on() and w.movies==0)
do
    local L={h=22,n=0,max=0}
    local e=X.new({N=function(name,_,...) if string.find(name,"CLOCK_HOURS") then return L.h elseif string.find(name,"DRAW_LIGHT") then L.n+=1 L.max=math.max(L.max,(select(8,...))) end end,
        F={offset=function(_,x,y,z) return x,y,z end,inVehicle=function() return false end},joaat=function() return 1 end,id=function() return "dibnah" end,load=function() end,save=function() end,log=function() end,Radio={new=function() return {tick=function() end,quiet=function() end,name=function() return "" end} end}})
    local t=0 local function go(s,bed) L.n,L.max=0,0 for _=1,s*20 do t+=.05 e.tick("me","ship",true,t,bed) end end
    go(1) local a=L.max go(10) ok("lights come up slowly, without lamps of your own",a>0 and a<.5 and L.max>1.3) go(4,true) go(1,true) ok("off when you are in bed",L.n==0) go(8) L.h=12 go(4) go(1) ok("off by day",L.n==0)
end
print(good.." of "..all.." OK")
