"""The languages: every text has all of them, the values stay in, and what the mod shows is in the list. Usage: python talen.py <luau.exe>"""
import os,re,shutil,subprocess,sys,tempfile
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S=os.path.join(root,'scripts'); L=os.path.join(S,'lib'); T=tempfile.mkdtemp()
rd=lambda p: open(p,encoding='utf8').read()
words=rd(os.path.join(L,'yl_words.luau')); bad=[]
have={}
for m in re.finditer(r'^\t\["((?:[^"\\]|\\.)*)"\] = \{ (.*) \},$',words,re.M): have[m[1]]=dict(re.findall(r'(\w+) = "((?:[^"\\]|\\.)*)"',m[2]))
if len(have)<480: bad.append('only %d texts'%len(have))
for en,w in have.items():
    for c in ('fr','de','it','es','br','pl','ru','ko','ja','zh','zht'):
        if c not in w: bad.append('%s: no %s'%(en,c))
        elif sorted(re.findall(r'\{\d\}',en))!=sorted(re.findall(r'\{\d\}',w[c])): bad.append('%s: values differ in %s'%(en,c))
letters=rd(os.path.join(L,'yl_letters.luau'))
for g,codes in dict(lat=('fr','de','it','es','mx','br','pl'),ru=('ru',),ko=('ko',),ja=('ja',),zh=('zh',),zht=('zht',)).items():
    page=re.search(r'^%s=\{(.*)$'%g,letters,re.M)[1]; drawn=set(map(int,re.findall(r'\[(\d+)\]=',page)))
    need={ord(ch) for w in have.values() for c in codes for ch in w.get(c,'') if ord(ch)>126}
    if need-drawn: bad.append('%s: run tools/letters.py, missing %s'%(g,''.join(map(chr,sorted(need-drawn)))[:40]))
# Not there in the game, though luau.exe does have it.
for d in (S,L):
    for f in os.listdir(d):
        if f.endswith('.luau') and re.search(r'\butf8\.',rd(os.path.join(d,f))): bad.append(f+': the game has no utf8 library')
# What is said, named or asked in the code. Text with values in it is tried out below.
shown=[]
for p in [os.path.join(S,'yacht_life.luau')]+[os.path.join(L,f+'.luau') for f in ('yl_menu','yl_captain','yl_extra','yl_places','yl_accounts','yl_lounge','yl_thrust','yl_cook','yl_party','yl_mirror','jacht_inrichten_catalogus')]:
    for l in rd(p).split('\n'):
        l=re.sub(r'--.*$','',l)
        if 'log(' in l and 'say(' not in l or 'STATIONS' in l: continue
        for q in re.findall(r'"([A-Z][^"\\%{}]*[a-z.?!])"',l):
            if re.search(r'\.\.\s*"'+re.escape(q)+'"|"'+re.escape(q)+r'"\s*\.\.',l): continue
            if re.match(r'^(Captain: )?[A-Za-z\', .:?!-]+$',q): shown.append(q)
SKIP={'Purchased.','Restored.',"I'll be below",'Getting the fishing rod...','Fishing rod in hand. Cast it from the edge of the deck.','Jason','Lucia','Dibnah','Yakuruna','Leonida Yachts','Ocean Beach','Crystal Beach','Tipsy Palms Beach','Wildland Zoo Beach','Catalan Key','Peacock Bay','Key Lento','Key Lento South','Watson Bay','Steak and vegetables','Vegetable stir-fry','Burgers','Drink'}
for q in dict.fromkeys(shown):
    k=q[9:] if q.startswith('Captain: ') else q
    if k not in have and k not in SKIP and not k.startswith('SKEL'): bad.append('not in yl_words: '+q)
for f in ('yl_lang','yl_words'): open(os.path.join(T,f+'.luau'),'w',encoding='utf8').write('local vise=require("./vise")\n'+rd(os.path.join(L,f+'.luau')).replace('require("yl_','require("./yl_'))
open(os.path.join(T,'vise.luau'),'w').write('return {says=0,joaat=function(s) local h=0 for i=1,#s do h=(h*33+string.byte(s,i))%4294967296 end return h+100 end,log=function() end,native={call=function() return require("./now").v end}}')
open(os.path.join(T,'now.luau'),'w').write('return {v=0}')
open(os.path.join(T,'t.luau'),'w',encoding='utf8').write('''local T,V,W=require("./yl_lang"),require("./vise"),require("./now") local bad,n=0,0
local function c(s,ok) n+=1 print((if ok then "OK   " else "FAIL ")..s) if not ok then bad+=1 end end
W.v=V.joaat("en-us") T.tick(0) c("English stays as it is",T.code=="en" and T.t("Trip")=="Trip")
W.v=V.joaat("fr") T.tick(1) c("not asked every tick",T.code=="en") T.tick(5) c("the game turns to French",T.code=="fr" and T.t("Trip")=="Trajet")
W.v=12345678 T.tick(10) c("unknown language: English",T.code=="en") W.v=V.joaat("es_mx") T.tick(15) c("Mexican, with Spanish where it is the same",T.t("Refuel")=="Cargar combustible" and T.t("Trip")=="Viaje")
T.set("de") c("values filled in",T.t("About 6 min to go. Takes 9% of the tank, 82% left.")=="Noch etwa 6 min. Braucht 9 % des Tanks, 82 % übrig.")
c("the captain",T.t("Captain: here she is, 12 m from you.")=="Kapitän: Da ist sie, 12 m von dir.") c("a name inside is put over too",T.t("Saved as Beach.")=="Gespeichert als Strand.")
c("money",T.t("Sold for $340000.")=="Verkauft für $340000.") c("refuel button",T.t("Stop refueling (40%, $12)")=="Tanken beenden (40%, $12)")
c("fuel warning with a station",T.t("Captain: we are almost out of fuel: 9%. Nearest known station: 1.2 km.")=="Kapitän: Wir haben fast keinen Kraftstoff mehr: 9 %. Nächste bekannte Tankstelle: 1.2 km.")
c("a row of keys",T.t("A  Buy    X  Undo    B  Leave")=="A  Kaufen    X  Rückgängig    B  Verlassen") c("nothing known: as it was",T.t("Phantom Blue")=="Phantom Blue" and T.t("")=="" and T.t(nil)==nil)
-- Sentences put together in the code: each of them has to come out in German.
for _,q in {"Captain: slowing down.","Captain: cruising speed.","Captain: full speed ahead.","You are already at Ocean Beach.","The captain will take you to Beach.","Captain: setting course for Beach.","The captain will take us home.","The captain will take us to Ocean Beach.","The captain will take us to the pump.","The captain will take us to the marina.","Captain: setting course for home.","Captain: to the pump.","Captain: to the marina.","Captain: good water for a swim, 12 metres deep.","Captain: we won't make it on this tank, 8% left. Refuel first?","Captain: fuel is at 30%. Shall I call at the pump first?","Alarm   7:00 am","This place is already saved as Beach.","Next channel (1 of 3, hold: off)","Paid $500. Looking good!","Kept Dibnah. Credited $5 for the other yacht.","Purchased. See yacht map icon.","Restored. See yacht map icon.","Captain: I'll be below.","You wake up next to your bed at Vespucci.","Stick  Move    LB/RB  Turn    Y  Height    A  Place    X  Remove    B  Undo"} do
    local o=T.t(q) c("German: "..q,o~=q and not string.find(o,"{%d}") and not (string.sub(q,1,8)=="Captain:" and string.sub(o,11)==string.sub(q,10))) end
T.set("ja") c("letters VISE does not have: English there",T.plain("Trip")=="Trip" and T.t("Trip")=="航行") T.set("ru") c("Russian it does have",T.plain("Trip")=="Рейс")
print(n-bad.." of "..n.." OK") assert(bad==0)''')
r=subprocess.run([sys.argv[1],os.path.join(T,'t.luau')],capture_output=True,text=True,encoding='utf8',cwd=T); shutil.rmtree(T); sys.stdout.reconfigure(encoding='utf8')
print(r.stdout+r.stderr); print('\n'.join('FAIL '+b for b in bad)); sys.exit(1 if bad else r.returncode)
