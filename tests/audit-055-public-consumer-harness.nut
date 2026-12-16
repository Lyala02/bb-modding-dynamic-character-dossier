// Actual DCD public boundary paired with the sibling's current required adapter.
// Narrow native services preserve actor ownership; no game launch is involved.
local root=vargv[0],companion=vargv.len()>1 ? vargv[1] : root+"/../bb-modding-narrative-expansion",checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(callback,message){local rejected=false;try{callback();}catch(e){rejected=true;}check(rejected,message);}
function same(a,b) {
    if(typeof a!=typeof b)return false;
    if(typeof a=="table" || typeof a=="array") {
        if(a.len()!=b.len())return false;
        foreach(key,value in a)if(!(key in b) || !same(value,b[key]))return false;
        return true;
    }
    return a==b;
}
::logInfo <- function(text){};::logWarning <- function(text){};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={PermanentInjury=2}};
::DynamicCharacterDossier <- {Loading=false};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
function flags(){return {values={},has=function(key){return key in this.values;},get=function(key){return key in this.values?this.values[key]:false;},
    getAsInt=function(key){return key in this.values?this.values[key]:0;},set=function(key,value){this.values[key] <- value;},
    increment=function(key,value){this.set(key,this.getAsInt(key)+value);}};}
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
::World <- {Flags=flags(),State={},getPlayerRoster=function(){return roster;},getTime=function(){return {Days=20};}};
function brother(id) {
    local f=flags();
    return {m={DCDData=null},id=id,stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},days=0,
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
        getNameOnly=function(){return "Hermann <the bold> [x]";},getTitle=function(){return "the \"Eyeless\"";},getName=function(){return this.getNameOnly();},
        getBackground=function(){return {getName=function(){return "Farmhand";}};},getDaysWithCompany=function(){return this.days;},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};}};
}
foreach(file in ["core/store","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/builtin_queries","core/personal_records","core/observations","core/presentation",
    "core/memorial_archive","integration/characters","api"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,P=D.Presentation,a=brother(101),b=brother(102);roster.Brothers=[a,b];
D.Characters.ensureRoster();local data=D.Characters.get(a),other=D.Characters.get(b),uid=data.UID;
::NarrativeExpansion <- {DossierTest=false,Registry={Definitions=[{ID="event.ne_stage1_stranger_by_the_road"}]},
    Conditions={test=function(reason,callback){return {Reason=reason,matches=callback};}},
    BB={log=function(text){},context=function(event,screen=null){return {event=event,actors={}};}}};
dofile(companion+"/mod/narrative_expansion_stage1/integration/dossier.nut");
local N=::NarrativeExpansion,bridge=N.DossierBridge,stranger=N.Registry.Definitions[0];
local ctx={event={ID=stranger.ID},actors={stranger=a},dossier=bridge};
stranger.onChoice(ctx,"Help");
check(::Dossier.has(a,stranger.ID,"Help") && !::Dossier.has(b,stranger.ID),"actual consumer writes only recruited brother's durable fact");
check(bridge.firstWithNarrative(stranger.ID,"Help")==a,"actual consumer selector returns exact active actor");
check(N.BB.context(ctx.event).dossier==bridge,"optional adapter extends and preserves base context");
local milestoneGate=N.Conditions.DossierMilestone("witness","deaths_companion");
check(!milestoneGate.matches({actors={witness=a}}) && !milestoneGate.matches({actors={witness=null}}),"milestone predicate safely fails for unearned or absent actors");
a.stats.Kills=200;D.Characters.get(a);
check(milestoneGate.matches({actors={witness=::WeakTableRef(a)}}) && !milestoneGate.matches({actors={witness=b}}),"real native weak actor is accepted by earned public milestone query");
check(::Dossier.hasMilestone(a,"killer") && ::Dossier.hasMilestone(a,"seasoned_killer")
    && ::Dossier.getHighestMilestoneInFamily(a,"kills").ID=="deaths_companion","aliases and highest family preserve existing public meanings");
check(::Dossier.getHighestMilestoneInFamily(a,"honor")==null && !::Dossier.hasMilestone(a,"invented"),"artwork family and unknown medal are not fabricated progression results");
local highest=::Dossier.getHighestMilestoneInFamily(a,"kills");highest.Name="browser mutation";highest.Tags.clear();
check(::Dossier.getHighestMilestoneInFamily(a,"kills").Name=="Death's Companion"
    && ::Dossier.getHighestMilestoneInFamily(a,"kills").Tags.len()>0,"ranked public result has independent name and tags");
local ledger=D.Distinctions.ensure(data);ledger.ActiveID="deaths_companion";
::Dossier.addMilestone(a,"leviathans_bane",{event="qualified_consumer_attestation"});
check(!ledger.PerkAwarded && ledger.PerkMilestoneID==null,"explicit mythical recognition itself never applies a perk reward in public API call");
ledger.PerkAwarded=true;ledger.PerkMilestoneID="leviathans_bane";ledger.PerkDay=20;
D.Records.mutateNote(data,"add",null,"Captain <&[note]> \"quote\"",0,20);
local publicView=::Dossier.get(a),canonicalBefore=S.copy(data);
check(!("Distinctions" in publicView) && !("PersonalRecords" in publicView),"real public capture excludes both operational supplements");
check("Distinctions" in D.Characters.capture(a,true) && "PersonalRecords" in D.Characters.capture(a,true),"internal capture retains ledger and owned note state for archives");
local authoredText=null;
foreach(entry in publicView.History)if(entry.Type=="captain_note") {
    authoredText=entry.Text;
    check(!("DCDOwnedNote" in entry) && !("noteID" in entry.Data),"public history strips private note ownership and IDs");
}
check(authoredText=="Captain <&[note]> \"quote\"" && publicView.Name==a.getNameOnly(),"presentation preserves authored/name text exactly for frontend plain-text rendering");
publicView.MilestoneList[0].Data.mutation <- true;publicView.History[0].Data.mutation <- true;
publicView.Narrative.clear();publicView.Counters.kills=0;
check(same(canonicalBefore,data),"every mutable public capture branch is detached from saved source");
local saved=S.copy(data),savedStats=S.copy(a.stats);
::Dossier.record(a,"narrative_event",{event="future",choice="yes",text="Future choice"});
check(::Dossier.has(a,"future","yes"),"future fact fixture is accepted once before rollback");
a.m.DCDData=S.restore(S.copy(saved),uid);a.stats=S.copy(savedStats);data=D.Characters.get(a);
check(!::Dossier.has(a,"future") && bridge.firstWithNarrative(stranger.ID,"Help")==a,"rollback removes future fact and preserves earlier consumer witness");
for(local i=0;i<340;i++)::Dossier.record(a,"ordinary_memory",{text="Ordinary memory "+i});
local retainedAnchor=false;foreach(entry in data.History)if(entry.Type=="narrative_event" && "event" in entry.Data && entry.Data.event==stranger.ID)
    retainedAnchor=entry.Importance==S.Importance.anchor;
check(retainedAnchor,"current consumer source scene remains an anchor when only ordinary memories saturate retention");
// Current NE source scenes are anchors. Saturate that same retention tier so
// the real bounded all-anchor policy trims this row while durable facts remain.
for(local i=0;i<340;i++)::Dossier.record(a,"ordinary_memory",{text="Retention saturation "+i},{importance="anchor"});
check(data.History.len()==256 && ::Dossier.has(a,stranger.ID,"Help") && bridge.firstWithNarrative(stranger.ID,"Help")==a,
    "bounded visible chronicle cannot erase retained consumer eligibility");
local visible=false;foreach(entry in data.History)if(entry.Type=="narrative_event" && "event" in entry.Data && entry.Data.event==stranger.ID)visible=true;
check(!visible && ::Dossier.count(a,"narrative_event")==1,"trimmed source scene still has durable fact/count rather than invented visible row");
local removed=roster.Brothers.remove(0);
check(bridge.firstWithNarrative(stranger.ID,"Help")==null,"dismissed witness disappears from live consumer selection");
rejects(function(){::Dossier.get(removed);},"removed actor is not a readable public target");
rejects(function(){::Dossier.record(removed,"note",{text="detached"});},"removed actor cannot author a new record");
roster.Brothers.insert(0,removed);
local impostor=brother(a.id);impostor.getFlags().set("DCD.UID",uid);
rejects(function(){::Dossier.has(impostor,stranger.ID,"Help");},"same engine ID and dossier UID cannot authorize another object");
rejects(function(){::Dossier.get(::WeakTableRef(impostor));},"native weak wrapper does not authorize a same-ID detached object");
local fullAPI=::Dossier;
::Dossier={APIVersion=1,get=fullAPI.get,record=fullAPI.record,has=fullAPI.has};
check(bridge.available() && bridge.firstWithNarrative(stranger.ID,"Help")==a,"legacy API1 still supports ordinary narrative witness selection");
check(!milestoneGate.matches({actors={witness=a}}),"legacy API1 without later medal capability fails optional predicate safely");
::Dossier.hasMilestone <- 17;
check(!milestoneGate.matches({actors={witness=a}}),"noncallable medal capability fails optional predicate safely");
::Dossier={APIVersion=2};
check(!bridge.available() && bridge.firstWithNarrative(stranger.ID,"Help")==null && !milestoneGate.matches({actors={witness=a}}),"different API version leaves optional consumer inactive");
getroottable().rawdelete("Dossier");
check(!bridge.available() && bridge.firstWithNarrative(stranger.ID,"Help")==null && !milestoneGate.matches({actors={witness=a}}),"absent library does not break optional consumer");
rejects(function(){bridge.record(a,"absent","ignore","No library");},"required consumer refuses a provenance write after its library disappears");::Dossier <- fullAPI;
foreach(metric in ["kills","battles","arena_victories"]) {
    local counter=::Dossier.getCounter(a,metric);
    rejects(function(){::Dossier.increment(a,metric,1);},"native authoritative counter rejects consumer writes "+metric);
    check(::Dossier.getCounter(a,metric)==counter,"native authoritative counter remains unchanged "+metric);
}
foreach(value in [-1,1.5,true,"1",null])rejects(function(){::Dossier.increment(a,"retreats",value);},"invalid increment amount rejects without typed mutation");
local counterBefore=::Dossier.getCounter(a,"retreats");
check(::Dossier.increment(a,"retreats",0)==counterBefore,"zero attestation leaves counter unchanged");
data.Counters.retreats=2147483647;
rejects(function(){::Dossier.increment(a,"retreats",1);},"native signed-counter overflow is rejected before mutation");
check(data.Counters.retreats==2147483647,"overflow rejection preserves previous valid counter");data.Counters.retreats=counterBefore;
local finiteBefore=S.copy(data);
foreach(value in [1.0e39,-1.0e39,sqrt(-1.0)]) {
    rejects(function(){::Dossier.record(a,"nonfinite",{value=value});},"nonfinite scalar is rejected before it can poison archive serialization");
    check(same(finiteBefore,data),"rejected nonfinite field leaves all counters/history/keys unchanged");
}
local typeNames=["captain_note","name_changed","battle_episode","legendary_deed","notable_battle","death","recruited","dismissed","tracking_started",
    "first_battle","first_victory","first_retreat","first_kill","first_observed_kill","notable_kill","champion_kill","struck_down_survived","recovery_again",
    "permanent_injury","existing_permanent_injury","unrecorded_permanent_injury","milestone","unrecognised_consumer_type"];
local fieldNames=["enemy","injury","name","milestone","text","category","oldName","newName"];
local scalarValues=[null,false,true,-1,0,2147483647,0.5,"","<b>[unsafe]</b> & \"quoted\"","UTF-8: \xc3\xb1"];
foreach(type in typeNames)foreach(field in fieldNames)foreach(value in scalarValues) {
    local fields={};fields[field] <- value;
    local entry=S.newEntry(type,fields,20),before=S.copy(entry),description=P.describe(entry),category=P.category(entry),categories=P.categories(entry);
    check(typeof description=="string" && typeof category=="string" && categories.len()>0,
        "every accepted scalar envelope has safe deterministic presentation "+type+"/"+field);
    check(same(before,entry),"presentation never annotates or mutates canonical entry "+type+"/"+field);
}
check(P.describe({Type="milestone",Data={milestone="blooded"}})=="Survived his first battle with the company.","explicit first-battle medal avoids invalid 1th ordinal");
foreach(value in [null,false,true,0,-1,2147483647,0.5,""]) {
    local episode={Type="battle_episode",Data={injury=value,name="invented wound"}};
    check(P.describe(episode)=="Stood in a battle that would be remembered.","invalid injury scalar cannot invent a lasting wound in an episode");
    check(P.categories(episode).find("injuries")==null,"invalid injury scalar cannot place an episode in the injury filter");
}
local woundedEpisode={Type="battle_episode",Data={injury="injury.missing_eye"}};
check(P.describe(woundedEpisode)=="Lost an eye.","valid injury ID retains the native episode clause");
check(P.categories(woundedEpisode).find("injuries")!=null,"valid injury ID retains the injury filter");
print("PASS "+checks+" public consumer audit checks\n");
