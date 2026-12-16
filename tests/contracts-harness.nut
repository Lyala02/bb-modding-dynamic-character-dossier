// Accepted observable outputs, not an emulation of the Battle Brothers engine.
local source=vargv[0], project=vargv.len()>1 ? vargv[1] : source;
::DynamicCharacterDossier <- {};
::Const <- {Serialization={Version=100}};
foreach(file in ["store","milestones","distinctions","camp_mentor","presentation","observations","memorial_archive"])
    dofile(source+"/mod/dynamic_character_dossier/core/"+file+".nut");
dofile(project+"/tests/msu-codec-bootstrap.nut");
dofile(source+"/mod/dynamic_character_dossier/integration/archive_codec.nut");
dofile(source+"/mod/dynamic_character_dossier/integration/compact_codec.nut");
local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones,O=D.Observations,P=D.Presentation,A=D.MemorialArchive;

function json(value) {
    local type=typeof value;
    if(type=="null" || type=="bool" || type=="integer" || type=="float") return value==null ? "null" : value.tostring();
    if(type=="string") {
        local result="\"";
        for(local i=0;i<value.len();i++) {
            local c=value.slice(i,i+1);
            result+=c=="\\" ? "\\\\" : c=="\"" ? "\\\"" : c=="\n" ? "\\n" : c=="\r" ? "\\r" : c=="\t" ? "\\t" : c;
        }
        return result+"\"";
    }
    local result=type=="table" ? "{" : "[",first=true,keys=[];
    if(type=="table") {foreach(k,v in value) keys.push(k);keys.sort();} else for(local i=0;i<value.len();i++)keys.push(i);
    foreach(key in keys) {
        if(!first) result+=",";first=false;
        result+=(type=="table" ? json(key)+":" : "")+json(value[key]);
    }
    return result+(type=="table" ? "}" : "]");
}
function view(d,days=0) {
    local s=::DynamicCharacterDossier.Store.copy(d);
    s.Name <- "Hermann";s.Title <- "the Ashen";s.Background <- "Hedge Knight";
    s.DaysWithCompany <- days;s.CurrentPermanentInjuries <- [];
    s.MilestoneList <- ::DynamicCharacterDossier.Milestones.list(s);
    s.DisplayMilestones <- ::DynamicCharacterDossier.Milestones.displayList(s.MilestoneList);
    return ::DynamicCharacterDossier.Presentation.decorate(s);
}
local cases={};
local fresh=S.newData(1,7,7,0,0,false);S.record(fresh,"recruited",{},7);
cases.fresh <- view(fresh);

local battle=S.newData(3,1,1,24,49,false);M.evaluate(battle,0);
battle.LastArenaWins <- 24;battle.Counters.arena_victories <- 24;
local episode={Rows=[]};
O.kill(battle,49,50,"Sir Roland",700,false,9,1,true,false,false,episode);
O.injury(battle,"injury.missing_eye","Missing Eye",true,9,episode);
O.battle(battle,25,true,false,9,true,false,false,episode);
O.notableBattle(battle,8,"victory",9,episode);O.finishEpisode(battle,episode);O.arena(battle,25,9);
cases.composedBattle <- view(battle,8);

local keyed=S.newData(4,1,1,0,0,false),options={importance="anchor",source="mod_narrative_expansion",dedupeKey="red_oath"};
S.record(keyed,"recruited",{},1);
local accepted=S.record(keyed,"narrative_event",{event="red_oath",choice="keep",title="The Red Oath",text="Kept the Red Oath."},2,options)!=null;
local duplicate=S.record(keyed,"narrative_event",{event="red_oath",choice="break",text="Changed prose."},3,options)!=null;
for(local i=0;i<300;i++)S.record(keyed,"note",{text="Ordinary memory "+i},4+i);
local selected=[];foreach(i,e in keyed.History)if(i<3 || i>=keyed.History.len()-3)selected.push(e);
cases.retention <- {accepted=accepted,duplicate=duplicate,rows=keyed.History.len(),retained=selected,Counts=keyed.Counts,Narrative=keyed.Narrative,AuthoredKeys=keyed.AuthoredKeys};

local dead=S.copy(battle);dead.MemorialUID <- dead.UID;dead.OriginalDossierUID <- dead.UID;
dead.Name <- "Hermann";dead.Title <- "the Ashen";dead.Background <- "Hedge Knight";dead.Level <- 5;
dead.DaysWithCompany <- 9;dead.CurrentPermanentInjuries <- ["Missing Eye"];
dead.FinalInjuries <- [{ID="injury.missing_eye",Name="Missing Eye",Permanent=true}];
dead.Death <- {Day=10,Cause="Slain by an Orc Warrior",Kind="battle",Enemy="Orc Warrior",EnemyType=2};
dead.Counters.battles++;S.record(dead,"death",{cause=dead.Death.Cause,kind="battle",enemy="Orc Warrior",category="battles"},10);
local archive=A.newData(1);A.add(archive,dead);
local row={Name="Hermann the Ashen",Time=10,TimeWithCompany=9,Kills=50,Battles=26,KilledBy="Slain by an Orc Warrior",Expendable=false};
A.link(archive,0,row,3);
local memorial=view(A.get(archive,3),9);memorial.Memorial <- true;
cases.memorial <- memorial;
cases.archive <- {data=archive,packed=D.CompactCodec.pack(archive)};

local ranked=S.newData(5,1,1,0,0,false);
// The current contract covers all 36 built-in distinctions; historical snapshots
// remain separate immutable fixtures.
foreach(def in M.Catalogue)
    M.award(ranked,def.id,null,"fixture",{enemy="Named Opponent"},false);
local medals=M.list(ranked);cases.catalogue <- {all=medals,display=M.displayList(medals)};
local missing=S.copy(dead);missing.Death.Kind="missing";missing.Death.Cause="Missing";missing.Milestones={};missing.MilestoneDetails={};
cases.missing <- view(missing,9);
print(json(cases)+"\n");
