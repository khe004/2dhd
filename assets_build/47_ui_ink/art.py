import numpy as np
from scipy.ndimage import gaussian_filter as G, zoom, map_coordinates
from PIL import Image
R=np.random.default_rng(7)
def noise(h,w,cell,oct=5,per=.5,ax=(1,1)):
    o=np.zeros((h,w));amp=1;t=0
    for k in range(oct):
        c=max(1.5,cell/2**k);gh=int(h/(c*ax[0]))+4;gw=int(w/(c*ax[1]))+4
        g=R.random((gh,gw));y=np.linspace(0,h/(c*ax[0]),h)+1;x=np.linspace(0,w/(c*ax[1]),w)+1
        o+=amp*map_coordinates(g,np.meshgrid(y,x,indexing='ij'),order=3,mode='reflect');t+=amp;amp*=per
    return o/t
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def save(rgb,a,n,q=88):
    im=np.dstack([rgb,a*255]) if a is not None else rgb
    Image.fromarray(np.clip(im,0,255).astype('uint8')).save(n,quality=q,method=6)
W,H=1920,1080
Y,X=np.mgrid[0:H,0:W].astype(float)
fib=noise(H,W,5,3)-.5
def bg(name,tone,mist):
    p=noise(H,W,420,6); base=np.array(tone)[None,None]*np.ones((H,W,1))
    v=(1+ (p-.5)[...,None]*.42 + fib[...,None]*.10)
    img=base*v
    ink=np.array([26,29,30.])
    # layered mountains, far to near
    for i,(y0,amp,al,cell) in enumerate([(420,240,.20,420),(560,260,.30,330),(720,230,.42,280),(880,190,.62,240)]):
        r=noise(4,W,cell,7,.48)[1]; rid=y0+ (0.5-r)*amp*2.6
        edge=np.abs(X/W-.5)*2          # valley open in the middle
        rid=rid+(1-edge**1.3)*170-edge*60
        d=(Y-rid)
        m=ss(-2,4+i,d)
        fade=np.exp(-np.clip(d,0,None)/(150+i*40))   # ink at ridge, mist below
        tex=.72+.75*(noise(H,W,60,5,.6,(2.2,.7))-.5)*2
        a=m*fade*al*np.clip(tex,.15,1.5)
        a=np.clip(a,0,1)[...,None]; img=img*(1-a)+ink*a
    # ink clouds in corners
    c=noise(H,W,300,6,.55); corner=np.clip(1.25-np.hypot((X/W),(Y/H)*1.2)*2.0,0,1)+np.clip(1.15-np.hypot(1-X/W,(1-Y/H)*1.2)*2.2,0,1)+.6*np.clip(1-np.hypot(1-X/W,Y/H)*2.4,0,1)
    a=ss(.42,.72,c*.75+corner*.42)*.62; img=img*(1-a[...,None])+ink*a[...,None]
    # splashes
    s=np.zeros((H,W))
    for cx,cy,n,sp in[(1790,900,46,110),(90,860,40,90),(520,90,26,80)]:
        for _ in range(n):
            q=R.normal(size=2)*sp; rr=R.pareto(1.8)*2.2+1.2; rr=min(rr,17)
            s=np.maximum(s,ss(rr+1.2,rr-1.2,np.hypot(X-cx-q[0],(Y-cy-q[1])))*R.uniform(.35,.8))
    img=img*(1-s[...,None]*.8)+ink*s[...,None]*.8
    vg=1-.42*ss(.55,1.25,np.hypot((X/W-.5)*1.7,(Y/H-.5)*1.7)); img*=vg[...,None]
    save(img,None,name,82)
bg('bg.webp',(168,166,155),.5)
# enso ring
N=1000;y,x=np.mgrid[0:N,0:N]-N/2.;r=np.hypot(x,y);th=(np.arctan2(y,x)+np.pi*1.25)%(2*np.pi)
def pol(cr,ct,o=5):
    n=noise(260,2200,40,o,.6,(cr,ct)); return map_coordinates(n,[np.clip((r-300)/200*259,0,259),th/(2*np.pi)*2199],order=1)
st=pol(.12,9);wob=pol(3,14,3)-.5
prog=th/(2*np.pi); wid=62*(1-.55*prog)+8; c0=405+wob*34-prog*10
d=np.abs(r-c0)/wid; dry=ss(.25,1,prog)
a=ss(1.12,.86,d+(st-.5)*(.5+dry*1.1)); a*=1-ss(.42,.75,st)*dry*.9; a*=ss(0,.02,prog-.03+(st-.5)*.10)*ss(1,.955,prog)
save(np.ones((N,N,3))*[22,24,25],np.clip(a,0,1)*.95,'enso.webp',86)
wash=ss(1,.0,r/400)*(.35+.9*noise(N,N,220,5)); wash*=ss(400,360,r)
save(np.ones((N,N,3))*[52,92,98],np.clip(wash*.75+ss(400,300,r)*.35,0,1),'wash.webp',84)
# rough brush panel
def panel(w,h,n,dark=(24,27,28),al=.88,ed=9):
    p=26;y,x=np.mgrid[0:h+2*p,0:w+2*p].astype(float)
    dx=np.minimum(x-p,w+p-x);dy=np.minimum(y-p,h+p-y)
    nx=noise(h+2*p,w+2*p,34,5,.65,(.35,4))-.5; ny=noise(h+2*p,w+2*p,34,5,.65,(4,.35))-.5
    a=ss(-1,1.5,dy+nx*ed*4.4)*ss(-1,1.5,dx+ny*ed*4.4)
    t=noise(h+2*p,w+2*p,260,6); inner=np.minimum(dx,dy); e=ss(26,0,inner)
    rgb=np.array(dark)[None,None]*(1+(t-.5)[...,None]*.9)+ (t-.5)[...,None]*14
    save(rgb,np.clip(a*(al+e*.12),0,1),n,86)
panel(500,820,'pL.webp');panel(560,820,'pR.webp');panel(470,800,'pM.webp')
# brush strokes: title, button, hud plate
def stroke(w,h,n,col,al=1,dryR=.55,seed=1):
    y,x=np.mgrid[0:h,0:w].astype(float);v=(y/h-.5)*2;u=x/w
    s=noise(h,w,16,5,.6,(.16,16));wob=noise(4,w,150,3)[1]-.5
    env=.72*np.sqrt(ss(-.004,.02,u))*(1-.28*u)
    a=ss(1,.8,np.abs(v+wob*.35)/env+(s-.5)*(.55+u*.9)); a*=1-ss(.45,.72,s)*ss(dryR,1,u); a*=ss(1,.93,u+(s-.5)*.22)
    save(np.ones((h,w,3))*col,np.clip(a,0,1)*al,n,88)
stroke(520,150,'title.webp',[20,22,23]);stroke(560,170,'hud.webp',[18,20,21],.86,.7);stroke(320,84,'btn.webp',[142,40,30],1,.75);stroke(320,84,'btn2.webp',[58,62,62],1,.75);stroke(420,56,'sec.webp',[88,82,64],.55,.35)
# diamond ink tile
n=220;y,x=np.mgrid[0:n,0:n]-n/2.;t=noise(n,n,26,5,.6)
dd=np.abs(x)+np.abs(y);a=ss(98,92,dd+(t-.5)*22);g=noise(n,n,120,5)
rgb=np.array([27,31,32])[None,None]+ (g-.35)[...,None]*np.array([30,62,64])*ss(95,20,dd)[...,None]
save(rgb,a*.96,'dia.webp',90)
# portrait: cut background, ink fade at bottom
A='/home/user/2dhd/assets_build/09_battle_v8/raw/portrait_swordsman_raw.jpg'
im=np.array(Image.open(A).convert('RGB'),float)
from scipy.ndimage import label,binary_fill_holes,binary_erosion
bgc=np.median(im[:40].reshape(-1,3),0);print(bgc)
df=np.abs(im-bgc).max(2); m=df<20; lb,k=label(m); keep=np.zeros_like(m)
ids=set(np.r_[lb[0],lb[:,0],lb[:,-1],lb[-1]])-{0}
keep=np.isin(lb,list(ids)); fg=binary_fill_holes(~keep); fg=binary_erosion(fg,iterations=2); lb,k=label(fg); sz=np.bincount(lb.ravel());sz[0]=0; fg=lb==sz.argmax()
al=G(fg.astype(float),1.1); yy,xx=np.mgrid[0:1024,0:1024]; nz=noise(1024,1024,130,5,.6,(1,1))
al*=ss(960,800,yy+(nz-.5)*190)
save(im,al,'hero.webp',90)
B=Image.open('/mnt/project-files/main.png').convert('RGB').crop((190,78,1253,676)).resize((1920,1080),Image.LANCZOS);B.save('world.webp',quality=88)
for q in['sit','ren','du','yang','yin','dai','chong']:
    m=np.array(Image.open(f'sil_{q}.png').resize((900,900)),float)/255
    save(np.ones((900,900,3))*255,m,f's_{q}.webp',80)
C=Image.new('RGB',(1920,1080),(150,150,140));C.paste(Image.open('bg.webp'))
for f,p in[('pL.webp',(20,150)),('enso.webp',(500,40)),('title.webp',(20,0)),('hud.webp',(600,0)),('btn.webp',(1500,900)),('sec.webp',(1450,40)),('dia.webp',(1400,200)),('hero.webp',(950,100))]:
    i=Image.open(f).convert('RGBA');C.paste(i,p,i)
C.save('art.png')
