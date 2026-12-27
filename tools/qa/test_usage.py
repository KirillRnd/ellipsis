"""Synthetic rollouts only. No user session, command, network or Godot access."""
import argparse
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from uuid import UUID

if __package__:
    from . import usage
else:
    import usage


THREAD, A, B, CHILD, OTHER, C = [str(UUID(int=n)) for n in range(1, 7)]


def record(kind, **fields):
    return {"type": kind, "payload": fields}


def event(name, **fields):
    return record("event_msg", type=name, **fields)


def token(turn, response, total, cached, thread=THREAD, root=None):
    return record("token_usage_record", thread_id=thread, turn_id=turn,
                  root_turn_id=root or turn, response_id=response,
                  usage=dict(input_tokens=total, cached_input_tokens=cached))


def old(cumulative, total, cached):
    return event("token_count", info=dict(total_token_usage={"total_tokens": cumulative},
                                          last_token_usage=dict(input_tokens=total, cached_input_tokens=cached)))


class Usage(unittest.TestCase):
    def test_plans_are_not_runs(self):
        self.assertIsNone(usage.TEST.search("python tools/ellipse.py qa --scope cursor"))
        self.assertIsNone(usage.TEST.search("python tools/ellipse.py play --help"))
        self.assertTrue(usage.TEST.search("python -B tools/ellipse.py play route.json"))
        self.assertTrue(usage.TEST.search("python tools/ellipse.py qa --scope ui --run"))
        self.assertTrue(usage.TEST.search("& ./tools/run_v8_checks.ps1 -NamedTests trial"))
        self.assertIsNone(usage.TEST.search("Get-Content tools/run_v8_checks.ps1"))

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        home = self.root / "home"
        self.enterContext(patch.dict(os.environ, CODEX_HOME=str(home)))
        self.enterContext(patch.object(usage, "ROOT", self.root))
        self.folder = home / "sessions" / "2026" / "12" / "27"
        self.folder.mkdir(parents=True)

    def write(self, *events, thread=THREAD, cwd=None, parent=None):
        spawn = {"subagent": {"thread_spawn": {"parent_thread_id": parent}}}
        header = record("session_meta", id=thread, cwd=str(cwd or self.root), source=spawn if parent else "cli")
        path = self.folder / f"rollout-2026-12-27T00-00-00-{thread}.jsonl"
        path.write_text("".join(json.dumps(r) + "\n" for r in (header, *events)), encoding="utf-8")
        return path

    def invoke(self, *args):
        parser = argparse.ArgumentParser()
        usage.add_commands(parser.add_subparsers(required=True))
        a = parser.parse_args(["usage", "--thread", THREAD, *args])
        with redirect_stdout(StringIO()) as out, redirect_stderr(StringIO()) as err:
            code = a.run(a)
        return code, out.getvalue(), err.getvalue()

    def test_records_override_mirrors_per_turn(self):
        self.write(event("task_started", turn_id=A), old(9000, 100, 25),
                   token(A, "same", 100, 25), token(A, "same", 100, 25), old(9000, 100, 25),
                   token(A, "other", 100, 25), old(9123, 100, 25),
                   record("compacted", replacement_history=["private"]),
                   record("turn_context", turn_id=A, cwd=str(self.root)),
                   event("task_complete", turn_id=A, duration_ms=2750),
                   event("task_started", turn_id=B), old(9123, 100, 25), old(9200, 42, 21))
        counts, _ = usage._scan(THREAD, None)
        self.assertEqual((counts["calls"], counts["new"], counts["cache"], counts["legacy"]), (3, 171, 71, 1))
        self.assertEqual((counts["turns"], counts["timed"], counts["ms"], counts["compactions"]), (2, 1, 2750, 1))
        counts, _ = usage._scan(THREAD, A)
        self.assertEqual((counts["calls"], counts["new"], counts["cache"], counts["legacy"]), (2, 150, 50, 0))
        counts, _ = usage._scan(THREAD, B)
        self.assertEqual((counts["calls"], counts["new"], counts["cache"], counts["legacy"]), (1, 21, 21, 1))

    def test_legacy_repeated_snapshots_missing_info_and_aborted_turn(self):
        self.write(event("task_started", turn_id=A), old(100, 30, 21), event("token_count", info=None),
                   old(100, 30, 21), event("turn_aborted", turn_id=A), old(140, 30, 21),
                   event("task_started", turn_id=B), old(140, 30, 21), old(190, 30, 21),
                   old(230, 30, 21), event("task_complete", turn_id=B, duration_ms=500))
        counts, _ = usage._scan(THREAD, B)
        self.assertEqual((counts["calls"], counts["new"], counts["cache"], counts["legacy"]), (2, 18, 42, 2))
        self.assertEqual(usage._scan(THREAD, A)[0]["calls"], 1)

    def test_agents_require_verified_parent_cwd_and_root_turn(self):
        def link(child):
            return event("item_completed", item=dict(type="SubAgentActivity", agent_thread_id=child))

        self.write(event("task_started", turn_id=A), token(A, "a", 100, 50), link(CHILD), link(CHILD),
                   link(OTHER), event("task_started", turn_id=B), token(B, "b", 200, 80), link(CHILD))
        self.write(event("task_started", turn_id=C, root_turn_id=A), token(C, "a1", 30, 12, CHILD, A),
                   token(C, "a2", 40, 35, CHILD, A), event("task_started", turn_id=OTHER, root_turn_id=B),
                   token(OTHER, "b1", 50, 39, CHILD, B), thread=CHILD, parent=THREAD)
        self.write(token(C, "secret", 99999, 0, OTHER, A), thread=OTHER, parent=THREAD, cwd=self.root / "other")
        self.assertNotIn("Помощники", usage.report(THREAD))
        a = usage.report(THREAD, A, agents=True)
        self.assertIn("Помощники 1 · недоступно 1", a)
        self.assertIn("Первый вход 30", a)
        self.assertIn("Всего · ответы 3 · вход новый 73 · кеш 97", a)
        b = usage.report(THREAD, B, agents=True)
        self.assertIn("Первый вход 0 токенов у 0", b)
        self.assertIn("Всего · ответы 2 · вход новый 131 · кеш 119", b)
        self.write(token(C, "secret", 99999, 0, OTHER, A), thread=OTHER, parent=B)
        self.assertEqual(a, usage.report(THREAD, A, agents=True))

    def test_reject_foreign_project_unknown_turn_and_path_injection(self):
        self.write(token(A, "a", 99999, 0), cwd=self.root.parent / (self.root.name + "-other"))
        with self.assertRaises(ValueError):
            usage.report(THREAD)
        self.assertEqual(self.invoke("--save")[0], 2)
        self.assertFalse((self.root / "build").exists())
        self.write(event("task_started", turn_id=A), record("turn_context", turn_id=A, cwd=str(self.root / "other")))
        self.assertEqual(self.invoke()[0], 2)
        self.write(event("task_started", turn_id=A))
        self.assertEqual(self.invoke("--turn", B)[0], 2)
        self.assertEqual(self.invoke("--thread", "../*")[0], 2)

    def test_counts_only_no_paths_or_text_even_with_save(self):
        command = "Get-Content -Raw 'private.txt'; Get-Content -LiteralPath ./private.txt; python -m unittest"
        path = self.write(event("task_started", turn_id=A), token(A, "id", 1000, 950),
                          event("item_completed", item=dict(type="CommandExecution", command=["pwsh", "-Command", command],
                                                            cwd=self.root.as_uri(), aggregated_output="private")),
                          record("response_item", type="message", content=["private 99 tokens truncated"]),
                          record("response_item", type="reasoning", summary="private"),
                          record("response_item", type="custom_tool_call_output",
                                 output=[dict(type="input_text", text="private 23 tokens truncated"),
                                         dict(type="input_image", image_url="private")]))
        with path.open("ab") as stream:
            stream.write(b'{"type":')
        counts, _ = usage._scan(THREAD, A)
        self.assertEqual((counts["reads"], counts["repeats"], counts["tests"]), (2, 1, 1))
        self.assertEqual((counts["truncated"], counts["images"], counts["broken"]), (1, 1, 1))
        code, before, _ = self.invoke()
        self.assertEqual(code, 0)
        self.assertFalse((self.root / "build").exists())
        code, saved, err = self.invoke("--save")
        self.assertEqual((code, err), (0, ""))
        output = next((self.root / "build" / "ellipse-prep").glob("usage-*.txt"))
        self.assertEqual(output.read_text(encoding="utf-8"), before)
        for secret in ("private", str(self.root), THREAD, A):
            self.assertNotIn(secret, saved)


if __name__ == "__main__":
    unittest.main()
