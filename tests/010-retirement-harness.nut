// Installed asset_manager/background bodies run in the standalone VM. No game
// process, installation write, save deletion or native acceptance is involved.
local root=vargv[0],native=vargv[1],passed=0,roster=[],randomIndex=0,evils=0;
function check(v,message){if(!v)throw message;passed++;}
function rejects(fn){try{fn();}catch(error){return true;}return false;}
function same(a,b){if(typeof a!=typeof b)return false;if(typeof a=="table" || typeof a=="array"){
    if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b) || !same(v,b[k]))return false;return true;
    }
    return a==b;
}
::logWarning <- function(text){};
::Hooks <- {errorAndThrow=function(message){throw message;},error=function(message){throw message;},warn=function(message){}};
dofile(native+"/../modern_hooks/modern_hooks/q_object.nut");
::inherit <- function(path,body){return body;};
::Const <- {SkillType={Background=1,Trait=2},SkillOrder={Background=1},MoodState={Neutral=1},Bodies={AllMale=[],Muscular=[]},
    Faces={AllMale=[]},Hair={AllMale=[]},HairColors={Young=[]},Beards={All=[]},
    Attributes={Initiative=0,RangedSkill=1},FactionType={NobleHouse=1},
    Music={Retirement1Tracks=[],Retirement2Tracks=[],Retirement3Tracks=[],Retirement4Tracks=[],CrossFadeTime=0},
    Strings={CharacterNames=["Bruno"],KnightNames=["Sir Bruno"]}};
::Math <- {rand=function(a,b){return randomIndex>=a && randomIndex<=b ? randomIndex:a;}};
dofile(native+"/scripts/states/world/asset_manager.nut");
dofile(native+"/scripts/skills/backgrounds/character_background.nut");
dofile(native+"/scripts/skills/backgrounds/hedge_knight_background.nut");
local hooksOwner={getID=function(){return "mod_dynamic_character_dossier";},getName=function(){return "DCD";},
    hook=function(path,callback){check(path=="scripts/states/world/asset_manager","retirement hooks only the native ending owner");callback(::Hooks.__Q.Q(this,path,::asset_manager));}};
::DynamicCharacterDossier <- {MH=hooksOwner,Loading=false,CampaignEpoch=1};
local D=::DynamicCharacterDossier;
foreach(file in ["store","milestones","distinctions","camp_mentor","extensions","narrative","observations","retirement"])dofile(root+"/mod/dynamic_character_dossier/core/"+file+".nut");
D.Characters <- {unwrap=function(bro){return bro;},active=function(bro){return roster.find(bro)!=null;},
    alive=function(bro){return bro.Alive;},savedUID=function(flags){return flags.UID;},
    validateCached=function(bro,uid){if(!("m" in bro) || !("DCDData" in bro.m) || bro.m.DCDData==null)return;
        if(uid==0 || uid!=bro.m.DCDData.UID)throw "mismatched UID";}};
dofile(root+"/mod/dynamic_character_dossier/integration/retirement.nut");
local a={Alive=true,Flags={UID=1},m={DCDData=D.Store.newData(1,1,1,0,0,false)},
    getCurrentProperties=function(){return {getBravery=function(){return 50;}};},
    getFlags=function(){return this.Flags;},getNameOnly=function(){return "Alrik";},getBackground=function(){return this.Background;}};
a.Background <- {m=clone ::character_background.m,character_background={create=function(){}},Math=::Math,Const=::Const,
    getGoodEnding=::character_background.getGoodEnding,getBadEnding=::character_background.getBadEnding};
// getID is inherited from skill natively; the explicit stub below preserves the
// actual background's ID and good/bad text while avoiding unrelated skill setup.
a.Background.getID <- function(){return this.m.ID;};
foreach(key in ["ID","Name","Icon","IsCombatBackground"])a.Background.m[key] <- null;
::hedge_knight_background.create.call(a.Background);
local other={Alive=true,Flags={UID=2},m={DCDData=D.Store.newData(2,1,1,0,0,false)},
    getFlags=function(){return this.Flags;},getNameOnly=function(){return "Bruno";},
    getCurrentProperties=function(){return {getBravery=function(){return 100;}};},
    getBackground=function(){return {getID=function(){return "background.none";},getGoodEnding=function(){return null;},getBadEnding=function(){return null;}};}};
roster=[a,other];
::World <- {getPlayerRoster=function(){return {getAll=function(){return clone roster;}};},
    Statistics={getFlags=function(){return {get=function(key){return evils;}};}},
    EntityManager={getSettlements=function(){return [{getNameOnly=function(){return "Testheim";}}];}},
    FactionManager={getFactionsOfType=function(type){return [{getName=function(){return "Test House";}}];}}};
local assets=::asset_manager;assets.setdelegate(getroottable());assets.m.BusinessReputation=0;
assets.isIronman=function(){return false;};assets.getScore=function(){return 1;};assets.getName=function(){return "Test Company";};
assets.updateAchievement <- function(name,value,maximum){};assets.Music <- {setTrackList=function(tracks,time){}};
assets.buildGameFinishText=function(text){return text;};
assets.buildTextFromTemplate <- function(text,vars){return text;};
::World.Assets <- assets;
local nativeBackground=D.Store.copy(a.Background.m),before=D.Store.copy(a.m.DCDData);
local plain=assets.getGameFinishData(true);
check(plain.Text.find(a.Background.getBadEnding())!=null,"ordinary retirement retains installed native background ending verbatim");
check(same(before,a.m.DCDData) && same(nativeBackground,a.Background.m),"ordinary projection changes no saved facts or background");
D.Milestones.award(a.m.DCDData,"blooded",1);check(D.Retirement.epilogue(a.m.DCDData)=="","first battle does not invent an exceptional ending");
D.Milestones.award(a.m.DCDData,"company_relic",250);D.Milestones.award(a.m.DCDData,"leviathans_bane",251);
D.Distinctions.ensure(a.m.DCDData).ActiveID="company_relic";
local memory=D.Retirement.epilogue(a.m.DCDData),saved=D.Store.copy(a.m.DCDData),finished=assets.getGameFinishData(true);
check(memory.find("Kraken")!=null && memory.find("two hundred and fifty")==null,"rarer earned deed takes priority over a service milestone and selected benefit");
check(finished.Text.find(a.Background.getBadEnding())!=null && finished.Text.find(memory)!=null,"native bad post-retirement fate is preserved with the factual career epilogue");
check(finished.Image==plain.Image && finished.Score==plain.Score,"native company ending and score remain native");
evils=2;assets.m.BusinessReputation=6000;local good=assets.getGameFinishData(true);
check(good.Text.find(a.Background.getGoodEnding())!=null && good.Text.find(memory)!=null,"native positive background ending and chosen actor receive the same earned career memory");
check(good.Text.find(a.Background.getBadEnding())==null && roster.len()==2,"native positive selection neither substitutes a bad fate nor mutates the real roster");
evils=0;assets.m.BusinessReputation=0;
check(same(saved,a.m.DCDData) && same(nativeBackground,a.Background.m),"qualified ending cannot mutate data, rewards or native background text");
check(assets.getGameFinishData(true).Text==finished.Text && same(saved,a.m.DCDData),"repeat projection neither duplicates paragraphs nor changes history");
// Every farewell is told to the captain. No current pupil, younger man or third
// participant is inferred from a milestone earned earlier in somebody's life.
local fullRoster=roster,originalData=a.m.DCDData;roster=[a];
foreach(row in D.Retirement.Endings) {
    a.m.DCDData=D.Store.newData(1,1,1,0,0,false);a.m.DCDData.Milestones[row[0]] <- 1;
    local soloBefore=D.Store.copy(a.m.DCDData),solo=assets.getGameFinishData(true);
    check(solo.Text.find(row[1])!=null && solo.Text.find(a.Background.getBadEnding())!=null,"sole brother receives the qualified captain farewell with native fate intact: "+row[0]);
    check(row[1].find("younger")==null && row[1].find("old pupil")==null && row[1].find("the others")==null
        && same(soloBefore,a.m.DCDData),"solo prose neither materializes other attendees nor mutates facts: "+row[0]);
}
a.m.DCDData=originalData;roster=fullRoster;
check(roster.len()==2 && assets.getGameFinishData(true).Text.find(memory)!=null,"two-brother roster retains its earned farewell");
other.m.DCDData.UID=1;
check(assets.getGameFinishData(true).Text.find(memory)==null,"duplicate captured UID with a different actor flag refuses attribution");
other.m.DCDData.UID=2;other.Flags.UID=1;
check(assets.getGameFinishData(true).Text.find(memory)==null,"duplicate flag UID with a mismatched cache refuses attribution");
other.m.DCDData.UID=1;
check(assets.getGameFinishData(true).Text.find(memory)==null,"two internally matching actors with the same UID are still ambiguous");
other.Flags.UID=2;other.m.DCDData.UID=2;
local otherData=other.m.DCDData;other.Flags.UID=0;other.m.DCDData=null;
check(assets.getGameFinishData(true).Text.find(memory)!=null && other.Flags.UID==0 && other.m.DCDData==null,"an untracked roster brother is inspected without allocating an identity or importing facts");
other.Flags.UID=2;other.m.DCDData=otherData;
check(same(saved,a.m.DCDData),"refused duplicate identities leave the selected brother's saved facts unchanged");
local stableFlags=a.getFlags;a.getFlags=function(){D.CampaignEpoch++;return this.Flags;};
check(assets.getGameFinishData(true).Text.find(memory)==null,"epoch change during identity reads cannot append stale career prose");a.getFlags=stableFlags;
check(assets.getGameFinishData(false).Text.find(memory)==null,"defeat cannot gain a retirement epilogue");
check(assets.addBrotherEnding([a],[],true).find(memory)==null,"direct helper and dismissal-like calls cannot masquerade as retirement");
a.Alive=false;check(assets.getGameFinishData(true).Text.find(memory)==null,"dead actor cannot receive a living retirement epilogue");a.Alive=true;
a.m.DCDData.Death <- {Day=252};check(assets.getGameFinishData(true).Text.find(memory)==null,"confirmed death metadata cannot be overwritten by a retirement projection");delete a.m.DCDData.Death;
a.m.DCDData.Departure <- {Day=252,Kind="dismissed"};check(assets.getGameFinishData(true).Text.find(memory)==null,"dismissal remains distinct from retirement");delete a.m.DCDData.Departure;
D.Loading=true;check(assets.getGameFinishData(true).Text.find(memory)==null,"campaign load cannot attribute a retirement memory");D.Loading=false;
a.Flags.UID=7;check(assets.getGameFinishData(true).Text.find(memory)==null,"mismatched cached identity preserves native result");a.Flags.UID=1;
local selected=D.RetirementRuntime.selected([a,other],[a]);check(selected==other,"native selected actor is identified by exact removal rather than first roster position");
check(D.RetirementRuntime.selected([a,other],[])==null && D.RetirementRuntime.selected([a,other],[{}])==null,"ambiguous native removals receive no invented attribution");
local wrappedBuild=assets.buildTextFromTemplate;assets.buildTextFromTemplate=function(text,vars){D.CampaignEpoch++;return text;};
check(assets.getGameFinishData(true).Text.find(memory)==null,"epoch change during native ending refuses stale attribution");assets.buildTextFromTemplate=wrappedBuild;
assets.buildTextFromTemplate=function(text,vars){throw "native interrupted";};local thrown=false;try{assets.getGameFinishData(true);}catch(error){thrown=true;}
check(thrown && D.RetirementRuntime.Context==null,"native interruption propagates and restores retirement context");assets.buildTextFromTemplate=wrappedBuild;
local orphan=D.Store.newData(2,1,1,0,0,false);
check(D.Retirement.epilogue(orphan)=="","story offers and unknown metadata cannot grant an ending");
foreach(row in D.Retirement.Endings)check(D.Milestones.definition(row[0])!=null || row[0]=="beyond_the_last_tale","each paragraph has an explicit existing earned milestone");
local nonhuman=D.Store.newData(3,1,1,0,0,false);
D.Observations.kill(nonhuman,0,1,"Goblin Overseer",200,false,20,1,true);
local championText=D.Retirement.epilogue(nonhuman);
check("champions_bane" in nonhuman.Milestones && championText.find("champion he killed")!=null
    && championText.find("the man's")==null,"actual nonhuman champion qualification receives a species-neutral farewell");
// Concrete NE acquisition consumers use the existing accepted outcome writer.
// Native battle/grant authority belongs to NE, not to this read-only projection.
local owner="mod_narrative_expansion_stage1",N=D.Narrative,E=D.Extensions;
E.provider(owner,true);E.Frozen=true;
function artifact(key,uid=1) {
    local owner="mod_narrative_expansion_stage1";
    return {Event=owner+":artifact_"+key,Choice=owner+":keep",Instance=owner+":artifact."+key,
        Title="An artifact recovered",Text="Helped recover an artifact after the company won its site battle.",
        Participants=[{UID=uid,Role="recipient",Name="Alrik"}],Item="ne_"+key};
}
local savedCareer=a.m.DCDData;
foreach(def in D.Retirement.ArtifactEndings) {
    local career=D.Store.newData(1,1,1,0,0,false),outcome=artifact(def[0]);
    check(N.canRecordOutcomes(owner,career,[outcome],20) && N.record(owner,career,outcome,20),
        "actual API 1 admission accepts a concrete personal recovery: "+def[0]);
    local accepted=D.Store.copy(career);a.m.DCDData=career;
    local projected=assets.getGameFinishData(true);
    check(projected.Text.find(def[1])!=null && projected.Text.find(a.Background.getBadEnding())!=null,
        "accepted recovery appends its farewell beside the native selected fate: "+def[0]);
    check(projected.Text.find(def[1],projected.Text.find(def[1])+1)==null
        && assets.getGameFinishData(true).Text==projected.Text && same(accepted,career),
        "reopening retirement adds exactly one paragraph and never writes proof/rewards: "+def[0]);
    check(!N.record(owner,career,outcome,21) && career.StoryData.Outcomes[0].Day==20,
        "duplicate acquisition preserves its accepted date: "+def[0]);
    check(D.Retirement.epilogue(D.Store.restore(D.Store.copy(career),1))==def[1],
        "same-build restore preserves exact acquired-person qualification: "+def[0]);
    career.History.clear();check(D.Retirement.epilogue(career)==def[1],
        "bounded Chronicle trimming cannot erase accepted narrative authority: "+def[0]);
    career.History=accepted.History;
    foreach(kind in ["Death","Departure"]) {
        local archived=D.Store.copy(career);archived[kind] <- {Day=21};
        check(D.Retirement.epilogue(archived)=="","accepted recovery does not replace a recorded completed fate: "+kind);
    }
    a.Flags.UID=99;check(assets.getGameFinishData(true).Text.find(def[1])==null,
        "mismatched live recipient identity cannot receive an accepted artifact farewell");a.Flags.UID=1;
}
local artifactCareer=D.Store.newData(1,1,1,0,0,false);
N.record(owner,artifactCareer,artifact("pilgrims_coat"),20);
N.record(owner,artifactCareer,artifact("last_man_falchion"),21);
N.record(owner,artifactCareer,artifact("mournmail"),22);
check(D.Retirement.epilogue(artifactCareer)==D.Retirement.ArtifactEndings[0][1],
    "several accepted recoveries choose one explicit fixed-priority farewell");
D.Milestones.award(artifactCareer,"company_relic",250);D.Milestones.award(artifactCareer,"arena_legend",251);
check(D.Retirement.epilogue(artifactCareer)==D.Retirement.ArtifactEndings[0][1],
    "accepted personal recovery precedes ordinary arena/service tallies");
D.Milestones.award(artifactCareer,"winters_bane",252);
check(D.Retirement.epilogue(artifactCareer)==D.Retirement.Endings[4][1],
    "exceptional native deed retains priority over artifact recovery");
foreach(field,value in {Choice=owner+":decline",Event=owner+":artifact_watchmans_token",
    Instance=owner+":artifact.other",Item="ne_other"}) {
    local career=D.Store.newData(1,1,1,0,0,false),outcome=artifact("mournmail");outcome[field]=value;
    N.record(owner,career,outcome,20);
    check(D.Retirement.epilogue(career)=="","nonmatching accepted proof is not an artifact acquisition: "+field);
}
foreach(mode in ["other_recipient","witness","empty","unknown_day"]) {
    local career=D.Store.newData(1,1,1,0,0,false),outcome=artifact("mournmail");
    if(mode=="other_recipient")outcome.Participants[0].UID=2;
    if(mode=="witness")outcome.Participants[0].Role="witness";
    if(mode=="empty")outcome.Participants=[];
    N.record(owner,career,outcome,mode=="unknown_day" ? null : 20);
    check(D.Retirement.epilogue(career)=="","personal acquisition refuses missing current-recipient/date authority: "+mode);
}
local foreign="another_story_mod",foreignCareer=D.Store.newData(1,1,1,0,0,false),foreignOutcome=artifact("mournmail");
E.Providers[foreign] <- {Metrics={},Milestones={},Families={},Presentations={}};
foreach(field in ["Event","Choice","Instance"])foreignOutcome[field]=foreign+foreignOutcome[field].slice(owner.len());
N.record(foreign,foreignCareer,foreignOutcome,20);
check(D.Retirement.epilogue(foreignCareer)=="","a foreign provider's similarly named item/story does not qualify");
local noProof=D.Store.newData(1,1,1,0,0,false);
noProof.Narrative["event.ne_artifact_mournmail"] <- "keep";
check(D.Retirement.epilogue(noProof)=="","an offer, ordinary narrative marker or item-like label is not accepted acquisition proof");
noProof.StoryData={OfferedEnding="not accepted"};
check(rejects(function(){D.Retirement.epilogue(noProof);}),"malformed narrative storage refuses projection rather than granting a story ending");
local fallback=D.Store.newData(1,1,1,0,0,false);N.record(owner,fallback,artifact("mournmail"),20);
local fallbackBefore=D.Store.copy(fallback);E.Providers={};
check(D.Retirement.epilogue(fallback)==D.Retirement.ArtifactEndings[0][1] && same(fallbackBefore,fallback),
    "optional provider absence retains already accepted history without registration or writes");
a.m.DCDData=savedCareer;
// The six finale choices use the real API envelope, not background or item
// membership. Source-driven native ending calls are still offline evidence.
dofile(root+"/mod/dynamic_character_dossier/core/presentation.nut");
dofile(root+"/mod/dynamic_character_dossier/core/builtin_queries.nut");
E.Providers[owner] <- {Metrics={},Milestones={},Families={},Presentations={}};
function finale(key,branch,uid=1) {
    local owner="mod_narrative_expansion_stage1",event=owner+":ne013_"+key+"_finale";
    return {Event=event,Choice=owner+":"+branch,Instance=event+"."+branch,Title="A personal decision",
        Text="Made an accepted personal decision.",Participants=[{UID=uid,Role="recipient",Name="Alrik"}],Item=""};
}
local paragraphs=0;
foreach(def in D.Retirement.PersonalEndings)foreach(branch in def[1]) {
    local career=D.Store.newData(1,1,1,0,0,false),outcome=finale(def[0],branch[0]);
    check(N.canRecordOutcomes(owner,career,[outcome],20) && N.record(owner,career,outcome,20),
        "finale admission accepts exact recipient proof: "+def[0]+"/"+branch[0]);
    career.Name <- "Renamed Brother";career.DaysWithCompany <- 20;career.CurrentPermanentInjuries <- [];
    local before=D.Store.copy(career);a.m.DCDData=career;
    local finished=assets.getGameFinishData(true),memory=D.Retirement.personalMemory(career);
    check(memory!=null && memory.Day==20 && finished.Text.find(branch[1])!=null
        && finished.Text.find(a.Background.getBadEnding())!=null && finished.Text.find(branch[1],finished.Text.find(branch[1])+1)==null,
        "exact finale adds one memory beside actual native background text: "+branch[0]);
    check(D.Presentation.summary(career).find(branch[2])!=null && career.StoryData.Outcomes[0].Outcome.Participants[0].Name=="Alrik"
        && same(before,career) && assets.getGameFinishData(true).Text==finished.Text,
        "renamed recipient, summary and repeated retirement preserve captured name, accepted day, selection and rewards");
    local view=D.Presentation.prepare(D.Store.copy(career)),points=D.BuiltinQueries.turningPoints(view);
    check(points.len()==1 && points[0].Day==20 && view.History[points[0].HistoryIndex].Data.instance==outcome.Instance
        && points[0].Text==outcome.Text && same(before,career),"accepted personal fact uses existing exact Chronicle history link without new saved state");
    check(!N.record(owner,career,outcome,21) && D.Retirement.personalMemory(D.Store.restore(D.Store.copy(career),1)).Day==20,
        "same-build restore and duplicate finale preserve first accepted proof date");
    foreach(kind in ["Death","Departure"]) {
        local archived=D.Store.copy(career);archived[kind] <- {Day=21,Kind=kind=="Death" ? "missing":"dismissed"};
        check(D.Retirement.epilogue(archived)=="" && D.Presentation.summary(archived).find(branch[2])!=null,
            "accepted career fact survives archive without adding living retirement prose: "+kind);
    }
    D.Milestones.award(career,"company_relic",250);
    check(D.Retirement.epilogue(career)==branch[1],"personal finale outranks ordinary service");
    D.Milestones.award(career,"champion_hunter",251);
    check(D.Retirement.epilogue(career)==D.Retirement.Endings[6][1],"Champion Hunter outranks personal finale");
    D.Milestones.award(career,"arena_legend",252);
    check(D.Retirement.epilogue(career)==D.Retirement.Endings[5][1],"Arena Legend has explicit priority over champion and personal memories");
    N.record(owner,career,artifact("mournmail"),253);
    check(D.Retirement.epilogue(career)==D.Retirement.ArtifactEndings[0][1],"accepted artifact outranks arena and personal memories");
    foreach(id in ["leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"]) {
        local trial=D.Store.copy(career);D.Milestones.award(trial,id,254);
        check(D.Retirement.epilogue(trial)!=D.Retirement.ArtifactEndings[0][1],"exceptional landmark remains above artifact: "+id);
    }
    career.Milestones.beyond_the_last_tale <- 255;
    check(D.Retirement.epilogue(career)==D.Retirement.Endings[0][1],"chronicler refusal remains first");
    paragraphs++;
}
check(D.Retirement.Endings.len()==22 && D.Retirement.ArtifactEndings.len()==3
    && D.Retirement.PersonalEndings.len()==3 && paragraphs==6,"28 memory entries retain exactly 31 paragraph variants");
foreach(mode in ["event","choice","instance","item","other_recipient","witness","participant","empty","two_recipients","extra_witness","unknown_day"]) {
    local career=D.Store.newData(1,1,1,0,0,false),outcome=finale("sapper","braced");
    if(mode=="event")outcome.Event=owner+":ne013_sapper_recruit";
    if(mode=="choice")outcome.Choice=owner+":leave";
    if(mode=="instance")outcome.Instance=owner+":ne013_sapper_finale.other";
    if(mode=="item")outcome.Item="some_item";
    if(mode=="other_recipient")outcome.Participants[0].UID=2;
    if(mode=="witness" || mode=="participant")outcome.Participants[0].Role=mode;
    if(mode=="empty")outcome.Participants=[];
    if(mode=="two_recipients")outcome.Participants.push({UID=2,Role="recipient",Name="Bruno"});
    if(mode=="extra_witness")outcome.Participants.push({UID=2,Role="witness",Name="Bruno"});
    N.record(owner,career,outcome,mode=="unknown_day" ? null:20);
    local before=D.Store.copy(career);
    check(D.Retirement.personalMemory(career)==null && D.Retirement.epilogue(career)=="" && same(before,career),
        "personal finale refuses inexact recipient authority without writes: "+mode);
}
local ambiguous=D.Store.newData(1,1,1,0,0,false);
N.record(owner,ambiguous,finale("sapper","braced"),20);N.record(owner,ambiguous,finale("sapper","propped"),21);
check(D.Retirement.personalMemory(ambiguous)==null,"contradictory completion branches receive no invented combined memory");
local full=D.Store.newData(1,1,1,0,0,false);N.record(owner,full,finale("veteran","names"),20);
for(local i=1;i<64;i++) {
    local other=finale("veteran","names");other.Instance=owner+":other."+i;N.record(owner,full,other,20+i);
}
local fullBefore=D.Store.copy(full);E.Providers={};
check(D.Retirement.personalMemory(full).Branch=="names" && full.StoryData.Outcomes.len()==64 && same(fullBefore,full),
    "full 64-outcome envelope and absent provider keep accepted personal memory read-only");
full.History.clear();check(D.Retirement.personalMemory(full).Day==20 && D.BuiltinQueries.turningPoints(full).len()==0,
    "trimmed history preserves durable accepted proof without inventing a lost Chronicle link");
local foreignPersonal=D.Store.newData(1,1,1,0,0,false),foreignFinale=finale("bailiff","supported");
E.Providers[foreign] <- {Metrics={},Milestones={},Families={},Presentations={}};
foreach(field in ["Event","Choice","Instance"])foreignFinale[field]=foreign+foreignFinale[field].slice(owner.len());
N.record(foreign,foreignPersonal,foreignFinale,20);
check(D.Retirement.personalMemory(foreignPersonal)==null,"similarly named foreign-provider finale never grants an NE memory");
a.m.DCDData=savedCareer;
print("PASS "+passed+" retirement010 native-source checks\n");
