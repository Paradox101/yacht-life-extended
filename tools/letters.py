# The letters of the phone app for the other languages: only those that yl_words uses. The plain ones are in yl_atlas.
# Writes scripts/lib/yl_letters.luau and one picture per script. Run again after changing yl_words.
# python tools/letters.py path/to/fonts   (ru, zh, zht, ja, ko .ttf: Roboto Condensed and Noto Sans, all OFL)
import os,re,sys,math
from PIL import Image,ImageDraw,ImageFont
HERE=os.path.dirname(os.path.abspath(__file__)); LIB=os.path.join(HERE,'..','scripts','lib'); SRC=sys.argv[1]
GROUP=dict(lat=('fr','de','it','es','mx','br','pl'),ru=('ru',),ko=('ko',),ja=('ja',),zh=('zh',),zht=('zht',))
WEIGHT={'text':500,'bold':600}; BARLOW={'text':'Medium','bold':'SemiBold'}
words=open(os.path.join(LIB,'yl_words.luau'),encoding='utf-8').read()
lua=['-- Made by tools/letters.py: where the letters are in yl_letters_*.png, by their number: {x, y, width, step, room before}','return {']
W=2048
for g,codes in GROUP.items():
    have=set()
    for c in codes:
        for s in re.findall(r'\b%s = "((?:[^"\\]|\\.)*)"'%c,words): have|=set(s)
    have=sorted(ch for ch in have if ord(ch)>126)
    size,draw=(60,60) if g in('lat','ru') else (46,45)
    x,y=2,2; jobs=[]; info={}
    for key in ('text','bold'):
        if g=='lat': f=ImageFont.truetype(os.path.join(HERE,'font','BarlowSemiCondensed-%s.ttf'%BARLOW[key]),draw)
        else:
            f=ImageFont.truetype(os.path.join(SRC,g+'.ttf'),draw); f.set_variation_by_axes([WEIGHT[key]])
        up=max(-f.getbbox(ch,anchor='ls')[1] for ch in have)+3; low=max(f.getbbox(ch,anchor='ls')[3] for ch in have)+3; hi=up+low
        rows=[]
        for ch in have:
            adv=f.getlength(ch); l,_,r,_=f.getbbox(ch,anchor='ls'); wide=max(1,int(math.ceil(r-min(l,0))))+6
            if x+wide>W: x,y=2,y+hi+2
            jobs.append((ch,f,x+3-min(l,0),y+up)); rows.append('[%d]={%d,%d,%d,%.2f,%.1f}'%(ord(ch),x,y,wide,adv,3-min(l,0))); x+=wide+2
        info[key]='%s={size=%d,h=%d,base=%d,{%s}}'%(key,size,hi,up,','.join(rows)); x,y=2,y+hi+2
    H=(y+3)//4*4; assert H<=2048,(g,H)
    mask=Image.new('L',(W,H),0); q=ImageDraw.Draw(mask)
    for ch,f,a,b in jobs: q.text((a,b),ch,font=f,fill=255,anchor='ls')
    im=Image.new('RGBA',(W,H),(255,255,255,0)); im.putalpha(mask); im.save(os.path.join(LIB,'yl_letters_%s.png'%g),optimize=True)
    lua.append('%s={W=%d,H=%d,%s,%s},'%(g,W,H,info['text'],info['bold'])); print(g,len(have),'letters',H)
lua.append('}'); open(os.path.join(LIB,'yl_letters.luau'),'w',encoding='utf-8',newline='\n').write('\n'.join(lua)+'\n')
