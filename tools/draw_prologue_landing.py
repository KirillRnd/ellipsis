"""Эллипс • Берег перед переправой. Местный план у края карты гавани r26.
Требуется Pillow. Из корня проекта: python tools/draw_prologue_landing.py
"""
import argparse, math as m, random
from pathlib import Path
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont

parser=argparse.ArgumentParser(description=__doc__)

parser.add_argument("--out",type=Path,default=Path("build/prologue-map"))
args=parser.parse_args()
out=args.out
out.mkdir(parents=True,exist_ok=True)
rng=random.Random(826)
W,H=1280,570
S=3
im=Image.new("RGB",(W*S,H*S),"#f7edda")
d=ImageDraw.Draw(im)
paper="#fcf1d9"
ink="#382638"
wine="#872956"
plum="#57234d"
gold="#deb46e"
blue="#1d525f"
ocean="#236172"
sand="#edd6a8"
shore="#a4805f"
ivory="#ffefc3"
jewel="#784267"
sea_line="#ffe8ac"

def pt(p):
    return tuple(round(k*S) for k in p)
def coords(pts):
    return [pt(z) for z in pts]
def line(pts,c,w=1):
    d.line(coords(pts),fill=c,width=max(1,round(w*S)),joint="curve")
def polygon(pts,c,edge=None,w=1):
    d.polygon(coords(pts),fill=c)
    if edge:line([*pts,pts[0]],edge,w)
def rect(x1,y1,x2,y2,c,bd=None,w=1,r=0):
    d.rounded_rectangle((pt((x1,y1)),pt((x2,y2))),round(r*S),c,bd,round(w*S))
def oval(x,y,rx,ry,c,bd=None,w=1):
    d.ellipse((pt((x-rx,y-ry)),pt((x+rx,y+ry))),c,bd,round(w*S))
def ring(p,r,c,bd=None,w=1):
    oval(*p,r,r,c,bd,w)
def off(pts,dx,dy):
    return [(x+dx,y+dy) for x,y in pts]
def turn(pts,x,y,ang=0,s=1):
    a=m.radians(ang)
    return [(x+s*(u*m.cos(a)-v*m.sin(a)),y+s*(u*m.sin(a)+v*m.cos(a))) for u,v in pts]
def bez(a,b,c,e,n=30):
    def val(i,t):
        u=1-t
        return u*u*u*a[i]+3*t*u*u*b[i]+3*t*t*u*c[i]+t*t*t*e[i]
    return [(val(0,k/n),val(1,k/n)) for k in range(n+1)]
def dash(pts,col,width=1,period=12,length=6):
    phase=0
    for a,b in zip(pts,pts[1:]):
        z=m.dist(a,b)
        if z<.001: continue
        def at(t):
            return a[0]+t*(b[0]-a[0])/z, a[1]+t*(b[1]-a[1])/z
        u=0
        while u<z-.0001:
            period_pos=phase%period
            on=period_pos<length
            step=min(z-u,(length if on else period)-period_pos)
            if step<.0001:step=.0001
            if on:line([at(u),at(u+step)],col,width)
            u+=step
            phase+=step
def point_arrow(p,angle,col,size=10,edge=None):
    polygon(turn([(size,0),(-size*.8,-size*.58),(-size*.38,0),(-size*.8,size*.58)],*p,angle),col,edge,.8)
def sailroute(pts,arr=False):
    line(pts,"#285066",6)
    dash(pts,sea_line,3.8,13,7.8)
    if arr:
        a,b=pts[-2:]
        point_arrow(b,m.degrees(m.atan2(b[1]-a[1],b[0]-a[0])),sea_line,11,blue)
fontdir=Path("C:/Windows/Fonts")
@lru_cache(None)
def ff(n,face):
    file={"r":"georgia","i":"georgiai","b":"georgiab","s":"segoeui","sb":"seguisb","bold":"segoeuib"}[face]
    if not (fontdir/(file+".ttf")).exists():
        file="/usr/share/fonts/truetype/dejavu/DejaVu"+("Serif" if face in ('i','b','r') else "Sans")+("-Bold" if face in ('b','bold','sb') else "")
    return ImageFont.truetype(str(fontdir/(file+".ttf")),int(n*S))
def text(x,y,t,n=19,c=ink,face="s",halo=None,sw=2,anchor="mm"):
    d.text(pt((x,y)),t,font=ff(n,face),fill=c,anchor=anchor,stroke_width=round(sw*S) if halo else 0,stroke_fill=halo)
def tag(x,y,t,n=20):
    text(x,y,t,n,ink,"b",paper,3)
def wt(x,y,t,n=18):
    text(x,y,t,n,"#fff1c8","i",blue,2.4)
def sub(x,y,t,n=15):
    text(x,y,t,n,plum,"sb",paper,2.4)
def surf(x,y,w,col):
    line([(x+i*w/12,y+1.35*m.sin(4*m.pi*i/12)) for i in range(13)],col,.75)

def land(pts,w=1):
    for thick,col in [(94,"#367885"),(62,"#438987"),(38,"#65a099"),(29,"#427974"),(24,"#b7c8a9"),(18,"#77aaaa"),(14,"#275364"),(11,"#927154"),(6,"#c79d67"),(3,"#765344")]:
        line(pts,col,w*thick)
    polygon(pts,sand)
    line(pts,"#f7e5b3",w*3)
    for i in range(len(pts)-1):
        p,q=pts[i:i+2]
        n=int(m.dist(p,q)/12)
        for k in range(n):
            t=k/n
            a,b=(p[0]*(1-t)+q[0]*t,p[1]*(1-t)+q[1]*t)
            ring((a,b),1.2,"#ac8058")
coast=[(-20,832),(57,801),(109,769),(111,723),(158,712),(170,683),(195,677),(204,627),
       (179,594),(181,537),(191,511),(194,450),(219,400),(218,358),(239,322),(289,301),
       (336,293),(352,274),(463,272),(496,307),(513,388),(568,434),(607,458),(750,475),
       (802,468),(827,447),(873,452),(865,486),(828,494),(786,482),(742,472),(627,479),
       (586,495),(550,559),(512,593),
       (467,612),(469,654),(422,697),(361,719),(356,773),(330,805),(313,840),
       (306,936),(-20,936)]
cape=[(874,64),(891,101),(934,112),(942,143),(982,176),(983,191),(1015,223),(1047,218),
      (1089,191),(1100,158),(1151,144),(1173,109),(1184,66)]
def cypress(x,y,r=8):
    oval(x+3,y+3,r*.73,r,"#b9975e")
    oval(x,y,r*.58,r,"#324947","#2e4845",.65)
    oval(x-1,y-2,r*.33,r*.75,"#67754c")
    line([(x-2,y-r*.57),(x-2,y)],"#acac71",.8)
def building(x,y,w,h,ang=0,style=0):
    def tr(points):return turn(points,x,y,ang)
    a,b=w/2,h/2
    pts=tr([(-a,-b),(a,-b),(a,b),(-a,b)])
    polygon(off(pts,4,6),"#b79465","#a57d54")
    polygon(pts,"#fae2ad","#855940",1.3)
    a,b=a-3,b-3
    pal=[("#db985f","#b96c46","#774335"),("#c78d74","#a36461","#734246"),
         ("#9f668a","#734366","#553453"),("#e7ba77","#bd8252","#905335"),
         ("#9c745a","#705143","#563937")][style]
    polygon(tr([(-a,-b),(a,-b),(a,0),(-a,0)]),pal[0],pal[2],.9)
    polygon(tr([(-a,b),(a,b),(a,0),(-a,0)]),pal[1],pal[2],.9)
    for i in range(2,int(2*a),5):
        line(tr([(-a+i,-b),(-a+i,b)]),pal[2],.45)
    line(tr([(-a,0),(a,0)]),"#fae1a3",1.35)
    for a1 in (-a,a):
        polygon(tr([(a1,-b),(a1-m.copysign(min(b,a*.7),a1),0),(a1,b)]),pal[1],pal[2],.7)
def board(x1,y1,x2,y2):
    rect(x1+4,y1+4,x2+4,y2+4,"#335056",r=2)
    rect(x1,y1,x2,y2,"#bc885b","#704635",1.8)
    for x in range(x1+3,x2,8):
        line([(x,y1),(x,y2)],"#855a46",.92)
        line([(x+1,y1),(x+1,y2)],"#e0ac74",.86)
    for z in [y1+3,y2-3]:
        line([(x1,z),(x2,z)],"#5b4239",1.7)
        for xx in range(x1+5,x2,32):ring((xx,z),3.1,"#e7c68c","#533927")
def road(path):
    line(path,paper,8.4)
    line(path,wine,4.4)
def cam(p,angle):
    ring(p,12,plum,paper,2)
    polygon(turn([(23,0),(8,-7),(10,0),(8,7)],*p,angle),plum,paper,1.5)
    ring(p,4.2,ivory)

# Слева устье, справа фрагмент берега у лестницы на основном плане.
rect(0,0,W,H,ocean)
for i in range(1100):
    surf(rng.randint(0,W),rng.randint(0,H),rng.randint(4,29),rng.choice(["#347180","#437c83","#2d6875","#306877"]))
land([(-50,421),(102,405),(192,390),(266,352),(311,302),(316,267),(382,250),(474,266),(528,245),(546,204),(631,211),(656,173),(637,119),(600,102),(595,-22),(-50,-20)])
land([(995,-25),(987,78),(1012,120),(1007,157),(972,193),(973,238),(930,297),(950,350),(894,437),(918,528),(969,610),(1300,610),(1300,-24)])
# Плиты и зелень
a,b,c,e=(95,336),(338,209),(579,172),(1046,151)
way=[a,(182,313),(256,266),b,(452,191),c]
line(way,"#c19b66",49)
line(way,"#f7e7bf",45)
dash(way,"#e2c89b",45,13,1.2)
line(way,"#edd5a7",22)
for x,y,w,h,ang,st in [(74,102,136,55,-8,3),(168,122,64,103,-10,1),(259,91,78,40,0,0),
        (369,96,75,44,-12,0),(470,105,72,40,6,1),(1232,191,80,49,-23,1),
        (1116,233,89,54,-24,3),(1233,80,105,37,-23,2),(1075,66,55,48,9,0),(1233,273,91,44,-26,0)]:
    building(x,y,w,h,ang,st)
for x,y in [(77,157),(96,151),(112,150),(222,140),(231,123),(186,203),(173,208),(206,201),(272,234),(302,263),
        (354,141),(334,148),(481,144),(501,147),(482,220),(498,217),(592,92),(1010,221),(1005,237),(1024,240),
        (1080,290),(1063,281),(1052,300),(1169,271),(1187,273),(1204,294),(1250,131),(1230,138)]:
    cypress(x,y,rng.randint(9,16))

def wall(path,w):
    line(off(path,4,6),"#ae905e",w+1)
    line(path,"#906a49",w+3)
    line(path,"#f9e2af",w)
    dash(path,"#bd905e",w,11,1)
    line(off(path,0,-w*.36),paper,2)
wall([(303,254),(365,233),(467,246),(517,229)],11)
wall([(279,261),(299,306)],17)
wall([(-15,192),(126,170),(171,181)],14)
wall([(221,190),(320,165),(346,155)],12)
wall([(410,221),(380,109)],17)
# Цветы над стеной.
for x,y,r in [(368,121,14),(376,134,13),(379,145,10),(385,134,11),(388,155,9)]:
    ring((x,y),r,"#8b496e","#84515d",1)
    for j in range(13):
        ring((x+rng.uniform(-r*.8,r*.8),y+rng.uniform(-r*.8,r*.8)),2.25,rng.choice(["#c85386","#e48c95","#eb718b","#9e366a"]))
road(way)
for x,y,ang in [(237,278,-32),(207,298,148),(503,184,-9)]:
    point_arrow((x,y),ang,wine,9,paper)
# Арка сбоку от прибрежной стены, проход по оси улицы
for x,y in [(386,180),(400,219)]:
    rect(x-10,y-11,x+10,y+8,"#f7dc9d","#926040",1.6,2)
    rect(x-8,y-22,x+8,y+2,"#bc8656","#744a38",1.2)
    rect(x-10,y-25,x+10,y-16,"#ffe2a3","#744a38",1.2)
arch=bez((386,160),(388,129),(402,149),(400,196))
for width,col in [(19,"#704434"),(16,"#fee8b6"),(11,"#d3a062")]: line(arch,col,width)
dash(arch,"#7a4b31",15,9,1.2)
for i in range(14):
    x=425+i*2.35
    line(bez((x,235+i*.32),(x-9,256),(x+7,257),(x+6,264+8*m.sin(i/5))),["#693789","#9856b5","#b377d0"][i%3],2.45)
# Два тюка у борта. Парус разорван о кораллы.
for x,y,ang in [(154,350,15),(183,342,-23)]:
    def loc(pts):return turn(pts,x,y,ang)
    polygon(loc([(-13,-8),(10,-9),(14,2),(8,8),(-13,6)]),"#b97457",ink,1.2)
    for t in [-7,4]:line(loc([(t,-8),(t+2,7)]),ivory,2)
    line(loc([(-13,0),(13,0)]),sand,1.7)
for x,y,r in [(69,420,9),(76,450,18),(278,447,14),(260,457,19),(201,470,13),(228,449,9),(311,426,8),(51,463,7)]:
    oval(x,y,r*1.5,r,"#6ca9a3")
    for t in range(12):
        u,v=x+rng.uniform(-r,r),y+rng.uniform(-r*.5,r*.5)
        oval(u,v,r*.44,r*.33,rng.choice(["#ac7760","#e69777","#eec397"]),"#755449",.75)
def keel(cx,cy,deg,scale,hull):
    def loc(pts): return turn(pts,cx,cy,deg,scale)
    shape=bez((-93,0),(-75,-27),(67,-33),(98,0))+bez((98,0),(48,36),(-68,31),(-93,0))
    polygon(off(loc(shape),4,5),"#305860")
    polygon(loc(shape),hull,ink,1.65)
    for j in [0,1]:
        line(loc(bez((-92,0),(-60,(-1)**j*25),(45,(-1)**j*30),(94,0))),"#e1ab71",2)
    for j in range(-62,70,13):
        h=15-abs(j)*.1
        line(loc([(j,-h),(j,h)]),"#dc9d64",2)
    line(loc([(-89,0),(94,0)]),"#412235",2.5)
keel(177,396,-16,1.08,"#813e31")
line([(171,393),(203,475)],ink,6)
line([(171,393),(203,475)],"#d79954",3.2)
line([(113,442),(246,405)],ink,5)
line([(113,442),(246,405)],"#e7aa64",2)
polygon([(119,442),(244,405),(264,449),(251,449),(246,435),(244,451),(226,461),(210,449),
    (214,462),(170,467),(148,458),(153,468),(128,465)],"#733282",ink,1.7)
for k in range(5):
    x,y=121+k*27,442-k*7.6
    line(bez((x,y),(x+5,y+11),(x+1,454),(x+12,462-k)),"#a667b2",2.8)
line([(121,442),(244,406)],"#d195d5",2)
line([(279,365),(246,404)],"#996744",1.6)
# Паром ожидает у дальнего берега. Трос и маршрут показаны раздельно.
board(559,150,690,203)
board(976,124,1067,166)
building(572,132,84,29,-3,2)
for x,y in [(620,196),(643,196)]:
    ring((x,y),11,ivory,ink,1.5)
    ring((x,y),8,"#773db0",plum,1)
    ring((x-1,y-2),3,"#efc5ef")
line([(646,187),(994,139)],"#321e2b",5)
line([(646,187),(994,139)],"#d7ad76",2.5)
sailroute([(688,202),(971,165)],True)
keel(921,149,-8,.61,"#c68957")
building(918,149,56,27,-8,2)
for i in range(7):
    polygon(turn([(-5,-19),(5,-19),(5,19),(-5,19)],1065+8*i,148-i*5,-32),paper,"#986b4d",1)
building(1114,147,35,86,-31,2)
for p,ang in [(a,26),(b,-10),(c,-8),(e,-32)]:cam(p,ang)
tag(130,247,"Ф–00 · Упавший",20)
tag(126,274,"корабль",21)
tag(261,116,"Ф–01",21)
tag(247,143,"Набережная у арки",19)
wt(448,298,"Нити на парапете",18)
# Под гребнем волны видны отмели.
for i in range(36):
    x=rng.randrange(359,768)
    y=rng.randrange(345,492)
    surf(x,y,rng.randint(10,30),"#569798")
wt(192,499,"Парус на кораллах",19)
tag(573,88,"№02 · Паромный причал",20)
line([(604,165),(637,163)],ink,2)
ring((609,165),6,"#ab4747",ink,1)
ring((609,164),3,"#ffd8a1")
line([(609,158),(649,127),(661,127)],ivory,1.5)
sub(688,125,"Рахн",17)
wt(638,237,"Двойной приёмник",18)
wt(902,104,"Паром",19)
line([(788,199),(796,166)],ivory,1.4)
wt(787,215,"Трос",17)
tag(1132,86,"Ф–03 · Лестница",19)
tag(1143,111,"под парусом",18)

# Указатель положения в гавани по геометрии tools/draw_harbour.py.
rect(798,308,1256,518,paper,ink,1.8,9)
rect(803,313,1251,513,ocean,shore,1,6)
def small(pts):return [(1007+x*.18,331+y*.189) for x,y in pts]
polygon(small(coast),sand,paper,1.5)
polygon(small(cape),sand,paper,1.5)
polygon([(805,389),(859,394),(888,423),(929,422),(947,486),(880,491),(869,501),(805,510)],sand,paper,1.5)
for xs in [[(140,748),(288,657),(432,563),(297,414),(428,311),(432,563),(671,474),(847,464)],
        [(671,474),(654,339)]]:
    line(small(xs),wine,2)
    for z in small(xs):ring(z,3,plum)
for x,y in [(841,497),(901,481),(943,480)]:ring((x,y),4,wine)
line([(841,497),(901,481),(943,480)],wine,2.5)
sailroute([(943,480),*small([(140,748)])],True)
rect(820,445,1047,504,None,"#ffd469",2.7,8)
wt(893,350,"Положение в гавани",17)
sub(882,437,"Ф–00  —  №02",15)
wt(1156,455,"Порт",17)
wt(1150,392,"Волнолом",15)
# Легенда и граница перехода в первую главу
rect(0,0,W,60,paper,shore,1)
text(27,29,"Фиолетовый диск",26,plum,"b",anchor="lm")
text(331,30,"Берег перед переправой",22,ink,"r",anchor="lm")
cam((678,30),-12)
text(711,29,"Взгляд",16,ink,"sb",anchor="lm")
road([(809,30),(863,30)])
text(878,29,"Пешком",16,ink,"sb",anchor="lm")
sailroute([(979,30),(1034,30)],True)
text(1058,29,"На пароме",16,ink,"sb",anchor="lm")
rect(0,534,W,H,paper,shore)
text(640,551,"С набережной можно вернуться к кораблю. От Рахна к лестнице — на пароме (№03, №04) или в обход по берегу (№05).",17,ink,"sb")

preview=im.resize((W,H),Image.Resampling.LANCZOS)
p=out/"landing.jpg"
for quality in range(94,59,-2):
    preview.save(p,quality=quality,subsampling=0,optimize=True)
    if p.stat().st_size<=196*1024:break
assert p.stat().st_size <= 200*1024
print(p,preview.size,p.stat().st_size)
