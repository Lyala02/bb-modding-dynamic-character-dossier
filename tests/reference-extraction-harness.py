"""Native reference members survive long Windows checkout paths safely."""
import importlib.util
from pathlib import Path
import shutil
import unittest
import uuid

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("reference_extraction", ROOT / "tools/extract-reference.py")
extractor = importlib.util.module_from_spec(spec)
spec.loader.exec_module(extractor)


class ReferenceExtraction(unittest.TestCase):
    def setUp(self):
        self.scratch = ROOT / "artifacts/reference" / ("fault-" + uuid.uuid4().hex)
        self.scratch.mkdir(parents=True)

    def tearDown(self):
        resolved = self.scratch.resolve()
        if not resolved.is_relative_to((ROOT / "artifacts/reference").resolve()):
            raise ValueError("Unsafe reference fixture cleanup")
        shutil.rmtree(extractor.io_path(resolved))

    def test_actual_native_member_in_long_checkout(self):
        member = "ui/screens/tactical/modules/tactical_combat_result_screen/tactical_combat_result_screen_statistics_panel.css"
        base = self.scratch / ("long-checkout-" + "x" * 90) / "vanilla"
        destination = extractor.target(base, member)
        self.assertGreater(len(str(destination)), 260)
        data = b"/* native UI fixture */\r\n"
        extractor.io_path(destination).write_bytes(data)
        self.assertEqual(extractor.io_path(destination).read_bytes(), data)

    def test_native_source_suffix_preserves_bytes(self):
        destination = extractor.target(self.scratch, "scripts/states/world_state.cnut")
        extractor.io_path(destination.with_suffix(".nut")).write_text("return true;\n", encoding="utf-8")
        self.assertEqual(destination.with_suffix(".nut").read_bytes(), b"return true;\r\n" if __import__("os").name == "nt" else b"return true;\n")

    def test_archive_traversal_refuses_before_writing(self):
        for member in ("../outside", "ui/../../outside", "ui\\..\\outside", "/outside", "C:/outside"):
            with self.subTest(member=member), self.assertRaises(ValueError):
                extractor.target(self.scratch, member)
        self.assertEqual(list(self.scratch.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
