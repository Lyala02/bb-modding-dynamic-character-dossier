"""Distribution faults: debug switches, foreign trees and non-runtime files."""
from pathlib import Path
import importlib.util
import shutil
import uuid
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('packaging',ROOT/'tools/package.py')
package=importlib.util.module_from_spec(spec);spec.loader.exec_module(package)

class Safety(unittest.TestCase):
    def setUp(self):
        self.root=ROOT/'artifacts/packages'/('package-fault-'+uuid.uuid4().hex);self.root.mkdir(parents=True)
    def tearDown(self):
        assert self.root.resolve().is_relative_to((ROOT/'artifacts').resolve())
        shutil.rmtree(self.root)
    def test_normal_payload_has_all_test_switches_off(self):
        package.check_normal(package.payload())
    def test_enabled_testing_is_refused(self):
        files=package.payload();key=('dynamic_character_dossier' if package.IS_DCD else 'narrative_expansion_stage1')+'/test_config.nut'
        files[key]=files[key].replace(b'TestMode = false',b'TestMode = true')
        with self.assertRaisesRegex(ValueError,'switches OFF'):package.check_normal(files)
    def test_foreign_runtime_tree_is_refused(self):
        root=self.root;name='narrative_expansion_stage1' if package.IS_DCD else 'dynamic_character_dossier'
        (root/name).mkdir();(root/name/'foreign.nut').write_bytes(b'local x=1;')
        with self.assertRaisesRegex(ValueError,'Unexpected'):package.payload(root)
    def test_private_or_compiled_payload_is_refused(self):
        root=self.root;(root/'scripts').mkdir();(root/'scripts/private.sav').write_bytes(b'private')
        with self.assertRaisesRegex(ValueError,'Unexpected'):package.payload(root)
    def test_output_rejects_workspace_escape_and_container_root(self):
        for target in (ROOT/'artifacts/../outside-packages',ROOT/'artifacts/packages'):
            with self.subTest(target=target),self.assertRaisesRegex(ValueError,'escaped'):
                package.package_destination('preview',target)
    def test_explicit_output_preserves_an_existing_directory(self):
        marker=self.root/'preserved.txt';marker.write_bytes(b'original build evidence')
        with self.assertRaisesRegex(ValueError,'fresh'):
            package.package_destination('preview',self.root)
        self.assertEqual(marker.read_bytes(),b'original build evidence')
    def test_explicit_fresh_output_stays_inside_own_package_tree(self):
        target=ROOT/'artifacts/packages'/('new-'+uuid.uuid4().hex)
        self.assertEqual(package.package_destination('preview',target),target.resolve())
        self.assertFalse(target.exists())

if __name__=='__main__':unittest.main(verbosity=2)
