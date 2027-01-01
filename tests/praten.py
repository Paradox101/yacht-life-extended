"""Praten met de kapitein: draait yl_talk met nagemaakte knoppen. Gebruik: praten.py <luau.exe>"""
import subprocess,sys,tempfile,pathlib
R=pathlib.Path(__file__).resolve().parent.parent/'scripts'/'lib'
src=(R/'yl_talk.luau').read_text(encoding='utf8').replace('require("yl_actions")','A0').replace('return T','')
T='''local K,labels,cleared={},nil,0
local vise={native={call=function() return false end},input={pad_is_down=function(b) return K[b]==true end,is_down=function(k) return K[k]==true end}}
local A0={accept=1,sleep=2,cancel=3,show=function(t,n,r) labels=r return true end,pressed=function() return false end,clear=function() cleared+=1 end}
'''+src+'''
local bad=0 local function c(n,ok) if not ok then bad+=1 end print((if ok then "OK   " else "FAIL ")..n) end
local cap={h=false,g=2,close=true} local names={"Slow","Cruise","Fast"}
function cap.near() return cap.close end function cap.state() return cap.h,names[cap.g] end
function cap.halt() cap.h=not cap.h return "halt" end function cap.speed() cap.g=cap.g%3+1 return "speed" end
K.A=true T.start(0) c("held button does nothing",T.step("p",cap,.1)==nil and not cap.h) K.A=nil T.step("p",cap,.2)
c("shows the choices",labels[1][2]=="Stop here" and labels[2][2]=="Speed: Cruise" and labels[3][2]=="Back")
K.A=true c("stop",T.step("p",cap,1)=="halt" and cap.h) c("once per press",T.step("p",cap,1.1)==nil and labels[1][2]=="Sail on") K.A=nil T.step("p",cap,1.2)
K.X=true c("speed",T.step("p",cap,2)=="speed" and cap.g==3) K.X=nil T.step("p",cap,2.1)
K.BACKSPACE=true T.step("p",cap,3) c("back",not T.active()) K.BACKSPACE=nil
T.start(3.5) cap.close=false T.step('p',cap,3.6,true) c('far from the helm, still aboard: goes on',T.active()) T.step('p',cap,3.7,false) c('off the yacht: ends',not T.active()) cap.close=true
T.start(4) cap.close=false T.step("p",cap,5) c("walk away",not T.active()) cap.close=true T.start(6) T.step("p",cap,30) c("does not stay open",not T.active() and cleared>=3)
print(bad==0 and "alles OK" or bad.." fout")'''
with tempfile.TemporaryDirectory() as d:
    f=pathlib.Path(d)/'t.luau'; f.write_text(T,encoding='utf8'); r=subprocess.run([sys.argv[1],str(f)],capture_output=True,text=True); print(r.stdout+r.stderr); sys.exit('alles OK' not in r.stdout)
