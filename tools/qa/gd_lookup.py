"""Read-only, on-demand source navigation for the project's GDScript files."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[2] / "godot"
_TOKEN = re.compile(r"""#[^\n]*|('''|\"\"\"|'|")(?:\\.|(?!\1)[^\\])*\1""", re.S)
_DECL = re.compile(
    r"(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?"
    r"(class_name|class|func|const|var|signal|enum|extends)\b(?:\s+(\w+))?"
)


@dataclass
class Member:
    scope: str
    kind: str
    name: str
    line: int
    end: int


class Script:
    def __init__(self, path: Path):
        self.path = "godot/" + path.relative_to(ROOT).as_posix()
        self.stem = path.stem
        self.uri = "res://" + self.path[6:]
        self.test = self.path.startswith("godot/tests/")
        self.name = self.base = ""
        self.members: list[Member] = []
        self.references: dict[str, int] = {}
        self.context = {}
        text = path.read_text(encoding="utf-8-sig")
        # Replace literals with numbered tokens. Keep every physical line, even
        # if a shader contains what looks like a complete script.
        self.strings = []

        def mask(match):
            quote = match[1]
            if not quote:
                return ""
            value = match[0][len(quote):-len(quote)]
            self.strings.append(value)
            lines = "\n" * value.count("\n")
            return f"({lines})" if lines else f"§{len(self.strings) - 1}"

        self.lines = [""] + text.split("\n")
        self.code = [""] + _TOKEN.sub(mask, text).split("\n")
        self._parse()

    def _parse(self):
        classes = [(0, "")]
        nested = ""
        depth, continued = 0, False
        method = None
        for n, line in enumerate(self.code):
            code = line.lstrip()
            if not code:
                continue
            for index in re.findall(r"§(\d+)", code):
                value = self.strings[int(index)]
                if value.startswith(("res://", "uid://")):
                    self.references.setdefault(value, n)
            if not depth and not continued:
                indent = len(line) - len(code)
                if nested and indent > classes[-1][0]:
                    classes.append((indent, nested))
                nested = ""
                while indent < classes[-1][0]:
                    classes.pop()
                level, scope = classes[-1]
                # Only members at class scope. In particular, skip local vars
                # and anonymous functions inside methods or property setters.
                if indent == level:
                    method = None
                    decl = _DECL.match(code)
                    if decl:
                        kind, name = decl[1], decl[2] or ""
                        member = Member(scope, kind, name, n, n)
                        self.members.append(member)
                        if kind == "class":
                            nested = (scope + "." + name).strip(".")
                        if kind == "func":
                            method = member
                        if kind == "class_name" and not scope:
                            self.name = name
                        if not scope and kind in ("extends", "class_name"):
                            base = re.search(r"\bextends\s+(§\d+|\w+)", code)
                            if base:
                                token = base[1]
                                self.base = self.strings[int(token[1:])] if token.startswith("§") else token
            depth += sum(line.count(c) for c in "([{") - sum(line.count(c) for c in ")]}")
            continued = code.rstrip().endswith("\\")
            if method:
                method.end = n
            self.context[n] = (classes[-1][1], method.name if method else "")

    def reference(self, other):
        """First exact script URI or global type identifier, never a substring."""
        line = self.references.get(other.uri)
        if not line and other.name:
            word = re.compile(rf"\b{re.escape(other.name)}\b")
            line = next((n for n, code in enumerate(self.code) if word.search(code)), None)
        return line


def _scripts():
    for folder in ("scripts", "tests"):
        for path in sorted((ROOT / folder).rglob("*.gd")):
            if path.resolve().is_relative_to(ROOT) and path.is_file():
                yield Script(path)


def _resolve(scripts, query):
    key = query.replace("\\", "/").removeprefix("./")
    key = key.removeprefix(ROOT.parent.as_posix() + "/").removeprefix("res://")
    key = key.removeprefix("godot/")
    name, dot, scope = key.replace(".gd.", ".").removesuffix(".gd").partition(".")
    if not name or dot and not scope:
        raise ValueError(f"Некорректное имя: {query}")
    matches = [s for s in scripts if name in (s.name, s.stem, s.path[6:-3])]
    if not matches:
        raise ValueError(f"Скрипт не найден: {query}")
    if len(matches) > 1:
        raise ValueError("Уточните путь: " + ", ".join(s.path for s in matches))
    script = matches[0]
    if scope and not any(m.kind == "class" and (m.scope + "." + m.name).strip(".") == scope
                         for m in script.members):
        raise ValueError(f"Вложенный класс не найден: {query}")
    return script, scope


def _short(source):
    text = source.strip()
    return text if len(text) <= 144 else text[:141] + "..."


def _outline(script, scope):
    if scope:
        outer, _, name = scope.rpartition(".")
        for m in script.members:
            if m.kind == "class" and m.scope == outer and m.name == name:
                yield f"{m.line}  {_short(script.lines[m.line])}"
    members = [m for m in script.members if m.scope == scope]
    order = ("class_name", "extends", "class", "signal", "func", "enum", "var", "const")
    for kind in order:
        for member in members:
            if member.kind == kind:
                count = f"-{member.end}" if member.line < member.end else ""
                yield f"{member.line}{count}  {_short(script.lines[member.line])}"


def _related(scripts, target):
    incoming = [(s, s.reference(target)) for s in scripts if s is not target]
    users = [s for s, n in incoming if n and not s.test]
    for script, n in incoming:
        if n:
            label = "тест" if script.test else "ссылка"
            yield f"{label}  {script.path}:{n}  {_short(script.lines[n])}"
    for uri, n in target.references.items():
        yield f"ресурс  {target.path}:{n}  {_short(uri)}"
    for script, n in incoming:
        if n or not script.test:
            continue
        for via in users:
            line = script.reference(via)
            if line:
                yield f"тест через {via.stem}  {script.path}:{line}"
                break
        else:
            for via in [target, *users]:
                scene = f"res://scenes/{via.stem}.tscn"
                if scene in script.references:
                    yield f"тест?  {script.path}:{script.references[scene]}  по имени {scene}"
                    break


def _callers(scripts, target, scope, method):
    # Only propagate a bare call along explicit extends edges. A receiver
    # stored in a variable cannot be resolved reliably by a text search.
    family = {target}
    overrides = set()
    if not scope:
        while True:
            bases = {k for s in family - overrides for k in (s.uri, s.name) if k}
            children = {s for s in scripts if s.base in bases} - family
            if not children:
                break
            family.update(children)
            overrides.update(s for s in children if any(
                not m.scope and m.kind == "func" and m.name == method for m in s.members))
    direct = re.compile(rf"\b{re.escape(method)}\b\s*(?:\.\s*call(?:_deferred)?\s*)?\(")
    dynamic = re.compile(r"\b(?:(?:call(?:_deferred|v)?|rpc)\s*\(|Callable\s*\(\s*([^,]+),)\s*&?§(\d+)")
    for s in sorted(scripts, key=lambda x: (x not in family, x is not target)):
        for n, (owner, function) in s.context.items():
            code = s.code[n]
            local = s in family and s not in overrides and owner == scope
            kind = ""
            for found in direct.finditer(code):
                prefix = code[:found.start()].rstrip()
                if re.search(r"\bfunc$", prefix):
                    continue
                if re.search(r"\bsuper\s*\.$", prefix):
                    if s in family and s is not target and not owner:
                        kind = "super"
                elif not prefix.endswith(".") or re.search(r"\bself\s*\.$", prefix):
                    if local:
                        kind = "свой" if s is target else "наследник"
                else:
                    kind = "объект?"
            for found in dynamic.finditer(code):
                if s.strings[int(found[2])] != method:
                    continue
                prefix = code[:found.start()].rstrip()
                external = found[1].strip() != "self" if found[1] else (
                    prefix.endswith(".") and not re.search(r"\bself\s*\.$", prefix))
                if local or external:
                    kind = "динамический?"
            if kind:
                name = (owner + "." + function).strip(".") or "<script>"
                yield f"{kind}  {s.path}:{n}  {name}  {_short(s.lines[n])}"


def _run(args):
    try:
        if args.limit <= 0 or args.offset < 0:
            raise ValueError("Нужны --limit > 0 и --offset >= 0")
        action, name = args.lookup, args.name
        if action in ("function", "callers"):
            name, _, method = name.rpartition(".")
            if not name or not method.isidentifier():
                raise ValueError("Ожидается NAME.method")
        scripts = list(_scripts())
        script, scope = _resolve(scripts, name)
        header = script.path
        if action == "class":
            rows = list(_outline(script, scope))
        elif action == "related":
            rows = list(_related(scripts, script))
            header += "  (связи файла, ? — эвристика)"
        else:
            matches = [m for m in script.members if m.scope == scope and m.kind == "func" and m.name == method]
            if len(matches) != 1:
                raise ValueError(f"Нет однозначного объявления: {args.name}")
            start, end = matches[0].line, matches[0].end
            header += f":{start}-{end}  {args.name}"
            if action == "function":
                rows = [f"{n:4}  {script.lines[n]}" for n in range(start, end + 1)]
            else:
                header += "  (? — эвристика, тип объекта и динамические вызовы не проверены)"
                rows = list(_callers(scripts, script, scope, method))
        stop = min(len(rows), args.offset + args.limit)
        if args.offset and args.offset >= len(rows):
            raise ValueError(f"--offset вне выдачи ({len(rows)})")
        print(f"{header}  [{args.offset + 1 if rows else 0}-{stop}/{len(rows)}]")
        for row in rows[args.offset:stop]:
            print(row)
        if stop < len(rows):
            print(f"Далее --offset {stop} --limit {args.limit}")
        return 0
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 2


def add_commands(subparsers):
    for action, target, limit, help_text in (
        ("class", "NAME", 50, "Объявления класса и номера строк"),
        ("function", "NAME.method", 40, "Исходный текст метода"),
        ("callers", "NAME.method", 24, "Места вызова и возможные динамические вызовы"),
        ("related", "NAME", 24, "Ресурсы, ссылки на скрипт и близкие тесты"),
    ):
        parser = subparsers.add_parser(action, help=help_text, description=help_text)
        parser.add_argument("name", metavar=target, help="class_name, имя файла или путь внутри godot")
        parser.add_argument("--limit", type=int, default=limit, help=f"строк за раз (по умолчанию {limit})")
        parser.add_argument("--offset", type=int, default=0, help="пропустить первые N строк")
        parser.set_defaults(run=_run, lookup=action)
