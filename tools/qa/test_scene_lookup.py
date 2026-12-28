"""Exercise the scene command against the checked-in game data, without Godot."""
import argparse
from contextlib import redirect_stdout
from io import StringIO
import json
import re
import unittest

if __package__:
    from . import scene_lookup as scene
else:
    import scene_lookup as scene


class SceneLookupTests(unittest.TestCase):
    def test_command_and_live_references(self):
        parser = argparse.ArgumentParser()
        scene.add_commands(parser.add_subparsers())
        cases = {
            "voyage:camp": ("Тренировочная площадка", "home, ship", "crane_hook", "_inspect_crane", "prologue_voyage_route.gd"),
            "r26:d01/gap": ("d01/hold", "d01/A4", "flag:membrane", "o061", "o062", "L1/G1", "VioletWaves.gd"),
            "r26:beacon": ("z18", "z19", "camp", "flag:signal", "o088", "o089", "VioletBeacon.gd"),
            "r26:d08/A9": ("RaceTrial.gd", "start"),
        }
        for name, tokens in cases.items():
            with self.subTest(name=name), redirect_stdout(StringIO()) as out:
                args = parser.parse_args(["scene", name])
                self.assertEqual(args.run(args), 0)
                result = out.getvalue()
                for token in (*tokens, "godot/tests/", f"-Scene '{name}'"):
                    self.assertIn(token, result)
                for path, number in re.findall(r"(godot/[^\s:]+):(\d+)", result):
                    self.assertTrue(scene._read(path).splitlines()[int(number) - 1].strip())

    def test_all_presets(self):
        for prefix, path, field in (("", scene.NUMERIC, "IDS"), ("voyage:", scene.VOYAGE, "ENTRIES"),
                                    ("r26:", scene.PRESETS, "IDS")):
            for key in scene._literal(path, "const " + field):
                with self.subTest(name=prefix + key):
                    self.assertIn(f"-Scene '{prefix + key}'", scene.describe(prefix + key))

    def test_screens_without_preset(self):
        screens = json.loads(scene._read(scene.R26))["screens"]
        for key in screens.keys() - set(scene._literal(scene.PRESETS, "const IDS")):
            with self.subTest(key=key):
                result = scene.describe("r26:" + key)
                self.assertIn(screens[key]["title"], result)
                self.assertNotIn("scene.ps1 start", result)

    def test_scope_and_invalid_names(self):
        for name, scope in (("voyage:boom", "crane"), ("voyage:ship", "prologue"), ("r26:d01/gap", "knots"),
                            ("r26:beacon", "beacon"), ("r26:d02/A1", "sea"), ("r26:d01/A1", "arena"),
                            ("r26:song", "mooring"), ("r26:d02/entry", "mooring"),
                            ("r26:z12-return", "bench"), ("r26:camp", "siege"), ("r26:z02", "ledger"),
                            ("voyage:flight", "flight"), ("voyage:a3", "training"), ("r26:z16", "sight")):
            self.assertEqual(scene.scene_scope(name), scope)
        self.assertIn("scene.ps1 start", scene.describe("r26:camp"))
        for name in ("", "camp", "r26:d01/A5-clear", "r26:beacon-return", "voyage:../x", "R26:beacon"):
            with self.assertRaises(ValueError):
                scene.scene_scope(name)


if __name__ == "__main__":
    unittest.main()
