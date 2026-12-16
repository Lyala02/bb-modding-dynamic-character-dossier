// Actual personal-record functions and boundary wrappers, installed MSU codec,
// native credited-kill collector and native obituary function. No game launch.
local root=vargv[0],checks=0,hooks={};
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
    if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
    return a==b;
}
::logInfo <- function(value){};::logWarning <- function(value){};::logError <- function(value){throw value;};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {Serialization={Version=100},SkillType={Injury=1,PermanentInjury=2,StatusEffect=4},FatalityType={None=0,Unconscious=1,Suicide=2,Decapitated=3,Devoured=4,Kraken=5}};
::isSteamBuild <- function(){return true;};::createColor <- function(value){return value;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/global.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/factions.nut");
::Const.Tactical <- {CombatResult={None=0,EnemyRetreated=1,EnemyDestroyed=2,PlayerRetreated=3,PlayerDestroyed=4}};
::Const.MoraleCheckType <- {Default=0};
::inherit <- function(path,value){return value;};
::isKindOf <- function(actor,kind){return "kind" in actor && actor.kind==kind;};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/player.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/special/stats_collector.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
function flags(){local result=clone ::tag_collection;result.m={};return result;}
::new <- function(path){return flags();};
::DynamicCharacterDossier <- {Loading=false,TestMode=false,CampaignEpoch=0,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,fn){
    local q={initMap=null,gatherBrothers=null,onActorKilled=null,add=null,setScreen=null,onHired=null,onSerialize=null,onDeserialize=null,getObituaryInfo=null,create=null,addFallen=null};
    hooks[path] <- q;fn(q);
}}};
foreach(file in ["core/store","core/milestones","core/personal_records","core/presentation","core/observations","core/memorial_archive","integration/characters","integration/combat_context","integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage","api"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,R=D.Records;
local fresh=S.newData(1,7,7,0,0,false),untouched=S.copy(fresh);
check(R.best(fresh)==null && R.notes(fresh).len()==0 && same(S.restore(fresh,1),untouched),"unobserved old shape remains byte-contract compatible");
check(!("PersonalRecords" in fresh),"read-only personal projection never initializes a supplement");
local zero=S.copy(fresh);
check(R.considerBest(zero,0,8,false,{Outcome="victory"}) && R.best(zero).Kills==0,"observed zero is distinct from unknown");
check(!R.considerBest(zero,0,9,true) && R.best(zero).Day==8 && !R.best(zero).Fatal,"ties retain the first date and fatal state");
check(R.considerBest(zero,6,10,false,{Outcome="withdrawal",Encounter="Old Watchtower"}),"strictly higher withdrawal best accepted");
local firstBest=S.copy(zero);
check(!R.considerBest(zero,5,11) && !R.considerBest(zero,6,12,true) && same(zero,firstBest),"lower or equal values do not rewrite saved context");
check(R.considerBest(zero,7,13,true,{Outcome="victory",Encounter="Broken Keep"}) && R.best(zero).Outcome=="unknown" && R.best(zero).Fatal,"fatal result never guesses the later company outcome");
local copiedBest=R.best(zero);copiedBest.Kills=999;
check(R.best(zero).Kills==7,"best projection is detached");
foreach(args in [[-1,14,false],[1.5,14,false],[1,0,false],[1,14,1]])
    check(rejects(function(){R.considerBest(zero,args[0],args[1],args[2]);}),"invalid observed best arguments rejected");
check(rejects(function(){R.considerBest(zero,9,14,false,{Outcome="invented"});}),"unknown outcome cannot enter canonical records");
local retained=S.newData(2,30,1,100,900,true);
S.record(retained,"notable_battle",{personalKills=10,battleResult="victory"},6);
check(R.best(retained)==null && !("PersonalRecords" in retained),"retained prose does not reconstruct a best-battle supplement");
check(R.considerBest(retained,3,30) && R.best(retained).Kills==3 && R.best(retained).Source=="observed","only a newly observed battle establishes the best");
for(local i=0;i<300;i++)S.record(retained,"anchor_test",{},31,{importance="anchor"});
check(R.best(retained).Kills==3,"explicit current best survives loss of retained source rows");
local notes=S.newData(4,1,1,0,0,false),counts=S.copy(notes.Counts),facts=S.copy(notes.Narrative),metrics=S.copy(notes.Counters);
local result=R.mutateNote(notes,"add",null,"Remember the fallen & [brothers] <plain>.",0,2);
check(result.Success && result.NoteID==1 && result.NotesRevision==1 && notes.PersonalRecords.NextNoteID==2,"first note gets stable ID and actor-global revision");
check(notes.History[0].DCDOwnedNote && notes.History[0].Importance==2 && notes.History[0].Day==2 && notes.History[0].Data.title=="Captain's note","owned notes use the dated anchor envelope");
check(same(notes.Counts,counts) && same(notes.Narrative,facts) && same(notes.Counters,metrics) && notes.AuthoredKeys.len()==0,"notes cannot create counts, narrative facts, medals or authored keys");
local projected=R.notes(notes);projected[0].Text="Changed copy";
check(R.notes(notes)[0].Text.find("Remember")==0,"note projection is detached");
local beforeInvalid=S.copy(notes);
check(!R.mutateNote(notes,"add",null,"Duplicate request",0,2).Success && same(notes,beforeInvalid),"CAS rejects repeated add without consuming an ID");
check(R.mutateNote(notes,"add",null,"Duplicate request",0,2).Reason=="revision_conflict","CAS failure exposes a stable recovery reason");
check(!R.mutateNote(notes,"edit",77,"Wrong row",1,3).Success && same(notes,beforeInvalid),"unknown stable note ID cannot change the chronicle");
check(R.mutateNote(notes,"edit",77,"Wrong row",1,3).Reason=="note_missing" && !("Reason" in R.mutateNote(notes,"add",null,"",1,3)),"missing-note recovery reason excludes invalid paragraph failures");
check(R.mutateNote(notes,"edit",1,notes.History[0].Data.text,1,3).Success && same(notes,beforeInvalid),"unchanged note text does not bump revision or edited day");
check(!R.mutateNote(notes,"edit",1,"An impossible earlier edit",1,1).Success && same(notes,beforeInvalid),"earlier edit date is rejected before mutation");
check(R.mutateNote(notes,"edit",1,"A revised paragraph.",1,4).Success && R.notes(notes)[0].Day==2 && R.notes(notes)[0].EditedDay==4 && notes.PersonalRecords.NotesRevision==2,"edit preserves original date and records the edit date");
local chronology=S.copy(notes);
check(R.mutateNote(chronology,"edit",1,"A later revision.",2,8).Success,"later edit advances the recorded edit date");
local chronologyBefore=S.copy(chronology);
check(!R.mutateNote(chronology,"edit",1,"A backward revision.",3,6).Success && same(chronology,chronologyBefore),"edit before the previous edit date rejects without changing text or revision");
check(R.mutateNote(chronology,"edit",1,"Another same-day revision.",3,8).Success && R.notes(chronology)[0].EditedDay==8,"multiple edits on the same campaign day remain valid");
check(R.mutateNote(notes,"delete",1,null,2,5).Success && R.notes(notes).len()==0 && notes.PersonalRecords.NextNoteID==2,"delete affects only the owned row and does not recycle IDs");
check(R.mutateNote(notes,"add",null,"A second note.",3,5).NoteID==2,"next add never reuses a deleted ID");
foreach(text in ["","   ","Two\nparagraphs","Carriage\rreturn","Tab\there","NUL"+format("%c",0),"DEL"+format("%c",127)]) {
    local saved=S.copy(notes);
    check(!R.mutateNote(notes,"add",null,text,notes.PersonalRecords.NotesRevision,6).Success && same(saved,notes),"invalid plain paragraph rejected without mutation");
}
local unicode="";for(local i=0;i<120;i++)unicode+="é";
check(unicode.len()==240 && R.mutateNote(notes,"add",null,unicode,notes.PersonalRecords.NotesRevision,6).Success,"240 UTF-8 bytes accepted without glyph-count confusion");
check(!R.mutateNote(notes,"add",null,unicode+"é",notes.PersonalRecords.NotesRevision,6).Success,"241-plus bytes rejected even below 240 glyphs");
function bytes(values){local result="";foreach(value in values)result+=format("%c",value);return result;}
foreach(text in [bytes([0x80]),bytes([0xc0,0xaf]),bytes([0xc2]),bytes([0xe0,0x80,0xaf]),bytes([0xed,0xa0,0x80]),
    bytes([0xf0,0x80,0x80,0xaf]),bytes([0xf4,0x90,0x80,0x80]),bytes([0xf5,0x80,0x80,0x80]),bytes([0xc2,0x85]),
    bytes([0xe2,0x80,0xa8]),bytes([0xe2,0x80,0xa9]),bytes([0xc2,0xa0]),bytes([0xef,0xbb,0xbf])]) {
    local saved=S.copy(notes);
    check(!R.mutateNote(notes,"add",null,text,notes.PersonalRecords.NotesRevision,6).Success && same(saved,notes),"invalid UTF-8, control, separator or blank Unicode paragraph rejected");
}
check(R.validText(bytes([0xf0,0x9f,0x9b,0xa1])) && R.validText("Капітан"),"valid supplementary emoji and non-Latin UTF-8 accepted");
while(R.notes(notes).len()<R.NoteLimit)check(R.mutateNote(notes,"add",null,"Retained note.",notes.PersonalRecords.NotesRevision,7).Success,"note capacity accepts available slots");
local full=S.copy(notes);
check(!R.mutateNote(notes,"add",null,"Thirteenth",notes.PersonalRecords.NotesRevision,8).Success && same(full,notes),"retained note cap rejects without evicting a note or consuming an ID");
check(R.mutateNote(notes,"delete",2,null,notes.PersonalRecords.NotesRevision,8).Success && R.mutateNote(notes,"add",null,"Slot reused, identity new.",notes.PersonalRecords.NotesRevision,8).NoteID==14,"deletion frees capacity but preserves monotonic identity");
local spoof=S.newData(5,1,1,0,0,false);
S.record(spoof,"captain_note",{noteID=77,text="External row",title="Captain's note"},2,{importance="anchor"});
local spoofBefore=S.copy(spoof);
check(R.notes(spoof).len()==0 && !R.mutateNote(spoof,"edit",77,"Attempt",0,3).Success && same(spoof,spoofBefore),"public type/data spoof is not an owned editable note");
check(R.mutateNote(spoof,"add",null,"Owned row",0,3).Success && spoof.History[0].Data.text=="External row","owned notes cannot overwrite a consumer row");
local corruptions=[function(d){d.PersonalRecords.Version=2;},function(d){d.PersonalRecords.NotesRevision=-1;},function(d){d.PersonalRecords.NextNoteID=1;},
    function(d){d.PersonalRecords.NextNoteID=1.5;},function(d){d.PersonalRecords.Actor <- function(){};},function(d){d.History[0].DCDOwnedNote=false;},
    function(d){d.History[0].Data.text="\n";},function(d){d.History[0].Data.editedDay <- 1;},function(d){d.History.push(S.copy(d.History[0]));}];
local valid= S.newData(6,1,1,0,0,false);R.mutateNote(valid,"add",null,"Saved note",0,2);
foreach(corrupt in corruptions){local bad=S.copy(valid);corrupt(bad);check(rejects(function(){S.restore(bad,6);}),"malformed optional personal records rejected during restore");}
local staleRevision=S.copy(valid);staleRevision.PersonalRecords.NotesRevision=0;
check(rejects(function(){S.restore(staleRevision,6);}),"saved revision cannot predate an allocated owned note");
local staleTrimmed=S.copy(staleRevision);staleTrimmed.History.clear();
check(rejects(function(){S.restore(staleTrimmed,6);}),"allocator and revision remain consistent even after every note was deleted or trimmed");
local invalidOld=S.copy(valid);delete invalidOld.RetentionVersion;invalidOld.PersonalRecords.Version=2;
invalidOld.History.push({Type="recruited",Day=1,Data={}});
local invalidOldBefore=S.copy(invalidOld);
check(rejects(function(){S.restore(invalidOld,6);}) && same(invalidOld,invalidOldBefore),"invalid optional restore cannot partially annotate legacy data before rejecting it");
local noState=S.copy(valid);delete noState.PersonalRecords;
check(rejects(function(){S.restore(noState,6);}),"owned row cannot restore without its allocator and revision");
foreach(corrupt in [function(d){d.PersonalRecords.BestBattle.Kills=-1;},function(d){d.PersonalRecords.BestBattle.Day=null;},
    function(d){d.PersonalRecords.BestBattle.Source="guessed";},function(d){d.PersonalRecords.BestBattle.Outcome="victory";},function(d){d.PersonalRecords.BestBattle.Encounter="";}]) {
    local bad=S.copy(zero);corrupt(bad);
    check(rejects(function(){S.restore(bad,zero.UID);}),"malformed optional best rejected by save restoration");
}
foreach(key in ["NextNoteID","NotesRevision"]){local exhausted=S.copy(valid);exhausted.PersonalRecords[key]=R.MaxSequence;if(key=="NextNoteID")exhausted.PersonalRecords.NotesRevision=R.MaxSequence-1;local before=S.copy(exhausted);check(!R.mutateNote(exhausted,"add",null,"No wrap",exhausted.PersonalRecords.NotesRevision,3).Success && same(exhausted,before),"sequence exhaustion fails without wrapping");}
local anchors=S.newData(7,1,1,0,0,false);for(local i=0;i<256;i++)S.record(anchors,"death",{},1);
local blockedBefore=S.copy(anchors);
check(!R.mutateNote(anchors,"add",null,"No retainable slot",0,2).Success && same(anchors,blockedBefore),"trim failure cannot claim a saved note or consume its identity");
local renamed=S.newData(8,1,1,0,0,false);
check(R.recordNameChange(renamed,"Hermann","the Ashen","Hakon","the Bold",5) && renamed.History.len()==1,"one confirmed combined rename becomes one typed memory");
check(!R.recordNameChange(renamed,"Hakon","the Bold","Hakon","the Bold",6) && renamed.History.len()==1,"no-op native rename creates no memory");
check(S.count(renamed,"name_changed")==1 && renamed.Narrative.len()==0,"confirmed rename gets one lifetime count without creating narrative eligibility");
local trimmedRename=S.copy(renamed);
for(local i=0;i<S.HistoryLimit+1;i++)S.record(trimmedRename,"anchor_test",{},6,{importance="anchor"});
check(trimmedRename.History.filter(function(i,e){return e.Type=="name_changed";}).len()==0 && S.count(trimmedRename,"name_changed")==1,"factual name-change count survives retention of its memory");
check(D.Presentation.describe(renamed.History[0])=="From this day, Hermann the Ashen was known as Hakon the Bold.","grouped rename prose includes the original and final title");
check(renamed.History[0].Data.text==D.Presentation.describe(renamed.History[0]),"rename includes factual prose for older-version generic rendering");
local longName="";for(local i=0;i<80;i++)longName+="中";
local longRename=S.newData(9,1,1,0,0,false);
check(R.recordNameChange(longRename,longName,"",longName+"a","",5),"bounded long native or modded name components retain their literal change");
check(D.Presentation.describe(longRename.History[0])==longRename.History[0].Data.text && D.Presentation.describe(longRename.History[0]).len()<=S.TextLimit,"long rename display honors the saved bounded fallback");
check(D.Presentation.describe({Type="name_changed",Data={}})=="His name changed." && D.Presentation.describe({Type="captain_note",Data={text=false}})=="Captain's note.","public malformed new row types remain presentation-safe");
check(D.Presentation.describe(valid.History[0])=="Saved note" && D.Presentation.category(valid.History[0])=="notes","owned captain note belongs to Notes and the aggregate All chronicle");
// Installed flag serde round-trips the supplement and stable owned envelopes.
local f=flags();::CodecTestSerialization.flagSerialize("Dossier",notes,f);
local restored=S.restore(::CodecTestSerialization.flagDeserialize("Dossier",null,null,f),notes.UID);
check(same(restored,notes),"actual MSU flag serializer preserves notes, ownership, IDs and revision");::MSU.System.Serialization.clearFlags();
local packed=D.CompactCodec.pack(zero);
check(same(S.restore(D.CompactCodec.unpack(packed),zero.UID),zero),"current codec2 preserves best context exactly");
// Real boundary wrappers with native credited-kill semantics.
local roster={Brothers=[],getAll=function(){return this.Brothers;},getSize=function(){return this.Brothers.len();}};
::World <- {Flags=flags(),State={},Statistics=clone ::statistics_manager,getPlayerRoster=function(){return roster;},getTime=function(){return {Days=20};}};
::World.Statistics.m={Flags=flags(),Fallen=[],News=[]};::World.Statistics.setdelegate(getroottable());
function brother(id){local f=flags();return {id=id,m={DCDData=null,LifetimeStats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0,MostPowerfulVanquished="",MostPowerfulVanquishedType=0}},combat={Kills=0},
    getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.m.LifetimeStats;},getCombatStats=function(){return this.combat;},
    getNameOnly=function(){return "Hermann";},getName=function(){return this.getNameOnly();},getTitle=function(){return "the Ashen";},getDaysWithCompany=function(){return 10;},getLevel=function(){return 6;},
    getBackground=function(){return {getName=function(){return "Farmhand";},getID=function(){return "background.farmhand";}};},
    getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};}
}.setdelegate(getroottable());}
local a=brother(100),b=brother(101),reserve=brother(102);roster.Brothers=[a,b,reserve];
::Tactical <- {State=null,Entities={Players=[a,b],Hostiles=[],Result=::Const.Tactical.CombatResult.EnemyDestroyed,
    getAllInstancesAsArray=function(){return this.Players;},getAllHostilesAsArray=function(){return this.Hostiles;},getCombatResult=function(){return this.Result;}},
    getRetreatRoster=function(){return {getAll=function(){return [b];}};},getSurvivorRoster=function(){return {getAll=function(){return [];}};}};
local state={m={StrategicProperties=null,CombatResultRoster=[]},isScenarioMode=function(){return false;},getStrategicProperties=function(){return this.m.StrategicProperties;}};
::Tactical.State=::WeakTableRef(state);D.Characters.ensureRoster();
dofile(root+"/mod/dynamic_character_dossier/integration/observers.nut");
local observationHooks=clone hooks,init=hooks["scripts/states/tactical_state"].initMap(function(){return "native init";});
init.call(state);
::Time <- {getFrame=function(){return 1;},getRound=function(){return 1;}};
function credit(bro,times,friendly=false){
    local target={getXPValue=function(){return 100;},isPlayerControlled=function(){return friendly;},getKilledName=function(){return "Opponent";},getType=function(){return ::Const.EntityType.BanditThug;}};
    local collector=clone ::stats_collector;collector.m={Frame=0,FrameKills=0,Round=0,RoundRangedKills=0};collector.getContainer <- function(){return {getActor=function(){return bro;}};};collector.updateAchievement <- function(a,b,c){};collector.setdelegate(getroottable());
    for(local i=0;i<times;i++)collector.onTargetKilled(target,null);
}
credit(a,4);credit(b,2,true);credit(reserve,99);
check(a.getCombatStats().Kills==4 && a.getLifetimeStats().Kills==4 && b.getCombatStats().Kills==2,"actual native collector credits matching combat/lifetime kills including friendly XP targets");
local gather=observationHooks["scripts/states/tactical_state"].gatherBrothers(function(v){a.m.LifetimeStats.Battles++;b.m.LifetimeStats.Battles++;this.m.CombatResultRoster=[a,b];});
gather.call(state,true);
check(R.best(a.m.DCDData).Kills==a.getCombatStats().Kills && R.best(a.m.DCDData).Outcome=="victory","observed winner best equals native per-battle credited total");
check(R.best(b.m.DCDData).Kills==2 && R.best(b.m.DCDData).Outcome=="withdrawal" && R.best(reserve.m.DCDData)==null,"individual flight recorded accurately and reserves receive no best");
R.mutateNote(a.m.DCDData,"add",null,"A living note",0,20);
local canonicalBefore=S.copy(a.m.DCDData),public=::Dossier.get(a);
check(!("PersonalRecords" in public) && !("PersonalDetails" in public) && same(a.m.DCDData,canonicalBefore),"public API strips only the internal supplement without mutating actor records");
local partial={m={DCDCombatContext=null},isScenarioMode=function(){return false;}};
check(D.CombatContext.personalBest(a,partial)==null,"missing tactical-load baseline cannot invent a whole-battle record");
local mismatch={m={DCDCombatContext=S.copy(state.m.DCDCombatContext)},isScenarioMode=function(){return false;}};
mismatch.m.DCDCombatContext.ParticipantUIDs[a.id]++;
check(D.CombatContext.personalBest(a,mismatch)==null,"reused runtime actor ID cannot inherit another dossier's baseline");
local contextBefore=S.copy(state.m.DCDCombatContext),actorBefore=S.copy(a.m.DCDData);D.Loading=true;init.call(state);
check(state.m.DCDCombatContext==null && same(a.m.DCDData,actorBefore),"loading map suppresses baseline collection and record mutations");
check(D.CombatContext.personalBest(a,mismatch)==null,"loading suppresses best reads even with an old baseline");D.Loading=false;init.call(state);
check(state.m.DCDCombatContext!=null,"a new observed battle after loading captures fresh context");
state.m.StrategicProperties={IsAttackingLocation=true,IsArenaMode=false};::World.State.getLastLocation <- function(){return {getTypeID=function(){return "location.bandit_camp";},getName=function(){return "Old Watchtower";}};};
init.call(state);
check(state.m.DCDCombatContext.Encounter=="Old Watchtower" && state.m.DCDCombatContext.Deed==null && state.m.DCDCombatContext.Location=="","ordinary location name does not grant or alter legendary deed attribution");
credit(a,5);credit(b,3);::Tactical.Entities.Result=::Const.Tactical.CombatResult.PlayerDestroyed;
gather.call(state,false);
check(R.best(a.m.DCDData).Kills==5 && R.best(a.m.DCDData).Outcome=="non_victory" && R.best(a.m.DCDData).Encounter=="Old Watchtower","non-victory maximum captures reliable actual encounter");
// Living save hook clears stale memory on restore and restores optional data.
dofile(root+"/mod/dynamic_character_dossier/integration/persistence.nut");
local persistence=hooks["scripts/entity/tactical/player"],out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);
persistence.onSerialize(function(stream){this.getFlags().onSerialize(stream);}).call(a,out);
local nativeFlags=out.getData();::MSU.System.Serialization.clearFlags();
local loaded=brother(103);loaded.m.LifetimeStats=S.copy(a.m.LifetimeStats);roster.Brothers.push(loaded);
persistence.onDeserialize(function(stream){this.getFlags().onDeserialize(stream);}).call(loaded,::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,nativeFlags));
check(same(loaded.m.DCDData,a.m.DCDData) && loaded.m.DCDEpisode==null,"actual living wrapper restores complete optional personal state and clears transient journal");
local oldFlags=flags();oldFlags.set("DCD.UID",loaded.getFlags().getAsInt("DCD.UID"));::CodecTestSerialization.flagSerialize("Dossier",S.newData(loaded.m.DCDData.UID,1,1,0,0,false),oldFlags);
local oldOut=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);oldFlags.onSerialize(oldOut);::MSU.System.Serialization.clearFlags();
persistence.onDeserialize(function(stream){this.getFlags().onDeserialize(stream);}).call(loaded,::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,oldOut.getData()));
check(!("PersonalRecords" in loaded.m.DCDData) && R.notes(loaded.m.DCDData).len()==0 && R.best(loaded.m.DCDData)==null,"rollback to older actor data removes ghost bests and notes");
roster.Brothers.remove(roster.Brothers.len()-1);
// Fatal native obituary captures before removal; left-behind path uses same capture.
init.call(state);credit(a,6);
dofile(root+"/mod/dynamic_character_dossier/integration/memorials.nut");
local memorialHooks=clone hooks,stats=hooks["scripts/statistics/statistics_manager"],manager=::World.Statistics;
manager.addFallen=stats.addFallen(manager.addFallen);
local obituary=hooks["scripts/entity/tactical/player"].getObituaryInfo(::player.getObituaryInfo),attack={isType=function(type){return false;}};
local row=obituary.call(a,attack,a,::Const.FatalityType.Decapitated),uid=a.m.DCDData.UID;
check(row.DCDSnapshot.PersonalRecords.BestBattle.Kills==6 && row.DCDSnapshot.PersonalRecords.BestBattle.Fatal && row.DCDSnapshot.PersonalRecords.BestBattle.Outcome=="unknown","fatal best captured at native obituary before actor removal");
check(R.notes(row.DCDSnapshot)[0].Text=="A living note" && !("PersonalRecords" in D.Characters.capture(a)),"memorial explicitly retains notes and supplement omitted by public capture");
manager.addFallen(row);local archive=D.Memorials.current(),frozen=D.MemorialArchive.get(archive,uid);
R.mutateNote(a.m.DCDData,"edit",1,"Live object changed after capture",1,21);roster.Brothers.remove(0);
check(R.best(frozen).Kills==6 && R.notes(D.MemorialArchive.get(archive,uid))[0].Text=="A living note","detached memorial cannot follow later live edits or removal");
local reloadedArchive=D.ArchiveStorage.loadMemorial(D.ArchiveStorage.pack(archive,"memorial"),manager.m.Fallen);
check(D.ArchivePages.same(D.ArchivePages.materialize(reloadedArchive),D.ArchivePages.materialize(archive)) && R.best(D.MemorialArchive.get(reloadedArchive,uid)).Fatal,"memorial projection and installed codec preserve frozen best and note fields exactly");
::Tactical.Entities.Players=[b];::Tactical.getSurvivorRoster=function(){return {getAll=function(){return [b];}};};init.call(state);credit(b,7);
local left=memorialHooks["scripts/states/tactical_state"].gatherBrothers(function(v){manager.addFallen({Name=b.getName(),Time=19,TimeWithCompany=10,Kills=b.getLifetimeStats().Kills,Battles=b.getLifetimeStats().Battles,KilledBy="Left to die",Expendable=false});roster.Brothers=[];});
local leftUID=b.m.DCDData.UID;left.call(state,false);
check(R.best(D.MemorialArchive.get(D.Memorials.current(),leftUID)).Kills==7 && R.best(D.MemorialArchive.get(D.Memorials.current(),leftUID)).Fatal,"unrescued unconscious brother's final best is captured before native loss removal");
print("PASS "+checks+" personal record checks\n");
