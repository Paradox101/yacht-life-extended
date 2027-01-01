"""The wardrobe and its plugin, with a small fake of both. Usage: python wardrobe.py <path to luau.exe>"""
import os,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T=tempfile.mkdtemp()
def w(n,s): open(os.path.join(T,n+'.luau'),'w',encoding='utf8').write(s)
w('w','return {log={},asked={},state=1,N={}}')
w('vise','''local W=require("./w") local on={}
W.say=function(d) on.yacht_wardrobe_says(d) end
return {mm3_64=function(s) return s end,log=function(s) table.insert(W.log,s) end,events={on=function(k,f) on[k]=f end,emit=function(_,d) if W.job then W.lost=(W.lost or 0)+1 return end W.job=d.q end},
 native={call=function(n,_,...) local f=W.N[string.match(n,"::(.*)")] if f then return f(...) end return true end}}''')
w('yl_fleet','return {at=function() return 100,200,2.4 end,heading=function() return 1 end,offset=function() return 100,200,1.4 end,live=function() return true end,aboard=function() return true end,distance=function() return 9 end}')
w('yl_interior','return {relative=function() return 0,0,0 end,surface=function() return true end,layout={dibnah={floor=1.4,closet={0,0,0,0}}}}')
w('yl_guest','return {partner=function() end}')
w('yl_wardrobe','local vise=require("./vise") '+open(os.path.join(root,'scripts','lib','yl_wardrobe.luau'),encoding='utf8').read().replace('require("yl_','require("./yl_'))
w('t','''local W=require("./w") local M=require("./yl_wardrobe") local bad,n=0,0 local function c(s,ok) n+=1 print((if ok then "OK   " else "FAIL ")..s) if not ok then bad+=1 end end
local now,tries,page=0,0,nil local seen={}
local function plugin() -- one question at a time, answered a frame later
    local q=W.job W.job=nil if not q or W.dead then return end
    local what=string.match(q,"^%a+") table.insert(seen,q)
    local r="1F" if what=="prepare" then tries+=1 if tries<3 or W.never then r="0" end elseif what=="open" then W.opened=q page=now end
    W.state=if page and now-page<9 then 2 else 1 if page and now-page>=9 then page=nil end
    W.say({q=what,r=r,s=if what=="ready" then W.state else 0}) end
local busy=false local function run(s) for _=1,s*30 do now+=1/30 busy=M.tick("me",now,"ship") if not busy then M.ready("me",now) end plugin() end end
c("no answer yet: no button",not M.ready("me",0)) plugin() c("the plugin is there: button",M.ready("me",.01))
run(1) now+=1 M.open("me",now,"ship","dibnah",7) run(2)
c("made ready after three tries, then opened",tries>=3 and W.opened~=nil and busy)
local y,x,z,h,who,_,ahead=string.match(W.opened,"open (%x%x%x%x%x%x%x%x)(%x+) (%x+) (%x+) (%x+) (%x%x%x%x%x%x%x%x)(%x+) (%x+)")
c("with your place, the floor and the camera",y=="43480000" and x=="42C80000" and z=="3FB33333" and h=="3F800000" and who=="7")
run(5) c("open: nothing else happens",busy) run(5) c("closed: over, and the button comes back",not busy and M.ready("me",now)) c("opened once",(function() local k=0 for _,q in seen do if string.sub(q,1,4)=="open" then k+=1 end end return k end)()==1)
page,tries=nil,0 run(2) for _=1,30 do now+=1/30 M.warm(now) plugin() end W.opened=nil M.open("me",now,"ship","dibnah",7) plugin() c("made ready while turning: opens at once",W.opened~=nil) run(12)
page,tries=nil,0 for _=1,3 do now+=1/30 M.warm(now) plugin() end M.cool() plugin() c("walked away while turning: let go of",seen[#seen]=="release") run(2)
seen={} tries=-99 W.never=true M.open("me",now,"ship","dibnah",7) run(5) c("never ready: stops, and says so",not busy and string.find(W.log[#W.log],"does not open it",1,true)~=nil)
local released=false for _,q in seen do if q=="release" then released=true end end c("and lets go of it",released)
run(3) W.dead=true M.ready("me",now) run(1) M.open("me",now,"ship","dibnah",7) run(5) c("no plugin: not stuck",not busy)
print(n-bad.." of "..n.." OK") assert(bad==0)''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,cwd=T); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit(r.returncode)
