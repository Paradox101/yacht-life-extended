# Shows the phone app without the game: the real scripts draw, this puts their pictures together.
# python tools/app_preview.py path/to/luau out.png [language]
import os,re,shutil,subprocess,sys,tempfile
from PIL import Image
LIB=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','lib'); T=tempfile.mkdtemp()
for f in ('yl_menu','yl_places','yl_home','yl_screen','yl_art','yl_lang','yl_words','yl_letters'):
    s=open(os.path.join(LIB,f+'.luau'),encoding='utf-8').read()
    open(os.path.join(T,f+'.luau'),'w',encoding='utf-8').write('local vise=require("./vise")\n'+re.sub(r'require\("(\w+)"\)',r'require("./\1")',s))
open(os.path.join(T,'vise.luau'),'w').write('return {joaat=function() return 1 end,gameui={picture_load=function(p) return p end,picture_release=function() end},native={call=function(...) print("D",select(3,...)) end}}')
open(os.path.join(T,'t.luau'),'w').write('''local M,S=require("./yl_menu"),require("./yl_screen") S.load()
local Lang=require("./yl_lang") Lang.set("LANG")
local st={active="dibnah",home=true,boats={dibnah={id="dibnah"}}}
local function new() local v=M.open(st) v.anchor="up" v.decor=true v.clock="14:25" v.night=false
  v.captain={{"Stop here","4.2 km","About 6 min to go. Takes 9% of the tank, 82% left.","captain_stop"},{"Speed","Cruise","Ask for slow, cruise or fast.","captain_speed"},{"Dismiss captain","4.2 km","The yacht stops and drops anchor.","captain"},{"Captain on board","Always","Lives aboard, also when he is not at the helm.","captain_stay"},{"Another captain",">","Not your type? Whoever comes next stays.","captain_new"}}
  v.places={{x=1,y=1,n=2},{x=1,y=1,n=4},{x=1,y=1,n=7}} v.home={far=3400} v.pump={1250,.82} v.swims={{name="Ocean Beach",far=900},{name="Crystal Beach",far=2300},{name="Wildland Zoo Beach",far=4100}}
  v.extra={{"Music","Blaine County Radio","Goes with you to the speakers you placed.","extra_music"},{"Mood lights","Evening","Soft light on the decks. Off when you go to bed.","extra_lights"},{"Light color","Sunset","Warm, sunset, ocean or party.","extra_color"},{"Fishing rod","Take","Fish from your own deck.","extra_fish"}}
  v.party=false
  return v end
local function show(v,head) v.rows=M.rows(v,st) v.focus=math.min(v.focus,#v.rows) v.head=if v.top then head else nil print("PAGE") S.draw(v) end
local sail={state="Under way",detail="4.2 km, about 6 min",speed="14 kn",fuel=.82,heading=62}
local still={state="At anchor",speed="0 kn",fuel=.31,heading=305}
local v=new() show(v,sail)
v=new() v.page="places" v.focus=2 show(v,still)
v=new() v.night=true v.clock="21:40" v.page="aboard" v.focus=2 show(v,still)
v=new() v.night=true v.clock="21:40" v.page="yacht" v.focus=1 v.notice="Captain: I live aboard from now on." show(v,still)
v=new() v.page="swim" v.focus=2 show(v)
st={active="",boats={}} v=M.open(st) v.clock="09:05" v.focus=3 show(v)
v.pick="yakuruna" M.page(v,"buy") v.focus=2 v.night=true show(v)
st={active="dibnah",home=true,boats={dibnah={id="dibnah"}}} v=new() v.page="shop" v.focus=2 v.notice="Sell your current yacht first." show(v)
v=new() v.night=true v.clock="21:40" v.page="aboard" v.focus=1 show(v,still)
v=new() v.night=true v.clock="21:41" v.page="party" v.focus=3 v.party="wild" show(v)
''')
s=open(os.path.join(T,'t.luau'),encoding='utf-8').read().replace('LANG',sys.argv[3] if len(sys.argv)>3 else 'en'); open(os.path.join(T,'t.luau'),'w',encoding='utf-8').write(s)
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,encoding='utf-8'); shutil.rmtree(T)
if r.returncode: print(r.stdout[-500:]+r.stderr); sys.exit(1)
arts={}; pages=[]
for l in r.stdout.splitlines():
    if l=='PAGE': pages.append([Image.new('RGBA',(690,1206)),0]); continue
    if not l.startswith('D'): continue
    k=l.split('\t'); k=next(q for q in k if q.startswith('lib/')); art=arts.get(k) or arts.setdefault(k,Image.open(os.path.join(LIB,k[4:])).convert('RGBA'))
    _,_,_,x,y,w,h,_,cr,cg,cb,ca,u,v,u2,v2=l.split('\t'); x,y,w,h,u,v,u2,v2=map(float,(x,y,w,h,u,v,u2,v2)); cr,cg,cb,ca=(int(float(k)) for k in (cr,cg,cb,ca))
    dw,dh=max(1,round(w*690)),max(1,round(h*1206)); src=(u*art.width,v*art.height,u2*art.width,v2*art.height)
    g=art.resize((dw,dh),Image.BILINEAR,box=src); R,G,B,A=g.split()
    g=Image.merge('RGBA',(R.point(lambda k:k*cr//255),G.point(lambda k:k*cg//255),B.point(lambda k:k*cb//255),A.point(lambda k:k*ca//255)))
    p=pages[-1]; p[0].alpha_composite(g,(max(0,round((x-w/2)*690)),max(0,round((y-h/2)*1206)))); p[1]+=1
n=len(pages); out=Image.new('RGB',(n*710+20,1246),(70,70,74))
for i,(im,_) in enumerate(pages): out.paste(im.convert('RGB'),(20+i*710,20))
out.save(sys.argv[2]); print('pictures per page:',[c for _,c in pages])
