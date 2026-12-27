"""Check the reference catalogue against the game without importing assets."""
import argparse
from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import re
import unittest

if __package__:
    from . import references
else:
    import references


ROOT = Path(__file__).resolve().parents[2]


class ReferenceTests(unittest.TestCase):
    def command(self, *args):
        parser = argparse.ArgumentParser()
        references.add_commands(parser.add_subparsers())
        parsed = parser.parse_args(["refs", *args])
        with redirect_stdout(StringIO()) as out:
            self.assertEqual(parsed.run(parsed), 0)
        return out.getvalue()

    def test_index_and_single_topic(self):
        index = self.command()
        self.assertNotIn("godot/", index)
        self.assertEqual([line.split()[0] for line in index.splitlines()[1:]], [
            "ui", "embedded", "transitions", "geometry", "receivers", "feedback",
            "lighting", "characters", "typography",
        ])
        result = self.command("characters")
        for token in ("r26:vh", "Ирвеля", "irvel.png", "одобрено автором", ".jpg"):
            self.assertIn(token, result)
        self.assertNotIn("street.png", result)
        self.assertNotIn("одобрено автором", self.command("typography"))
        self.assertIn("рабочий ориентир", self.command("typography"))
        with self.assertRaisesRegex(ValueError, "Неизвестная тема"):
            self.command("unknown")

    def test_sources_and_direct_entries(self):
        screens = json.loads((ROOT / "godot/chapter/r26.json").read_text(encoding="utf-8"))["screens"]
        presets = ROOT / "godot/scripts/developer"
        violet = (presets / "VioletPresets.gd").read_text(encoding="utf-8").split("const IDS := [")[1].split("]")[0]
        voyage = (presets / "VoyagePresets.gd").read_text(encoding="utf-8").split("const ENTRIES := {")[1].split("}")[0]
        for key, group in references.catalog().items():
            with self.subTest(topic=key):
                result = self.command(key)
                self.assertIn(len(group["samples"]), range(1, 4))
                for sample in group["samples"]:
                    self.assertIsInstance(sample["approved"], bool)
                    for field in ("scene", "title", "compare"):
                        self.assertTrue(sample[field].strip())
                        self.assertIn(sample[field], result)
                    self.assertTrue(sample["paths"])
                    for path in sample["paths"]:
                        self.assertIn(path, result)
                        self.assertTrue((ROOT / path).is_file(), path)
                        self.assertTrue((ROOT / path).resolve().is_relative_to(ROOT / "godot"), path)
                for name in re.findall(r"(?:r26|voyage):[\w/-]+", result):
                    section, entry = name.split(":")
                    if section == "r26":
                        self.assertIn(f'"{entry}"', violet)
                        self.assertIn(entry.removesuffix("-return"), screens)
                    else:
                        self.assertIn(f'"{entry}":', voyage)


if __name__ == "__main__":
    unittest.main()
