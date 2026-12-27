"""Index the selected working-tree changes without inspecting file bodies outside Godot."""
from dataclasses import dataclass
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]


@dataclass(frozen=True)
class Change:
    status: str
    path: str
    methods: tuple = ()


def git(root, *args):
    cmd = ["git", "--no-optional-locks", "--literal-pathspecs", *args]
    p = subprocess.run(cmd, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode:
        raise ValueError(p.stderr.decode("utf-8", "replace").strip()[:450])
    return p.stdout.decode("utf-8", "replace")


def _functions(root, paths):
    # Report hunk names and explicit additions/removals. A hunk heading is a
    # location hint only. Avoid loading large binary assets and generated data.
    pattern = re.compile(r"^(?:static\s+)?func\s+(\w+)\s*\(")
    for start in range(0, len(paths), 60):
        batch = paths[start:start+60]
        diff = git(root, "-c", "core.quotePath=false", "diff", "--no-ext-diff",
                   "--no-textconv", "--no-renames", "--unified=0", "HEAD", "--", *batch)
        current = None
        for line in diff.splitlines():
            if line.startswith("diff --git "):
                current = next((p for p in batch if line == f"diff --git a/{p} b/{p}"), None)
            if not current:
                continue
            if line.startswith("@@ "):
                code = line.partition("@@ ")[2].partition("@@ ")[2]
            elif line.startswith(("+", "-")):
                code = line[1:]
            else:
                continue
            if m := pattern.match(code):
                yield current, m[1]


def changes(paths=(), *, details=True, root=ROOT):
    """HEAD versus disk, including staged and new, non-ignored files. Paths are repo-relative."""
    for p in paths:
        if not p or Path(p).anchor or ".." in Path(p).parts:
            raise ValueError("Укажите файл или каталог внутри проекта относительно его корня.")
    raw = git(root, "diff", "--no-ext-diff", "--no-textconv", "--no-renames",
              "--name-status", "-z", "HEAD", "--", *paths).rstrip("\0")
    fields = raw.split("\0")
    changed = {path: kind for kind, path in zip(fields[::2], fields[1::2])}
    others = git(root, "ls-files", "-o", "--exclude-standard", "-z", "--", *paths)
    changed.update((p, "?") for p in others.split("\0") if p)
    functions = {}
    if details:
        scripts = [p for p, status in changed.items() if status != "?" and
                   p.startswith("godot/") and p.endswith(".gd")]
        for path, method in _functions(root, scripts):
            functions.setdefault(path, {})[method] = True
    return [Change(status, path, tuple(functions.get(path, ())))
            for path, status in sorted(changed.items())]
