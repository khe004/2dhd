import numpy as np, json, math
from PIL import Image, ImageDraw, ImageFilter
N=1200
def P(*a): return np.array(a,float)
def cap(d,p,q,a,b,n=60):
    p,q=P(*p),P(*q)
    for t in np.linspace(0,1,n):
        c=p+(q-p)*t; r=a+(b-a)*t; d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=255)
def leg(d,h,k,a,toe,w=1.0):
    cap(d,h,k,62*w,58*w); cap(d,k,a,56*w,30)      # loose trousers, tied ankle
    m=P(*k)*.45+P(*a)*.55; cap(d,k,m,56*w,50*w)
    cap(d,a,toe,27,17); 
def arm(d,s,e,w,hand,fist=True):
    cap(d,s,e,40,35); cap(d,e,w,37,33); 
    v=P(*hand)-P(*w); L=np.hypot(*v)+1e-6; v/=L; n=P(-v[1],v[0])
    # sleeve flare
    b=P(*w); d.polygon([tuple(b-v*60+n*30),tuple(b+n*36+v*4),tuple(b-n*42+v*4),tuple(b-v*60-n*32)],fill=255)
    if fist: cap(d,w,hand,17,24)
    else: cap(d,w,hand,17,18); cap(d,hand,P(*hand)+v*34,16,6)
def head(d,c,tilt=0,side=0):
    c=P(*c); u=P(math.sin(tilt),-math.cos(tilt)); r=P(-u[1],u[0])
    pts=[]
    for a in np.linspace(0,2*np.pi,60):
        pts.append(tuple(c+r*50*math.cos(a)-u*62*math.sin(a)))
    d.polygon(pts,fill=255)
    if side:   # face profile: nose, chin
        s=side
        d.polygon([tuple(c+r*s*44+u*20),tuple(c+r*s*63-u*8),tuple(c+r*s*47-u*18)],fill=255)
        cap(d,c-u*20+r*s*20,c-u*52+r*s*30,28,15)
    else: cap(d,c-u*30,c-u*52,30,20)
    h=c+u*66-r*(side*14); cap(d,h,h+u*26,15,24)      # topknot
    return h+u*12
def ribbon(d,pts,w0,w1):
    pts=[P(*p) for p in pts]
    # catmull
    ps=[pts[0]]+pts+[pts[-1]]; out=[]
    for i in range(1,len(ps)-2):
        for t in np.linspace(0,1,30):
            a,b,c,e=ps[i-1:i+3]
            out.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-e)*t*t+(-a+3*b-3*c+e)*t**3))
    for i,c in enumerate(out):
        r=w0+(w1-w0)*i/len(out); d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=255)
def torso(d,neck,chest,waist,hip,w=1.0):
    cap(d,neck,chest,26,30); cap(d,chest,waist,92*w,68*w); cap(d,waist,hip,68*w,78*w)
def finish(im,d2,name,s=9):
    a=np.array(im.filter(ImageFilter.GaussianBlur(s)),float)/255
    a=np.clip((a-.5)*9+.5,0,1)
    b=np.array(d2.filter(ImageFilter.GaussianBlur(2.5)),float)/255   # fine parts, less smoothing
    b=np.clip((b-.5)*4+.5,0,1); a=np.maximum(a,b)
    Image.fromarray((a*255).astype('uint8')).save(f'sil_{name}.png')
def new():
    a=Image.new('L',(N,N)); b=Image.new('L',(N,N)); return a,ImageDraw.Draw(a),b,ImageDraw.Draw(b)
pts={}
# ---- seated
a,d,b,f=new()
cap(d,(600,215),(600,240),58,56);head(d,(600,222)); torso(d,(600,300),(600,430),(600,620),(600,720),1.08)
cap(d,(600,345),(490,385),40,56);cap(d,(600,345),(710,385),40,56)
for s in(-1,1):
    X=lambda x:600+s*x
    cap(d,(X(120),395),(X(205),590),54,48);cap(d,(X(205),590),(X(275),735),48,42)
    f.polygon([(X(165),560),(X(255),575),(X(318),740),(X(300),800),(X(225),760)],fill=255)
    cap(f,(X(280),745),(X(312),768),20,13)
    cap(d,(X(80),760),(X(350),815),92,72);cap(d,(X(350),815),(X(60),885),62,46)
    cap(d,(X(60),885),(X(-70),890),36,24)
d.polygon([(470,640),(730,640),(800,850),(600,930),(400,850)],fill=255)
ribbon(f,[(600,150),(650,170),(690,230),(735,250)],9,3);ribbon(f,[(600,150),(640,190),(668,260),(700,300)],8,3)
finish(a,b,'sit')
# ---- ren : bow-stance punch (facing right, 3/4 chest)
a,d,b,f=new()
h=head(d,(560,215),.05,1); torso(d,(555,290),(545,385),(530,540),(535,610))
arm(d,(610,365),(760,372),(905,350),(950,346)); arm(d,(480,370),(395,480),(490,545),(520,540))
leg(d,(580,640),(780,720),(790,960),(870,985),1.1); leg(d,(490,640),(330,800),(170,950),(120,985),1.1)
f.polygon([(470,560),(600,560),(690,760),(610,800),(560,740),(470,850),(380,790)],fill=255)
ribbon(f,[(470,580),(400,650),(330,650),(250,710)],15,8);ribbon(f,[tuple(h),(470,130),(400,170),(320,150)],10,4)
finish(a,b,'ren')
pts['ren']=[(545,565),(556,650),(552,478),(562,385),(590,274)]
# ---- du : golden-rooster stand, one palm up (back/spine)
a,d,b,f=new()
h=head(d,(600,250),0,1); torso(d,(596,325),(590,415),(590,570),(595,640))
arm(d,(655,395),(745,290),(720,140),(715,105),False); arm(d,(525,400),(400,470),(270,430),(235,420),False)
leg(d,(585,670),(580,850),(575,1060),(650,1085),1.05); leg(d,(630,665),(800,690),(745,870),(800,915),1.05)
f.polygon([(520,600),(665,600),(730,790),(640,770),(590,860),(480,850)],fill=255)
ribbon(f,[(530,610),(450,700),(420,800),(340,850)],15,8);ribbon(f,[tuple(h),(510,170),(450,220),(370,210)],10,4)
finish(a,b,'du')
pts['du']=[(558,580),(566,662),(560,360),(600,168),(553,285)]
# ---- yang : high side kick
a,d,b,f=new()
h=head(d,(420,330),-.35,1); torso(d,(445,395),(475,480),(530,610),(555,660))
arm(d,(545,450),(655,395),(690,265),(700,215),False); arm(d,(410,490),(300,560),(215,480),(190,445))
leg(d,(540,690),(520,870),(540,1070),(615,1095),1.05); leg(d,(590,650),(780,500),(950,330),(985,260),1.05)
f.polygon([(465,610),(620,590),(720,620),(640,750),(560,860),(440,850)],fill=255)
ribbon(f,[(480,640),(380,700),(330,790),(250,810)],15,8);ribbon(f,[tuple(h),(300,240),(240,290),(160,280)],10,4)
finish(a,b,'yang')
pts['yang']=[(652,392),(694,235),(676,310),(520,425),(860,420)]
# ---- yin : low pu-bu
a,d,b,f=new()
h=head(d,(500,470),-.12,-1); torso(d,(505,540),(520,625),(560,760),(580,820))
arm(d,(450,610),(330,690),(200,790),(165,820),False); arm(d,(590,600),(720,520),(830,420),(855,395),False)
leg(d,(610,850),(800,800),(740,985),(660,1000),1.1); leg(d,(540,850),(360,930),(180,985),(120,970),1.0)
f.polygon([(500,770),(650,770),(740,900),(660,960),(560,930),(420,940)],fill=255)
ribbon(f,[(620,770),(740,740),(830,790),(930,760)],15,8);ribbon(f,[tuple(h),(600,380),(670,420),(750,390)],10,4)
finish(a,b,'yin')
pts['yin']=[(205,785),(275,732),(825,425),(185,982),(275,955)]
# ---- dai : qinggong leap
a,d,b,f=new()
h=head(d,(660,270),.25,1); torso(d,(635,340),(610,425),(560,575),(540,640),1.02)
arm(d,(680,410),(820,380),(930,290),(960,265),False); arm(d,(545,410),(410,400),(290,470),(255,490),False)
leg(d,(580,660),(760,730),(680,900),(735,945),1.05); leg(d,(510,670),(380,820),(190,880),(130,925),1.05)
f.polygon([(480,590),(630,600),(730,740),(600,780),(480,860),(330,850),(400,740)],fill=255)
ribbon(f,[(490,600),(390,640),(320,610),(210,650)],15,8);ribbon(f,[tuple(h),(560,180),(490,220),(400,190)],10,4)
finish(a,b,'dai')
pts['dai']=[(612,612),(585,680),(530,560),(520,650),(455,735)]
# ---- chong : horse stance, twin palms
a,d,b,f=new()
h=head(d,(600,250),0,0); torso(d,(600,325),(600,420),(600,590),(600,660),1.08)
arm(d,(690,400),(840,460),(960,390),(985,360),False); arm(d,(510,400),(360,460),(240,390),(215,360),False)
leg(d,(650,690),(840,770),(850,990),(915,1015),1.12); leg(d,(550,690),(360,770),(350,990),(285,1015),1.12)
f.polygon([(515,610),(685,610),(760,800),(650,790),(600,900),(550,790),(440,800)],fill=255)
ribbon(f,[(600,170),(690,180),(740,240),(820,230)],10,4);ribbon(f,[(660,620),(760,650),(800,620),(900,660)],14,7)
finish(a,b,'chong')
pts['chong']=[(885,1000),(655,730),(600,705),(600,490),(600,600)]
json.dump(pts,open('pts.json','w'))
W=Image.new('L',(2800,1400),200)
for i,n in enumerate(['sit','ren','du','yang','yin','dai','chong']):
    m=Image.open(f'sil_{n}.png').resize((700,700)); W.paste(20,(i%4*700,i//4*700),m)
    dd=ImageDraw.Draw(W)
    for j,(x,y) in enumerate(pts.get(n,[])):
        x=x*700/N+i%4*700;y=y*700/N+i//4*700;dd.ellipse([x-8,y-8,x+8,y+8],fill=255);dd.text((x+10,y-6),str(j+1),fill=255)
W.save('sil_all.png')
