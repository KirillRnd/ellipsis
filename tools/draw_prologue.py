"""План пролога «Эллипса». Из корня проекта: python tools/draw_prologue.py

Чтобы заново отрисовать обе карты и встроить их в граф пролога,
выполните python tools/draw_prologue.py --update-html.

Требуется Pillow. Все координаты условные, в плоскости настилов. Изображены
соседние площадки в момент передачи паруса. Ветер и течение не задают осей мира.
"""

import argparse
import base64
from functools import lru_cache
import math
from pathlib import Path
import random
import re
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFont

W, H, S = 1280, 970, 3
PAPER, CREAM, INK = "#f8ecd1", "#fff4d7", "#183341"
SEA, DEEP, AIR = "#295760", "#183d4b", "#4a7675"
GOLD, SAIL, WALK = "#f4bd64", "#f4cf88", "#99375c"
WOOD, DARK, PURPLE = "#af7843", "#583933", "#592e6c"
rng = random.Random(710)
im = Image.new("RGB", (W*S, H*S), PAPER)
p = ImageDraw.Draw(im)


def pt(x, y):
    return (round(x*S), round(y*S))


def line(path, c=INK, w=1):
    p.line([pt(*a) for a in path], c, max(1, round(w*S)), joint="curve")


def poly(path, c, edge=None, w=1):
    p.polygon([pt(*a) for a in path], c)
    if edge:
        line([*path, path[0]], edge, w)


def box(x, y, a, b, c, edge=None, w=1, r=0):
    p.rounded_rectangle((pt(x, y), pt(a, b)), r*S, c, edge, round(w*S))


def disc(x, y, r, c, edge=None, w=1):
    p.ellipse((pt(x-r, y-r), pt(x+r, y+r)), c, edge, round(w*S))


@lru_cache(None)
def face(n, kind):
    win, linux = {
        "t": ("georgiab", "DejaVuSerif-Bold"), "i": ("georgiai", "DejaVuSerif"),
        "r": ("segoeui", "DejaVuSans"), "b": ("seguisb", "DejaVuSans-Bold"),
    }[kind]
    for filename in (Path("C:/Windows/Fonts", win+".ttf"),
                     Path("/usr/share/fonts/truetype/dejavu", linux+".ttf"), linux+".ttf"):
        try:
            return ImageFont.truetype(str(filename), int(n*S))
        except OSError:
            pass
    raise FileNotFoundError("Нужен шрифт Segoe UI, Georgia или DejaVu")


def text(x, y, value, n=18, color=INK, kind="b", halo=None, anchor="mm"):
    p.text(pt(x, y), value, font=face(n, kind), fill=color, anchor=anchor,
           stroke_fill=halo, stroke_width=round(2.6*S) if halo else 0)


def label(x, y, value, n=18, color=CREAM, anchor="mm"):
    text(x, y, value, n, color, "b", DEEP, anchor)


def tag(x, y, value, n=18):
    text(x, y, value, n, INK, "b", PAPER)


def title(x, y, key, name):
    f = face(23, 't')
    length = f.getlength(name)/S+20
    box(x, y, x+72+length, y+36, PAPER, INK, 1.4, 4)
    box(x+1, y+1, x+70, y+35, INK, r=2)
    text(x+35, y+16, key, 19, GOLD)
    text(x+80, y+17, name, 23, INK, "t", anchor="lm")


def turn(x, y, a, points):
    si, co = math.sin(math.radians(a)), math.cos(math.radians(a))
    return [(x+u*co-v*si, y+u*si+v*co) for u,v in points]


def move(path, dx, dy):
    return [(x+dx,y+dy) for x,y in path]


def arrow(x, y, a, ink, edge=DEEP, size=12):
    poly(turn(x, y, a, [(size,0), (-size,-.55*size), (-.52*size,0), (-size,.55*size)]), ink, edge, 1)


def bez(a,b,c,d,n=100):
    return [tuple((1-t)**3*a[k]+3*(1-t)**2*t*b[k]+3*t*t*(1-t)*c[k]+t**3*d[k]
                  for k in (0,1)) for t in [i/n for i in range(n+1)]]


def mark_path(points, color, w=3):
    line(points, DEEP, w+3)
    for i in range(0, len(points), 8):
        line(points[i:i+6], color, w)
    (x,y), (u,v) = points[-1],points[-3]
    arrow(x,y,math.degrees(math.atan2(y-v,x-u)),color,size=14)


def camera(x, y, a):
    poly(turn(x,y,a,[(0,0),(28,-10),(28,10)]), WALK, CREAM, 2)
    disc(x,y,12,WALK,CREAM,2)
    disc(x,y,4,CREAM)


def road(points):
    line(points, PAPER,9)
    line(points, WALK,4.5)


def bridge(a, b, w):
    theta = math.degrees(math.atan2(b[1]-a[1],b[0]-a[0]))
    length = math.dist(a,b)
    def uv(*path):
        return turn(*a,theta,path)
    poly(uv((0,-w),(length,-w),(length,w),(0,w)),DARK)
    n = round(length/11)
    for i in range(n):
        x = length*i/n
        v = length*(i+1)/n
        h = w+rng.uniform(-1.2,1.8)
        poly(uv((x,-h),(v,-h),(v,h),(x,h)),rng.choice(["#e7bf86", "#c89256","#d9a96d"]),DARK,.9)
    for h in (w-3,3-w):
        line(uv((-4,h),(length+4,h)),DARK,4)
        line(uv((-4,h),(length+4,h)),SAIL,1.2)
        for i in range(0,n+1,3):
            disc(*uv((length*i/n,h))[0],4,WOOD,DARK,1.6)


def reef(x, y, w, h, large=True):
    # Гранёные сколы по кромке белёсого коралла, обломки висят над бездной.
    m = 56 if large else 17
    path=[]
    for i in range(m):
        a=i*2*math.pi/m
        r=rng.uniform(.88,1.07)
        path.append((x+w*math.cos(a)*r,y+h*math.sin(a)*r))
    poly(move(path,10,17), DEEP)
    poly(move(path,3,9), "#9b7854", DEEP, 2)
    poly(path,"#d4b783",CREAM,2.5)
    for q,k in zip(path,[*path[1:],path[0]]):
        a = ((q[0]+k[0]+x)*.333,(q[1]+k[1]+y)*.333)
        poly([q,k,a], rng.choice(["#dab87f","#ffebbc","#f7d499","#f3ddac"]))
    poly([(x+.79*(a-x),y+.79*(b-y)) for a,b in path],PAPER)
    if not large:
        return
    for _ in range(46):
        t=rng.uniform(0,math.tau)
        u,v = x+math.cos(t)*w*.88, y+math.sin(t)*h*.88
        for _ in range(4):
            disc(u+rng.uniform(-8,8),v+rng.uniform(-8,8),
                 rng.uniform(1,4),CREAM,"#bf9565",.7)


def timber(x,y,r):
    disc(x,y,r,DARK)
    disc(x,y,r*.78,WOOD)
    disc(x,y,r*.49,"#efc381",DARK,.9)


def crate(x, y, size=25):
    box(x+3,y+4,x+size+3,y+size+4,DARK)
    box(x,y,x+size,y+size,WOOD,DARK,1.8)
    for a in range(5,size,5):
        line([(x+a,y),(x+a,y+size)],DARK,.7)
    line([(x+3,y+3),(x+size-3,y+size-3)],SAIL,3)
    line([(x+size-3,y+3),(x+3,y+size-3)],SAIL,3)


def deck(x,y,w,h):
    box(x+6,y+9,x+w+6,y+h+9,DARK)
    box(x,y,x+w,y+h,WOOD,DARK,2)
    for i in range(y+2,y+h-4,12):
        j=x+1
        while j<x+w-2:
            k=min(x+w-1,j+rng.randrange(56,121))
            row = rng.choice(["#d5aa76","#d6b684","#ebcd99","#e5bf8c"])
            box(j,i,k,min(i+12,y+h),row,"#997349",.75)
            disc(j+3,i+5,1,"#977248")
            j=k


def ring(x,y,code):
    for k in range(code):
        u=x+18*k-9*(code-1)
        disc(u,y,10,PURPLE,CREAM,2)
        disc(u,y,5,"#c987dc","#57245e")
        disc(u-1,y-1,2,"#fce5ff")


def stonewall(x,y,num,angle,unit=17):
    for i in range(num):
        t=unit*i
        path=turn(x,y,angle,[(t,0),(t+unit,0),(t+unit,11),(t,11)])
        poly(move(path,1,4),"#967353",DARK,.7)
        poly(path, rng.choice([CREAM,"#eacf9b","#efddb1"]), "#805739",1)


def backdrop():
    box(0,68,W,884,SEA)
    for _ in range(830):
        x,y=rng.randrange(W),rng.randrange(74,870)
        l=rng.randrange(4,27)
        line([(x,y),(x+l*.4,y-2),(x+l*.75,y-1),(x+l,y+1)],rng.choice((AIR,"#386970","#38686a")), .9)
    for x,y,w,h in [(54,216,27,16),(100,272,8,6),(50,393,42,30),(498,102,19,12),
                    (519,172,29,22),(1231,342,80,46),(1180,423,22,19),(1103,467,13,8),
                    (1252,547,42,27),(1030,120,21,15),(309,790,21,14),(459,848,9,7),
                    (553,665,14,9),(286,516,17,11),(220,375,19,11),(692,226,13,9),
                    (786,102,39,21),(423,307,9,6)]:
        reef(x,y,w,h,False)
    # Дрейфующая улица за местом якорной стоянки.
    reef(947,228,148,66)
    stonewall(851,202,9,-8)
    stonewall(851,207,3,73)
    stonewall(1003,178,3,72)
    stonewall(933,250,6,-7)
    for x in range(878,1010,32):
        for y in [215,237]:
            disc(x,y-(x-878)*.11,7,CREAM,DARK,1.2)
    stonewall(1192,320,4,24)
    stonewall(1192,320,2,115)
    label(953,330,"Обломок чужой улицы",18)
    for x,y in [(768,170),(1108,209),(1119,302),(555,220),(136,409)]:
        line([(x-21,y+3),(x+22,y-4)],"#7ba39b",1.1)
        arrow(x+20,y-4,-11,"#89a699",SEA,7)


def house():
    reef(273,194,159,107)
    deck(159,132,227,118)
    # Убрать крышу со стороны взгляда в мастерскую.
    stonewall(158,125,13,0)
    stonewall(156,127,7,90)
    stonewall(394,127,7,90)
    stonewall(159,245,9,0)
    stonewall(366,245,2,0)
    box(174,144,207,235,DARK,INK,2)
    for i in range(4):
        disc(191,157+21*i,8,CREAM,"#bd925a",1)
        disc(191,157+21*i,4,AIR)
    for i in [218,238]:
        crate(i,216,19)
    # Большой стол с развёрнутой Картой.
    box(307,151,371,206,DARK,INK,1)
    box(303,147,367,201,"#bc8554",DARK,2)
    poly([(314,161),(352,156),(357,187),(321,194)],PAPER,INK)
    p.ellipse((pt(323,164),pt(348,184)),outline=INK,width=S)
    for i in (313,358):
        disc(i,154,4,GOLD,DARK)
    camera(265,169,47)
    title(132,82,"П–01","Дом Астарима")
    line([(347,180),(429,180),(453,148),(490,148)],DEEP,4)
    line([(347,180),(429,180),(453,148),(490,148)],CREAM,1.5)
    disc(347,180,4,INK,PAPER)
    label(443,133,"КП–01 · Стол")
    label(508,242,"Мостки")
    line([(406,281),(460,251)],PAPER,1.6)


def camp():
    reef(557,479,263,176)
    deck(350,365,403,220)
    bridge((338,249),(487,374),21)
    # Настил тренировочных боёв.
    box(443,404,689,554,"#886340","#714625",2,3)
    box(448,409,684,549,"#eacf9c",DARK,1,2)
    for y in range(421,549,15):
        line([(448,y),(684,y)],"#cba26a",.7)
    for x in (459,566,674):
        timber(x,415,5)
        timber(x,545,5)
    for x in (509,623):
        disc(x,480,41,None,"#c59c65",1)
    p.ellipse((pt(494,424),pt(638,536)),outline="#c79c6b",width=4)
    # Бинет на стойке перед первым занятием.
    for x in (467,667):
        line([(x,411),(x,565)],DARK,2)
        timber(x,411,6)
        timber(x,564,6)
    poly([(467,412),(496,418),(498,545),(467,565)],"#a15a79",DARK,1)
    for dx in range(8,31,8):
        line([(467+dx,418),(467+dx,545)],"#e9b9b1",1)
    ring(467,564,1)
    # Навес с ящиком клиньев.
    box(360,348,446,461,"#81634c",DARK,1)
    poly([(347,343),(449,342),(441,427),(357,438)],"#bc9d77",DARK,2)
    poly([(347,343),(400,357),(397,422),(357,438)],PAPER,DARK,1)
    poly([(400,357),(449,342),(441,427),(397,422)],"#d1b284",DARK,1)
    for i in (1,2,3):
        line([(351+i*2,348+21*i),(398,358+16*i),(447-2*i,347+20*i)],"#ad8555",1.1)
    for x in (357,432):
        timber(x,438,5)
    crate(367,445,27)
    crate(399,448,22)
    # Двойная арка лежит наружной стороной к проходу.
    for x in (469,550):
        stonewall(x,331,4,90,13)
        p.arc((pt(x-9,320),pt(x+66,381)),183,355,fill=DARK,width=14*S)
        p.arc((pt(x-9,320),pt(x+66,381)),183,355,fill=CREAM,width=11*S)
        for deg in range(192,355,15):
            t=math.radians(deg)
            line([(x+28+r*math.cos(t),350+(r-7)*math.sin(t)) for r in (32,43)],"#a27a43",1)
    stonewall(631,331,4,90,13)
    for x in range(461,598,10):
        line([(x,344),(x+24,382)],"#765038",1.1)
        line([(x,382),(x+24,344)],"#765038",1.1)
    for y in (343,382):
        line([(459,y),(620,y)],DARK,1.7)
    label(548,291,"Двойная арка и сети")
    # Дальние перила за помостом, от сетей до стороны грузовой стрелы.
    for x in (643,691):
        line([(x,357),(x+24,363),(x+48,357)],DARK,3)
        line([(x,357),(x+24,363),(x+48,357)],SAIL,1)
    for x in (643,691,739):
        timber(x,357,5)
    title(59,459,"П–02","Лагерь")
    line([(229,477),(285,477),(353,491)],CREAM,2)
    line([(246,359),(291,359),(357,380)],CREAM,2)
    label(247,338,"Навес")
    tag(587,449,"А–01 / 02 / 03",22)
    tag(587,477,"Общий настил",17)
    # Р–02 у сетей после первого занятия. Р–03 остаётся на дальних перилах
    # до возвращения с Ковырялкой в лагерь. География помоста общая.
    for x, y, code in ((560, 368, 'Р–02'), (671, 377, 'Р–03')):
        poly([(x-8,y),(x,y-8),(x+8,y),(x,y+8)], PURPLE, CREAM, 2)
        tag(x+33,y,code,15)
    # В А–03 подбор прилетевшей с обломками Ковырялки завершает занятие.
    line([(514,517),(533,497),(538,497),(538,503)], DARK, 6)
    line([(514,517),(533,497),(537,497)], CREAM, 2)
    tag(599,507,"Ковырялка",16)
    label(388,623,"Бинет · Ф")
    line([(435,611),(468,580)],DARK,3)
    line([(435,611),(468,580)],CREAM,1.5)


def hull():
    # Нос слева, корма справа. Координаты в системе корабля.
    def at(*coords):
        return turn(901,725,-10,coords)
    def edge(x):
        return 99*(1-(max(0,(-45-x)/278))**2.48)-22*(max(0,x-116)/178)**2
    outline=[(x, edge(x)) for x in range(-322,288,6)]
    def border(k):
        return at(*[(x*k,y*k) for x,y in outline],*[(x*k,-y*k) for x,y in reversed(outline)])
    poly(move(border(1),8,17),DEEP)
    poly(border(1),DARK, INK,3)
    poly(border(.986),PURPLE,SAIL,2)
    poly(border(.941),"#d0a375",DARK,4)
    for x in range(-271,262,17):
        v=edge(x/.94)*.92
        if v>0:
            line(at((x,-v),(x,v)),"#946448",1)
    for dy in (-64,-24,15,47):
        line(at((-172,dy),(209,dy)),"#99815d",1)
    for x in range(-245,273,29):
        v=edge(x)*.967
        for side in (-1,1):
            timber(*at((x,side*v))[0],4)
    for a in (-1,1):
        poly(at((152,49*a),(269,42*a),(270,65*a),(156,76*a)),WOOD,DARK,1.4)
        line(at((154,60*a),(266,54*a)),SAIL,2.5)
    # Фальшборт, витки каната, основание мачты, лебёдка.
    line(at((-357,0),(-184,0)),DARK,9)
    line(at((-357,0),(-184,0)),GOLD,2)
    p.ellipse((pt(848,670),pt(956,781)),outline="#a4724c", width=5)
    for r in (42,37):
        disc(901,725,r,None,"#b48457",1.5)
    for x,y in [(-112,-8),(-112,24),(100,40)]:
        for r in (12,9,6):
            disc(*at((x,y))[0],r,None,"#79492a",1.3)
    for dx in (-80,-74):
        line(at((dx,-76),(dx,76)),DARK,3)
    timber(*at((-77,0))[0],13)
    for i in range(3):
        crate(*at((106+i*26,-63))[0],22)
    ring(*at((-75,57))[0],2)
    # Приёмник перед барабаном, ручной привод слева от него.
    for r in range(13,5,-3):
        disc(*at((-110,54))[0],r,DARK if r==13 else WOOD,GOLD,1)
    line(at((-111,54),(-123,43),(-135,43)),DARK,5)
    line(at((-111,54),(-123,43),(-135,43)),CREAM,2)
    poly(at((-111,77),(-105,65),(-93,77)),INK,CREAM,1)
    ring(*at((-208,0))[0],2)
    # Штурвал.
    for a in range(0,360,45):
        line(at((181,0), (181+27*math.cos(math.radians(a)),27*math.sin(math.radians(a)))),DARK,3)
    disc(*at((181,0))[0],19,None,DARK,4.5)
    timber(*at((181,0))[0],7)
    ring(*at((224,0))[0],1)
    for a,b in [((515,604),(686,729)),((752,511),(1027,619))]:
        line([a,b],DARK,6)
        line([a,b],SAIL,2.6)
        timber(*a,7)
        timber(*b,7)
    camera(991,736,-142)
    tag(916,712,"А–04",21)
    tag(915,738,"Палуба")
    label(632,863,"Нос · Пуск Ф/Ф")
    label(1114,800,"Корма · Ф у штурвала")
    for path in [[(697,776),(670,835),(670,858)],
                 [(1126,704),(1158,754),(1158,783)],
                 [(837,811),(857,841),(874,847)]]:
        line(path,DARK,4)
        line(path,CREAM,1.8)
    label(974,854,"Лебёдка · Ф/Ф")
    title(1025,520,"П–03","Корабль")


def crane():
    # Вылет стрелы одинаков в исходной и конечной точках.
    x,y = 744,535
    r=151
    def tip(deg):
        return turn(x,y,deg,[(r,0)])[0]
    for deg in (181,53):
        points=turn(x,y,deg,[(0,12),(r,5),(r,-5),(0,-12)])
        poly(points,WOOD,DARK,2)
        for j in range(6):
            line(turn(x,y,deg,[(j*24,-8+j),(j*24+12,8-j),(j*24+24,-7+j)]),DARK,1.2)
        line(turn(x,y,deg,[(0,0),(r,0)]),SAIL,2)
        disc(*tip(deg),8,SAIL,DARK,2)
    timber(x,y,25)
    ring(x,y,2)
    for start in (181,53):
        u,v=tip(start)
        poly([(u-31,v-6),(u+32,v-6),(u+27,v+17),(u-25,v+17)],
             "#a74c70" if start==181 else "#d79eb2",DARK,1.8)
        for a in range(-20,27,10):
            line([(u+a,v-7),(u+a+1,v+17)],CREAM,1.5)
    mark_path([tip(k) for k in range(168,62,-1)], GOLD,4)
    label(894,448,"П–02 · Грузовая стрела")
    label(888,474,"Поворот от Ф/Ф",17)
    label(894,604,"Перенос бинета",17,GOLD)
    line([(765,516),(798,465)],CREAM,1.5)
    label(520,703,"Сходни")
    line([(577,698),(653,622)],CREAM,1.6)


def compose():
    backdrop()
    house()
    camp()
    hull()
    bridge((606,578),(792,707),21)
    road([(301,210),(338,249),(487,374),(502,393),(724,393),(724,477),
          (703,509),(703,572),(600,575),
          (606,578),(792,707),(802,737)])
    camera(549,577,-113)
    crane()
    mark_path(bez((544,787),(259,929),(34,707),(129,548)),CREAM,4)
    label(244,694,"Курс вылета",21)
    label(243,722,"в Поток",19)
    for i in (5,9,60,63,890,894,961,965):
        line([(9,i),(W-9,i)],"#b39762",1)
    text(32,32,"Море обломков",32,INK,"t",anchor="lm")
    text(W-32,34,"Пролог   /   Стоянка перед вылетом",22,INK,"i",anchor="rm")
    road([(34,927),(86,927)])
    text(101,925,"Переход",20,anchor="lm")
    camera(263,927,-26)
    text(307,925,"Направление взгляда",20,anchor="lm")
    ring(601,927,2)
    text(634,925,"Приёмники",20,anchor="lm")
    mark_path(bez((821,927),(843,927),(865,927),(887,927),23),GOLD,4)
    text(911,925,"Парус",20,anchor="lm")
    mark_path(bez((1037,927),(1057,927),(1077,927),(1097,927),23),CREAM,4)
    text(1123,925,"Корабль",20,anchor="lm")


def update_maps(out):
    tools = Path(__file__).resolve().parent
    subprocess.run(
        [sys.executable, str(tools / "draw_prologue_landing.py"), "--out", str(out)],
        check=True,
    )
    html = tools.parent / "docs" / "prologue_geography.html"
    source = html.read_bytes()
    for name in ("prologue", "landing"):
        key = f'"{name}": "data:image/jpeg;base64,'.encode("ascii")
        jpeg = (out / f"{name}.jpg").read_bytes()
        source, count = re.subn(
            re.escape(key) + rb'[A-Za-z0-9+/=]+"', key + base64.b64encode(jpeg) + b'"', source
        )
        if count != 1:
            raise ValueError(f"Ожидалась одна карта {name}, найдено {count}")
    if source != html.read_bytes():
        html.write_bytes(source)
    print(html)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path("build/prologue-map"))
    parser.add_argument("--update-html", action="store_true", help="Обновить обе карты в HTML")
    args = parser.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    compose()
    img = im.resize((W,H), Image.Resampling.LANCZOS)
    path = out / "prologue.jpg"
    for quality in range(93,56,-2):
        img.save(path, quality=quality, optimize=True)
        if path.stat().st_size <= 200*1024:
            break
    else:
        raise RuntimeError("Размер JPEG превышает 200 КиБ")
    print(path, img.size, path.stat().st_size)
    if args.update_html:
        update_maps(out)


if __name__ == "__main__":
    main()
