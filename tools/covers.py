# Draws images/cover.jpg and images/features.jpg.  python tools/covers.py <photo for the cover, 16:9> [overview: leaves the cover as it is]
import math,sys
import numpy as np
from PIL import Image,ImageDraw,ImageEnhance,ImageFilter,ImageFont
W,H=1920,1080
FONT='C:/Windows/Fonts/bahnschrift.ttf'
WHITE,SOFT=(255,255,255),(240,240,236)
def font(s,v):
    f=ImageFont.truetype(FONT,s); f.set_variation_by_name(v); return f
def width(d,t,f,sp): return sum(d.textlength(c,font=f)+sp for c in t)-sp
def text(d,p,t,f,sp,fill):
    x,y=p
    for c in t: d.text((x,y),c,font=f,fill=fill); x+=d.textlength(c,font=f)+sp
    return x
def grad(y0,y1,a=(255,196,72),b=(255,92,92)):
    t=np.clip((np.arange(H)-y0)/(y1-y0),0,1)[:,None]
    return Image.fromarray(np.repeat(((1-t)*np.array(a)+t*np.array(b))[:,None,:],W,1).astype('uint8'))
def title(im,y,size,sub=None):
    big,small=font(size,'Bold Condensed'),font(48,'SemiBold Condensed')
    sh=Image.new('L',(W,H),0); d=ImageDraw.Draw(sh); text(d,(74,y+6),'LEONIDA YACHTS',big,4,255)
    if sub: text(d,(80,y+204),sub,small,3,255)
    im=Image.composite(Image.new('RGB',(W,H),(14,6,18)),im,sh.filter(ImageFilter.GaussianBlur(14)).point(lambda q:int(q*.8)))
    d=ImageDraw.Draw(im); x=text(d,(70,y),'LEONIDA ',big,4,WHITE)
    m=Image.new('L',(W,H),0); text(ImageDraw.Draw(m),(x,y),'YACHTS',big,4,255)
    im=Image.composite(grad(y+28,y+size*.95),im,m)
    if sub: text(ImageDraw.Draw(im),(76,y+200),sub,small,3,SOFT)
    return im
photo=Image.open(sys.argv[1]).convert('RGB')
# The cover: a little lighter in the dark parts, darker water behind the title at the bottom (sites put their logo at the top).
w,h=photo.size; k=.94; x0=int(w*(1-k)*.6); y0=int(h*(1-k)*.35)
c=photo.crop((x0,y0,x0+int(w*k),y0+int(h*k))).resize((W,H),Image.LANCZOS)
f=np.asarray(c).astype(float)/255; f=f+.7*f*(1-f)**3*2
y=np.mgrid[0:H,0:W][0]; f*=(1-.45*np.clip((y-H*.66)/(H*.2),0,1))[...,None]
c=Image.fromarray((f.clip(0,1)*255).astype('uint8'))
c=ImageEnhance.Contrast(ImageEnhance.Color(c).enhance(1.25)).enhance(1.05).filter(ImageFilter.UnsharpMask(2,60,3))
if sys.argv[2:]!=['overview']: title(c,762,188,'THREE YACHTS  /  YOUR OWN CAPTAIN  /  LIVE ABOARD').save('images/cover.jpg',quality=92)
# The overview.
y,x=np.mgrid[0:H,0:W]; a=np.asarray(photo.resize((W,H)).filter(ImageFilter.GaussianBlur(7))).astype(float)
k=.55-.27*np.clip((y-120)/420,0,1); a=a*k[...,None]+np.array([20,10,28])*(1-k[...,None])*.9
a+=np.array([70,20,44])*np.clip(1-np.hypot((x-W*.92)/900,(y-40)/520),0,1)[...,None]
im=title(Image.fromarray(a.clip(0,255).astype('uint8')),70,150)
sub=font(48,'SemiBold Condensed'); d=ImageDraw.Draw(im); s='DIBNAH  /  CB69  /  YAKURUNA'
text(d,(W-76-width(d,s,sub,3),160),s,sub,3,SOFT)
N=440
def icon(name):
    i=Image.new('L',(N,N),0); d=ImageDraw.Draw(i); u=N/110; lw=int(7*u)
    B=lambda *v:[q*u for q in v]
    L=lambda *p,f=255:d.line([(p[j]*u,p[j+1]*u) for j in range(0,len(p),2)],fill=f,width=lw,joint='curve')
    P=lambda *p,f=255:d.polygon([(p[j]*u,p[j+1]*u) for j in range(0,len(p),2)],fill=f)
    R=lambda x0,y0,x1,y1,r,f=255:d.rounded_rectangle(B(x0,y0,x1,y1),radius=r*u,fill=f)
    def dot(x,y,r,f=255): d.ellipse(B(x-r,y-r,x+r,y+r),fill=f)
    def ring(x,y,r): d.ellipse(B(x-r,y-r,x+r,y+r),outline=255,width=lw)
    if name=='boat':
        P(4,58,106,52,90,82,20,82); P(28,52,40,30,70,30,88,50); P(44,46,49,37,66,37,75,45,f=0); R(50,17,64,26,2)
        L(*[v for q in range(4,107,2) for v in (q,96+4*math.sin((q-4)/102*math.pi*6))])
    if name=='wheel':
        ring(55,55,33); dot(55,55,10)
        for g in range(0,360,45):
            r=math.radians(g); L(55+8*math.cos(r),55+8*math.sin(r),55+48*math.cos(r),55+48*math.sin(r)); dot(55+47*math.cos(r),55+47*math.sin(r),5)
    if name=='party':
        L(55,2,55,24); dot(55,62,38)
        for q in (-1,0,1):
            d.arc(B(55-(14 if q else 0),24,55+(14 if q else 0),100),0,360,fill=0,width=int(3.5*u)) if q==1 else None
            y=62+q*19; L(18,y,92,y,f=0)
        d.line(B(55,24,55,100),fill=0,width=int(3.5*u))
        for x,y,z in ((98,18,9),(10,24,7),(104,98,6)): P(x,y-z,x+z*.3,y-z*.3,x+z,y,x+z*.3,y+z*.3,x,y+z,x-z*.3,y+z*.3,x-z,y,x-z*.3,y-z*.3)
    if name=='bed':
        R(4,22,13,94,4); R(4,62,106,82,5); R(97,62,106,94,4); R(19,42,43,58,7); R(48,40,106,58,9)
    if name=='tv':
        d.rounded_rectangle(B(6,18,104,80),radius=8*u,outline=255,width=lw); P(45,35,45,63,70,49); L(34,94,76,94)
    if name=='pan':
        R(8,50,70,78,12); R(66,54,106,63,4)
        for q in (24,39,54): L(*[v for t in range(0,26,2) for v in (q+3.5*math.sin(t/25*math.pi*2),40-t)])
    if name=='hanger':
        d.arc(B(44,12,66,34),150,450,fill=255,width=lw); L(55,33,55,46); L(55,46,102,80,98,86,12,86,8,80,55,46)
    if name=='sofa':
        R(20,28,90,66,12); R(5,46,27,88,10); R(83,46,105,88,10); R(20,62,90,84,4); L(30,60,80,60,f=0); R(14,86,24,96,2); R(86,86,96,96,2)
    if name=='spray':
        R(36,44,76,102,9); R(44,28,68,42,4); R(50,16,62,27,3); R(45,58,67,82,4,0)
        for q,r in ((34,18),(20,10),(20,24),(6,4),(6,17),(6,30)): dot(q,r,4)
    return i.resize((110,110),Image.LANCZOS)
items=[('boat','THREE YACHTS',['Buy them on your','phone, sell them too']),('party','PARTIES',['Up to 30 guests dance, also','under way. Three dress codes']),('wheel','YOUR CAPTAIN',['Plans the route, sails','and moors for you']),
('bed','SLEEP ABOARD',['With an alarm, and the','phone and TV in reach']),('tv','TV AND MUSIC',['Watch from the couch,','radio all over the yacht']),
('pan','COOK A MEAL',['On the hob or the grill,','it heals you']),('hanger','WARDROBE',['Change your clothes','without going ashore']),
('sofa','INTERIOR EDITOR',['Place furniture and','save your layout']),('spray','MOD SHOP',['Colors, trim and the','name on the stern'])]
head,body=font(50,'Bold Condensed'),font(40,'SemiBold SemiCondensed'); cw=(W-76*2-2*28)/3; ch=206
for n,(ic,t,ls) in enumerate(items):
    X=76+(n%3)*(cw+28); Y=276+(n//3)*(ch+20)
    pn=Image.new('L',(W,H),0); ImageDraw.Draw(pn).rounded_rectangle([X,Y,X+cw,Y+ch],radius=14,fill=30); im=Image.composite(Image.new('RGB',(W,H),(255,228,232)),im,pn)
    m=Image.new('L',(W,H),0); m.paste(icon(ic).resize((84,84),Image.LANCZOS),(int(X+22),int(Y+22))); im=Image.composite(grad(Y+22,Y+106),im,m); d=ImageDraw.Draw(im)
    d.text((X+122,Y+64),t,font=head,fill=WHITE,anchor='lm'); assert d.textlength(t,font=head)<cw-130,t
    for j,l in enumerate(ls):
        d.text((X+24,Y+110+j*44),l,font=body,fill=(230,222,224)); assert d.textlength(l,font=body)<cw-36,l
text(d,(76,982),'STORY MODE  /  RUNS ON VISE',sub,3,SOFT)
im.save('images/features.jpg',quality=92)
