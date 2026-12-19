"""Publish the accepted chapter into the Godot project. Copy original PNGs verbatim."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
from shutil import copyfile
from PIL import Image

BASE = Path(__file__).resolve().parents[1]
ATLAS = BASE / "production/chapter_one/scenes_r1"
OUT = BASE / "godot/chapter"


def read(name):
    return json.loads((ATLAS/name).read_text(encoding="utf-8-sig"))


def publish(original, relative, alpha=False):
    src = ATLAS / original
    dest = OUT / relative
    with Image.open(src) as im:
        assert im.format == "PNG", src
        if alpha:
            assert im.mode == "RGBA" and im.getchannel("A").getextrema()[0] == 0, src
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not dest.exists() or hashlib.sha256(dest.read_bytes()).digest() != hashlib.sha256(src.read_bytes()).digest():
        copyfile(src, dest)
    return "res://chapter/" + relative


def chapter_data():
    data = read("playdesk/action_map.json")
    rooms = data["rooms"]
    # Keep the inspection point on the exposed wood, clear of the chip's alpha.
    slot = next(p for p in rooms["zoom-08"]["items"] if p["id"] == "zoom-08.05")
    slot.update(target=[861,380], pin=[861,380])

    # The atlas has editing handles for two personal notes. In play these
    # are observations of the rope and the headland, not duplicate documents.
    points = {p["id"]: p for room in rooms.values() for p in room["items"]}

    def position(key, x, y, w, h):
        points[key].update(target=[x,y], pin=[x,y], hit=[x-w//2,y-h//2,w,h])

    def detail(key, name, look):
        point = points[key]
        for field in ("do","draft","need"):
            point.pop(field, None)
        point.update(name=name, group="2.1", label="Осмотр", look=look,
                     revisit=look, fail="Я только присмотрелся.")

    detail("ferry.04", "Трос на причальной тумбе",
           "Верхние витки сухие. С нижнего ещё капает вода.")
    position("ferry.04", 442, 566, 78, 70)
    detail("song.04", "Дальний мыс",
           "С причала два мыса почти сходятся. Между ними видна узкая полоска воды.")
    position("song.04", 848, 234, 84, 55)
    rooms["secret"]["name"] = "Бронзовая плита"
    rooms["vh"]["name"] = "Мастерская Крона"
    rooms["hub"]["name"] = "У стойки Тиу"
    points["secret.01"]["do"] = "Одна борозда отзывается тонким звоном. Вторая гудит ниже."
    points["secret.02"]["need"] = "Щель слишком узкая. Под пальцами чувствуется край крышки."
    points["port.03"]["do"] = "Услышал ответ с улицы. «Третью пену пропусти»."
    points["port.04"]["name"] = "Тележка разносчика"
    points["port.04"].pop("do", None)  # Address the driver to discuss the grain.
    points["lev.05"]["name"] = "Книга купца"
    points["war.01"]["do"] = "Один дом помнит нижний спуск, другой — место, где поднимали лодки."
    points["zoom-08.01"]["do"] = "На одной накладке оба знака. Птица рядом с цветком."
    points["stores.04"]["do"] = "У самой зарубки один мыс закрывает другой."
    points["song.01"]["do"] = "Старик запевает. «Мыс за мысом, глаз за глазом…»"
    points["district.04"]["do"] = "Темная черта осталась на одну риску выше поплавка."
    points["war.03"]["do"] = "У двух прорисей совпадает край. Клейма на разных сторонах одной доски."
    points["song.07"]["do"] = "Из лодки донеслось окончание строки."
    points["ferry.05"]["do"] = "На той стороне канат натянут. Здесь он провисает."
    points["zoom-01.03"]["do"] = "Отверстие в ползунке на одно деление левее отверстия в рейке."
    points["zoom-01.05"]["do"] = "В лиловом стекле отражаются две риски."
    # Place characters on their floor planes. Masking the table top cuts
    # their clickable silhouette at the same edge as the painted figure.
    position("vh.01",490,337,106,180)
    position("vh.02",356,342,95,177)
    position("vh.03",715,356,97,158)
    position("hub.01",85,376,88,209)
    position("hub.02",446,305,82,118)
    position("court.01",552,363,69,125)
    position("stores.05",652,378,62,132)
    position("port.03",706,377,64,143)
    position("port.04",381,521,151,102)
    position("gates.05",328,494,61,72)
    position("gates.02",837,430,62,47)
    position("court.05",445,494,86,44)
    position("song.03",640,282,216,94)
    # The desk skipped the voyage with crew or without the optional song.
    # Keep both painted exits at the pier. The sheltered one is for return trips.
    def route(source, target):
        return next(edge for edge in rooms[source]["routes"] if edge["to"] == target)

    for src,dst,why in (
        ("war","traces","Семьи с обеих сторон держат засов. Мимо них тут не пройти."),
        ("traces","war","Каменная дверь закрыта со стороны двора."),
        ("line","race","Маяки пока стоят тёмные. Стартовый флажок поднят."),
        ("fight","return","Дорогу перекрывает Рыцарь."),
        ("ferry","shore","До другого берега отсюда далеко."),
        ("gates","siege","В прорези мелькнуло лицо. Задвижка осталась на месте."),
        ("iout","hub","Городские ворота всё ещё заперты."),
        ("siege","town","Мосток стоит торчком. Цепь уходит на галерею."),
        ("court","iout","Караул ждёт распоряжения со двора."),
        ("battle","after","Нижняя дорога ещё занята."),
    ):
        route(src,dst)["why"] = why
    route("secret","iout").update(why="Бронзовая плита не поддаётся. За ней слышны шаги.",landmark="Верхний шов")
    route("iout","secret").update(why="Камень пока не сдвинулся.",landmark="Щель под плитой")
    route("port", "vout").update(to="sea", revisit="vout")
    route("song", "sea").update(gate="departure", why="Судно ещё у причала.")
    route("song", "vout").update(gate="passage", why="За молом лежит открытое море.",
                                 landmark="Знакомым путём к двум маякам")
    route("sea", "vout").update(why="Между нами и берегом ещё одна гряда.")
    route("vout", "port").update(gate="sea", why="Судно ещё в пути.")
    rooms["sea"]["notes"] = [["Морской путь", "Первый рейс проходит между грядами. Песня и ориентиры помогают в пути. Вернуться можно по уже пройденному пути."]]
    points["iout.02"].update(
        look="Под петлёй в стену врезана бронзовая плита. Сквозь пыль проступают две борозды.",
        do="Смахнул пыль. Одна борозда уходит к петле, вторая пересекает её у самой стены.")
    data["goals"]["11"]["condition"] = "Записаны запев, ответ с берега и последняя строка с лодки."
    data["goals"]["23"]["condition"] = "Пройден весь круг через маршрутные маяки."
    assert len(rooms) == 46 and sum(len(r["routes"]) for r in rooms.values()) == 90
    return data


def write(name, value):
    (OUT/(name+".json")).write_bytes((json.dumps(value, ensure_ascii=False, indent=2)+"\n").encode())


ARENA = ATLAS.parent / "stage_r4/arena"
PAINTED_FLOORS = {
    "siege": "siege_v2", "battle": "battle_v2", "traces": "traces",
    "vault": "vault", "varn": "varn", "fight": "fight",
}


def publish_arenas():
    for key in ("prologue_training", "prologue_astarim_ship"):
        publish(ARENA / f"{key}_v2.png", f"../assets/arena/{key}_bg.png")
    return {key: publish(ARENA / f"{source}.png", f"art/{key}.png")
            for key, source in PAINTED_FLOORS.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-only", action="store_true", help="Update data.json without republishing sprites.")
    parser.add_argument("--arenas-only", action="store_true", help="Publish just the eight revised arena floors.")
    args = parser.parse_args()
    if args.arenas_only:
        publish_arenas()
        return
    data = chapter_data()
    if args.data_only:
        write("data", data)
        return
    rooms = data["rooms"]
    art = dict(backgrounds={}, items={}, layers={}, actors={})
    floors = publish_arenas()
    for key, room in rooms.items():
        art["backgrounds"][key] = floors.get(key) or publish(room["png"], f"art/{key}.png")
    for item in read("pickups/manifest.json"):
        art["items"][item["name"]] = publish("pickups/"+item["png"], "goods/"+Path(item["png"]).name, True)
    for item in read("layers.json")["gear"]:
        art["items"][item["name"]] = publish(item["png"], "goods/"+Path(item["png"]).name, True)
    for shot in read("chroma_review/review.json")["scenes"]:
        key = shot["id"]
        # №41 has a wider, self-contained view. Its original overlay is a different scale.
        if key == "cat":
            continue
        art["layers"][key] = []
        for obj in shot["layers"]:
            path = publish("chroma_review/"+obj["masked"], "layers/"+obj["id"]+".png", True)
            art["layers"][key].append(dict(id=obj["id"], path=path, light=obj["light"],
                rect=[obj[v] for v in ("x", "y", "width", "height")]))
    for who in ("tiu", "warn", "irvel", "orum", "golden_knight"):
        publish(BASE/"artbook"/(who+".png"), "portraits/"+who+".png")
    # Varn's standalone rifle pose supersedes the earlier figure in allies.
    for name in ("allies","locals","fixtures","warn_rifle"):
        meta = ATLAS/"sprites"/(name+".json")
        if not meta.is_file():
            continue
        sheet = publish("sprites/"+name+".png", "people/"+name+".png", True)
        for key, rect in read(meta)["regions"].items():
            art["actors"][key] = dict(path=sheet, rect=rect)
    assert len(art["items"]) == 45
    assert all(o["name"] in art["items"] for room in rooms.values() for o in room.get("placement", []))
    write("data", data)
    write("art", art)
    print({k:len(v) for k,v in art.items()})


if __name__ == "__main__":
    main()
