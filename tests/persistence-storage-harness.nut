// Production player persistence, actual installed MSU and native tag_collection
// bodies. Controlled host callbacks exercise loading/error boundaries only.
local root=vargv[0],checks=0,hooks={},logs=[],nativeFailure=null,nativeReads=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function same(a,b) {
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(key,value in a)if(!(key in b) || !same(value,b[key]))return false;}
    else if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(at,value in a)if(!same(value,b[at]))return false;}
    else if(typeof a=="float" && a==0.0 && b==0.0){if(format("%.9g",a)!=format("%.9g",b))return false;}
    else if(a!=b)return false;
    return true;
}
::logInfo <- function(message){logs.push(message);};::logWarning <- function(message){logs.push(message);};
// Installed PrimitiveData logs malformed payloads without throwing. Production
// explicit guards must reject them independently of this host logger.
::logError <- function(message){logs.push(message);};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,callback){
    local q={onHired=null,onSerialize=null,onDeserialize=null};hooks[path] <- q;callback(q);
}}};
foreach(file in ["core/store","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/personal_records","integration/archive_codec","integration/archive_storage"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,R=D.Records;D.Extensions.freeze();
D.Characters <- {active=function(bro){return true;},get=function(bro){return bro.m.DCDData;}};
dofile(root+"/mod/dynamic_character_dossier/integration/persistence.nut");
local playerHooks=hooks["scripts/entity/tactical/player"];
function flags(){local f=clone ::tag_collection;f.m={};return f;}
function actor(initial=null) {
    local f=flags(),bro={m={DCDData=initial,DCDEpisode={Old=true},DCDUIPayloadLogged=true},getFlags=function(){return f;}};
    bro.onSerialize <- playerHooks.onSerialize(function(out){this.getFlags().onSerialize(out);});
    bro.onDeserialize <- playerHooks.onDeserialize(function(input){
        nativeReads++;check(D.Loading,"native player deserialization runs under dossier loading guard");
        if(nativeFailure!=null)throw nativeFailure;
        this.getFlags().onDeserialize(input);
    });
    return bro;
}
function stream(f){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);f.onSerialize(out);return out.getData();}
function read(bro,data){bro.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,data));}
function envelope(data,uid=41) {
    local f=flags();if(uid!=null)f.set("DCD.UID",uid);
    local out=::MSU.Class.FlagSerializationEmulator(::CodecTestMod,"Dossier",f);
    ::MSU.Serialization.serialize(data,out);out.storeDataInFlagContainer();return f;
}
local data=S.newData(41,2,1,4,7,false);
S.record(data,"narrative_event",{event="the_oath",choice="swear",text="An oath was remembered."},2,{source="consumer.mod",dedupeKey="oath",importance="anchor"});
D.Milestones.award(data,"blooded",1,"observed",{enemy="Brigand Thug"},false);
D.Milestones.award(data,"arena_legend",2,"observed",{},false);
local ledger=D.Distinctions.ensure(data);
ledger.ActiveID="blooded";ledger.Revision=7;ledger.PerkAwarded=true;
ledger.PerkMilestoneID="arena_legend";ledger.PerkDay=2;
check(R.mutateNote(data,"add",null,"An <important> captain's note.",0,2).Success,"fixture owns a valid saved personal note");
R.considerBest(data,3,2,false,{Outcome="victory",Encounter="The fields"});
data.Unknown <- {Whole=1.0,Negative=-0.0,Fraction=1.25,Bool=true,False=false,Text="é Україна",Null=null,Array=[null,3,true],IntegerKeys={[7]="seven"}};
local original=S.copy(data),living=actor(data);living.getFlags().set("DCD.UID",41);living.getFlags().set(D.Persistence.RewardAnchor,true);
local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);
living.onSerialize(out);::MSU.System.Serialization.clearFlags();
local saved=out.getData(),loaded=actor({Stale=true});read(loaded,saved);
check(same(loaded.m.DCDData,original),"production living persistence retains every field and scalar type through installed MSU/native flags");
check(same(loaded.m.DCDData.Distinctions,original.Distinctions),"active selection and once-only mythical perk ledger survive actual native flag framing");
check(typeof loaded.m.DCDData.Unknown.Whole=="float" && format("%.9g",loaded.m.DCDData.Unknown.Negative)=="-0","whole floats and signed zero survive native framing");
check(R.notes(loaded.m.DCDData)[0].Text=="An <important> captain's note." && R.best(loaded.m.DCDData).Kills==3,"owned notes and observed best survive living load");
check(!D.Loading && loaded.m.DCDEpisode==null && !loaded.m.DCDUIPayloadLogged,"successful load restores guard and clears prior tactical/UI state");
check(loaded.getFlags().m.len()==2 && loaded.getFlags().get("DCD.UID")==41 && loaded.getFlags().get(D.Persistence.RewardAnchor)==true,
    "decode consumes only temporary owner flags and keeps persistent UID and native reward anchor");
local unanchored=envelope(original),early=actor();read(early,stream(unanchored));
check(same(early.m.DCDData,original) && !early.getFlags().has(D.Persistence.RewardAnchor),
    "valid early awarded ledger without independent tag loads unchanged for settled backfill");
local oldLive=S.copy(original);
foreach(key in ["RetentionVersion","AuthoredKeys","PermanentInjuryIDs","MilestoneDetails","Survivals","PersonalRecords","Distinctions"])delete oldLive[key];
for(local at=oldLive.History.len()-1;at>=0;at--) {
    if("DCDOwnedNote" in oldLive.History[at])oldLive.History.remove(at);
    else delete oldLive.History[at].Importance;
}
local oldLoaded=actor(),oldRefused=false;
seterrorhandler(function(error){});
try{read(oldLoaded,stream(envelope(oldLive)));}catch(e){oldRefused=true;}
check(oldRefused && oldLoaded.m.DCDData==null,"older living shape fails closed without migration");
local absent=flags();absent.set("OtherModFlag",true);local unowned=actor();read(unowned,stream(absent));
check(unowned.m.DCDData==null && unowned.getFlags().get("OtherModFlag"),"unowned native actor retains other flags");
absent.set("DCD.UID",41);local missing=actor(),missingRefused=false;try{read(missing,stream(absent));}catch(e){missingRefused=true;}
check(missingRefused && missing.m.DCDData==null,"allocated dossier without its envelope fails closed");
local prefix="MSU.mod_dynamic_character_dossier.Dossier";
function invalid(f,message) {
    local bro=actor({Stale=true}),error=null;
    try {read(bro,stream(f));}catch(e){error=e;}
    check(error!=null,message);
    check(bro.m.DCDData==null && bro.m.DCDEpisode==null && !bro.m.DCDUIPayloadLogged,"invalid load publishes no saved data or stale actor/UI cache");
    check(!D.Loading,"invalid bridge load restores prior false loading state");
}
// Expected callback errors are muted; an actual failed assertion still prevents
// the final PASS marker and therefore fails the aggregate runner.
seterrorhandler(function(error){});
local anchorAbsent=flags();anchorAbsent.set("DCD.UID",41);anchorAbsent.set(D.Persistence.RewardAnchor,true);
invalid(anchorAbsent,"awarded native actor with completely absent dossier envelope fails closed instead of legacy reimport");
local noIdentity=flags();noIdentity.set(D.Persistence.RewardAnchor,true);
invalid(noIdentity,"orphan reward anchor without actor UID or saved ledger fails closed");
foreach(value in [false,1,1.0,"true",null]) {
    local invalidAnchor=envelope(original);invalidAnchor.set(D.Persistence.RewardAnchor,value);
    invalid(invalidAnchor,"native reward anchor must be actual boolean true, not a default or coercion");
}
local erased=S.copy(original);delete erased.Distinctions;
local erasedEnvelope=envelope(erased);erasedEnvelope.set(D.Persistence.RewardAnchor,true);
invalid(erasedEnvelope,"native anchor rejects an otherwise valid older dossier that erased the award ledger");
local reset=S.copy(original);reset.Distinctions.PerkAwarded=false;reset.Distinctions.PerkMilestoneID=null;reset.Distinctions.PerkDay=null;
local resetEnvelope=envelope(reset);resetEnvelope.set(D.Persistence.RewardAnchor,true);
invalid(resetEnvelope,"native anchor rejects a consistent but falsely reset award ledger");
local brokenSave=actor(S.copy(erased));brokenSave.getFlags().set("DCD.UID",41);brokenSave.getFlags().set(D.Persistence.RewardAnchor,true);
local saveError=null;try{brokenSave.onSerialize(::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData));}catch(e){saveError=e;}
check(saveError!=null && !brokenSave.getFlags().has("MSU.mod_dynamic_character_dossier.Dossier"),
    "save boundary refuses an anchored actor whose ledger disappeared before staging owner flags");
foreach(part in [".data.0",".type.0",""]) {
    local f=envelope(original);f.remove(prefix+part);invalid(f,"incomplete or orphan living owner fails closed "+part);
}
local trailing=envelope(original);trailing.set(prefix+".data.99999",true);invalid(trailing,"trailing living owner flags fail closed");
local typed=envelope(original);typed.set(prefix+".data.0",true);invalid(typed,"explicit primitive type guard rejects corruption while logger does not throw");
local withoutUID=envelope(original,null);invalid(withoutUID,"present dossier cannot load without persistent native UID");
invalid(envelope(original,42),"decoded UID must exactly match persistent native UID");
invalid(envelope(original,41.0),"persistent native UID must be an actual integer");
foreach(change in [function(d){d.Distinctions.PerkAwarded=0;},function(d){d.Distinctions.PerkMilestoneID="blooded";},
    function(d){delete d.Distinctions.PerkDay;},function(d){d.Distinctions.ExtraReward <- 1;},
    function(d){d.Distinctions.ActiveID="unknown_medal";},function(d){d.Distinctions.Revision=7.0;}]) {
    local invalidLedger=S.copy(original);change(invalidLedger);
    invalid(envelope(invalidLedger),"malformed owned reward ledger fails closed through production living persistence");
}
foreach(change in [function(d){d.Counters.observed_battles=-1;},function(d){d.Counts.narrative_event="seven";},
    function(d){d.Narrative.the_oath=[true];},function(d){d.Milestones.blooded=0;},
    function(d){d.MilestoneDetails.blooded.day=2;},function(d){d.PermanentInjuryIDs.false_id <- false;},
    function(d){d.FirstKill={enemy=false};},function(d){d.NotableKill={enemy="Orc",xp=-2};},
    function(d){d.History[0].Importance=9;},function(d){d.History[0].Data={actor={}};}]) {
    local invalidOwned=S.copy(original);change(invalidOwned);
    invalid(envelope(invalidOwned),"invalid core-owned state is rejected through native flag framing before a live dossier is published");
}
foreach(key in ["JoinedDay","TrackingDay","Imported","LastCompletedBattles","FirstKill","NotableKill"]) {
    local incomplete=S.copy(original);delete incomplete[key];
    invalid(envelope(incomplete),"living envelope cannot omit a mandatory tracking field "+key);
}
local missingStrength=S.copy(original);missingStrength.NotableKill={enemy="Orc"};
invalid(envelope(missingStrength),"living strongest-kill record must retain the strength used by later observations");
foreach(change in [function(d){delete d.TrackingDay;},function(d){d.Counters.kills=-1;},function(d){d.PersonalRecords.Extra <- true;}]) {
    local invalidLive=S.copy(original);change(invalidLive);
    local refuse=actor(invalidLive);refuse.getFlags().set("DCD.UID",41);saveError=null;
    try{refuse.onSerialize(::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData));}catch(e){saveError=e;}
    check(saveError!=null && !refuse.getFlags().has(prefix),"save preflight refuses malformed owned living state before staging its owner stream");
}
local floatUID=S.copy(original);floatUID.UID=41.0;invalid(envelope(floatUID),"decoded UID must be an actual integer despite numeric equality");
local floatSchema=S.copy(original);floatSchema.Schema=1.0;invalid(envelope(floatSchema),"decoded schema must be an actual integer despite numeric equality");
local wrongSchema=S.copy(original);wrongSchema.Schema=2;invalid(envelope(wrongSchema),"decoded schema must remain actor schema one");
local explicitNull=envelope(null);invalid(explicitNull,"present null dossier is corruption rather than genuine legacy absence");
local invalidUID=envelope(original,0);invalid(invalidUID,"persistent native UID must be positive");
// Current envelope and observer type-budget corruption fail through the actual
// installed MSU/native stream before a living dossier can be published.
local missingCurrent=S.copy(original);delete missingCurrent.Extensions;
invalid(envelope(missingCurrent),"current living storage rejects a missing required Extensions envelope");
local overTypes=S.copy(original);for(local i=overTypes.Counts.len();i<=S.FactTypeLimit;i++)overTypes.Counts["storage_overflow_"+i] <- 1;
invalid(envelope(overTypes),"current native flag framing rejects a type budget that would disable settled notifications");
local prior=actor({Stale=true});D.Loading=true;read(prior,saved);
check(D.Loading && same(prior.m.DCDData,original),"successful nested loading preserves the caller's prior true state");
local failure={Exact="native deserialization error"};nativeFailure=failure;
foreach(priorLoading in [false,true]) {
    D.Loading=priorLoading;local bro=actor({Stale=true}),error=null;
    try{read(bro,saved);}catch(e){error=e;}
    check(error==failure,"native callback exception identity survives production persistence wrapper");
    check(D.Loading==priorLoading,"native callback failure restores the caller's exact loading state");
    check(bro.m.DCDData==null && bro.m.DCDEpisode==null && !bro.m.DCDUIPayloadLogged,"native callback failure leaves no stale actor data published");
}
nativeFailure=null;D.Loading=false;
check(::MSU.System.Serialization.EmulatorsToClear.len()==0,"suite leaves no pending flag serializer handles");
// Actual campaign preflight reuses the living/reward validators before native I/O.
local preflightOrder=[],memorialOwner={},formerOwner={},archiveFailure=false;
D.Characters.ensureRoster <- function(){preflightOrder.push("roster");};
D.Characters.unwrap <- function(bro){return bro;};
::World <- {getPlayerRoster=function(){return {getAll=function(){return [living];}};}};
D.Memorials <- {current=function(){return memorialOwner;}};
D.FormerBrothers <- {current=function(){return formerOwner;}};
D.ArchiveStorage.verifyDistinct=function(a,b){check(a==memorialOwner && b==formerOwner,"preflight checks exact archive owners");if(archiveFailure)throw "overlapping archives";};
D.ArchiveStorage.pack=function(a,kind){preflightOrder.push(kind);return {};};
D.Persistence.preflightCampaign();
check(preflightOrder.len()==3 && preflightOrder[1]=="memorial" && preflightOrder[2]=="former","valid campaign preflights both archive wire shapes");
local priorSchema=living.m.DCDData.Schema;living.m.DCDData.Schema=-1;local refused=false;
try{D.Persistence.preflightCampaign();}catch(e){refused=true;}
check(refused && preflightOrder.len()==4,"invalid living state rejected before archive encoding");living.m.DCDData.Schema=priorSchema;
living.getFlags().set(D.Persistence.RewardAnchor,false);refused=false;
try{D.Persistence.preflightCampaign();}catch(e){refused=true;}
check(refused,"invalid native reward anchor rejected in campaign preflight");living.getFlags().set(D.Persistence.RewardAnchor,true);
archiveFailure=true;refused=false;try{D.Persistence.preflightCampaign();}catch(e){refused=true;}
check(refused,"overlapping archive identities rejected in campaign preflight");
print("PASS "+checks+" persistence storage checks\n");
