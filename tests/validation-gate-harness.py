"""Current aggregate, reviewed delta and version/evidence refusal regressions."""
import copy
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


def module(name, relative):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


gate = module("gate_contracts", "tools/validate.py")
contracts = module("canonical_contracts", "tests/contract-compare.py")
browser = module("browser_contracts", "tools/browser-workflow.py")
accepted_output = module("output_contracts", "tools/validation-result.py").accepted_output


class CurrentGate(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        for name, value in {"SQ": "DCD_SQ", "NODE": "DCD_NODE", "REFERENCE": "DCD_REFERENCE",
                            "HONOURS_REFERENCE": "DCD_HONOURS_REFERENCE", "NARRATIVE": "DCD_NARRATIVE_PROJECT",
                            "GAME": "DCD_GAME_DATA"}.items():
            setattr(gate, name, Path(os.environ[value]).resolve())
        gate.PRIVATE = Path(os.environ["DCD_VALIDATION_OUTPUT"])
        gate.BOOTSTRAP = gate.PRIVATE / "bootstrap.nut"
        gate.RESULTS = gate.PRIVATE / "logs"

    def test_public_source_fingerprint_needs_no_repository_and_ignores_local_output(self):
        with tempfile.TemporaryDirectory(prefix="source snapshot ") as scratch:
            root = Path(scratch)
            runtime = root / "mod/runtime.nut"
            test = root / "tests/case.txt"
            note = root / "README.md"
            for path, content in ((runtime, b"runtime\r\n"), (test, b"fixture\r\n"), (note, b"help\n")):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
            initial = gate.source_state(root)
            self.assertEqual(set(initial["source_files"]), {"mod/runtime.nut", "tests/case.txt", "README.md"})
            for local in (root / "artifacts/receipt.json", root / "tests/__pycache__/case.pyc"):
                local.parent.mkdir(parents=True)
                local.write_bytes(b"ignored")
            self.assertEqual(gate.source_state(root), initial)
            test.write_bytes(b"fixture\n")
            changed = gate.source_state(root)
            self.assertNotEqual(changed["source_sha256"], initial["source_sha256"])
            self.assertEqual(changed["mod_source_sha256"], initial["mod_source_sha256"])
            runtime.write_bytes(b"runtime\n")
            self.assertNotEqual(gate.source_state(root)["mod_source_sha256"], initial["mod_source_sha256"])

    def test_all_original_aggregate_entries_remain_registered_once(self):
        historical = json.loads((ROOT / "tests/fixtures/aggregate-0.14.11-suites.json").read_text())
        names = [spec["name"] for spec in gate.suite_specs()]
        self.assertEqual(len(names), len(set(names)))
        self.assertEqual(len(historical["suites"]), 169)
        self.assertTrue(set(historical["suites"]).issubset(names))

    def test_every_focused_command_uses_exact_aggregate_specification(self):
        specs = gate.suite_specs()
        for spec in specs:
            with self.subTest(suite=spec["name"]):
                self.assertEqual(gate.select_suites(specs, spec["name"]), [spec])
        self.assertEqual(gate.select_suites(specs), specs)
        self.assertTrue(all(spec["name"].startswith("syntax-") for spec in gate.select_suites(specs, "syntax")))
        with self.assertRaises(ValueError):
            gate.select_suites(specs, "not-a-suite")

    def test_native_memories_share_explicit_reference_arguments(self):
        names = {"058-vanilla-memories-harness", "059-vanilla-stories-harness", "075-vanilla-memories-harness",
                 "060-native-teaching-harness", "audit-060-native-owner-harness"}
        for spec in gate.suite_specs():
            if spec["name"] in names:
                self.assertEqual(Path(spec["command"][-1]), gate.MEMORIES_REFERENCE)
                self.assertIn(gate.MEMORIES_REFERENCE, spec["references"])
                self.assertTrue(spec["expected"])

    def test_declared_version_bump_passes_real_preload_and_registration_mismatches_fail(self):
        original = (ROOT / "mod/scripts/!mods_preload/mod_dynamic_character_dossier.nut").read_text(encoding="utf-8")
        import re
        bumped = re.sub(r'Version = "[0-9.]+"', 'Version = "9.8.7"', original, count=1)
        variants = {"declaration": bumped,
                    "hooks": bumped.replace('::DynamicCharacterDossier.ID, ::DynamicCharacterDossier.Version,',
                                              '::DynamicCharacterDossier.ID, "0.0.0",', 1),
                    "msu": bumped.replace('::MSU.Class.Mod(D.ID, D.Version,', '::MSU.Class.Mod(D.ID, "0.0.0",', 1)}
        with tempfile.TemporaryDirectory(prefix="version-") as scratch:
            root = Path(scratch)
            preload = root / "mod/scripts/!mods_preload/mod_dynamic_character_dossier.nut"
            preload.parent.mkdir(parents=True)
            for name, source in variants.items():
                preload.write_text(source, encoding="utf-8")
                run = subprocess.run([str(gate.SQ), str(ROOT / "tests/save-queue-harness.nut"), str(root)],
                                     cwd=ROOT, capture_output=True, text=True, encoding="utf-8", timeout=30)
                output = run.stdout + run.stderr
                self.assertEqual(accepted_output(run.returncode, output, r"PASS \d+ save queue checks"), name == "declaration", output)

    def test_reviewed_brief_delta_cannot_hide_fact_catalogue_or_codec_changes(self):
        before = contracts.accepted_contracts(with_careers=False)
        actual = contracts.accepted_contracts()
        contracts.assert_canonical_unchanged(before, actual)
        for path in (("composedBattle", "Counters", "kills"), ("composedBattle", "History", 0, "Day"),
                     ("archive", "codecContract", "sha256"), ("fresh", "History", 0, "BriefText")):
            changed = copy.deepcopy(actual)
            parent = changed
            for key in path[:-1]:
                parent = parent[key]
            parent[path[-1]] = "unreviewed mutation"
            with self.assertRaises(AssertionError):
                contracts.assert_canonical_unchanged(before, changed)
        changed = copy.deepcopy(actual)
        changed["catalogue"].pop(next(iter(changed["catalogue"])))
        with self.assertRaises(AssertionError):
            contracts.assert_canonical_unchanged(before, changed)

    def test_delta_refuses_unreviewed_paths_duplicates_and_stale_baselines(self):
        delta = json.loads(contracts.BRIEF_DELTA.read_text(encoding="utf-8"))
        with tempfile.TemporaryDirectory(prefix="brief-") as scratch:
            target = Path(scratch) / "delta.json"
            for mode in ("numeric", "duplicate", "stale", "omitted"):
                value = copy.deepcopy(delta)
                if mode == "numeric":
                    value["changes"][0]["path"][-1] = "Day"
                elif mode == "duplicate":
                    value["changes"][1] = value["changes"][0]
                elif mode == "stale":
                    value["baseline_sha256"] = "changed"
                else:
                    value["changes"].pop()
                target.write_text(json.dumps(value), encoding="utf-8")
                with patch.object(contracts, "BRIEF_DELTA", target), self.assertRaises(AssertionError):
                    contracts.accepted_contracts()

    def test_current_browser_evidence_requires_exact_plan_fit_and_positive_cases(self):
        plan = json.loads((ROOT / "tests/browser/current-plan.json").read_text())
        valid = {"suite": plan["suite"], "plannedCases": plan["cases"], "status": "passed",
                 "cases": [{"name": name, "status": "passed", "checks": 1} for name in plan["cases"]],
                 "chronicleFit": [{}] * plan["chronicleConfigurations"], "runtimeErrors": [], "missingAssets": [],
                 "nativeGameplayAccepted": False}
        self.assertTrue(browser.accepted_browser(valid, "current-critic"))
        for mode in ("partial", "self-advertised-subset", "duplicate", "zero", "failed", "asset", "error", "native", "fit", "legacy"):
            value = copy.deepcopy(valid)
            if mode in ("partial", "self-advertised-subset"):
                value["cases"].pop()
                if mode == "self-advertised-subset":
                    value["plannedCases"].pop()
            elif mode == "duplicate":
                value["cases"][1] = value["cases"][0]
            elif mode == "zero":
                value["cases"][0]["checks"] = 0
            elif mode == "failed":
                value["cases"][0]["status"] = "failed"
            elif mode == "asset":
                value["missingAssets"] = ["missing"]
            elif mode == "error":
                value["runtimeErrors"] = ["error"]
            elif mode == "native":
                value["nativeGameplayAccepted"] = True
            elif mode == "fit":
                value["chronicleFit"].pop()
            else:
                value["suite"] = "legacy"
            self.assertFalse(browser.accepted_browser(value, "current-critic"), mode)


if __name__ == "__main__":
    unittest.main(verbosity=2)
