"""Assemble the offline review album and validate links between the chapter sheets."""
from collections import Counter
import json
from hashlib import sha256
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[2]
def read(file):
    return json.loads((HERE/file).read_text(encoding="utf-8-sig"))
def write(file, data):
    (HERE/file).write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")

graph = (PROJECT/"docs/chapter_one_density/chains.html").read_text(encoding="utf-8")
data = json.loads(graph.split("const data = ")[1].split(";\n")[0])
order="""bank ferry shore vh zoom-01 secret lev stores zoom-02 treasure zoom-03 port song sea vout
camp gates siege zoom-04 town court zoom-05 iout
hub zoom-06 district river sluice zoom-07 war traces zoom-08 cat vault zoom-09 varn zoom-10 road line battle race after recogn fight return exit""".split()
assert set(order)==set(data["screens"])
rooms = {r:data["screens"][r] for r in order}
layers = read("layers.json")
dialogue = read("dialogue/west.json") + read("dialogue/blue.json")
fields = {row["id"]:row for row in read("arena/manifest.json")["scenes"]}
anchors = {a["id"]:a["anchors"] for a in read("concepts/prompts_zoom.json")["assets"]}
anchors.update({
 "zoom-02":[["Коромысло для тюков",.4,.31]],
 "zoom-05":[["Матрица распоряжения",.90,.48]],
 "zoom-06":[["Тиски Тиу",.11,.61],["Контрольное гнездо",.84,.49],["Отпечатки на стойке",.49,.62]]
})
pickups = [{**x, "png":"pickups/"+x["png"],"jpg":"pickups/"+x["jpg"]} for x in read("pickups/manifest.json")]
all_items = pickups + layers["gear"]
required = {(r,i["name"]) for r,room in rooms.items() for i in room["items"] if i["group"]=="2.2"}
supplied = {(i["room"],i["name"]) for i in all_items}
assert len(required)==44 and supplied==required|{("ferry","Журнал")},(supplied-required,required-supplied)
# Use the later dedicated scene document for the ferry, preserving the earlier graph in place.
rooms["ferry"]["items"]=[
 {"name":"Рахн","type":"Разговор","action":"После знакомства Рахн отдаёт Журнал. Об обходе гавани можно заговорить трижды."},
 {"name":"Приёмный блок","type":"Две волны","action":"Зажечь второе окно двумя Фиолетовыми. Ритм волн общий."},
 {"name":"Тормоз","type":"Ковырялка","action":"Приподнять собачку. Рахн поставит упор."},
 {"name":"Журнал","type":"Личный документ","action":"Первая запись хранит поручение Астарима и наблюдение о пароме."}]
rooms["ferry"]["notes"]=[]
rooms["ferry"]["name"]="Переправа"
rooms["shore"]["items"][0]["action"]="По глубине борозды видно, сколько раз здесь натягивали канат."
story = {r:{k:v for k,v in x.items() if k != "art"} for r,x in data["stories"].items()}
ferry = story['ferry']
ferry['before']="Паром у дальнего причала. На приёмном блоке горит одно окно. Рахн тщетно пытается сдвинуть ворот."
for path,action,effect in [
 ("gold","Зажечь второе окно двумя Фиолетовыми.","На дальнем берегу видны два огня. Паром снова ходит сам."),
 ("grey","Ковырялкой поднять собачку, дать Рахну поставить упор и перевезти паром вручную.","Тормоз держится на упоре. Тяговая петля осталась на ближнем берегу."),
 ("other","Трижды заговорить с Рахном об обходе и уйти вместе.","Оба пришли пешком. На дальнем берегу их ждёт тот же пустой паром.")]:
    ferry["choices"][path].update(action=action,effect=effect,passage="")
choices = {}
for r,v in story.items():
    for path,c in v["choices"].items():
        choices[c["number"]] = {**c,"path":path,"start":r,"witness":v["witness"]}
assert len(choices)==27 and len(dialogue)==len({s["id"] for s in dialogue})
seen=[]
for s in dialogue:
    assert s["room"] in rooms
    for c in s["choices"]:
        assert not c["afterRoom"] or c["afterRoom"] in rooms
        if n:=c["number"]:
            desc=choices[n]
            assert s["room"]==desc["at"] or rooms[s["room"]]["parent"]==desc["at"],(s["id"],n)
            if n not in ("03","04"):
                assert c["afterRoom"]==desc["witness"],(n,c["afterRoom"])
            desc.update(sid=s["id"],room=s["room"])
            seen.append(n)
assert sorted(seen)==sorted(choices)
titles={"ferry-winch":"Ворот","lev-balance":"Весы","lev-chest":"Ларец","song-hawser":"Швартов",
 "camp-letter":"Письмо","court-scroll":"Свиток","court-box":"Футляр матриц","river-crate":"Ящик с полотном",
 "river-basket":"Корзина","war-bronze":"Бронзовая реликвия","war-relief":"Плита с рельефом",
 "cat-ribs":"Обломки ребра","line-map":"Карта рубежа"}
staged=read("staging/manifest.json") if (HERE/"staging/manifest.json").is_file() else []
for idx,(rid,room) in enumerate(rooms.items(),1):
    room.update(id=rid,index=idx,dialogues=[s for s in dialogue if s["room"]==rid],goods=[i for i in all_items if i["room"]==rid],
                sub=[k for k,v in rooms.items() if v["parent"]==rid],props=[{**v,"name":titles[k]} for k,v in layers["props"].items() if v["room"]==rid])
    if rid in story:
        p=layers["plates"][rid]
        room.update(kind="story",story=story[rid],jpg=p["before"],clean=p["jpg"],png=p["png"],plate=p)
    elif rid in fields:
        a=fields[rid]
        room.update(kind="arena",jpg="arena/"+rid+"/room.jpg",png="arena/"+rid+"/room.png",field=a["play_rect"])
    else:
        stem=rid+"-r2" if rid in {"vh","port","stores","town","iout","hub","district"} else rid
        room.update(kind="zoom" if room["parent"] else "place",jpg="concepts/"+stem+".jpg",png="concepts/"+stem+".png")
    if room["parent"]:
        room["anchors"]=anchors[rid]
        assert all(i[0] in [t["name"] for t in room["items"]] for i in room["anchors"]),rid
        if (HERE/("staging/"+rid+".jpg")).is_file():
            room.update(staged="staging/"+rid+".jpg",placed=[i for i in staged if i["room"]==rid])
    room["size"]=Image.open(HERE/room["png"]).size
    if room["kind"]=="arena": assert room["size"]==(1280,720)
    if room["kind"]=="story":
        assert room["props"] and (HERE/room["plate"]["master"]).is_file()
        # The wide view is independent of the original paired plates for sprite review.
        if rid=="cat":
            stem="concepts/cat-r4"
            with Image.open(HERE/(stem+".png")) as master, Image.open(HERE/(stem+".jpg")) as preview:
                assert abs(master.width/master.height-preview.width/preview.height)<.005
                room["navigation"]=dict(jpg=stem+".jpg",png=stem+".png",size=master.size)
    for i in room["items"]:
        if rid=="ferry":continue
        i["links"]=[r for r in i["links"] if r in rooms]
assert len(rooms)==46 and len(fields)==10 and len(anchors)==10
assert len(staged)==23 and len({(i["room"],i["name"]) for i in staged})==23
for i in staged:
    w,h = rooms[i["room"]]["size"]
    assert i["x"]>=0 and i["y"]>=0 and i["x"]+i["width"]<=w and i["y"]+i["height"]<=h
    assert (i["room"],i["name"]) in required
assert len(layers["props"])==13 and len(layers["plates"])==9
counts=dict(screens=len(rooms),scenes=len(dialogue),replies=sum(len(s["choices"]) for s in dialogue),
            lines=sum(len(s["lines"])+sum(len(c["lines"])+len(c["after"]) for c in s["choices"]) for s in dialogue),
            results=len(seen),staging=sum("staged" in v for v in rooms.values()))
for v in [*all_items,*layers["props"].values()]:
    with Image.open(HERE/v["png"]) as im:
        assert im.mode=="RGBA" and im.getchannel('A').getextrema()==(0,255)
    if "key" in v:
        with Image.open(HERE/v["key"]) as im:
            assert im.getpixel((0,0))[:3]==(0,255,0)
for pic in HERE.rglob('*.jpg'):
    with Image.open(pic) as im:
        assert im.format=="JPEG" and max(im.size)<=1600 and pic.stat().st_size<=204800, pic
payload=dict(rooms=rooms,choices=choices,counts=counts)
html=(HERE/"album.html.in").read_text(encoding="utf-8").replace("__CHAPTER_DATA__",json.dumps(payload,ensure_ascii=False,separators=(',',':')).replace("</","<\\/"))
(HERE/"index.html").write_bytes(html.encode())
write('manifest.json',dict(counts=counts,sha256=sha256(html.encode()).hexdigest(),rooms=[{k:v for k,v in room.items() if k in ["id","name","role","kind","disc","jpg","clean","png","size","navigation","staged","anchors","field","props","goods","parent","sub"]} for room in rooms.values()],outcomes=choices))
print(counts,sha256(html.encode()).hexdigest())
