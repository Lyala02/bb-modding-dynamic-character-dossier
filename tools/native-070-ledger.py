"""Validate private source-bound 0.7 driver assertions without approving artwork."""
from pathlib import Path
import argparse, hashlib, html, json, re
ROOT=Path(__file__).resolve().parents[1]
DCD_CASES=['api_outcomes','api_stale_handles','api_archives','api_roundtrip','api_rollback','apoc_four_deeds','apoc_split_deeds','apoc_arena_excluded','apoc_unique_recipient','apoc_terminal_loss','apoc_passive','apoc_selection','unwritten_melee','unwritten_ranged','unwritten_multistrike','unwritten_cost','unwritten_exclusions','unwritten_expiry','unwritten_invalid','unwritten_protection','unwritten_reset','apoc_obituary','apoc_reload','existing_distinctions','native_ui']
PAIRED_CASES=DCD_CASES+['story_sword_choices','story_sword_failure','story_chronicler_choices','story_chronicler_failure','story_delays','story_candidate_freeze','story_interruption','story_pack_toggle','story_aftermath','sword_original_identity','sword_owner_stats','sword_other_wielder','sword_other_weapon','sword_rename','sword_stash_trade','sword_master_death','sword_reload','echo_single_twice','echo_split','echo_swing_twice','echo_mixed_overlap','echo_shield','echo_misses','echo_empty_primary','echo_new_occupants','echo_allies_terrain','echo_reactions','echo_no_recursion','echo_native_credit','echo_berserk','echo_viper','echo_frenzy','echo_refund_overflow','echo_refund_immediate','echo_refund_turn_reset','stance_movement','stance_displacement','stance_disarm_death','stance_stun_zoc','stance_battle_reset','balance_freeze']
DCD_075_CASES=DCD_CASES+['native_wages_075','native_crafts_075','native_joust_075','native_memory_reload_075']
PAIRED_075_CASES=PAIRED_CASES+DCD_075_CASES[len(DCD_CASES):]+['ritual_gates_075','ritual_fixed_offer_075','ritual_leave_075','ritual_native_price_075','ritual_inheritance_075','ritual_progression_075','ritual_memories_075','ninth_watch_075','ninth_heartbeat_075','ninth_ui_075','ritual_reload_075','ritual_guardrails_075']
REWARD_076_CASES=['story_reward_api_076','story_reward_native_point_076','story_reward_conditions_076','story_reward_ui_076','story_reward_reload_076','story_reward_rollback_076']
DCD_076_CASES=DCD_075_CASES+REWARD_076_CASES
ROAD_076_KEYS=['swim','stone','onion','copper','verse','letter','dice','mire','password','brawl','red_book','fencing','bell','watchman','grave_sword','tollhouse','sins','dead_pay','kiln','lost_road']
PAIRED_076_CASES=PAIRED_075_CASES+REWARD_076_CASES+['road_'+key+'_076' for key in ROAD_076_KEYS]+['road_scheduler_076','road_saved_rolls_076','road_guardrails_076','road_perk_learning_076','road_watchman_progression_076','road_equipment_076','road_chronicle_076','road_reload_076','road_rollback_076']
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def collect(manifest,raw):
    if manifest.get('schema')!=1 or manifest.get('mode') not in ('dcd','paired'):raise ValueError('Invalid driver manifest')
    contract=manifest.get('contract','0.7.0')
    contracts={'0.7.0':(DCD_CASES,PAIRED_CASES),'0.7.5':(DCD_075_CASES,PAIRED_075_CASES),'0.7.6':(DCD_076_CASES,PAIRED_076_CASES)}
    if contract not in contracts:raise ValueError('Unknown native case contract')
    required=contracts[contract][0 if manifest['mode']=='dcd' else 1]
    if manifest.get('required_cases')!=required:raise ValueError('Driver required-case contract differs')
    decoder=json.JSONDecoder();text=html.unescape(raw.decode('utf-8-sig'));rows=[];seen=set();last=0
    for match in re.finditer(r'\[AGENT070_JSON\]\s*',text):
        row,_=decoder.raw_decode(text,match.end())
        if set(row)!={'session','identity','token','driver','sequence','check','status','detail','epoch','uid'}:raise ValueError('Invalid native assertion fields')
        if any(row[key]!=manifest[key] for key in ('session','identity','token','driver')):raise ValueError('Foreign session/build/driver assertion')
        if type(row['sequence']) is not int or row['sequence']!=last+1:raise ValueError('Noncontiguous native sequence')
        if type(row['epoch']) is not int or row['epoch']<1 or type(row['uid']) is not int or row['uid']<1:raise ValueError('Unbound native epoch/UID')
        if row['check'] not in required or row['check'] in seen or row['status'] not in ('PASS','FAIL'):raise ValueError('Unknown/duplicate native case')
        if not isinstance(row['detail'],str) or not 1<=len(row['detail'])<=1024:raise ValueError('Invalid native assertion detail')
        seen.add(row['check']);last=row['sequence'];rows.append({key:row[key] for key in ('check','status','detail','epoch','uid')})
    missing=[case for case in required if case not in seen]
    log_errors=bool(re.search(r'class=[\"\']row (?:error|critical)[\"\']',text)) or '[AGENT070] FAIL ' in text
    completed=bool(re.search(r'\[AGENT070\] NATIVE_RUN_END assertions='+str(len(rows))+r' checks=\d+',text))
    return {'schema':1,'session':manifest['session'],'mode':manifest['mode'],'driver':manifest['driver'],'packages':manifest['packages'],
        'all_mechanical_cases_passed':not missing and completed and not log_errors and all(row['status']=='PASS' for row in rows),
        'native_run_completed':completed,'native_log_errors':log_errors,'missing_cases':missing,'assertions':rows,
        'human_visual_review':'pending','scope':'Verified source-bound driver assertions; no human artwork approval or natural-pacing acceptance.'}
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--manifest',type=Path,required=True);parser.add_argument('--log',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
    if not args.output.resolve().is_relative_to(ROOT/'artifacts'):parser.error('Reports must stay private below this checkout artifacts')
    manifest=json.loads(args.manifest.read_text(encoding='utf-8'));source=Path(manifest['driver_path'])
    if digest(source)!=manifest['driver']:raise ValueError('Driver source differs from manifest')
    result=collect(manifest,args.log.read_bytes());args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
    print(('PASS' if result['all_mechanical_cases_passed'] else 'PENDING')+f" native070 {len(result['assertions'])} cases; missing {len(result['missing_cases'])}; human visuals pending")
if __name__=='__main__':main()
