"""Эллипс • план гавани Фиолетового диска, r26.

Из корня проекта: python tools/draw_harbour.py --root . --out build/harbour
Требуется Pillow. Геометрия нарисована в условных единицах, без игровых ассетов.
Ключи экранов и связи сверяются с godot/chapter/r26.json, если указан --root.
"""
import argparse, json, math as m, random
from pathlib import Path
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--root", type=Path)
parser.add_argument("--out",type=Path,default=Path("build/harbour"))
args=parser.parse_args()
out=args.out
out.mkdir(parents=True,exist_ok=True)
rng=random.Random(826)
W,H=1280,920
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
# География. Считаем только соседние игровые локации, без крупных планов
# и внутренних экранов подземелий. Условные выходы проверяются отдельно.
A,K,P,R,G,L,B,O,V="shore vh port lev stores d01/entry breakwater song d02/entry".split()
pos={A:(140,748),K:(288,657),P:(432,563),R:(297,414),G:(428,311),
     L:(320,190),B:(847,464),O:(671,474),V:(654,339)}
walk={
 (A,K):[(186,746),(243,683)],
 (K,P):[(347,650),(403,609)],
 (P,R):[(367,519),(303,476)],
 (P,G):[(434,464)],
 (R,G):[(336,366),(373,353)],
 (P,O):[(475,544),(559,489),(611,469)],
 (O,B):[(758,474)],
 (O,V):[(667,426),(653,379)],
}
ferries={(G,L),(G,B)}
sailing=[*ferries,(V,"vout"),(V,"d02/A1")]
gates={(L,P):"gate",("stores","d01/hold"):"short",("d01/hold","stores"):"short"}
if args.root:
    data=json.loads((args.root/"godot/chapter/r26.json").read_text(encoding="utf-8"))
    actual={(a,e["to"]) for a in pos for e in data["exits"][a] if e["to"] in pos}
    both=set(walk)|ferries
    assert actual==both|{(b,a) for a,b in both}|{(L,P)}, actual.symmetric_difference(both|{(b,a) for a,b in both}|{(L,P)})
    for a,b in sailing:
        assert any(e["to"]==b for e in data["exits"][a])
    for (a,b),kind in gates.items():
        assert any(e["to"]==b and e["kind"]==kind and e["when"] is not True for e in data["exits"][a])
    print("r26:",len(pos),"screens,",len(both),"two-way links, return after victory, sling and both exits to sea verified.")

def surf(x,y,w,col):
    line([(x+i*w/12,y+1.35*m.sin(4*m.pi*i/12)) for i in range(13)],col,.75)

rect(0,77,W,H,ocean)
for i in range(2000):
    x=rng.randint(0,W)
    y=rng.randint(83,H)
    length=rng.randint(4,29)
    surf(x,y,length,rng.choice(["#347180","#437c83","#2d6875","#306877"]))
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
land(coast)
# Устье с парой башен. От стены порта до первой идёт один мол.
cape=[(874,64),(891,101),(934,112),(942,143),(982,176),(983,191),(1015,223),(1047,218),
      (1089,191),(1100,158),(1151,144),(1173,109),(1184,66)]
land(cape,.75)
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
def tower(x,y,r,hue,light):
    ring((x+4,y+6),r,"#785b44")
    ring((x,y),r,paper,"#593945",1.4)
    for k in range(8):
        line(turn([(r*.76,0),(r,0)],x,y,k*45),shore,1.3)
    ring((x,y),r*.69,hue,ink)
    ring((x,y),r*.4,light)
    ring((x-2,y-2),r*.14,ivory)
for x,y,w,h,a,k in [(231,524,46,74,16,0),(296,545,48,54,-8,3),(237,589,50,37,5,1),
 (316,596,75,31,9,0),(402,674,49,26,-32,3),
 (388,457,36,64,5,1),(365,395,39,40,9,3),(260,350,50,32,-21,0),
 (311,329,38,26,-10,1),(248,476,56,28,12,3),(279,697,63,22,10,3),
 (249,741,81,35,-7,0),(180,795,52,36,-26,1),(240,814,36,57,15,0),
 (66,853,87,34,-26,0),(144,850,28,53,24,3),(275,895,83,48,7,3),
 (88,899,46,29,3,1),(188,919,69,34,-15,0),(312,759,22,65,-3,1),
 (1003,122,61,24,7,0),(1041,168,41,20,-7,1),(1115,111,42,29,-12,3)]:
    building(x,y,w,h,a,k)
for group in [[(219,508),(221,486),(228,461)],[(329,522),(338,536),(345,550)],[(195,749),(194,728)],
  [(168,828),(183,844),(199,844)],[(299,713),(316,710),(334,695)],[(381,501),(391,519)],
  [(330,377),(245,370)],[(427,648),(445,646)],[(213,612),(266,577)],[(250,873),(283,854)],
  [(969,119),(981,139),(1012,157),(997,160)],[(1081,159),(1098,124),(1111,128)]]:
    for x,y in group:cypress(x,y,9)
building(1055,111,35,27,-4,2)
# Мол и линия внешнего берега.
mole=[pos[B],(908,449),(957,433),(1000,411),(1028,391),(1050,363)]
outer=[(1046,240),(1033,202)]
def wall(tr):
    for width,col in [(41,"#57918c"),(29,"#244d59"),(24,"#815b44"),(19,"#e6c592"),(13,"#af835c"),(10,"#f6dfb1")]:line(tr,col,width)
    dash(tr,"#9f7658",19,12,1.2)
wall(mole)
wall(outer)
tower(*mole[-1],18,"#70349b","#cc80ff")
tower(*outer[0],18,"#1347ad","#54adff")
# Настил, домики и отличимые крыши.
def board(x1,y1,x2,y2):
    rect(x1+4,y1+4,x2+4,y2+4,"#335056",r=2)
    rect(x1,y1,x2,y2,"#bc885b","#704635",1.8)
    for x in range(x1+3,x2,8):
        line([(x,y1),(x,y2)],"#855a46",.92)
        line([(x+1,y1),(x+1,y2)],"#e0ac74",.86)
    for z in [y1+3,y2-3]:
        line([(x1,z),(x2,z)],"#5b4239",1.7)
        for xx in range(x1+5,x2,32):ring((xx,z),3.1,"#e7c68c","#533927")
board(610,404,798,504)
board(591,448,619,504)
board(786,453,838,495)
board(122,729,178,765)
for i in range(6):
    line(turn([(-18,i*7),(18,i*7)],200,696,45),"#ac8463",3)
building(289,650,103,64,-4,2)
building(292,407,112,68,0,2)
building(425,306,113,61,0,4)
# Золотая раковина на фасаде.
ring((290,376),16,paper,"#623847",1.3)
polygon([(290,387),(278,374),(281,369),(286,367),(291,365),(299,368),(302,375)],gold,"#864628",1.5)
for x in [282,286,290,295,298]:line([(290,385),(x,369)],"#a06136",1)
# Складской кран.
line([(462,315),(484,295),(490,254)],"#573c34",6)
line([(462,315),(484,295),(490,254)],"#c59b67",2.4)
ring((483,295),6,ivory,ink,1.2)
line([(488,254),(475,265),(490,261)],ink,1.5)
# Основание мола с нишей.
rect(805,416,841,453,"#e5c494","#724542",2,3)
rect(812,423,833,447,"#714c52",r=9)
polygon([(813,436),(831,436),(826,441),(818,441)],gold)
polygon([(822,424),(822,434),(829,434)],ivory)

def whale(x,y):
    def tr(p):return turn(p,x,y,-3)
    path=bez((-109,-6),(-106,-55),(-4,-49),(25,-30))+bez((25,-30),(91,5),(100,-11),(127,-5))
    path+=bez((127,-5),(145,-31),(161,-26),(173,-21))+[(150,2),(170,26),(141,17),(125,5)]
    path+=bez((125,5),(86,1),(29,38),(-64,34))+bez((-64,34),(-99,29),(-114,14),(-109,-6))
    for w,col in [(17,"#357883"),(10,"#6da4a0"),(5,"#b5cbac")]:
        line(tr(path+[path[0]]),col,w)
    polygon(tr(path),"#374659","#162f41",2)
    polygon(tr(bez((-44,-35),(-28,-65),(1,-66),(9,-41))+[(-8,-27)]),"#455565","#233345",1.25)
    polygon(tr(bez((-29,13),(-21,45),(8,56),(27,50))+[(6,29),(-10,14)]),"#293a4c","#172f45",1.6)
    for k in range(5):
        line(tr(bez((-104,-14+k*6),(-78,-56+k*12),(-20,-48+9*k),(69,-8+k))),"#6f7a7a",.8)
    for k in range(40):
        ring(tr([(rng.uniform(-65,-23),rng.uniform(-27,13))])[0],rng.uniform(.4,1.8),"#998e79")
    line(tr(bez((-102,12),(-83,33),(-55,24),(-42,14))),"#b5a477",1.5)
    ring(tr([(-66,11)])[0],3.1,"#e8c194","#172839",1)
    ring(tr([(-66,11)])[0],1.3,ink)
def boat(x,y,ang,s=1,large=False):
    def tr(points):return turn(points,x,y,ang,s)
    hull=[(-85,-18),(-68,-29),(-42,-33),(29,-33),(62,-26),(101,0),(62,26),(29,33),(-42,33),(-68,29),(-85,18)]
    polygon(off(tr(hull),3*s,5*s),"#224353")
    polygon(tr(hull),"#c2844f","#4b3131",2*s)
    polygon(turn(hull,x,y,ang,.85*s),"#955939","#ffda86",1.5*s)
    for j in range(-58,61,17):
        h=(18 if j>46 or j< -45 else 23)
        line(tr([(j,h),(j,-h)]),"#582e32",6*s)
        line(tr([(j,h),(j,-h)]),"#f2c37f",3*s)
    if large:
        line(tr([(-74,0),(112,0)]),"#e2af6a",3)
        line(tr([(-73,2),(6,-42),(96,0),(5,42),(-73,2)]),"#482d33",1.2)
        line(tr([(9,-46),(9,45)]),"#4c3738",4)
        polygon(tr([(8,-42),(30,-32),(41,-8),(43,7),(33,29),(9,41),(15,19),(17,0),(12,-23)]),paper,"#674140",1.5)
        polygon(tr([(18,-14),(37,1),(17,13)]),plum)
        polygon(tr([(-27,-27),(-12,-19),(-6,2),(-13,19),(-27,27),(-22,0)]),"#914d85",ink,.8)
        line(tr([(-27,-31),(-27,31)]),"#523641",2)
        ring(tr([(12,0)])[0],4,gold,ink,1)
        ring(tr([(68,9)])[0],4,ivory,plum)
        ring(tr([(68,9)])[0],1.9,plum)

whale(370,143)
board(260,188,344,205)
boat(253,208,27,.24)
boat(757,541,8,.27)
boat(706,335,-5,1.04,True)
boat(72,791,-25,.42)
# Грузовая лодка огибает стоящее у пристани судно со стороны моря.
freight=bez(pos[G],(540,249),(602,260),(746,267))+bez((746,267),(868,268),(870,359),pos[B])
sailroute(freight)
def lighter(x,y):
    def local(points):return turn(points,x,y,8)
    polygon(local([(-29,-11),(-21,-15),(25,-15),(30,-10),(30,10),(25,15),(-21,15),(-29,11)]),"#382d50",gold,2)
    for dx in [-17,1,18]:
        for dy in [-7,7]:
            polygon(local([(dx-6,dy-5),(dx+6,dy-5),(dx+6,dy+5),(dx-6,dy+5)]),"#cb9059",paper,1)
    for dx in [-19,19]:
        for dy in [-16,16]:ring(local([(dx,dy)])[0],3.4,"#eeb977","#4b3131")
line([(824,434),(834,414)],"#553433",3)
line([(824,434),(834,414)],paper,1)
lighter(851,400)
# Подход к отмели и общий фарватер.
sailroute(bez((392,284),(384,229),(323,246),pos[L]))
boat(369,243,-140,.235)
channel=bez((817,320),(892,304),(965,301),(1052,301))+bez((1052,301),(1115,300),(1194,306),(1238,285))
assert all(m.dist(a,b)>38 for a in channel for b in (mole[-1],outer[0]))
assert all(m.dist(a,b)<10 for a,b in zip(channel,channel[1:]))
sailroute(channel,True)
sailroute(bez((9,812),(40,799),(71,790),(118,761)),True)
def road(path):
    line(path,paper,8.4)
    line(path,wine,4.4)
def route(e):
    return [pos[e[0]],*walk[e],pos[e[1]]]
# Мощёная улица без канала и надземной дороги.
for e in walk:
    if e!=(O,V):road(route(e))
# Настоящий швартов.
line(route((O,V)),"#5a3c31",10)
line(route((O,V)),"#edcc92",7)
dash(route((O,V)),"#97623a",7,8,2)
ring((665,410),9,"#fce5b5","#492832",2.4)
ring((665,410),5,"#8d5b3e")
# Точка зрения привязана к экрану, направление указано пиком.
def cam(p,angle):
    ring(p,12,plum,paper,2)
    polygon(turn([(23,0),(8,-7),(10,0),(8,7)],*p,angle),plum,paper,1.5)
    ring(p,4.2,ivory)
for k,angle in [(K,-90),(A,-32),(G,-95),(R,-72),(B,-86),(P,-90),(O,-103),(V,-6),(L,-79)]:
    cam(pos[k],angle)

# Подписи.
tag(101,671,"Лестница",19)
tag(101,695,"под парусом",18)
tag(344,697,"Мастерская Крона",19)
tag(469,592,"Портовая улица",20)
line([(159,417),(221,417),(249,414)],plum,1.4)
tag(113,402,"Лавка дома",19)
tag(113,428,"Раковины",19)
line([(524,240),(498,240),(488,254)],ivory,1.5)
tag(571,227,"Склад дома Ладьи",19)
tag(256,249,"Мостки на отмели",18)
wt(160,124,"Левиафан",21)
wt(136,815,"С парома",17)
tag(679,507,"Старая пристань",19)
tag(803,222,"Корабль у причала",19)
tag(924,512,"Волнолом",19)
tag(925,536,"у двух башен",18)
wt(1171,254,"Выход в море",21)
wt(724,170,"Г а в а н ь",26)
sub(929,347,"Грузовая лодка")
sub(752,389,"Малый причал")
sub(727,408,"Швартов")
sub(757,570,"Ялик")
# Подсказка к чтению плана.
rect(544,630,1231,862,"#153f4e",r=10)
rect(550,636,1225,856,None,"#a4a685",1,7)
text(577,666,"ОТПЛЫТИЕ",15,"#efc788","bold",anchor="lm")
for x,t in [(621,"Улица"),(798,"Пристань"),(999,"Корабль"),(1160,"Море")]:
    text(x,701,t,23,paper,"b")
for x in [696,904,1095]:
    line([(x-15,701),(x+15,701)],gold,2.4)
    line([(x+7,694),(x+15,701),(x+7,708)],gold,2.4)
line([(577,729),(1199,729)],"#7b9389",1)
for y,n,t in [(758,"1","На пристань идём с улицы. От склада к волнолому ходит грузовая лодка."),
              (793,"2","По швартову находим борт. Нажимаем на корабль и попадаем на корму."),
              (828,"3","На корабле нажимаем на море. Слева синий огонь, справа фиолетовый.")]:
    ring((588,y),10,"#e8c38b")
    text(588,y-.5,n,14,ink,"bold")
    text(610,y,t,16,paper,"s",anchor="lm")
# Картуш и легенда.
rect(0,0,W,78,paper)
line([(0,77),(1280,77)],"#af8246",3)
text(32,23,"Э Л Л И П С    /    Ф И О Л Е Т О В Ы Й   Д И С К",12,wine,"bold",anchor="lm")
text(30,53,"План гавани",33,ink,"b",anchor="lm")
cam((437,38),-32)
text(468,38,"Направление взгляда",17,ink,"sb",anchor="lm")
road([(695,38),(741,38)])
text(755,38,"Пешком",17,ink,"sb",anchor="lm")
sailroute([(863,38),(909,38)])
text(924,38,"По воде",17,ink,"sb",anchor="lm")
line([(1033,38),(1076,38)],"#875736",7)
dash([(1033,38),(1076,38)],"#e5b573",5,8,5)
text(1092,38,"Швартов",17,ink,"sb",anchor="lm")
rect(0,885,W,H,paper)
line([(0,885),(1280,885)],gold,1.3)
text(26,902,"r26    /    ВИД СВЕРХУ",13,wine,"bold",anchor="lm")
text(1254,902,"Основные маршруты. Масштаб условный.",15,ink,"s",anchor="rm")
im.save(out/"harbour.png")
preview=im.resize((W,H),Image.Resampling.LANCZOS)
p=out/"harbour.jpg"
for quality in range(94,59,-2):
    preview.save(p,quality=quality,subsampling=0,optimize=True)
    if p.stat().st_size<=196*1024:break
with Image.open(p) as pic:
    assert pic.format=="JPEG" and max(pic.size)<=1600 and p.stat().st_size<=200*1024
    print("JPEG OK",p,pic.size,p.stat().st_size,"q",quality)
