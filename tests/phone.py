# The app on the phone: when our picture hangs on it, and that the phone always gets its own back. python tests/phone.py path/to/luau
import os,re,shutil,subprocess,sys,tempfile
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','lib'); T=tempfile.mkdtemp()
s=open(os.path.join(B,'yl_phone.luau'),encoding='utf-8').read()
open(os.path.join(T,'yl_phone.luau'),'w',encoding='utf-8').write('local vise=require("./vise")\n'+re.sub(r'require\("(\w+)"\)',r'require("./\1")',s))
open(os.path.join(T,'yl_screen.luau'),'w').write('return {load=function() return true end,release=function() end,draw=function() local w=require("./w") w.draws+=1 if w.bad then error("draw") end end}')
open(os.path.join(T,'w.luau'),'w').write('return {t=0,out=false,launch=0,hand="A",target={A=900,B=901},key=nil,draws=0,live={},next=50,text=0,log={}}')
open(os.path.join(T,'vise.luau'),'w').write('''local w=require("./w")
local function call(name,_,...) local s,a,b,c=string.match(name,"::(.+)$"),...
 if s=="IS_CONTROL_PRESSED" then return b==({A=0x43DBF61F,B=0x308588E6,DPAD_UP=0x911CB09E})[w.key or ""]
 elseif s=="_GET_MOBILE_PHONE_MODEL_FOR_PED" then return 7 elseif s=="GET_ENTITY_MODEL" then return 7
 elseif s=="_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" then return w.hand
 elseif s=="_ALLOCATE_RENDER_TARGET" then w.next+=1 w.live[w.next]=true return w.next
 elseif s=="_DEALLOCATE_RENDER_TARGET" then w.live[a]=nil for _,id in w.target do if id==a then w.crash=true end end
 elseif s=="_UPDATE_RENDER_TARGET_ON_ENTITY" then w.target[a]=c return 1
 elseif s=="_GET_ENTITY_RENDER_TARGET_ID" then return w.target[a] or -1
 elseif s=="SET_TEXT_RENDER_ID" then w.text=a end return nil end
return {native={call=call,handle_valid=function(h) return h~=nil end},time={clock=function() return w.t end},log=function(x) table.insert(w.log,x) end,
 input={pad_is_down=function() return false end,is_down=function(k) return w.board==k end},
 gameui={available=function() return true end,picture_load=function() return "p" end,picture_release=function() end,
  phone={app_add=function() return 1 end,app_remove=function() w.gone=true end,app_lock=function(_,v) w.lock=v return true end,is_open=function() return w.out end,app_poll=function() local n=w.launch w.launch=0 return n end}}}''')
open(os.path.join(T,'t.luau'),'w').write('''local w,P=require("./w"),require("./yl_phone") local bad,n=0,0
local function c(name,ok) n+=1 print((if ok then "OK   " else "FAIL ")..name) if not ok then bad+=1 end end
local keys={} local last
local function run(s,ped) for _=1,math.ceil(s/.02) do w.t+=.02 local a,k,f=P.poll(if ped==false then nil else "me") last=a if k then table.insert(keys,k) end if a then P.draw({}) end end end
local function ours() return w.target.A>50 and w.target.A<900 end
local function count() local k=0 for _ in w.live do k+=1 end return k end
P.register() P.lock(false) run(.5) c("nothing opens by itself",last==false)
w.out=true w.launch=1 w.key="A" run(.3) c("open, and ours hangs on the phone",last and ours()) c("the press that opened it does not count",#keys==0)
w.key=nil run(.1) w.key="DPAD_UP" run(.5) c("held: one press",#keys==1 and keys[1]=="DPAD_UP") w.key=nil run(.1) w.board="ENTER" run(.1) w.board=nil c("the keyboard too",keys[2]=="A") run(.1)
c("text goes back to the screen",w.text==0) local id=w.target.A
P.close() c("closed: the phone has its own",w.target.A==900 and count()==1) run(1) c("and ours is given up after that",count()==0 and not w.crash)
w.launch=1 run(.3) c("again",ours()) w.out=false run(.1) c("phone put away",last==false and w.target.A==900) run(1)
w.out=true w.launch=1 run(.3) P.lock(true) c("locked while open",w.lock==true and w.target.A==900) w.launch=1 run(.5) P.lock(false) run(.5) c("a start while locked is not kept",last==false)
w.launch=1 run(.3) w.hand="B" run(.1) c("another phone in the hand: closed, first one has its own",last==false and w.target.A==900 and w.target.B==901) w.hand="A" run(1)
w.hand=nil w.launch=1 run(1) c("waits for the phone to come",last==true) run(1) c("but not for ever",last==false) w.hand="A" run(1)
w.launch=1 run(.3) w.target.A=333 run(2.5) c("the game hangs something else there: we stop, and leave it",last==false and w.target.A==333) run(1) w.target.A=900
w.launch=1 run(.1) w.bad=true local fine=pcall(P.draw,{}) c("an error in drawing: text still back",fine==false and w.text==0) w.bad=nil P.close() run(1)
w.launch=1 run(.3) P.unload() c("unload: tile gone, phone has its own",w.gone and w.target.A==900 and not w.crash)
print(string.format("%d of %d OK",n-bad,n)) if bad>0 then error("failed") end''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,timeout=60); print(r.stdout+r.stderr); shutil.rmtree(T); sys.exit(r.returncode)
