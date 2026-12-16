"""Current curated coverage preserves every historical native source hash."""
from pathlib import Path
import json,re,unittest
ROOT=Path(__file__).resolve().parents[1]
NEW={'event.oathtakers_all_oaths_complete','event.player_is_rich_event','event.more_men','event.bowyer_crafts_masterwork','event.houndmaster_tames_wolf','event.jousting_tournament'}

class Coverage075(unittest.TestCase):
    def test_current_inventory_and_exact_native_sources(self):
        historical=json.loads((ROOT/'coverage/vanilla-stories-0.5.9.json').read_text())
        current=json.loads((ROOT/'coverage/vanilla-stories-0.7.5.json').read_text())
        self.assertEqual((historical['version'],historical['included_count']),('0.5.9',139))
        self.assertEqual((current['version'],current['included_count'],current['inventory_count']),('0.7.5',145,427))
        self.assertEqual(len(current['rows']),427)
        self.assertEqual(sum(row['status']=='included' for row in current['rows']),145)
        changed=set()
        for old,new in zip(historical['rows'],current['rows']):
            if old['event_id'] in NEW:
                changed.add(old['event_id']);self.assertEqual(new['status'],'included')
                old={key:value for key,value in old.items() if key not in ('status','reason')}
                new={key:value for key,value in new.items() if key not in ('status','reason')}
            self.assertEqual(old,new)
        self.assertEqual(changed,NEW)

    def test_catalogue_matches_current_inventory(self):
        source=(ROOT/'mod/dynamic_character_dossier/integration/vanilla_memories_catalogue.nut').read_text()
        ids=re.findall(r'EventID\s*=\s*"([^"]+)"',source)
        inventory=json.loads((ROOT/'coverage/vanilla-stories-0.7.5.json').read_text())
        self.assertEqual(len(ids),145);self.assertEqual(len(set(ids)),145)
        self.assertEqual(set(ids),{row['event_id'] for row in inventory['rows'] if row['status']=='included'})
        self.assertIn('vanilla-stories-0.7.5.json',(ROOT/'tools/extract-vanilla-stories.py').read_text())

if __name__=='__main__':unittest.main()
