#!/usr/bin/env python3
"""Tests for drive's drive-dash. Usage: python3 scripts/test-drive-dash.py"""
import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from datetime import datetime, timezone
from http.client import HTTPConnection

sys.dont_write_bytecode = True
# Personal git settings, such as a global ignore file, must not change the results.
os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull)
SCRIPTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../skills/engineering/drive/scripts")
_loader = importlib.machinery.SourceFileLoader("drive_dash", os.path.join(SCRIPTS, "drive-dash"))
dash = importlib.util.module_from_spec(importlib.util.spec_from_loader("drive_dash", _loader))
_loader.exec_module(dash)

T0 = datetime(2026, 1, 1, 12, 0, tzinfo=timezone.utc).timestamp()
MIN = 60
STEM = "20260101-demo"

PLAN = """# Demo plan

## Overview
- [ ] not a task

## Implementation Steps

### Task 1: First
**Files:**
- Create: `a`

- [{0}] write it
- [{0}] test it

### Task 2: Second
- [{1}] write it
```
- [ ] example, not a box
```

### Task 2.1: ➕ Inserted
- [{2}] write it

### Task 3: Third
- [{3}] write it

## Post-Completion
- [ ] not a box either
"""


def stamp(minutes):
    return datetime.fromtimestamp(T0 + minutes * MIN, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def ev(minutes, event, **fields):
    return json.dumps(dict({"ts": stamp(minutes), "event": event}, **fields))


def phase(minutes, name):
    return ev(minutes, "phase", phase=name)


def task(minutes, task_id, attempt=1):
    return ev(minutes, "task", task=task_id, attempt=attempt)


FULL = ["quality", "implementation", "testing", "simplification", "documentation", "security"]


def review(minutes, number, *roles):
    return ev(minutes, "review", round=number, reviewers=list(roles))


def findings(minutes, critical=0, major=0, minor=0, **results):
    return ev(minutes, "findings", critical=critical, major=major, minor=minor, results=results)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def run_git(cwd, *args):
    subprocess.run(
        ["git", "-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", "-C", cwd, *args],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )


class Case(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = os.path.realpath(folder.name)
        self.repo = os.path.join(self.root, "app")
        self.drive = os.path.join(self.repo, ".git", "drive")
        self.log = os.path.join(self.drive, STEM + ".progress.md")
        self.plan = os.path.join(self.repo, "docs/plans", STEM + ".md")
        self.archive = os.path.join(self.repo, "docs/plans/completed", STEM + ".md")

    def make(self, phase="tasks", boxes="    ", log="", events=None, plan=True, **setup):
        values = dict(
            {"plan": self.plan, "ticket": "none", "work_dir": self.repo, "branch": "demo",
             "default_branch": "main", "archive": ""}, **setup)
        lines = "".join("- {}: {}\n".format(k, v) for k, v in values.items())
        write(self.log, "# drive: x\n\n## Setup\n{}- phase: {}\n\n## Log\n{}".format(lines, phase, log))
        if plan:
            write(self.plan, PLAN.format(*boxes))
        if events is not None:
            write(os.path.join(self.drive, STEM + ".events.jsonl"), "\n".join(events) + "\n")

    def load(self, minutes=60, detail=False):
        return dash.load_run(self.log, now=T0 + minutes * MIN, detail=detail)

    def states(self, run):
        return {t["id"]: t["state"] for t in run["tasks"]}

    def stage(self, run, name):
        return next(s for s in run["stages"] if s["name"] == name)


class Parsing(Case):
    def test_plan_counts_only_boxes_inside_tasks(self):
        plan = dash.parse_plan(PLAN.format("x", "X", " ", " "))
        self.assertEqual(plan["title"], "Demo plan")
        self.assertEqual([t["id"] for t in plan["tasks"]], ["1", "2", "2.1", "3"])
        self.assertEqual([len(t["items"]) for t in plan["tasks"]], [2, 1, 1, 1])
        self.assertEqual(plan["tasks"][2]["title"], "➕ Inserted")

    def test_log_notes_know_their_section(self):
        self.make(log="### task 2.1: ➕ Inserted\n- [decision] a\n- modified: x\n"
                      "### fixer: review-1 round 2\n- [backlog] b\n### something else\n- [deviation] c\n")
        notes = self.load()["notes"]
        self.assertEqual(notes[0], {"task": "2.1", "tag": "decision", "text": "a"})
        self.assertEqual(notes[1], {"phase": "review-1", "round": 2, "tag": "backlog", "text": "b"})
        self.assertEqual(notes[2], {"tag": "deviation", "text": "c"})

    def test_bad_event_lines_are_skipped(self):
        lines = [task(0, "1"), "", "nonsense", "[]", '"x"', "null", '{"ts":"2026-01-01T12:00:00Z"}',
                 '{"ts":"yesterday","event":"fixer"}', ev(1, "party"), ev(1, "task", task=3, attempt=1),
                 ev(1, "review", round=1), ev(1, "task", task="3", attempt=True), phase(1, "lunch"),
                 ev(1, "stopped", task=2), review(1, 1, 6), findings(1, quality=[1, 2]), findings(1, quality="failed"), ev(1, "fixer", results="x"),
                 ev(1, "review", round=1, reviewers=6), task(2, "2"), '{"ts":"2026-01-01T12:0']
        self.assertEqual([e["ts"] for e in dash.parse_events("\n".join(lines))], [T0, T0 + 2 * MIN])

    def test_every_call_of_the_event_script_is_understood(self):
        self.make()
        calls = ["phase tasks", "task 1 1", "task 2.1 2", "stopped 2.1", "stopped", "resume", "phase review-1",
                 "review 1 quality security", "findings 0 1 2 quality=0/1/2 security=failed", "fixer", "phase done"]
        for call in calls:
            subprocess.run([os.path.join(SCRIPTS, "drive-event.sh"), self.log, *call.split()],
                           check=True, stdout=subprocess.DEVNULL)
        events = dash.parse_events(dash.read_text(os.path.join(self.drive, STEM + ".events.jsonl")))
        self.assertEqual([e["event"] for e in events], [c.split()[0] for c in calls])
        self.assertEqual(events[8]["results"], {"quality": [0, 1, 2], "security": None})
        self.assertEqual(self.load()["status"], "done")


class WithoutEvents(Case):
    def test_first_unfinished_task_is_active(self):
        self.make(boxes="xx  ")
        run = self.load()
        self.assertFalse(run["has_events"])
        self.assertEqual(self.states(run), {"1": "done", "2": "done", "2.1": "active", "3": "pending"})
        self.assertEqual((run["now"]["task"], run["now"]["position"], run["now"]["of"]), ("2.1", 3, 4))
        self.assertIsNone(run["now"]["since"])

    def test_finished_run_with_archived_plan(self):
        self.make(phase="done", plan=False, archive=self.archive,
                  log="### fixer: review-1 round 1\n### fixer: review-1 round 2\n### review-2\n")
        write(self.archive, PLAN.format(*"xxxx"))
        run = self.load()
        self.assertEqual((run["status"], run["title"], run["plan_path"]), ("done", "Demo plan", self.archive))
        self.assertEqual({s["state"] for s in run["stages"]}, {"done"})
        rounds = {n: [r["state"] for r in self.stage(run, n)["rounds"]] for n in ("review-1", "review-2", "review-3")}
        self.assertEqual(rounds, {"review-1": ["fixed", "fixed"], "review-2": ["reviewed"], "review-3": []})

    def test_saved_plan_copy_is_not_trusted_for_boxes(self):
        self.make(plan=False, log="### task 1: First\n### task 2: Second\n- [blocked] no\n")
        write(os.path.join(self.drive, STEM + ".plan.md"), PLAN.format(*"    "))
        run = self.load()
        self.assertEqual(self.states(run), {"1": "done", "2": "active", "2.1": "pending", "3": "pending"})
        self.assertIsNone(run["tasks"][0]["checked"])

    def test_no_plan_at_all_uses_the_log(self):
        self.make(phase="review-1", plan=False, log="### task 1: First\n### task 2: Second\n")
        run = self.load()
        self.assertEqual(run["title"], STEM)
        self.assertEqual(self.states(run), {"1": "done", "2": "done"})

    def test_blocked_note_is_resolved_once_the_task_is_done(self):
        log = "### task 1: First\n- [blocked] a\n### task 2: Second\n- [blocked] b\n"
        self.make(boxes="x   ", log=log)
        self.assertEqual([n["resolved"] for n in self.load()["notes"]], [True, False])

    def test_blocked_note_names_its_task(self):
        # exec logs it without a heading, so it lands under the previous task.
        self.make(boxes="x   ", log="### task 1: First\n- [blocked] task 2: no luck\n")
        self.assertEqual(self.load()["notes"], [{"task": "2", "tag": "blocked", "text": "no luck", "resolved": False}])
        self.make(boxes="xx  ", log="### task 1: First\n- [blocked] task 2: no luck\n")
        self.assertTrue(self.load()["notes"][0]["resolved"])
        # The retry's own section appears while the task is still open.
        self.make(boxes="x   ", log="### task 1: First\n- [blocked] task 2: no luck\n### task 2: Second\n")
        self.assertFalse(self.load()["notes"][0]["resolved"])

    def test_unnamed_blocked_note_stays_open_until_something_follows(self):
        log = "### task 1: First\n- [blocked] no luck\n"
        self.make(boxes="x   ", log=log)
        self.assertFalse(self.load()["notes"][0]["resolved"])
        self.make(boxes="xx  ", log=log + "### task 2: Second\n")
        self.assertTrue(self.load()["notes"][0]["resolved"])

    def test_not_a_drive_log(self):
        self.make(phase="lunch")
        self.assertIsNone(self.load())
        self.assertIsNone(dash.load_run(os.path.join(self.drive, "gone.progress.md")))


class WithEvents(Case):
    def test_running_retry(self):
        self.make(boxes="x   ", log="### task 2: Second\n- [blocked] first try\n",
                  events=[phase(0, "tasks"), task(1, "1"), task(5, "2"), task(9, "2", 2)])
        run = self.load(minutes=12)
        self.assertEqual(run["status"], "running")
        self.assertEqual(self.states(run)["2"], "active")
        self.assertEqual((run["now"]["attempt"], run["now"]["since"]), (2, T0 + 9 * MIN))
        self.assertEqual((run["tasks"][0]["seconds"], run["tasks"][1]["seconds"]), (4 * MIN, 7 * MIN))
        self.assertEqual(self.stage(run, "tasks")["seconds"], 12 * MIN)
        self.assertFalse(run["notes"][0]["resolved"])
        self.assertEqual(run["tasks"][1]["attempts"], [
            {"attempt": 1, "state": "failed", "seconds": 4 * MIN, "reason": "first try"},
            {"attempt": 2, "state": "running", "seconds": 3 * MIN, "reason": None}])
        self.assertEqual([a["state"] for a in run["tasks"][0]["attempts"]], ["done"])

    def test_stopped_on_a_task(self):
        self.make(boxes="x   ", events=[phase(0, "tasks"), task(0, "1"), task(1, "2"), task(5, "2", 2), ev(9, "stopped", task="2")])
        run = self.load(minutes=500)
        self.assertEqual((run["status"], run["now"]["task"]), ("stopped", "2"))
        self.assertEqual(self.states(run)["2"], "stopped")
        self.assertEqual(self.stage(run, "tasks")["state"], "stopped")
        self.assertEqual(run["tasks"][1]["seconds"], 8 * MIN)
        self.assertEqual([(a["state"], a["reason"]) for a in run["tasks"][1]["attempts"]], [("failed", None)] * 2)
        self.assertEqual([a["state"] for a in run["tasks"][0]["attempts"]], ["done"])
        self.assertFalse(run["quiet"])

    def test_resume_after_stopped_adds_up_both_segments(self):
        self.make(boxes="x   ", events=[phase(0, "tasks"), task(1, "2"), ev(4, "stopped", task="2"),
                                         ev(300, "resume"), task(301, "2")])
        run = self.load(minutes=303)
        self.assertEqual(run["status"], "running")
        self.assertEqual(self.states(run)["2"], "active")
        self.assertEqual(run["tasks"][1]["seconds"], 5 * MIN)
        self.assertEqual(self.stage(run, "tasks")["seconds"], 7 * MIN)

    def test_crash_and_resume_hours_later_is_not_counted_as_work(self):
        self.make(boxes="x   ", events=[phase(0, "tasks"), task(1, "1"), task(3, "2"),
                                         ev(600, "resume"), task(600, "2")])
        run = self.load(minutes=605)
        self.assertTrue(run["tasks"][1]["interrupted"])
        self.assertEqual([a["state"] for a in run["tasks"][1]["attempts"]], ["unknown", "running"])
        self.assertEqual(run["tasks"][1]["seconds"], 5 * MIN)
        self.assertEqual(self.stage(run, "tasks")["seconds"], 5 * MIN)

    def test_finished_task_is_not_shown_as_running(self):
        self.make(boxes="x   ", events=[phase(0, "tasks"), task(1, "1")])
        run = self.load()
        self.assertEqual(self.states(run), {"1": "done", "2": "active", "2.1": "pending", "3": "pending"})
        self.assertEqual((run["now"]["task"], run["now"]["since"], run["now"]["attempt"]), ("2", None, None))
        self.assertEqual((run["tasks"][0]["seconds"], run["tasks"][0]["interrupted"]), (None, True))
        self.assertEqual(self.stage(run, "tasks")["seconds"], 60 * MIN)

    def test_all_tasks_checked_but_phase_not_moved(self):
        self.make(boxes="xxxx", events=[phase(0, "tasks"), task(1, "3")])
        self.assertEqual(self.load()["now"], {"kind": "between", "phase": "tasks"})

    def test_review_rounds(self):
        self.make(phase="review-1", boxes="xxxx", events=[
            phase(0, "tasks"), task(0, "3"), phase(10, "review-1"),
            review(10, 1, "quality", "testing", "security"),
            findings(14, major=2, minor=3, quality=[0, 2, 3], testing=None), ev(14, "fixer"),
            review(20, 2, "quality", "implementation")])
        run = self.load(minutes=21)
        first, second = self.stage(run, "review-1")["rounds"]
        self.assertEqual((first["state"], first["seconds"], first["fixer_seconds"]), ("fixed", 4 * MIN, 6 * MIN))
        self.assertEqual(first["findings"], {"critical": 0, "major": 2, "minor": 3, "failed": 1})
        self.assertEqual(first["reviewers"], [
            {"role": "quality", "state": "done", "findings": [0, 2, 3]},
            {"role": "testing", "state": "failed", "findings": None},
            {"role": "security", "state": "unknown", "findings": None}])
        self.assertEqual(second["state"], "reviewing")
        self.assertEqual([(r["role"], r["state"]) for r in second["reviewers"]],
                         [("quality", "running"), ("implementation", "running")])
        self.assertEqual(run["now"]["reviewers"], 2)
        self.assertEqual((run["now"]["kind"], run["now"]["round"]), ("review", 2))
        self.assertEqual(self.stage(run, "tasks")["seconds"], 10 * MIN)

    def test_fixer_running(self):
        self.make(phase="review-2", boxes="xxxx", events=[
            phase(0, "review-2"), review(0, 1, "smells"), findings(1, minor=1), ev(1, "fixer")])
        run = self.load()
        self.assertEqual(self.stage(run, "review-2")["rounds"][0]["state"], "fixing")
        self.assertEqual(run["now"]["kind"], "fixer")

    def test_clean(self):
        def state(name, **counts):
            self.make(phase=name, boxes="xxxx", events=[
                phase(0, name), review(0, 1, "quality"), findings(1, **counts)])
            return self.stage(self.load(), name)["rounds"][0]["state"]
        self.assertEqual(state("review-1"), "clean")
        self.assertEqual(state("review-1", minor=1), "findings")
        self.assertEqual(state("review-3", minor=1), "clean")
        self.assertEqual(state("review-3", major=1), "findings")
        self.assertEqual(state("review-3", quality=None), "findings")

    def test_missed_calls(self):
        # No phase call before the review, no review call before the findings of round 2.
        self.make(phase="review-1", boxes="xxxx", events=[
            task(0, "3"), review(5, 1, *FULL), findings(6, major=1), ev(6, "fixer"), findings(9, quality=[0, 0, 0])])
        run = self.load(minutes=10)
        self.assertEqual(self.stage(run, "tasks")["seconds"], 5 * MIN)
        self.assertEqual([r["state"] for r in self.stage(run, "review-1")["rounds"]], ["fixed", "clean"])
        self.assertEqual([r["role"] for r in self.stage(run, "review-1")["rounds"][1]["reviewers"]], ["quality"])
        self.assertEqual(run["status"], "running")

    def test_missed_review_calls_right_after_the_tasks(self):
        for event, state in ((findings(5, major=1, quality=[0, 1, 0]), "findings"), (ev(5, "fixer"), "fixing")):
            self.make(phase="review-1", boxes="xxxx", events=[phase(0, "tasks"), task(0, "3"), event])
            run = self.load(minutes=6)
            self.assertEqual(self.stage(run, "tasks")["seconds"], 5 * MIN)
            self.assertEqual([r["state"] for r in self.stage(run, "review-1")["rounds"]], [state])

    def test_the_log_wins_over_the_events(self):
        self.make(phase="review-1", boxes="xxxx", events=[phase(0, "tasks"), task(1, "3"), ev(2, "stopped", task="3")])
        run = self.load()
        self.assertEqual((run["phase"], run["status"]), ("review-1", "running"))
        self.assertEqual(set(self.states(run).values()), {"done"})

    def test_missed_done_call_stops_the_clocks(self):
        self.make(phase="done", boxes="xxxx", events=[phase(0, "tasks"), phase(5, "review-3"),
                                                      review(5, 1, "general")])
        run = self.load(minutes=999)
        self.assertEqual(self.stage(run, "tasks")["seconds"], 5 * MIN)
        self.assertEqual((self.stage(run, "review-3")["seconds"], self.stage(run, "review-3")["interrupted"]), (None, True))
        self.assertEqual([(r["state"], r["seconds"]) for r in self.stage(run, "review-3")["rounds"]], [("unknown", None)])

    def test_open_fixer_does_not_leak_into_the_next_phase(self):
        self.make(phase="review-2", boxes="xxxx", events=[
            phase(0, "review-1"), review(0, 1, *FULL), findings(1, major=1), ev(1, "fixer")])
        run = self.load()
        self.assertEqual(run["now"], {"kind": "between", "phase": "review-2"})
        self.assertEqual(self.stage(run, "review-1")["rounds"][0]["fixer_seconds"], None)

    def test_round_repeated_after_resume(self):
        self.make(phase="review-1", boxes="xxxx", events=[
            phase(0, "review-1"), review(0, 1, *FULL), findings(4, major=1, quality=[0, 1, 0]), ev(4, "fixer"),
            ev(100, "resume"), review(100, 1, *FULL)])
        entry, = self.stage(self.load(minutes=103), "review-1")["rounds"]
        self.assertEqual((entry["state"], entry["seconds"], entry["findings"]), ("reviewing", 7 * MIN, None))
        self.assertEqual({r["state"] for r in entry["reviewers"]}, {"running"})

    def test_finished(self):
        self.make(phase="done", boxes="xxxx", events=[phase(0, "tasks"), phase(5, "completion"), phase(6, "done")])
        run = self.load(minutes=999)
        self.assertEqual((run["started"], run["ended"]), (T0, T0 + 6 * MIN))
        self.assertEqual(self.stage(run, "completion")["seconds"], MIN)
        self.assertEqual(run["now"], {"kind": "done"})


class WithGit(Case):
    def setUp(self):
        super().setUp()
        os.makedirs(self.repo)
        run_git(self.repo, "init", "-q", "-b", "main")
        write(os.path.join(self.repo, "old.txt"), "old")
        run_git(self.repo, "add", ".")
        run_git(self.repo, "commit", "-qm", "init")
        run_git(self.repo, "switch", "-qc", "demo")
        write(os.path.join(self.repo, "new file.txt"), "new")
        run_git(self.repo, "add", ".")
        run_git(self.repo, "commit", "-qm", "feat: add a file")

    def test_commits_and_changed_files(self):
        self.make(events=[phase(0, "tasks")])
        for name, minutes in (("carried.txt", -5), ("söme file.txt", 50)):
            path = os.path.join(self.repo, name)
            write(path, name)
            os.utime(path, (T0 + minutes * MIN, T0 + minutes * MIN))
        for path in (self.log, self.plan):
            os.utime(path, (T0 - 1, T0 - 1))
        run = self.load(detail=True)
        self.assertEqual([c["subject"] for c in run["commits"]], ["feat: add a file"])
        self.assertEqual([f["path"] for f in run["changed"]], ["söme file.txt"])

    def test_file_changes_keep_a_run_from_being_quiet(self):
        self.make(events=[phase(0, "tasks")], branch="none")
        for path in (self.log, self.plan):
            os.utime(path, (T0, T0))
        self.assertTrue(self.load(minutes=11, detail=True)["quiet"])
        path = os.path.join(self.repo, "busy.txt")
        write(path, "x")
        os.utime(path, (T0 + 5 * MIN, T0 + 5 * MIN))
        run = self.load(minutes=11, detail=True)
        self.assertEqual((run["quiet"], run["last_activity"]["source"]), (False, "file"))
        self.assertIsNone(self.load(minutes=11, detail=False)["quiet"])

    def test_renamed_file(self):
        run_git(self.repo, "mv", "new file.txt", "renamed.txt")
        files = [f["path"] for f in dash.changed_files(self.repo, None)]
        self.assertEqual(files, ["renamed.txt"])

    def test_deleted_file_has_no_time(self):
        os.remove(os.path.join(self.repo, "old.txt"))
        self.assertEqual(dash.changed_files(self.repo, T0), [{"path": "old.txt", "status": "D", "mtime": None}])

    def test_missing_work_dir_and_deleted_branch(self):
        self.make(work_dir=os.path.join(self.root, "gone"), branch="gone")
        run = self.load(detail=True)
        self.assertEqual((run["commits"], run["changed"], run["status"]), ([], [], "running"))

    def test_finding_runs(self):
        self.make()
        run_git(self.repo, "worktree", "add", "-q", os.path.join(self.root, "tree"), "main")
        nested = os.path.join(self.repo, "code/nested/.git/drive", STEM + ".progress.md")
        write(nested, "x")
        write(os.path.join(self.root, "node_modules/dep/.git/drive", STEM + ".progress.md"), "x")
        self.assertEqual(dash.find_logs([self.root, self.repo]), [self.log])
        self.assertEqual(dash.find_logs([os.path.join(self.repo, "docs/plans")]), [self.log])
        # A plain directory inside a repository, like ~/code when the home directory is kept in git.
        self.assertEqual(dash.find_logs([os.path.join(self.repo, "code")]), sorted([self.log, nested]))
        self.assertEqual(dash.find_logs([os.path.join(self.root, "tree")]), [self.log])

    def test_json_output(self):
        self.make()
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(dash.main(["--json", self.root]), 0)
        self.assertEqual([r["stem"] for r in json.loads(out.getvalue())], [STEM])

    def test_bad_arguments(self):
        for args in (["--port", "65536"], ["--port", "-1"], [os.path.join(self.root, "gone")]):
            with contextlib.redirect_stderr(io.StringIO()) as err, self.assertRaises(SystemExit) as stop:
                dash.main(args)
            self.assertEqual(stop.exception.code, 2)
            self.assertIn("not a ", err.getvalue())


class Serving(Case):
    def setUp(self):
        super().setUp()
        self.make(boxes="x   ", events=[phase(0, "tasks"), task(1, "2")])
        self.server = dash.Server(0, dash.Store([self.root]))
        self.port = self.server.server_address[1]
        thread = threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.01})
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def ask(self, path, method="GET", host=None):
        connection = HTTPConnection("127.0.0.1", self.port, timeout=5)
        self.addCleanup(connection.close)
        connection.request(method, path, headers={"Host": host or "127.0.0.1:%d" % self.port})
        response = connection.getresponse()
        return response, response.read().decode("utf-8")

    def test_listens_on_this_machine_only(self):
        self.assertEqual(self.server.server_address[0], "127.0.0.1")

    def test_runs_and_one_run(self):
        response, body = self.ask("/api/runs")
        summary = json.loads(body)
        self.assertEqual((response.status, len(summary["runs"]), summary["roots"]), (200, 1, [self.root]))
        response, body = self.ask("/api/runs/" + summary["runs"][0]["id"])
        self.assertEqual((response.status, json.loads(body)["now"]["task"]), (200, "2"))
        self.assertIsNone(response.getheader("Access-Control-Allow-Origin"))

    def test_new_run_in_a_known_repo_shows_up(self):
        write(os.path.join(self.drive, "20260102-other.progress.md"), dash.read_text(self.log))
        self.assertEqual(len(json.loads(self.ask("/api/runs")[1])["runs"]), 2)

    def test_page_has_a_fresh_nonce(self):
        response, body = self.ask("/")
        policy = response.getheader("Content-Security-Policy")
        nonce = policy.split("'nonce-")[1].split("'")[0]
        self.assertIn('<script nonce="%s">' % nonce, body)
        self.assertNotIn("__NONCE__", body)
        self.assertNotIn(nonce, self.ask("/")[1])

    def test_page_never_builds_markup_from_text(self):
        page = dash.read_text(dash.PAGE)
        for unsafe in ("innerHTML", "outerHTML", "insertAdjacentHTML", "document.write"):
            self.assertNotIn(unsafe, page)

    def test_other_host_names_are_refused(self):
        for host in ("evil.example", "evil.example:%d" % self.port, "127.0.0.1", "127.0.0.1:1"):
            self.assertEqual(self.ask("/api/runs", host=host)[0].status, 403, host)
        self.assertEqual(self.ask("/api/runs", host="localhost:%d" % self.port)[0].status, 200)

    def test_only_get(self):
        for method in ("POST", "PUT", "DELETE", "OPTIONS"):
            self.assertEqual(self.ask("/api/runs", method=method)[0].status, 501, method)

    def test_ids_are_not_paths(self):
        for path in ("/api/runs/" + self.log, "/api/runs/../../etc/passwd", "/api/runs/%2e%2e", "/api/runs/", "/drive-dash"):
            self.assertEqual(self.ask(path)[0].status, 404, path)

    def test_port_in_use(self):
        with self.assertRaises(SystemExit) as stop:
            dash.serve([self.root], self.port, False)
        self.assertIn("cannot listen", str(stop.exception))


class Sorting(unittest.TestCase):
    def test_unfinished_first_then_latest(self):
        runs = [{"id": i, "status": s, "last_activity": {"ts": t}}
                for i, s, t in (("a", "done", 9), ("b", "running", 1), ("c", "stopped", 2), ("d", "done", None))]
        self.assertEqual([r["id"] for r in dash.sort_runs(runs)], ["c", "b", "a", "d"])


if __name__ == "__main__":
    unittest.main()
