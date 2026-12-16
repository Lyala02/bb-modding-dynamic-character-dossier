"""Fault contracts for browser evidence and contained reference extraction."""
import copy
import importlib.util
from pathlib import Path
import shutil
import unittest
import uuid

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("browser_workflow", ROOT / "tools/browser-workflow.py")
workflow = importlib.util.module_from_spec(spec)
spec.loader.exec_module(workflow)

class BrowserWorkflowContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.scratch = ROOT / "artifacts/browser-tests" / ("unit-" + uuid.uuid4().hex)
        cls.scratch.mkdir(parents=True)

    @classmethod
    def tearDownClass(cls):
        resolved = cls.scratch.resolve()
        if not resolved.is_relative_to((ROOT / "artifacts/browser-tests").resolve()):
            raise ValueError("Unsafe fixture cleanup")
        shutil.rmtree(resolved)

    def test_output_cannot_escape_checkout(self):
        with self.assertRaises(ValueError):
            workflow.fresh_output(ROOT.parent / "browser-test-escape")

    def test_output_cannot_touch_runtime_or_checkout_root(self):
        for path in (ROOT, ROOT / "mod/browser-test", ROOT / "artifacts/browser-tests"):
            with self.assertRaises(ValueError):
                workflow.fresh_output(path)

    def test_partial_evidence_cannot_be_overwritten(self):
        fixture = self.scratch / "interrupted"
        fixture.mkdir()
        (fixture / "browser.log").write_text("Interrupted evidence", encoding="utf-8")
        with self.assertRaises(ValueError):
            workflow.fresh_output(fixture)

    def test_archive_cannot_overwrite_neighboring_repo_files(self):
        for name in ("ui/../../tools/a.py", "../outside", "/absolute", "C:/outside", "ui\\..\\..\\outside"):
            with self.assertRaises(ValueError):
                workflow.destination(self.scratch / "reference", name)

    def test_nested_native_reference_is_allowed(self):
        self.assertEqual(workflow.destination(self.scratch, "ui/controls/button.js"), self.scratch / "ui/controls/button.js")

    def test_empty_or_duplicate_event_export_is_rejected(self):
        for rows in ([], [{"id":"x","choices":[]}], [{"id":"x","choices":[1]},{"id":"x","choices":[1]}]):
            with self.assertRaises(ValueError):
                workflow.valid_catalogue(rows, "events")

    def test_missing_id_is_rejected(self):
        with self.assertRaises(ValueError):
            workflow.valid_catalogue([{"Name":"Missing ID"}], "catalogue")

    def test_rendered_case_cannot_claim_native_acceptance(self):
        report = self.valid_report()
        self.assertTrue(workflow.accepted_browser(report))
        report["nativeGameplayAccepted"] = True
        self.assertFalse(workflow.accepted_browser(report))

    @staticmethod
    def valid_report():
        return {"status":"passed", "plannedCases":["a","b"], "cases":[{"name":"a","status":"passed","checks":1},{"name":"b","status":"passed","checks":2}], "runtimeErrors":[], "missingAssets":[], "nativeGameplayAccepted":False}

    def test_missing_or_duplicate_case_cannot_pass(self):
        for cases in ([self.valid_report()["cases"][0]], [self.valid_report()["cases"][0]] * 2):
            report = self.valid_report()
            report["cases"] = cases
            self.assertFalse(workflow.accepted_browser(report))

    def test_failed_case_and_zero_assertions_cannot_pass(self):
        for field, value in (("status","failed"),("checks",0),("checks",True)):
            report = self.valid_report()
            report["cases"][0][field] = value
            self.assertFalse(workflow.accepted_browser(report))

    def test_missing_asset_or_javascript_error_cannot_pass(self):
        for key in ("missingAssets", "runtimeErrors"):
            report = self.valid_report()
            report[key] = ["Regression"]
            self.assertFalse(workflow.accepted_browser(report))

    def test_runtime_edit_changes_tested_source_identity(self):
        project = self.scratch / "identity"
        (project / "mod").mkdir(parents=True)
        path = project / "mod/supplied.nut"
        path.write_text("before", encoding="utf-8")
        before = workflow.source_manifest(project)
        path.write_text("after", encoding="utf-8")
        self.assertNotEqual(before, workflow.source_manifest(project))

    def test_html_report_escapes_diagnostic_text(self):
        out = self.scratch / "html"
        out.mkdir()
        workflow.write_json(out / "browser-report.json", {"cases":[{"name":"<script>bad()</script>","status":"failed"}]})
        workflow.render_report(out, {"status":"failed", "error":"<img src=x onerror=bad()>"})
        text = (out / "report.html").read_text(encoding="utf-8")
        self.assertNotIn("<script>bad()", text)
        self.assertIn("&lt;script&gt;", text)

if __name__ == "__main__":
    unittest.main(verbosity=2)
