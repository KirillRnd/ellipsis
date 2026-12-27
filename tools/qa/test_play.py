"""Replay planning and diagnostics, no user sessions and no Godot required."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

if __package__:
    from . import play
else:
    import play


class Play(unittest.TestCase):
    def test_project_example(self):
        source = play.QA / "scenarios/desk.json"
        data = json.loads(source.read_text(encoding="utf-8"))
        for mode in play.MODES:
            self.assertEqual(len(play.plan(data, mode)), 5)

    def setUp(self):
        self.steps = [{"cmd": "start", "scene": "voyage:boom", "shot": "begin"},
                      {"cmd": "hover", "x": 630, "y": 377, "clip": 2.5},
                      {"cmd": "wait", "duration": .2, "shot": "hook"},
                      {"cmd": "key", "key": "Tab"}]

    def test_select(self):
        for mode, shots in (("none", []), ("final", [3]), ("selected", [0, 2]),
                            ("debug", [0, 1, 2, 3]), ("video", [0, 2])):
            plan = play.plan(self.steps, mode)
            self.assertEqual([i for i, (row, _, _) in enumerate(plan) if not row["noCapture"]], shots)
            self.assertEqual(plan[1][0].get("clipSeconds"), 2.5 if mode == "video" else None)

    def test_reject_before_start(self):
        for step in ({"cmd": "stop"}, {"cmd": "start", "scene": "1.1"},
                     {"cmd": "key", "key": "Tab", "engine": "somewhere"},
                     {"cmd": "hover", "x": 1280, "y": 0}, {"cmd": "wait", "clip": 8.5},
                     {"cmd": "drag", "x": 24, "y": 25}, {"cmd": "key", "key": None},
                     {"cmd": "click", "x": True, "y": 3}, {"cmd": "wait", "shot": "../x"}):
            with self.subTest(step=step), self.assertRaises(ValueError):
                play.plan([self.steps[0], step], "video" if "clip" in step else "debug")
        for data in (self.steps[1:], [], {}, [self.steps[0]]):
            with self.assertRaises(ValueError):
                play.plan(data, "video")

    def test_expect(self):
        state = {"done": {"cargo": True}, "hand": "", "pointer": {"side": "arena"}}
        play.verify(state, {"done.cargo": True, "pointer.side": "arena", "hand": ""})
        for check in ({"done.unknown": False}, {"done.cargo": 1}, {"hand": "bundle_sail"}):
            with self.assertRaises(ValueError):
                play.verify(state, check)

    def test_shutdown_is_part_of_result(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)
            for flag in ("forced", "already_exited"):
                with self.assertRaises(ValueError):
                    play.confirm_stop({"stopped": True, flag: True}, path)
            exit_file = path/"exit.json"
            exit_file.write_text('{"exit_code": -1}', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "-1"):
                play.confirm_stop({"stopped": True}, path)
            exit_file.write_text('{"exit_code": 0}', encoding="utf-8-sig")
            play.confirm_stop({"stopped": True}, path)

    def test_recording_uses_wall_time(self):
        key = "a"*32
        info = {"times_ms": [0, 100, 800], "length_ms": 1000}
        self.assertEqual(play.sample_indices(key, info), [0]*3 + [1]*21 + [2]*6)
        info = {"times_ms": [round(10+i*1000/30) for i in range(150)], "length_ms": 5000}
        self.assertEqual(play.sample_indices(key, info), list(range(150)))
        for times in ([1], [70, 50], [70, 70], [-1, 3], [0, 400]):
            with self.assertRaises(ValueError):
                play.sample_indices(key, {"times_ms": times, "length_ms": 400})
        with self.assertRaises(ValueError):
            play.sample_indices("../bad", info)

    def test_first_mismatch_retains_report_and_never_resends(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(play, "ROOT", Path(tmp)), \
                patch.object(play.sys, "platform", "win32"), patch.object(play.shutil, "which", return_value="pwsh"), \
                patch.object(play.subprocess, "Popen") as process, patch.object(play, "transact") as send:
            process.return_value.__enter__.return_value.returncode = 0
            self.steps[0]["expect"] = {"at": "camp"}
            send.return_value = {"id": "start", "status": {"at": "ship"}}
            out = Path(tmp)/"report"
            with self.assertRaisesRegex(ValueError, "Шаг 1"), patch("builtins.print"):
                play.play(play.plan(self.steps, "none"), "fake", out)
            self.assertEqual(send.call_count, 1)
            saved = json.loads((out/"report.json").read_text(encoding="utf-8"))
            self.assertFalse(saved["ok"])
            self.assertEqual(saved["steps"][0]["at"], "ship")


if __name__ == "__main__":
    unittest.main()
