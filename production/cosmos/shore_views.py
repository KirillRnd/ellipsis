"""Plot shore sight lines. Run from the project root with Python and Matplotlib."""
import json
from math import cos, sin, radians
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Wedge, Circle, Polygon

ROOT = Path(__file__).resolve().parents[2]
CAMERAS = json.loads((ROOT / "godot/chapter/horizons.json").read_text(encoding="utf-8"))
# Planimetric sketches, local to each disc. The vertical axis is the panorama seam's opposite.
LILAC = {
    "beacon": (125, 92, "Плавучий маяк"), "camp": (332, 121, "Белый флаг"),
    "entry": (370, 210, "Щиты · 03"), "gates": (405, 332, "Дозор"),
    "parade": (228, 408, "Выезд"), "market": (666, 381, "Мост над рынком"),
    "town": (448, 502, "Площадь"), "races": (119, 581, "Ипподром"),
    "garden": (320, 632, "Сад"), "court": (524, 660, "Дворец"),
    "iout": (877, 565, "Сигнальная башня"),
}
BLUE = {
    "hub": (93, 159, "Тиу · 07"), "war": (160, 300, "Два дома · 05"),
    "district": (364, 148, "Мастерские"), "river": (304, 313, "Мельница · 04"),
    "quay": (467, 350, "Набережная"), "harbor": (380, 493, "Гавань"),
    "roads": (422, 614, "Корабль"), "wharf": (553, 542, "Старый док"),
    "strait": (593, 678, "Пролив"), "red": (150, 490, "Обоз"),
    "pilots": (661, 432, "Лоцманы"), "line": (820, 470, "Камень"),
    "road": (703, 122, "Спуск"), "start": (895, 296, "Трибуны"),
    "cat": (586, 240, "Собор · 06"), "d08_entry": (855, 587, "Пост · 08"),
    "d09_entry": (1043, 505, "Зал · 09"), "turn": (1061, 638, "Дорога"),
    "return": (1168, 705, "Скамья"),
}
PATHS = {
    "lilac": ["beacon camp entry gates market town parade gates", "races town garden court town iout"],
    "azure": ["hub district war hub", "district river red quay district road start line pilots quay river",
              "quay harbor roads", "harbor wharf strait", "wharf quay", "district cat",
              "line d08_entry", "line d09_entry turn return", "start d09_entry"],
}
# Repeated sight lines in separate compositions, including landmarks outside the walkable paths.
LANDMARKS = {
    "lilac": [("Щиты и ворота", "camp", "gates"), ("Золотой купол", "gates", "court"),
              ("Мост", "parade", "market"), ("Вход во дворец", "town", "court")],
    "azure": [("Белый парус", "district", "harbor"), ("Подъёмник", "quay", "wharf"),
              ("Каменная арка", "road", "line"), ("Башня и паруса", "turn", "return")],
}

def draw(disc, target):
    violet = disc == "lilac"
    ink = "#332744" if violet else "#123459"
    accent = "#8051b9" if violet else "#05749b"
    sea = "#cae7e8"
    width = 1030 if violet else 1280
    base = LILAC if violet else BLUE
    view = CAMERAS[disc]
    fig, ax = plt.subplots(figsize=(width/84, 10), facecolor="#f9f4e8")
    fig.subplots_adjust(0, 0, 1, 1)
    ax.set(xlim=(0,width), ylim=(-20,820))
    ax.set_aspect("equal")
    ax.axis("off")
    def label(x,y,text,size=10,**style):
        ax.text(x,y,text,fontsize=size,va="center",color=ink,**style)
    if violet:
        coast = [(0,380),(107,297),(85,169),(221,164),(261,97),(454,56),(595,116),
                 (786,276),(920,396),(902,570),(1030,620),(1030,-20),(0,-20)]
    else:
        coast = [(0,540),(90,569),(227,519),(349,479),(398,494),(512,423),
                 (555,543),(676,418),(778,438),(890,261),(1031,376),(1088,490),
                 (814,566),(786,736),(0,736)]
    ax.add_patch(Polygon(coast,facecolor=sea,edgecolor="#87bcc2",lw=1))
    for path in PATHS[disc]:
        pts=[base[p] for p in path.split()]
        ax.plot([p[0] for p in pts],[p[1] for p in pts],color=ink,alpha=.52,lw=2.1,zorder=2)
    for title, a,b in LANDMARKS[disc]:
        x,y,_=base[a]
        u,v,_=base[b]
        ax.plot([x,u],[y,v],lw=1.3,ls=(0,(2,2)),color="#bd6332",zorder=4)
    for scene, (x,y,name) in base.items():
        if scene in view:
            yaw = view[scene]["pose"][0]
            # Projection matches OrbitProjection.gd, focal length 1, horizontal angle 90°.
            ax.add_patch(Wedge((x,y),73,45-yaw,135-yaw,facecolor=accent,alpha=.15,zorder=3))
            a=radians(yaw)
            ax.annotate("", (x+72*sin(a), y+72*cos(a)), (x,y),
                        arrowprops=dict(arrowstyle="-|>", color=accent, lw=1.65),zorder=4)
        ax.add_patch(Circle((x,y), 8,edgecolor=ink,facecolor="white",lw=2,zorder=5))
        label(x,y-23,name,10.5,ha="center",weight="bold",zorder=6,
              bbox=dict(boxstyle="round,pad=.2",fc="#f9f4e8",ec="none",alpha=.92))
    title = "Лиловый   /   Город у двух берегов" if violet else "Синий   /   От мастерских к проливу"
    label(45,778,title,20,weight="bold")
    label(width-42,779,"ВИДЫ С ПОВЕРХНОСТИ",10,ha="right",weight="bold")
    label(40,38,"Веер  ·  направление камеры        Линия  ·  связь мест        Пунктир  ·  ориентир в глубине",10.5,weight="bold")
    label(40,10,"Углы из игры. Расстояния условные. Показаны основные переходы без учёта состояния сюжета.",9.5)
    fig.savefig(target,dpi=135,format="jpg",pil_kwargs={"quality":93})
    plt.close(fig)

if __name__ == "__main__":
    output = ROOT / "build" / "chapter26"
    output.mkdir(parents=True,exist_ok=True)
    for key in ("lilac","azure"):
        draw(key, output/(key+"-coast.jpg"))
