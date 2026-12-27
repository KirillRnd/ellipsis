"""Read a single topic from the project's visual reference catalogue."""
import json
from pathlib import Path


def catalog():
    return json.loads(Path(__file__).with_suffix(".json").read_text(encoding="utf-8"))


def describe(topic=None):
    topics = catalog()
    if topic is None:
        return "\n".join(["refs <тема>", *(f"{key:12} {item['title']}" for key, item in topics.items())])

    key = topic.casefold()
    if key not in topics:
        raise ValueError(f"Неизвестная тема {topic!r}. Список тем — refs")
    group = topics[key]
    lines = [group["title"], "PNG — исходники. Для сравнения используйте кадры игры в JPEG (.jpg)."]
    for sample in group["samples"]:
        status = "одобрено автором" if sample["approved"] else "рабочий ориентир"
        lines.extend(("", f"{sample['scene']} · {sample['title']} · {status}", sample["compare"]))
        lines.extend("  " + path for path in sample["paths"])
    return "\n".join(lines)


def run(args):
    print(describe(args.topic))
    return 0


def add_commands(subparsers):
    parser = subparsers.add_parser("refs", help="Визуальные образцы игры по темам")
    parser.add_argument("topic", nargs="?", help="Ключ темы, например embedded. Без ключа — список тем")
    parser.set_defaults(run=run)
