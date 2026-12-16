"""Fault contracts for portable native session/evidence workflow."""
import copy
import importlib.util
import json
from pathlib import Path
import shutil
import unittest
from unittest.mock import patch
from types import SimpleNamespace
import uuid

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("native_workflow", ROOT / "tools/native-test-workflow.py")
w = importlib.util.module_from_spec(spec)
spec.loader.exec_module(w)

class NativeWorkflow(unittest.TestCase):
    def test_only_owned_atlases_with_brush_signature_enter_test_packages(self):
        root=self.scratch/('atlas-'+uuid.uuid4().hex);folder=root/'mod/brushes';folder.mkdir(parents=True)
        for name in ['ne_070','ne_076']:
            (folder/(name+'.brush')).write_bytes(b'\xad\xfa\xad\xba' + b'fixture')
        self.assertEqual(w.package(root,self.scratch/('atlas-'+uuid.uuid4().hex+'.zip'),{})['members'],2)
        (folder/'foreign.brush').write_bytes(b'\xad\xfa\xad\xba')
        with self.assertRaises(ValueError):w.package(root,self.scratch/('bad-'+uuid.uuid4().hex+'.zip'),{})
        (folder/'foreign.brush').unlink();(folder/'ne_076.brush').write_bytes(b'not a brush')
        with self.assertRaises(ValueError):w.package(root,self.scratch/('bad-'+uuid.uuid4().hex+'.zip'),{})
    @classmethod
    def setUpClass(cls):
        cls.scratch = ROOT / "artifacts/native-tests" / ("contracts-" + uuid.uuid4().hex)
        cls.scratch.mkdir(parents=True)

    @classmethod
    def tearDownClass(cls):
        if not cls.scratch.resolve().is_relative_to((ROOT / "artifacts/native-tests").resolve()):
            raise ValueError("Unsafe fixture cleanup")
        shutil.rmtree(w.disk(cls.scratch))

    def manifest(self):
        return {"session":"contract", "token":"token", "identity":"identity"}

    def row(self):
        return {**self.manifest(), "attempt":"run-1", "sequence":1, "epoch":0,
                "check":"boot", "status":"INFO", "detail":"quote \" <script> & Cyrillic Ж"}

    def test_historical_procedures_are_bounded_and_require_confirmation(self):
        raw = (ROOT / "tests/fixtures/native-plan-0.13.0.md").read_bytes()
        plan = w.entries(raw)
        self.assertEqual(len(plan), 2)
        self.assertEqual(len(plan), len({x["id"] for x in plan}))
        self.assertTrue(all(x["humanConfirmationRequired"] for x in plan))
        current = {x["id"]: x for x in plan}
        self.assertEqual(set(current), {"DCD-RETIRE", "DCD-RECORDS"})
        self.assertIn("native background ending", current["DCD-RETIRE"]["procedure"])
        self.assertIn("living/Fallen/Former", current["DCD-RECORDS"]["procedure"])
        self.assertTrue(all(x["supportingChecks"] == ["fixture", "overview", "chronicle", "native-tabs"] for x in plan))

    def test_current_smoke_plan_parses_and_keeps_fixture_scope(self):
        raw = (ROOT / "current_test_plan.md").read_bytes()
        text = raw.decode("utf-8-sig")
        self.assertTrue(text.startswith("# Current Dossier native smoke checks"))
        self.assertIn("[DEVELOPMENT.md](DEVELOPMENT.md)", text)
        plan = {row["id"]: row for row in w.entries(raw)}
        self.assertEqual(set(plan), {"DCD-RECORDS", "DCD-SAVE-ARCHIVE", "FRESH-BATTLE"})
        self.assertEqual(plan["DCD-RECORDS"]["supportingChecks"], ["fixture", "overview", "chronicle", "native-tabs"])
        self.assertEqual(plan["DCD-SAVE-ARCHIVE"]["group"], "save-archive")
        self.assertEqual(plan["FRESH-BATTLE"]["supportingChecks"], ["fixture"])
        self.assertTrue(all(row["humanConfirmationRequired"] for row in plan.values()))
        with self.assertRaises(ValueError):
            w.entries(b"A player observation without an identified pending procedure.")

    def test_unidentified_and_duplicate_plan_item_refused(self):
        for raw in (b"- [ ] no id", b"- [ ] **X-01 -- test**\n- [ ] **X-01 -- duplicate**"):
            with self.assertRaises(ValueError): w.entries(raw)

    def test_output_is_bounded(self):
        for path in (ROOT, ROOT / "mod/test", ROOT.parent / "escape", w.SESSIONS):
            with self.assertRaises(ValueError): w.contained(path)

    def test_html_native_log_receipts_and_utf8(self):
        import html
        row = self.row()
        raw = ("<div>time " + html.escape(w.PREFIX + json.dumps(row, ensure_ascii=False)) + "</div>").encode()
        self.assertEqual(w.receipts(raw), [row])

    def test_native_story_diagnostic_is_collected_without_human_acceptance(self):
        previous = [{"kind": "native", "receipt": self.row()}]
        row = {**self.row(), "sequence": 2, "check": "native-story", "status": "INFO"}
        self.assertTrue(w.validate(row, self.manifest(), previous))
        self.assertEqual(row["status"], "INFO")
        self.assertNotIn("native-story", w.CHECKS)

    def test_first_record_must_be_complete_boot(self):
        for changes in ({"sequence":2}, {"check":"note-add","status":"PASS"}, {"sequence":True}):
            with self.assertRaises(ValueError): w.validate({**self.row(), **changes}, self.manifest(), [])

    def test_wrong_session_source_and_token_refused(self):
        for field in ("session", "identity", "token"):
            with self.assertRaises(ValueError): w.validate({**self.row(),field:"other"}, self.manifest(), [])

    def test_duplicate_idempotent_but_conflict_refused(self):
        row = self.row(); old = [{"kind":"native","receipt":row}]
        self.assertFalse(w.validate(row, self.manifest(), old))
        with self.assertRaises(ValueError): w.validate({**row,"detail":"tampered"}, self.manifest(), old)

    def test_gap_and_invalid_attempt_status_refused(self):
        old = [{"kind":"native","receipt":self.row()}]
        for changes in ({"sequence":3}, {"attempt":"../outside"}, {"status":"ACCEPTED"}, {"epoch":True}, {"check":"arbitrary"}):
            with self.assertRaises(ValueError): w.validate({**self.row(),**changes}, self.manifest(), old)

    def test_separate_restart_requires_new_boot(self):
        old = [{"kind":"native","receipt":self.row()}]
        self.assertTrue(w.validate({**self.row(),"attempt":"run-2"}, self.manifest(), old))

    def test_runtime_identity_detects_edits(self):
        root = self.scratch / "source"; (root / "mod").mkdir(parents=True)
        path = root / "mod/test.nut"; path.write_text("before")
        before = w.sources(root); path.write_text("after")
        self.assertNotEqual(before, w.sources(root))

    def test_compiler_requires_output_even_after_successful_exit(self):
        root = self.scratch / "compiler-input"; (root / "mod").mkdir(parents=True)
        (root / "mod/test.nut").write_text("print(1);")
        for mode in ("missing", "empty", "error", "nonzero", "valid"):
            with self.subTest(mode=mode):
                def compile(command, **kwargs):
                    if mode != "missing":
                        Path(command[3]).write_bytes(b"compiled" if mode != "empty" else b"")
                    return SimpleNamespace(returncode=1 if mode == "nonzero" else 0,
                                           stdout="COMPILE ERROR" if mode == "error" else "", stderr="")
                output = self.scratch / ("compile-" + mode)
                with patch.object(w.subprocess, "run", side_effect=compile):
                    if mode == "valid": self.assertEqual(w.compile_sources(root, Path("sq.exe"), output), 1)
                    else:
                        with self.assertRaises(ValueError): w.compile_sources(root, Path("sq.exe"), output)
                self.assertTrue((output / "compiler.json").is_file())

    def test_package_is_exact_deterministic_test_only(self):
        root = self.scratch / "package"; (root / "mod/scripts").mkdir(parents=True)
        (root / "mod/scripts/test.nut").write_text("false")
        a=w.package(root,self.scratch / "a.zip",{"scripts/test.nut":"true"})
        b=w.package(root,self.scratch / "b.zip",{"scripts/test.nut":"true"})
        self.assertEqual(a["sha256"],b["sha256"])
        self.assertEqual((root / "mod/scripts/test.nut").read_text(), "false")
        with self.assertRaises(ValueError): w.package(root,self.scratch / "bad.zip",{"scripts/unknown.nut":"x"})

    def test_simulated_native_pass_does_not_accept_manual_procedure(self):
        out = self.scratch / "report"; out.mkdir()
        manifest={**self.manifest(),"procedures":[{"id":"X-01","procedure":"Original instructions","supportingChecks":[],"humanConfirmationRequired":True}]}
        w.write(out / "manifest.json",manifest)
        row={**self.row(),"sequence":2,"check":"overview","status":"PASS"}
        w.append(out,{"kind":"native","receipt":row})
        report=w.report(out)
        self.assertFalse(report["nativeAccepted"])
        self.assertEqual(report["counts"]["PENDING"],1)
        self.assertIn("Original instructions",(out / "report.md").read_text())
        self.assertNotIn("<script>",(out / "report.html").read_text())

    def test_incomplete_session_and_changed_plan_refused(self):
        name=self.scratch.name + "/unfinished"; out=w.contained(w.SESSIONS / name); out.mkdir()
        w.write(out / "manifest.json",{"schema":1,"prepared":False,"session":name})
        with self.assertRaises(ValueError): w.open_session(name)

    def test_crlf_plan_exports_without_duplicate_carriage_returns(self):
        out = self.scratch / "crlf-report"; out.mkdir()
        raw = "- [ ] **X-01 — Original procedure.**\r\n  Second paragraph.\r\n".encode("utf-8")
        procedures = w.entries(raw)
        manifest = {**self.manifest(), "procedures": procedures}
        w.write(out / "manifest.json", manifest)
        summary = w.report(out)
        self.assertEqual(summary["counts"]["PENDING"], 1)
        self.assertFalse(summary["nativeAccepted"])
        self.assertEqual(json.loads((out / "manifest.json").read_bytes())["procedures"], procedures)
        for name in ("report.md", "report.html"):
            data = (out / name).read_bytes()
            self.assertIn(b"Second paragraph.", data)
            self.assertNotIn(b"\r\r", data, "Exported procedures must retain ordinary line breaks on Windows")

    def test_ledger_changes_are_detected(self):
        out=self.scratch / "ledger";out.mkdir()
        w.append(out,{"kind":"native","receipt":self.row()})
        self.assertEqual(len(w.ledger(out)),1)
        path=out / "evidence.jsonl"
        row=json.loads(path.read_text());row["receipt"]["detail"]="changed"
        path.write_text(json.dumps(row)+"\n")
        with self.assertRaises(ValueError): w.ledger(out)

    def test_concurrent_writer_refused_and_lock_released(self):
        out=self.scratch / "locking";out.mkdir()
        with w.session_lock(out):
            with self.assertRaises(ValueError):
                with w.session_lock(out): pass
        with w.session_lock(out): self.assertTrue((out / ".collector-lock").exists())
        self.assertFalse((out / ".collector-lock").exists())

    def test_collect_is_atomic_on_gap_and_idempotent_on_repeat(self):
        out=self.scratch / "collect";out.mkdir()
        m={**self.manifest(),"procedures":[{"id":"X-01","procedure":"Keep","supportingChecks":[],"humanConfirmationRequired":True}]}
        w.write(out / "manifest.json",m)
        path=out / "input.html"
        path.write_text(w.PREFIX+json.dumps(self.row())+"\n"+w.PREFIX+json.dumps({**self.row(),"sequence":3,"check":"overview","status":"PASS"}))
        with self.assertRaises(ValueError): w.collect(out,m,path)
        self.assertEqual(w.ledger(out),[])
        path.write_text(w.PREFIX+json.dumps(self.row()))
        self.assertEqual(w.collect(out,m,path),1)
        self.assertEqual(w.collect(out,m,path),0)
        self.assertEqual(len(w.ledger(out)),1)

    def test_manual_pass_requires_confirmation_and_keeps_fail_history(self):
        from types import SimpleNamespace
        out=self.scratch / "manual";out.mkdir()
        m={**self.manifest(),"packages":[],"procedures":[{"id":"X-01","procedure":"Keep","supportingChecks":[],"humanConfirmationRequired":True}]}
        w.write(out / "manifest.json",m);proof=out / "proof.txt";proof.write_text("evidence")
        args=SimpleNamespace(id="X-01",result="PASS",note="Native confirmed",tester="tester/device",environment="hashes/scale",confirm_native=False,evidence=[proof])
        with self.assertRaises(ValueError): w.manual(out,m,args)
        args.result="FAIL";w.manual(out,m,args)
        args.result="PASS";args.confirm_native=True;w.manual(out,m,args)
        result=w.report(out)
        self.assertEqual(result["counts"]["PASS"],1)
        self.assertEqual([r["result"] for r in result["history"]],["FAIL","PASS"])
        self.assertTrue(result["nativeAccepted"])

    def test_truncated_or_malformed_native_receipt_is_not_accepted(self):
        for text in (w.PREFIX+'{"session":',w.PREFIX+'[]'):
            with self.assertRaises(ValueError): w.receipts(text.encode())

if __name__ == "__main__": unittest.main()
