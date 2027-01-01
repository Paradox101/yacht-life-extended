"""Tanken buiten het spel: draait tanken_in_game.luau met een nagemaakt vise. Gebruik: tanken.py <luau.exe>"""
import subprocess,sys,tempfile,pathlib
R=pathlib.Path(__file__).resolve().parent
t=(R/'tanken_in_game.luau').read_text(encoding='utf8').replace('require("jacht_tanken_kern")','require("./jacht_tanken_kern")')
with tempfile.TemporaryDirectory() as d:
    d=pathlib.Path(d); (d/'jacht_tanken_kern.luau').write_text((R.parent/'scripts/lib/jacht_tanken_kern.luau').read_text(encoding='utf8'),encoding='utf8')
    (d/'t.luau').write_text('local vise={log=print,on_tick=function(f) for _=1,20 do f() end end,native={available=function() return true end}}\n'+t,encoding='utf8')
    r=subprocess.run([sys.argv[1],str(d/'t.luau')],capture_output=True,text=True); print(r.stdout+r.stderr); n=r.stdout.count('] OK '); print(n,'goed,',r.stdout.count('FAIL'),'fout'); sys.exit('FAIL' in r.stdout or n<40 or r.returncode)
