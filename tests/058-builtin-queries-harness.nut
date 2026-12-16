// Fixed API1 reads and retained-history projections. No native launch is involved.
local root=vargv[0],checks=0,unexpected=0;
seterrorhandler(function(error){unexpected++;print("FAIL unexpected VM error: "+error+"\n");});
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
    if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
    return a==b;
}
::Math <- {max=function(a,b){return a>b?a:b;}};
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/vanilla_memories","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/observations","core/presentation","core/builtin_queries","core/memorial_archive","core/former_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,M=D.Milestones,Q=D.BuiltinQueries;D.Extensions.freeze();
local live={Data=S.newData(1,10,1,0,0,false),getDaysWithCompany=function(){return 9;}};
D.Characters <- {get=function(bro){if(bro!=live)throw "Inactive brother";return bro.Data;},unwrap=function(bro){return bro;},snapshot=function(bro){throw "Full presentation must not run for a thin query";}};
dofile(root+"/mod/dynamic_character_dossier/api.nut");
function fields(event,role,outcome="A"){return {event=event,role=role,outcome=outcome,peer="Konrad",consequence="Gained +1 Resolve.",title="Camp lesson",text="Learned at camp.",category="events"};}
local fresh=S.copy(live.Data);
foreach(id in [null,1,true,{},[]]){
    check(rejects(function(){::Dossier.getEligibility(live,id);}),"wrong eligibility ID type rejected");
    check(rejects(function(){::Dossier.getProgress(live,id);}),"wrong progress ID type rejected");
    check(!::Dossier.hasCapability(id),"wrong capability ID type returns false");
}
foreach(id in ["future_registry","Teacher","", "future_camp_mentor"]){
    check(rejects(function(){::Dossier.getEligibility(live,id);}),"unknown eligibility does not become an invented fact");
    check(rejects(function(){::Dossier.getProgress(live,id);}),"unknown progress stays outside fixed API1 scope");
}
foreach(method in ["getEligibility","getProgress"])foreach(target in [null,{},S.copy(live.Data)])
    check(rejects(function(){::Dossier[method](target,"teacher");}),"thin API retains active-actor target boundary");
check(same(live.Data,fresh),"invalid queries do not grant or record");
local unearned=::Dossier.getProgress(live,"teacher");
check(unearned.Value==0 && unearned.Required==1 && unearned.Remaining==1 && unearned.NextID=="teacher" && unearned.Source=="observed" && unearned.TrackingDay==10,"fresh canonical teaching has honest zero progress and its actual tracking boundary");
check(::Dossier.getProgress(live,"leviathans_bane")==null && ::Dossier.getProgress(live,"champions_bane")==null,"undiscovered standalone encounters have no progress spoiler");
check(::Dossier.getEligibility(live,"first_lifetime_kill").Day==null,"no observed first kill supplies no invented day");
D.Observations.kill(live.Data,0,1,"Hakon the Red",400,false,11,"bandit",true);
local observed=::Dossier.getEligibility(live,"first_lifetime_kill"),champion=::Dossier.getEligibility(live,"champions_bane");
check(observed.Eligible && observed.Observed && observed.Day==11 && observed.Data.enemy=="Hakon the Red","actual first lifetime kill retains observed opponent and day");
check(champion.Eligible && champion.Observed && champion.Day==11 && champion.Data.enemy=="Hakon the Red","actual champion context is a copied thin read");
observed.Data.enemy="Changed";champion.Data.enemy="Changed";
check(::Dossier.getEligibility(live,"first_lifetime_kill").Data.enemy=="Hakon the Red" && ::Dossier.getEligibility(live,"champions_bane").Data.enemy=="Hakon the Red","caller changes cannot mutate known opponent context");
foreach(day in [12,13,14])D.Observations.battle(live.Data,day-11,false,true,day,false,true);
local retreat=::Dossier.getEligibility(live,"company_retreats");
check(retreat.Value==3 && retreat.Required==3 && retreat.Eligible && retreat.Observed && retreat.Day==14,"precise company withdrawal threshold has the actual recognition date");
M.award(live.Data,"leviathans_bane",15,"observed",{location="Kraken"},false);
check(::Dossier.getEligibility(live,"leviathans_bane").Observed && ::Dossier.getProgress(live,"leviathans_bane").Day==15,"earned deed unlocks its known observed context");
local imported=S.newData(2,20,1,25,75,true);M.evaluate(imported,9);
check(Q.eligibility(imported,"veteran").Eligible && Q.eligibility(imported,"veteran").Day==null && !Q.eligibility(imported,"veteran").Observed,"native veteran totals qualify while unknown historical date remains unknown");
check(!Q.eligibility(imported,"first_lifetime_kill").Eligible,"pretracking native kill totals cannot prove a first lifetime kill");
D.Observations.kill(imported,75,76,"Bandit",60,false,21);
check(!Q.eligibility(imported,"first_lifetime_kill").Eligible,"first observed imported kill remains distinct from first lifetime kill");
local kills=Q.progress(imported,9,"kills"),service=Q.progress(imported,9,"company_service");
check(kills.MilestoneID=="seasoned_killer" && kills.Value==76 && kills.Required==100 && kills.Remaining==24 && !kills.Earned,"fixed kill family chooses the next unearned rank");
check(service.MilestoneID=="old_guard" && service.Value==9 && service.Remaining==91 && service.Source=="native_lifetime","service progress uses supplied native days rather than tracking age");
check(rejects(function(){Q.progress(imported,9,"killers_mark");}),"retired alias is outside the fixed query vocabulary");
local explicit=S.newData(3,20,1,0,0,false);
foreach(id in ["teacher","trade_remembered","learned_on_road"]){
    M.award(explicit,id,20,"explicit",{text="Attested by an independent consumer"},false);
    local e=Q.eligibility(explicit,id),p=Q.progress(explicit,19,id);
    check(e.Eligible && e.Value==null && e.Source=="explicit" && !e.Observed,"explicit role medal does not invent a native observation count");
    check(p.Earned && p.Value==null && p.Remaining==0 && p.NextID==null && p.Day==20 && !p.Observed,"explicit earned role has complete medal progress without fictional ledger coverage");
}
D.VanillaMemories.accept(explicit,"find:finder",21,fields("find","finder"));
check(Q.progress(explicit,20,"teacher").Value==null,"another role ledger does not manufacture an observed teaching count");
local beforeRoles=S.copy(live.Data);
D.VanillaMemories.accept(live.Data,"apprentice:teacher",16,fields("apprentice","teacher"));
local firstStudent=S.newData(20,16,1,0,0,false),secondStudent=S.newData(21,17,1,0,0,false);D.Extensions.recordTeaching(live.Data,firstStudent,16,"observed");
D.VanillaMemories.accept(live.Data,"apprentice:teacher",17,fields("apprentice","teacher"));D.Extensions.recordTeaching(live.Data,secondStudent,17,"observed");
local lesson=::Dossier.getEligibility(live,"teacher"),teaching=::Dossier.getProgress(live,"teaching");
check(lesson.Value==2 && lesson.Eligible && lesson.Day==16 && lesson.TrackingDay==10 && lesson.Observed,"distinct canonical students aggregate while first recognition date is stable");
check(teaching.MilestoneID=="camp_mentor" && !teaching.Earned && teaching.Value==2 && teaching.Required==3 && teaching.Remaining==1 && teaching.NextID=="camp_mentor","canonical teaching advances to the real third-distinct-student mentor threshold");
local afterRoles=S.copy(live.Data);foreach(id in ["first_lifetime_kill","company_retreats","champions_bane","veteran","leviathans_bane","teacher","trade_remembered","learned_on_road"]){
    local dto=::Dossier.getEligibility(live,id);dto.Data.modified <- true;
}
foreach(id in ["kills","battle_service","company_service","arena","teaching","teacher","veteran"]){
    local dto=::Dossier.getProgress(live,id);if(dto!=null)dto.Data.modified <- true;
}
check(same(live.Data,afterRoles),"thin queries copy context without mutating or granting medals");
for(local n=0;n<300;n++)S.record(live.Data,"story_filler",{text="An anchored later memory"},18,{importance="anchor"});
check(live.Data.History.len()==256 && S.count(live.Data,"vanilla_event")==1,"history retention remains the existing 256-row policy");
check(Q.eligibility(live.Data,"teacher").Value==2 && Q.eligibility(live.Data,"first_lifetime_kill").Day==11 && Q.eligibility(live.Data,"champions_bane").Data.enemy=="Hakon the Red","thin durable provenance survives trimmed source rows");
local invalid=S.copy(live.Data);invalid.VanillaMemories.Outcomes["apprentice:teacher"].Data.outcome="accepted";
check(rejects(function(){S.restore(invalid,invalid.UID);}),"wrong native outcome for a fixed role key is rejected on restore");
invalid=S.copy(live.Data);invalid.VanillaMemories.Outcomes["apprentice:teacher"].Data.extra <- "field";
check(rejects(function(){S.restore(invalid,invalid.UID);}),"native consequence preserves the eight-scalar envelope");
invalid=S.copy(live.Data);invalid.VanillaMemories.Outcomes["apprentice:teacher"].Count=S.Maximum;
D.VanillaMemories.accept(invalid,"brawler:learner",18,fields("brawler","learner","B"));
check(rejects(function(){D.VanillaMemories.accept(invalid,"brawler:teacher",19,fields("brawler","teacher","B"));}),"aggregate role addition rejects native signed overflow");
local view={History=[]};
function point(type,data,day=30,importance=0){return S.newEntry(type,data,day,importance);}
foreach(type in ["recruited","first_kill","first_observed_kill","permanent_injury","struck_down_survived","recovery_again","champion_kill","legendary_deed","name_changed","vanilla_event","death"]){
    view.History=[point(type,{text="Exact retained source"},null)];local p=Q.turningPoints(view);
    check(p.len()==1 && p[0].Kind==type && p[0].HistoryIndex==0 && p[0].ID=="history:0" && p[0].Day==null,"supported actual stored type has a stable same-projection link without invented day");
}
foreach(type,title in {first_kill="First blood",first_observed_kill="First recorded kill",recovery_again="Returned once more",permanent_injury="A lasting wound"}){
    view.History=[point(type,{text="Retained source"})];check(Q.turningPoints(view)[0].Title==title,"core turning-point title is concise and honest for "+type);
}
view.History=[point("vanilla_event",{title="An actual native lesson",text="Retained source"})];
check(Q.turningPoints(view)[0].Title=="An actual native lesson","authored native title wins over fixed fallback");
foreach(data in [{recovered=true},{injury="injury.missing_eye"},{champion="Hakon"}]){
    view.History=[point("battle_episode",data)];check(Q.turningPoints(view).len()==1,"composed episode retains proved recovery, wound or named champion");
}
foreach(data in [{personalKills=8},{recovered=false},{injury=""},{champion=""}]){
    view.History=[point("battle_episode",data)];check(Q.turningPoints(view).len()==0,"ordinary or empty composed data does not invent a turning point");
}
local episodeData=S.newData(4,23,1,0,0,false),episode={Rows=[]};
D.Observations.battle(episodeData,1,true,false,24,true,false,false,episode);
D.Observations.injury(episodeData,"injury.missing_eye","Missing Eye",true,24,episode);
check(D.Observations.finishEpisode(episodeData,episode),"actual observation settlement composes recorded recovery and wound");
local composed=Q.turningPoints(episodeData),found=false;
foreach(p in composed)if(p.Kind=="battle_episode")found=p.Day==24 && episodeData.History[p.HistoryIndex].Data.recovered && episodeData.History[p.HistoryIndex].Data.injury=="injury.missing_eye";
check(found,"actual composed recovery/wound links the exact retained settled Chronicle entry");
foreach(p in composed)if(p.Kind=="battle_episode")check(p.Title=="Wounded, but returned","composed title uses actual combined wound/recovery evidence");
view.History=[point("battle_episode",{champion="Hakon"})];check(Q.turningPoints(view)[0].Title=="Champion slain","champion-only composed title uses proved opponent context");
view.History=[point("narrative_event",{event="external_story",choice="fulfilled",text="Remembered"},null,S.Importance.anchor)];
check(Q.turningPoints(view).len()==1 && Q.turningPoints(view)[0].Day==null,"anchored external narrative is meaningful without assuming a historical date");
view.History=[point("narrative_event",{event="external_story",choice="fulfilled"})];
check(Q.turningPoints(view).len()==0,"ordinary story rows do not crowd compact turning points");
view.History=[];for(local n=0;n<8;n++)view.History.push(point("name_changed",{text="Name "+n},n+1));
local compact=Q.turningPoints(view);check(compact.len()==5 && compact[0].HistoryIndex==7 && compact[4].HistoryIndex==3,"latest five meaningful retained rows preserve exact indices");
compact[0].Text="Edited";check(view.History[7].Data.text=="Name 7","compact DTO mutation cannot alter source row");
view.Departure <- {Day=9,Kind="dismissed",Reason="Retired to his trade",CompensationSelected=false};
compact=Q.turningPoints(view);check(compact.len()==5 && compact[0].ID=="departure" && compact[0].HistoryIndex==null && compact[0].Day==9,"frozen departure occupies one bounded slot with no false Chronicle target");
local frozen=S.copy(live.Data);frozen.Name <- "Otto";frozen.Title <- "";frozen.Background <- "Apprentice";frozen.DaysWithCompany <- 29;frozen.Level <- 4;frozen.CurrentPermanentInjuries <- [];
frozen.OriginalDossierUID <- frozen.UID;frozen.MemorialUID <- frozen.UID;frozen.Death <- {Day=30,Kind="other",Cause="unknown"};
S.record(frozen,"death",{kind="other",cause="unknown"},30);
local projected=D.MemorialArchive.validateView(frozen);
check(!("VanillaMemories" in projected) && !("AuthoredKeys" in projected) && M.has(projected,"teacher"),"frozen memorial retains medals and readable records while discarding live observation bookkeeping");
local former=S.copy(live.Data);former.Name <- "Otto";former.Title <- "";former.Background <- "Apprentice";former.DaysWithCompany <- 29;former.Level <- 4;former.CurrentPermanentInjuries <- [];
former.OriginalDossierUID <- former.UID;former.FormerUID <- former.UID;former.Departure <- {Day=30,Kind="dismissed",CompensationSelected=false};
projected=D.FormerArchive.validateSnapshot(former);
check(!("VanillaMemories" in projected) && M.has(projected,"teacher") && projected.Departure.Day==30,"frozen former brother discards live role ledger and keeps confirmed career end");
check(unexpected==0,"thin reads and frozen projections emit no unexpected VM errors");
print("PASS builtin queries "+checks+" checks\n");
