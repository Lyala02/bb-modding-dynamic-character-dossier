"""Real ZIP round trips and failure safety; no BB runtime imitation."""
import importlib.util
import tempfile
import unittest
import zipfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("package", Path(__file__).resolve().parents[1] / "tools/normalize-package.py")
package = importlib.util.module_from_spec(spec)
spec.loader.exec_module(package)


class Package(unittest.TestCase):
    def test_reproducible_zip_and_unchanged_binary_payloads(self):
        package.ARTIFACTS.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=package.ARTIFACTS) as directory:
            files = {"scripts/test.nut": b"local value=1;\r\n", "gfx/test.png": bytes(range(256))}
            paths = [Path(directory) / "first.zip", Path(directory) / "second.zip"]
            for index, path in enumerate(paths):
                with zipfile.ZipFile(path, "w") as archive:
                    for name in list(files)[::1 if index == 0 else -1]:
                        info = zipfile.ZipInfo(name, (2000 + index, 1, 1, 0, 0, 0))
                        archive.writestr(info, files[name])
                package.normalize(path)
                with zipfile.ZipFile(path) as archive:
                    self.assertEqual({name: archive.read(name) for name in archive.namelist()}, files)
            self.assertEqual(paths[0].read_bytes(), paths[1].read_bytes())

    def test_unsafe_member_does_not_replace_existing_archive(self):
        with tempfile.TemporaryDirectory(dir=package.ARTIFACTS) as directory:
            path = Path(directory) / "bad.zip"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("../outside.nut", b"no")
            before = path.read_bytes()
            with self.assertRaisesRegex(ValueError, "Unsafe"):
                package.normalize(path)
            self.assertEqual(path.read_bytes(), before)

    def test_nonartifact_input_is_refused_without_changes(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "unrelated.zip"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("file", b"unchanged")
            before = path.read_bytes()
            with self.assertRaisesRegex(ValueError, "artifact"):
                package.normalize(path)
            self.assertEqual(path.read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
