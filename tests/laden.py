# Bij het laden mag een script nog niets aan het spel vragen (dan weigert het spel het hele script). Gebruik: python laden.py <luau.exe>
import os,re,shutil,subprocess,sys,tempfile
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts'); T=tempfile.mkdtemp(); names=[]
for d in (R,os.path.join(R,'lib')):
    for f in os.listdir(d):
        if f.endswith('.luau'):
            s=open(os.path.join(d,f),encoding='utf8').read(); names.append(f[:-5])
            open(os.path.join(T,f),'w',encoding='utf8').write('local vise=require("./vise")\n'+re.sub(r'require\("(?!\.)','require("./',s)+('\nreturn true\n' if d==R else ''))
open(os.path.join(T,'vise.luau'),'w').write("""local any any=setmetatable({},{__index=function(_,k) return any end,__call=function() return nil end})
return setmetatable({native={call=function(n) error("asks the game while loading: "..tostring(n)) end,available=function() return false end,handle_valid=function() return false end},mm3_64=function(s) return "0x"..s end,joaat=function(s) return #s end,storage={get=function() return nil end,set=function() return true end}},{__index=function() return any end})""")
bad=0
for n in names:
    open(os.path.join(T,'t_.luau'),'w').write(f'require("./{n}") print("OK")')
    r=subprocess.run([sys.argv[1],os.path.join(T,'t_.luau')],capture_output=True,text=True,timeout=30); o=r.stdout+r.stderr
    if 'asks the game' in o: bad+=1; print('FAIL',n,o[:200])
print(len(names),'geladen,',bad,'fout'); shutil.rmtree(T); sys.exit(bad>0)
