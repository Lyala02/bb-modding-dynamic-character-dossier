// Adversarial durable-owned-field validation before any legacy migration.
// Unknown consumer fields and supported missing legacy supplements remain intact.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table" || typeof a=="array"){
        if(a.len()!=b.len())return false;
        foreach(key,value in a)if(!(key in b) || !same(value,b[key]))return false;
        return true;
    }
    return a==b;
}
function rejected(callback){try{callback();return false;}catch(e){return true;}}
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/distinctions","core/personal_records","core/presentation"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store;
function fixture(){local d=::DynamicCharacterDossier.Store.newData(21,5,2,4,7,false);
    ::DynamicCharacterDossier.Store.record(d,"narrative_event",{event="an_oath",choice="swear",text="An oath was kept."},4);
    ::DynamicCharacterDossier.Milestones.award(d,"blooded",4,"observed",{},false);
    d.FirstKill={enemy="Brigand",day=3,first_lifetime=true};d.NotableKill={enemy="Orc",xp=300,day=4,imported=false};return d;}
seterrorhandler(function(error){if(typeof error=="string" && (error.find("FAIL ")==0 || error.find("the index")!=null))print(error+"\n");});
local baseline=fixture(),changes=[
    function(d){d.Schema=1.0;},function(d){d.UID=21.0;},function(d){d.UID=0;},
    function(d){d.Counters=[];},function(d){d.Counters.kills=1.5;},function(d){d.Counters.victories=-1;},function(d){delete d.Counters.observed_battles;},
    function(d){d.Counts.an_oath <- true;},function(d){d.Counts.narrative_event=-1;},function(d){d.Counts=[];},
    function(d){d.Narrative.an_oath={};},function(d){d.Narrative.an_oath=[false];},function(d){d.Narrative=[];},
    function(d){d.Milestones.blooded=0;},function(d){d.Milestones.blooded=4.0;},function(d){d.Milestones=[];},
    function(d){d.MilestoneDetails.blooded.day=3;},function(d){d.MilestoneDetails.blooded.Data={Object={}};},
    function(d){delete d.MilestoneDetails.blooded.source;},function(d){delete d.MilestoneDetails.blooded;},function(d){d.MilestoneDetails.veteran <- {day=null,source="native_total",Data={}};},
    function(d){d.JoinedDay=0;},function(d){d.TrackingDay=true;},function(d){d.Imported=0;},function(d){d.RetentionVersion <- 2;},
    function(d){d.LastCompletedBattles=-1;},function(d){d.LastServedDays <- 2.0;},function(d){d.Survivals=false;},
    function(d){d.PermanentInjuryIDs.eye <- false;},function(d){d.AuthoredKeys.bad <- 1;},
    function(d){d.FirstKill.enemy=false;},function(d){d.FirstKill.first_lifetime=1;},function(d){d.NotableKill.xp=-1;},function(d){d.NotableKill.day=0;},
    function(d){d.History[0].Type=false;},function(d){delete d.History[0].Day;},function(d){d.History[0].Day=0;},
    function(d){d.History[0].Data={Actor={}};},function(d){d.History[0].Importance <- true;},function(d){d.History[0].Source <- false;},
    function(d){d.History.push({Type="note",Day=4,Data={},Importance=9});}
];
foreach(change in changes){local d=S.copy(baseline);change(d);
    local before=S.copy(d);check(rejected(function(){S.restore(d,21);}),"invalid owned saved value rejects before publication");
    check(same(d,before),"failed owned-field validation does not annotate earlier legacy rows or rewrite facts");}
local future=S.copy(baseline);
future.MilestoneDetails.future_medal <- {day=null,source="consumer",Data={text="Future context"},Extra={Retained=true}};
S.restore(future,21);
check(future.MilestoneDetails.future_medal.Extra.Retained && !("future_medal" in future.Milestones),
    "unknown future milestone details retain the established extension contract without creating an award");
future.Milestones.future_medal <- 4;
check(rejected(function(){S.restore(future,21);}),"even unknown milestone details must match an existing award date");
local old=S.copy(baseline);delete old.RetentionVersion;delete old.History[0].Importance;delete old.MilestoneDetails;delete old.Survivals;
delete old.Counters.company_retreats;delete old.Counters.undead_battles;
old.UnknownConsumer <- {Nested=[null,true,1.0,{Text="kept"}],Extra="unknown fields remain"};
local oldBefore=S.copy(old);
check(rejected(function(){S.restore(old,21);}) && same(old,oldBefore),"unsupported older envelope rejects without adding compatibility fields");
check(rejected(function(){S.restore(S.copy(baseline),21.0);}),"expected persistent UID cannot be a numerically equal float");
local extremes=S.copy(baseline);extremes.Counters.victories=2147483647;
check(S.increment(extremes,"victories",0)==2147483647,"maximum stored counter admits an actual no-op");
check(rejected(function(){S.increment(extremes,"victories",1);}) && extremes.Counters.victories==2147483647,
    "counter increment refuses native signed overflow before mutation");
extremes.Counters.victories=1;
check(rejected(function(){S.increment(extremes,"victories",2147483647);}) && extremes.Counters.victories==1,
    "a large public consumer increment cannot wrap a small existing total");
extremes.Counts.narrative_event=2147483647;
local before=S.copy(extremes);
check(rejected(function(){S.record(extremes,"narrative_event",{event="new_event",choice="new_choice"},5);}) && same(extremes,before),
    "count overflow rejects before migration, narrative eligibility, authored keys or history changes");
foreach(value in [sqrt(-1.0),exp(1000.0),-exp(1000.0)]) {
    local d=S.copy(baseline),kept=S.copy(d);
    check(rejected(function(){S.record(d,"consumer_record",{value=value},5);}) && same(d,kept),
        "nonfinite public scalar cannot create a history row which archive codecs later refuse");
}
check(S.newEntry("note",{value=-0.0},null).Day==null && typeof S.newEntry("note",{value=1.0},5).Data.value=="float",
    "finite scalar types and unknown-date legacy envelopes remain valid");
print("PASS "+checks+" full backend audit checks\n");
