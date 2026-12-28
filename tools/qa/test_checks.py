"""Exercise plan selection and Git parsing without launching Godot or touching a user's index."""
import argparse
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

if __package__:
    from . import checks, worktree
else:
    import checks
    import worktree


class Checks(unittest.TestCase):
    def invoke(self, *args):
        p = argparse.ArgumentParser()
        checks.add_commands(p.add_subparsers(required=True))
        a = p.parse_args(args)
        with redirect_stdout(StringIO()) as out, patch.object(checks, "launch", return_value=0) as run:
            code = a.run(a)
        return code, out.getvalue(), run

    def test_scopes_and_files(self):
        for name in checks.SCOPES:
            with self.subTest(scope=name):
                local = checks.select([name])
                route = checks.select([name], route=True)
                self.assertTrue(local and route[:len(local)] == local)
                for test in route:
                    self.assertTrue(checks.test_file(test).is_file(), test)
        for _, name in checks.RULES:
            self.assertIn(name, checks.SCOPES)

    def test_first_plan_is_local_and_nonexecuting(self):
        code, text, run = self.invoke("qa", "--scene", "voyage:boom")
        self.assertIn("voyage_presets", text)
        self.assertNotIn("prologue_voyage_route", text)
        self.assertEqual(code, 0)
        run.assert_not_called()

    def test_deduplicate_and_preserve_explicit_scope(self):
        _, _, run = self.invoke("qa", "--scope", "prologue", "--scope", "crane", "--route", "--run")
        tests, timeout, rooms = run.call_args.args
        self.assertEqual(tests.count("prologue_voyage_route"), 1)
        self.assertEqual(tests.count("voyage_presets"), 1)
        self.assertIsNone(rooms)
        self.assertEqual(timeout, 180)

    def test_exact_preset(self):
        _, _, run = self.invoke("qa", "--scene", "r26:port", "--run")
        run.assert_called_once_with(["violet_presets"], 180, "port")
        _, _, run = self.invoke("qa", "--scene", "r26:z12-return", "--run")
        run.assert_called_once_with(["violet_bench_smoke", "violet_presets"], 180, "z12-return")
        _, _, run = self.invoke("qa", "--scene", "r26:camp", "--run")
        run.assert_called_once_with(["violet_presets"], 180, "camp")
        _, _, run = self.invoke("qa", "--scene", "r26:war", "--route", "--run")
        run.assert_called_once_with(["violet_presets", "war_journey"], 180, "war")

    def test_different_books(self):
        self.assertNotIn("violet_ledger_smoke", checks.select(["journal"], True))
        self.assertIn("violet_ledger_smoke", checks.select(["ledger"]))
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            self.assertNotIn("reading_marks", checks.select(["journal"], root=root))
            marker = root / "godot/scripts/adventure/AdventureReading.gd"
            marker.parent.mkdir(parents=True)
            marker.touch()
            self.assertIn("reading_marks", checks.select(["journal"], root=root))

    def test_numeric_is_not_voyage(self):
        _, _, run = self.invoke("qa", "--scene", "1.1", "--route", "--run")
        run.assert_called_once_with(["prologue_four_rooms_smoke"], 180, None)

    def test_scoped_diff_matches_cursor_plan(self):
        files = [worktree.Change("M", "godot/scripts/PhaseCursor.gd"),
                 worktree.Change("M", "godot/tests/field_cursor_smoke.gd")]
        with patch.object(checks, "changes", return_value=files):
            _, _, run = self.invoke("qa", "--changed", "godot/scripts", "godot/tests", "--run")
            run.assert_called_once_with(["field_cursor_smoke", "adventure_item_cursor", "violet_presets"],
                                        180, "port,d01/entry,d02/entry")
        # If the catalogue itself changed, exercise it without filtering its rooms.
        files.append(worktree.Change("M", "godot/tests/violet_presets.gd"))
        with patch.object(checks, "changes", return_value=files):
            _, _, run = self.invoke("qa", "--changed", "--run")
            self.assertIsNone(run.call_args.args[2])
        nested = [worktree.Change("?", "godot/tests/subdir/field_cursor_smoke.gd")]
        self.assertEqual(checks.by_change(nested), ([], [], [nested[0].path]))

    def test_unknown_game_code_cannot_silently_pass(self):
        items = [worktree.Change("M", "godot/scripts/PhaseCursor.gd"),
                 worktree.Change("?", "godot/scripts/Unknown.gd")]
        with patch.object(checks, "changes", return_value=items):
            with self.assertRaisesRegex(ValueError, "Неполный"):
                self.invoke("qa", "--changed", "--run")
        with patch.object(checks, "changes", return_value=[]):
            code, _, run = self.invoke("qa", "--changed", "--run")
            self.assertNotEqual(code, 0)
            run.assert_not_called()

    def test_invalid_cli_names(self):
        for test in ["../bad", "ab;cd", "hud_fifo_visual_capture", "resonance_performance_benchmark", "none_found"]:
            with self.subTest(test=test), self.assertRaises(ValueError):
                self.invoke("qa", "--test", test, "--run")
        with self.assertRaises(ValueError):
            worktree.changes(["../other-project"])

    def test_combined_diff_preserves_spaces_and_deletions(self):
        path = "godot/scripts/Phase Cursor.gd"
        data = ["M\0" + path + "\0D\0godot/old.gd\0", "notes/Тест данных.md\0",
                f"diff --git a/{path} b/{path}\n@@ -12,4 +12,6 @@ func move():\n"
                "-func removed():\n+static func added():\n"]
        with patch.object(worktree, "git", side_effect=data) as git:
            items = worktree.changes([path])
        self.assertEqual(items[1].methods, ("move", "removed", "added"))
        self.assertEqual([i.status for i in items], ["D", "M", "?"])
        self.assertIn("HEAD", git.call_args_list[0].args)
        self.assertNotIn("notes/Тест данных.md", git.call_args_list[-1].args)


if __name__ == "__main__":
    unittest.main()
