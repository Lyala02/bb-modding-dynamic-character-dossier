"""Output evidence must not turn a caught exit-zero Squirrel error into a pass."""
import runpy
import unittest
from pathlib import Path

accepted = runpy.run_path(str(Path(__file__).resolve().parents[1] / "tools/validation-result.py"))["accepted_output"]


class Evidence(unittest.TestCase):
    def test_exit_zero_failure_followed_by_success_rejects(self):
        self.assertFalse(accepted(0, "FAIL unexpected exception in native.call\nPASS 9 checks\n", r"PASS \d+ checks"))

    def test_stderr_style_marker_after_success_rejects(self):
        self.assertFalse(accepted(0, "PASS 9 checks\nFAIL: corrupt input was accepted\n", r"PASS \d+ checks"))

    def test_native_vm_error_rejects(self):
        self.assertFalse(accepted(0, "AN ERROR HAS OCCURRED [null]\nPASS 9 checks\n", r"PASS \d+ checks"))

    def test_process_failure_rejects_even_with_pass(self):
        self.assertFalse(accepted(1, "PASS 9 checks\n", r"PASS \d+ checks"))

    def test_missing_expected_marker_rejects(self):
        self.assertFalse(accepted(0, "PASS 9 unrelated checks\n", r"PASS \d+ checks"))

    def test_real_success_and_syntax_only_success_accept(self):
        self.assertTrue(accepted(0, "PASS 9 checks\n", r"PASS \d+ checks"))
        self.assertTrue(accepted(0, "", None))


if __name__ == "__main__":
    unittest.main()
