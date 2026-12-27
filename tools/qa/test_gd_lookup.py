"""Exercise the same argparse commands that tools/ellipse.py registers."""

import argparse
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

if __package__:
    from . import gd_lookup
else:
    import gd_lookup


class Commands(unittest.TestCase):
    def lookup(self, *argv, error=False):
        parser = argparse.ArgumentParser()
        gd_lookup.add_commands(parser.add_subparsers(required=True))
        args = parser.parse_args(argv)
        out, err = StringIO(), StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            status = args.run(args)
        self.assertEqual(status, 2 if error else 0, (out.getvalue(), err.getvalue()))
        return err.getvalue() if error else out.getvalue()


class ProjectTests(Commands):
    def test_adventure_stage(self):
        path = "scripts/adventure/AdventureStage.gd"
        lines = (gd_lookup.ROOT / path).read_text(encoding="utf-8").splitlines()
        start = next(n for n, line in enumerate(lines, 1) if line.startswith("func _field_click("))
        end = next(n for n in range(start, len(lines)) if lines[n].strip().startswith("get_viewport().set_input_as_handled()")) + 1
        text = self.lookup("function", "AdventureStage._field_click")
        self.assertIn(f"godot/{path}:{start}-{end}", text)
        self.assertIn(lines[end - 1], text)
        self.assertIn("_input  _field_click(", self.lookup("callers", "AdventureStage._field_click"))
        callers = self.lookup("callers", "AdventureStage.tell", "--limit", "500")
        self.assertIn("return_to_menu  tell(save_problem)", callers)
        self.assertIn("chapter/Chapter.gd", callers)
        self.assertIn("host.tell(", callers)
        self.assertNotIn("func tell(", callers)

    def test_crane(self):
        text = self.lookup("related", "VoyageCrane")
        for token in ("PrologueVoyagePlaces.gd", "VoyageCanvas.gd", "prologue_voyage_route.gd"):
            self.assertIn(token, text)


class FixtureTests(Commands):
    def setUp(self):
        build = gd_lookup.ROOT.parent / "build"
        build.mkdir(exist_ok=True)
        self.root = Path(self.enterContext(TemporaryDirectory(dir=build))) / "godot"
        self.enterContext(patch.object(gd_lookup, "ROOT", self.root))
        self.write("scripts/demo.gd", '''class_name Example
extends Node
signal changed
@export_range(0, 100) var count := 0
const SRC = """
func invented(): ping()
""" # No code here.
class Inner extends RefCounted:
    var secret
    func ping():
        ping()
@abstract func other()
static func ping(
    value := "ping()"
) -> void:
    var local = """noise
func unrelated(): ping()
"""
    print("#", value)

## Documentation belonging to next member
var after = 3
func run():
    ping()
    self.ping()
    host.ping()
    call_deferred(&"ping")
    Callable(host, "ping")
    var hidden = "ping()" # ping()
    ping_end()
    _ping()
''')

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")

    def test_class_and_scopes(self):
        text = self.lookup("class", "Example")
        for fragment in ("extends Node", "signal changed", "var count", "class Inner", "func other()", "13-19"):
            self.assertIn(fragment, text)
        for fragment in ("secret", "invented", "unrelated", "var local"):
            self.assertNotIn(fragment, text)
        nested = self.lookup("function", "demo.Inner.ping")
        self.assertIn(":10-11", nested)
        self.assertNotIn("other", nested)
        self.assertIn("extends RefCounted", self.lookup("class", "Example.Inner"))

    def test_exact_source_and_paging(self):
        for key in ("Example", "demo", "res://scripts/demo.gd", "scripts/demo.gd", r"godot\scripts\demo.gd"):
            text = self.lookup("function", key + ".ping")
            self.assertIn(":13-19", text)
            self.assertIn('print("#", value)', text)
            self.assertNotIn("Documentation", text)
            self.assertNotIn("after", text)
        first = self.lookup("function", "demo.ping", "--limit", "2")
        self.assertIn("--offset 2", first)
        self.assertNotIn("void", first)
        page = self.lookup("function", "demo.ping", "--offset", "2", "--limit", "1")
        self.assertIn("15  ) -> void:", page)

    def test_callers(self):
        self.write("scripts/child.gd", "extends Example\nfunc run(): ping()")
        self.write("scripts/override.gd", "extends Example\nfunc ping(): super.ping()\nfunc run(): ping()")
        self.write("scripts/other.gd", 'extends Node\nfunc ping(): ping()\nfunc run(): call_deferred("ping")')
        text = self.lookup("callers", "Example.ping")
        for token in ("child.gd:2", "override.gd:2", "demo.gd:24", "self.ping()", "host.ping()", "call_deferred", "Callable", "эвристика"):
            self.assertIn(token, text)
        for token in ("other.gd", "override.gd:3", "Inner", "hidden", "noise", "invented", "unrelated", "_ping()", "ping_end"):
            self.assertNotIn(token, text)
        self.assertIn("Inner.ping", self.lookup("callers", "Example.Inner.ping"))

    def test_related_and_reread(self):
        self.write("scripts/asset.gd", 'const ART = preload("res://assets/example.png")')
        self.assertIn("res://assets/example.png", self.lookup("related", "asset"))
        self.write("tests/real.gd", 'const Demo = preload("res://scripts/demo.gd")')
        self.write("tests/partial.gd", 'var value: ExampleExtra # Example\nvar demo = "Example"')
        text = self.lookup("related", "demo")
        self.assertIn("tests/real.gd:1", text)
        self.assertNotIn("partial", text)
        self.write("tests/real.gd", "extends Node")
        self.assertNotIn("real.gd", self.lookup("related", "demo"))

    def test_errors_and_ambiguity(self):
        self.write("tests/demo.gd", "class_name Example")
        for key in ("Example", "demo"):
            text = self.lookup("class", key, error=True)
            self.assertIn("tests/demo.gd", text)
            self.assertIn("scripts/demo.gd", text)
        self.assertIn("extends Node", self.lookup("class", "scripts/demo.gd"))
        for invalid in ("scripts/demo.gd.pin", "demo", "Unknown.m", "../outside.gd.m", "demo..ping"):
            self.lookup("function", invalid, error=True)
        self.lookup("class", "tests/demo.gd", "--offset", "-1", error=True)
        self.lookup("class", "tests/demo.gd", "--limit", "0", error=True)


if __name__ == "__main__":
    unittest.main()
