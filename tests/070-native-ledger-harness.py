from pathlib import Path
import importlib.util,json,unittest
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('ledger070',ROOT/'tools/native-070-ledger.py');L=importlib.util.module_from_spec(spec);spec.loader.exec_module(L)
class Ledger(unittest.TestCase):
    def setUp(self):
        self.manifest=dict(schema=1,mode='dcd',required_cases=L.DCD_CASES,session='synthetic-ledger',identity='fixture-identity',token='synthetic-not-a-live-token',driver='fixture-hash',packages={})
    def row(self,sequence=1,case=None):return dict(session=self.manifest['session'],identity=self.manifest['identity'],token=self.manifest['token'],driver=self.manifest['driver'],sequence=sequence,check=case or L.DCD_CASES[0],status='PASS',detail='Synthetic ledger validator fixture; no gameplay claim.',epoch=1,uid=1)
    def encode(self,rows):return ('<p>'+''.join('[AGENT070_JSON] '+json.dumps(row) for row in rows)+'</p>[AGENT070] NATIVE_RUN_END assertions='+str(len(rows))+' checks=10').encode()
    def test_missing_cases_cannot_accept(self):self.assertFalse(L.collect(self.manifest,self.encode([self.row()]))['all_mechanical_cases_passed'])
    def test_all_prefixes_on_one_html_line(self):self.assertTrue(L.collect(self.manifest,self.encode([self.row(i+1,case) for i,case in enumerate(L.DCD_CASES)]))['all_mechanical_cases_passed'])
    def test_foreign_binding_rejected(self):
        for key in ['session','identity','token','driver']:
            row=self.row();row[key]='foreign'
            with self.assertRaises(ValueError):L.collect(self.manifest,self.encode([row]))
    def test_unknown_duplicate_sequence_rejected(self):
        for rows in [[self.row(2)],[self.row(case='unknown')],[self.row(),self.row(2)]]:
            with self.assertRaises(ValueError):L.collect(self.manifest,self.encode(rows))
    def test_no_human_approval_from_receipts(self):self.assertEqual(L.collect(self.manifest,self.encode([self.row()]))['human_visual_review'],'pending')
    def test_075_contract_requires_every_new_case(self):
        for mode,cases in [('dcd',L.DCD_075_CASES),('paired',L.PAIRED_075_CASES)]:
            self.manifest.update(mode=mode,contract='0.7.5',required_cases=cases)
            rows=[self.row(i+1,case) for i,case in enumerate(cases)]
            self.assertTrue(L.collect(self.manifest,self.encode(rows))['all_mechanical_cases_passed'])
            self.assertFalse(L.collect(self.manifest,self.encode(rows[:-1]))['all_mechanical_cases_passed'])
        self.assertEqual((len(L.DCD_075_CASES),len(L.PAIRED_075_CASES)),(29,82))
    def test_unknown_or_incomplete_075_contract_rejected(self):
        self.manifest['contract']='0.7.7'
        with self.assertRaises(ValueError):L.collect(self.manifest,self.encode([]))
        self.manifest['contract']='0.7.5'
        with self.assertRaises(ValueError):L.collect(self.manifest,self.encode([]))
    def test_errors_and_missing_completion_block_acceptance(self):
        raw=self.encode([self.row(i+1,case) for i,case in enumerate(L.DCD_CASES)])
        for broken in [raw.split(b'[AGENT070] NATIVE_RUN_END')[0],raw+b'<div class="row error">Script error</div>',raw+b'[AGENT070] FAIL native fixture']:
            self.assertFalse(L.collect(self.manifest,broken)['all_mechanical_cases_passed'])
    def test_076_contract_requires_new_earned_rewards_and_all_twenty_scenes(self):
        for mode,cases in [('dcd',L.DCD_076_CASES),('paired',L.PAIRED_076_CASES)]:
            self.manifest.update(mode=mode,contract='0.7.6',required_cases=cases)
            rows=[self.row(i+1,case) for i,case in enumerate(cases)]
            self.assertTrue(L.collect(self.manifest,self.encode(rows))['all_mechanical_cases_passed'])
            self.assertFalse(L.collect(self.manifest,self.encode(rows[:-1]))['all_mechanical_cases_passed'])
            self.assertEqual(len(cases),len(set(cases)))
        self.assertEqual((len(L.DCD_076_CASES),len(L.PAIRED_076_CASES)),(35,117))
        self.assertEqual(len(L.ROAD_076_KEYS),20)
if __name__=='__main__':unittest.main()
