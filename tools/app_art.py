# Draws the pictures of the phone app: a sea chart by day and by night, the yacht seen from above in 36 directions,
# the letters and the icons. Writes scripts/lib/yl_atlas.png, yl_tile.png and yl_art.luau. python tools/app_art.py
import os, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); LIB=os.path.join(HERE,'..','scripts','lib')
W,H=2048,1440
HEAD_W,HEAD_H=690,452
RING=(492,246,142)          # the compass: middle and radius in the head
SHIP=150                    # a cell with the yacht from above
atlas=Image.new('RGBA',(W,H),(255,255,255,0))
DAY=dict(deep='#f4f9fa',mid='#dcedf3',low='#bcdcea',land='#efdfae',line='#7fb0c4',coast='#8a7a4a',ink='#17303f',mark='#a8246f')
NIGHT=dict(deep='#0b151c',mid='#0f202b',low='#143040',land='#2c2b1f',line='#2f5c72',coast='#6d6442',ink='#c4d3da',mark='#ee74b6')
def font(name,size): return ImageFont.truetype(os.path.join(HERE,'font','BarlowSemiCondensed-%s.ttf'%name),size)

def head(c):
    """Land and depth lines come from one field of heights, as on a real chart."""
    S=2; w,h=HEAD_W*S,HEAD_H*S
    y,x=np.mgrid[0:h,0:w]/S
    f=(150-x)*.0016+(y-250)*.0042
    for a,b,p,k in ((.011,.007,.4,.20),(-.006,.017,1.9,.15),(.023,-.012,3.1,.07),(.031,.027,.8,.04)): f+=k*np.sin(a*x+b*y+p)
    d=np.hypot(x-RING[0],y-RING[1]); f-=.55*np.exp(-(d/190)**2)   # deep water under the compass
    f-=.62*np.exp(-(((x-120)/250)**2+((y-120)/150)**2))              # and where the words are
    rgb=lambda s: np.array([int(s[i:i+2],16) for i in (1,3,5)],float)
    out=np.empty((h,w,3)); out[:]=rgb(c['deep'])
    for at,key in ((-.22,'mid'),(.10,'low'),(.44,'land')): out[f>at]=rgb(c[key])
    gy,gx=np.gradient(f); g=np.hypot(gx,gy)+1e-6
    for at,key,wide in ((-.22,'line',1.1),(.10,'line',1.3),(.44,'coast',2.1)):
        k=np.clip(wide*S*.5+.5-np.abs(f-at)/g,0,1)[...,None]*.9; out=out*(1-k)+rgb(c[key])*k
    im=Image.fromarray(out.astype('uint8')).convert('RGBA')
    over=Image.new('RGBA',im.size,(0,0,0,0)); q=ImageDraw.Draw(over)
    def a(key,o): return tuple(int(v) for v in rgb(c[key]))+(o,)
    small=font('Medium',17*S)
    rnd=np.random.RandomState(7)
    for gy_ in range(4):                                            # soundings
        for gx_ in range(8):
            px,py=40+gx_*88+rnd.randint(-22,22),118+gy_*92+rnd.randint(-24,24)
            if px>HEAD_W-24 or py>HEAD_H-20: continue
            v=f[int(py*S),int(px*S)]
            if v>.3 or math.hypot(px-RING[0],py-RING[1])<RING[2]+22 or (px<350 and py<240) or py>326: continue
            q.text((px*S,py*S),str(max(2,int(round(7-v*26)))),font=small,fill=a('line',255),anchor='mm')
    cx,cy,r=(v*S for v in RING)                                     # compass rose, in the magenta of a chart
    for rr,wd in ((r,2.2),(r*.80,1.2)): q.ellipse((cx-rr,cy-rr,cx+rr,cy+rr),outline=a('mark',235),width=int(wd*S))
    for i in range(72):
        t=math.radians(i*5); k=.865 if i%6==0 else .91 if i%2==0 else .945
        q.line((cx+math.sin(t)*r*k,cy-math.cos(t)*r*k,cx+math.sin(t)*r*.995,cy-math.cos(t)*r*.995),fill=a('mark',235),width=int((2.2 if i%6==0 else 1.1)*S))
    q.polygon([(cx,cy-r*1.17),(cx-10*S,cy-r*.995),(cx+10*S,cy-r*.995)],fill=a('mark',255))
    return Image.alpha_composite(im,over).resize((HEAD_W,HEAD_H),Image.LANCZOS)

def ship(size,heading,body=(255,255,255),line=(23,48,63),glass=(64,104,124)):
    """Seen from above. heading in degrees, clockwise from north."""
    S=6; n=size*S; im=Image.new('RGBA',(n,n),(0,0,0,0)); q=ImageDraw.Draw(im); u=n/150
    def half(pts): return [(75*u+x*u,y*u) for x,y in pts]+[(75*u-x*u,y*u) for x,y in reversed(pts)]
    def curve(top,end,wide,pw):
        return [(wide*min(1,((y-top)/(end-top)*1.9))**pw,y) for y in np.linspace(top,end,40)]
    q.polygon(half(curve(14,130,19,.62)+[(17,134)]),fill=body,outline=line,width=int(2.4*u))
    q.polygon(half(curve(40,116,14,.5)),fill=(222,232,236),outline=line,width=int(1.3*u))
    q.polygon(half([(2,46),(10,54),(11,62),(0,58)]),fill=glass)
    q.polygon(half([(0,66),(10,66),(10,98),(0,98)]),fill=body,outline=line,width=int(1.2*u))
    q.rectangle((75*u-12*u,118*u,75*u+12*u,129*u),fill=(205,176,128))
    return im.rotate(-heading,Image.BICUBIC).resize((size,size),Image.LANCZOS)

def icon_helm(q,u):
    for r,w in ((20,5),(7,4)): q.ellipse((32*u-r*u,32*u-r*u,32*u+r*u,32*u+r*u),outline='white',width=int(w*u))
    for i in range(8):
        t=math.radians(i*45); q.line((32*u+math.sin(t)*8*u,32*u-math.cos(t)*8*u,32*u+math.sin(t)*29*u,32*u-math.cos(t)*29*u),fill='white',width=int(4*u))
def icon_pin(q,u):
    q.ellipse((15*u,5*u,49*u,39*u),fill='white'); q.polygon([(17.5*u,31*u),(46.5*u,31*u),(32*u,60*u)],fill='white'); q.ellipse((25*u,15*u,39*u,29*u),fill=(0,0,0,0))
def icon_lamp(q,u):
    q.polygon([(21*u,7*u),(43*u,7*u),(53*u,34*u),(11*u,34*u)],fill='white'); q.rectangle((29.5*u,34*u,34.5*u,54*u),fill='white'); q.rounded_rectangle((18*u,53*u,46*u,59*u),3*u,fill='white')
def icon_boat(q,u):
    q.polygon([(4*u,36*u),(60*u,36*u),(51*u,53*u),(13*u,53*u)],fill='white'); q.polygon([(16*u,32*u),(24*u,22*u),(50*u,22*u),(54*u,32*u)],fill='white'); q.polygon([(26*u,18*u),(31*u,11*u),(45*u,11*u),(48*u,18*u)],fill='white')
def icon_next(q,u): q.line([(24*u,14*u),(42*u,32*u),(24*u,50*u)],fill='white',width=int(7*u),joint='curve')
def icon_note(q,u): q.ellipse((6*u,6*u,58*u,58*u),outline='white',width=int(5*u)); q.rectangle((29*u,28*u,35*u,46*u),fill='white'); q.ellipse((28*u,17*u,36*u,25*u),fill='white')
def icon(fn):
    im=Image.new('RGBA',(64*8,64*8),(0,0,0,0)); fn(ImageDraw.Draw(im),8); a=im.getchannel('A').resize((64,64),Image.LANCZOS)
    o=Image.new('RGBA',(64,64),(255,255,255,0)); o.putalpha(a); return o

lua=['-- Made by tools/app_art.py: where everything is in yl_atlas.png. Do not edit by hand.','local A={W=%d,H=%d}'%(W,H)]
atlas.paste(head(DAY),(0,0)); atlas.paste(head(NIGHT),(700,0))
lua.append('A.head={w=%d,h=%d,day={0,0},night={700,0},ring={%d,%d,%d}}'%(HEAD_W,HEAD_H,*RING))
for i in range(36): atlas.paste(ship(SHIP,i*10),((i%13)*(SHIP+4),460+(i//13)*(SHIP+4)))
lua.append('A.ship={x=0,y=460,size=%d,step=%d,row=13,n=36}'%(SHIP,SHIP+4))
atlas.paste((255,255,255,255),(1420,0,1452,32)); lua.append('A.plain={1428,8,16,16}')
names=[]
for i,(n,fn) in enumerate((('trip',icon_helm),('places',icon_pin),('aboard',icon_lamp),('yacht',icon_boat),('next',icon_next),('note',icon_note))):
    atlas.paste(icon(fn),(1420+i*72,48)); names.append('%s={%d,48}'%(n,1420+i*72))
lua.append('A.icon={size=64,'+','.join(names)+'}')
corner=Image.new('L',(64*8,64*8),0); ImageDraw.Draw(corner).rounded_rectangle((0,0,511,511),18*8,fill=255); corner=corner.resize((64,64),Image.LANCZOS)
o=Image.new('RGBA',(64,64),(255,255,255,0)); o.putalpha(corner); atlas.paste(o,(1420,130)); lua.append('A.round={1420,130,64,18}')
x,y=2,930
for key,name in (('text','Medium'),('bold','SemiBold')):
    size=60; f=font(name,size); up,down=f.getmetrics(); hi=up+down+4; cells=[]
    for c in range(32,127):
        ch=chr(c); adv=f.getlength(ch); l,t,r,b=f.getbbox(ch); wide=max(1,int(math.ceil(r-min(l,0))))+6
        if x+wide>W: x,y=2,y+hi+2
        g=Image.new('L',(wide,hi),0); ImageDraw.Draw(g).text((3-min(l,0),2),ch,font=f,fill=255)
        o=Image.new('RGBA',(wide,hi),(255,255,255,0)); o.putalpha(g); atlas.paste(o,(x,y))
        cells.append('{%d,%d,%d,%.2f,%.1f}'%(x,y,wide,adv,3-min(l,0))); x+=wide+2
    cap=-f.getbbox('H',anchor='ls')[1]
    lua.append('A.%s={size=%d,h=%d,base=%d,cap=%d,{%s}}'%(key,size,hi,up+2,cap,','.join(cells)))
print('letters end at',y+hi,'of',H); assert y+hi<=H
lua.append('return A')
atlas.save(os.path.join(LIB,'yl_atlas.png'),optimize=True)
open(os.path.join(LIB,'yl_art.luau'),'w',encoding='utf-8',newline='\n').write('\n'.join(lua)+'\n')
# The app's tile, like the game's own: a round, calm colour with one big white sign. A motor yacht from the side.
n=128; m=n*8; u=m/128
y=np.mgrid[0:m,0:m][0]/m
top,low=np.array((232,84,160),float),np.array((150,24,98),float)
im=Image.fromarray((top+(low-top)*y[...,None]).astype('uint8')).convert('RGBA')
q=ImageDraw.Draw(im); P=lambda *a:[(x*u,z*u) for x,z in a]
def soft(pts,r): # a shape with rounded corners
    q.polygon(P(*pts),fill='white'); q.line(P(*pts,pts[0],pts[1]),fill='white',width=int(r*2*u),joint='curve')
    for x,z in pts: q.ellipse(((x-r)*u,(z-r)*u,(x+r)*u,(z+r)*u),fill='white')
soft([(25,67),(105,65),(88,83),(31,83)],2)                            # hull
soft([(36,54),(73,54),(85,60),(36,60)],1.5)                           # saloon
soft([(44,41),(62,41),(70,47.5),(44,47.5)],1.5)                       # upper deck
q.line(P((50,41),(46,31)),fill='white',width=int(4*u))                # mast
def wave(z,a,b):
    w=[(x,z+2.6*math.sin((x-a)/(b-a)*math.pi*4)) for x in np.linspace(a,b,160)]
    for x,k in w: q.ellipse(((x-2.5)*u,(k-2.5)*u,(x+2.5)*u,(k+2.5)*u),fill='white')
wave(95,33,95)
mask=Image.new('L',(m,m),0); ImageDraw.Draw(mask).ellipse((0,0,m-1,m-1),fill=255); im.putalpha(mask)
im.resize((n,n),Image.LANCZOS).save(os.path.join(LIB,'yl_tile.png'))
