local root=vargv[0];
::DynamicCharacterDossier <- {};
dofile(root+"/mod/dynamic_character_dossier/core/store.nut");
local S=::DynamicCharacterDossier.Store;
dofile(root+"/mod/dynamic_character_dossier/core/milestones.nut");
dofile(root+"/mod/dynamic_character_dossier/core/distinctions.nut");
dofile(root+"/mod/dynamic_character_dossier/core/camp_mentor.nut");
dofile(root+"/mod/dynamic_character_dossier/core/presentation.nut");
dofile(root+"/mod/dynamic_character_dossier/core/observations.nut");
local O=::DynamicCharacterDossier.Observations;
local checks=0;
function check(value,message) { if (!value) throw "FAIL "+message; checks++; }
local a=S.newData(1,7,7,0,0,false), b=S.newData(2,7,1,20,31,true);
S.record(a,"recruited",{},7);
S.record(a,"narrative_event",{event="stranger",choice="help"},8);
check(S.has(a,"stranger","help"),"narrative exact match");
check(!S.has(a,"stranger","rob"),"choice mismatch");
check(!S.has(b,"stranger"),"independent brothers");
for(local i=0;i<300;i++) S.record(a,"note",{text="test"},9+i);
check(a.History.len()==S.HistoryLimit,"chronicle bound");
check(S.count(a,"note")==300,"untrimmed lifetime count");
check(S.has(a,"stranger","help"),"narrative fact survives trimming");
local copy=S.copy(a); copy.Counters.kills=999; copy.Narrative.stranger.clear();
check(a.Counters.kills==0 && S.has(a,"stranger","help"),"deep defensive copy");
check(S.increment(a,"retreats")==1,"counter increment");
check(S.restore(S.copy(a),1).UID==1,"schema round trip");
local bad=0;
foreach(f in [function(){S.restore(a,2);}, function(){S.record(a,"note",{actor={}},1);}, function(){S.increment(a,"invented");}, function(){S.record(a,"narrative_event",{},1);}]) { try {f();} catch(e){bad++;} }
check(bad==4,"invalid inputs rejected");
local c=S.newData(3,1,1,0,0,false);
check(!O.kill(c,0,0,"Uncredited",0,false,1),"uncredited kill ignored");
check(O.kill(c,0,1,"Brigand",100,false,2) && c.FirstKill.first_lifetime,"first native kill");
check("first_blood" in c.Milestones && S.count(c,"first_kill")==1 && S.count(c,"milestone")==0,"First Blood uses the first-kill story without a duplicate milestone row");
O.kill(c,1,2,"Friendly",999,true,2);
check(c.NotableKill.enemy=="Brigand","friendly kill excluded from strongest");
O.kill(c,2,3,"Orc",500,false,3);
check(c.NotableKill.enemy=="Orc" && S.count(c,"first_kill")==1,"record kill and first only once");
check(O.battle(c,1,true,false,3),"battle participation");
check(!O.battle(c,1,true,false,3),"duplicate combat result ignored");
O.battle(c,2,true,true,4);
O.battle(c,3,false,true,5);
check(c.Counters.victories==1 && c.Counters.retreats==2,"individual and company retreats");
for(local i=4;i<=11;i++) O.battle(c,i,true,false,i);
check(S.count(c,"first_battle")==1 && S.count(c,"first_retreat")==1,"first occurrence only");
local defeated=S.newData(41,1,1,0,0,false);
O.battle(defeated,1,false,false,2);
check(defeated.Counters.retreats==1 && S.count(defeated,"first_retreat")==0,"a non-retreat defeat contributes to the mixed counter without inventing a withdrawal");
O.battle(defeated,2,false,false,3,false,true);
check(defeated.Counters.retreats==2 && S.count(defeated,"first_retreat")==1 && defeated.History.top().Day==3,"the first actual company retreat is recorded after an earlier defeat");
O.battle(defeated,3,false,true,4);
check(S.count(defeated,"first_retreat")==1,"later personal flight never repeats the first withdrawal");
local flown=S.newData(42,1,1,0,0,false);
O.battle(flown,1,true,true,2);
check(flown.Counters.retreats==1 && S.count(flown,"first_retreat")==1,"personal flight records withdrawal even when the company wins");
check(S.count(c,"milestone")==0 && "blooded" in c.Milestones,"first battle medal remains without obsolete threshold rows");
O.injury(c,"injury.cut","Cut",false,12); O.injury(c,"injury.eye","Missing Eye",true,13);
check(c.Counters.injuries==2 && c.Counters.permanent_injuries==1 && S.count(c,"permanent_injury")==1,"counter versus notable injury");
O.kill(b,31,32,"Brigand",100,false,9);
check(!b.FirstKill.first_lifetime && S.count(b,"first_observed_kill")==1,"no fabricated old first kill");
check(S.count(b,"notable_kill")==0 && b.FirstKill.enemy=="Brigand" && b.NotableKill.enemy=="Brigand","first observed imported kill has one story row and retains both facts");
O.kill(b,32,33,"Orc Warrior",300,false,10);
check(S.count(b,"notable_kill")==1 && b.NotableKill.enemy=="Orc Warrior","later stronger opponent still receives its own row");
local M=::DynamicCharacterDossier.Milestones;
local nativeTotals=S.newData(20,200,1,67,67,true);
M.evaluate(nativeTotals,199);
check(nativeTotals.Milestones.veteran==null && nativeTotals.MilestoneDetails.killer.source=="native_total" && nativeTotals.History.len()==0,"authoritative totals qualify without an invented date or row");
local unsupported=S.copy(nativeTotals);delete unsupported.MilestoneDetails;local unsupportedBefore=S.copy(unsupported),refused=false;
try{S.restore(unsupported,20);}catch(e){refused=true;}
check(refused && !("MilestoneDetails" in unsupported) && unsupported.Counters.kills==unsupportedBefore.Counters.kills,"older incomplete envelope is rejected without repair");
local fresh=S.newData(22,1,1,0,0,false);
check(M.award(fresh,"veteran",9,"explicit",{event="test"}) && !M.award(fresh,"veteran",10),"award idempotent");
check(S.count(fresh,"milestone")==1 && fresh.Milestones.veteran==9,"one award one entry");
local restored=S.restore(S.copy(fresh),22);
check(restored.MilestoneDetails.veteran.Data.event=="test" && !M.award(restored,"veteran",11),"milestone persistence");
local listed=M.list(restored);listed[0].Name="changed";check(M.list(restored)[0].Name=="Veteran","milestone list detached");
listed[0].Data.event="mutated";check(M.list(restored)[0].Data.event=="test","public milestone metadata is a defensive copy");
local invalid=0;try{M.award(fresh,"imaginary",1);}catch(e){invalid++;}
check(invalid==1,"unknown milestone rejected");
local crossings=S.newData(23,1,1,9,9,false); M.evaluate(crossings,0);
O.kill(crossings,9,10,"Bandit",100,false,10,1,false);
check("first_blood" in crossings.Milestones && S.count(crossings,"milestone")==0,"current first-kill medal exists without obsolete threshold row");
O.kill(crossings,10,11,"Bandit",100,false,10,1,false);
check(S.count(crossings,"milestone")==0,"no duplicate obsolete threshold on next kill");
O.battle(crossings,10,true,false,10,true);
check("blooded" in crossings.Milestones && crossings.Survivals==1 && "survivor" in crossings.Milestones,"battle threshold and confirmed survival");
O.battle(crossings,11,true,false,11,true);
check(S.count(crossings,"first_victory")==1 && S.count(crossings,"struck_down_survived")==1 && crossings.Survivals==2,"curated first victory and survival");
O.kill(crossings,11,12,"Named Champion",500,false,12,2,true);
check(S.count(crossings,"champion_kill")==1 && crossings.NotableKill.enemy=="Named Champion","champion and strongest retained without repeated prose");
O.kill(crossings,12,13,"Friendly Champion",600,true,13,2,true);
check(S.count(crossings,"champion_kill")==1,"friendly champion excluded");
O.injury(crossings,"injury.eye","Missing Eye",true,14);O.injury(crossings,"injury.finger","Missing Finger",true,15);
check(crossings.Milestones.scarred_once==14,"two distinct permanent injuries qualify");
M.evaluate(crossings,100,101,"observed");check(crossings.Milestones.old_guard==101,"service milestone");
for(local i=0;i<S.HistoryLimit+20;i++)S.record(crossings,"test_note",{},200+i);
check("survivor" in crossings.Milestones && S.count(crossings,"first_victory")==1 && crossings.History.len()==S.HistoryLimit,"milestones and firsts survive trim");
foreach(total in [10,25,50,100]) {
    local threshold=S.newData(100+total,1,1,total-1,total-1,true);M.evaluate(threshold,0);
    local rows=S.count(threshold,"milestone");
    O.kill(threshold,total-1,total,"Orc",100,false,20);O.battle(threshold,total,true,false,20);
    local visible=total==10 ? 0 : [50,100].find(total)!=null ? 2 : 1;
    check(S.count(threshold,"milestone")==rows+visible,"current medal thresholds crossed exactly once at "+total);
    O.kill(threshold,total,total+1,"Orc",100,false,21);O.battle(threshold,total+1,true,false,21);
    check(S.count(threshold,"milestone")==rows+visible,"no repeat after threshold "+total);
}
local aliases=S.newData(308,1,1,0,0,false);M.award(aliases,"killer",45,"observed",{enemy="Orc"});
check(M.has(aliases,"killer") && !M.has(aliases,"killers_mark") && M.definition("reaper")==null,"retired aliases do not resolve to current awards");
local metadata=M.list(aliases);metadata[0].Tags.push("changed");metadata[0].Data.enemy="changed";
check(M.list(aliases)[0].Tags.find("changed")==null && M.list(aliases)[0].Data.enemy=="Orc","medal tags and earned context are defensive copies");
foreach(def in M.Catalogue) {
    check(def.flavor.len()>0 && def.family.len()>0 && def.category.len()>0 && def.tags.len()>0 && def.icon.find("ui/milestones/dcd_0614/")==0,"complete presentation metadata for "+def.id);
}
local medalOrder=["veteran","old_guard","blooded","first_blood","killer","seasoned_killer","champions_bane","scarred_once","iron_remains","survivor","twice_born","orcslayer","grave_walker","beast_hunter","mark_of_flight","teacher","trade_remembered","learned_on_road","battle_hardened_100","company_relic","deaths_companion","arena_blooded","arena_champion","arena_legend","champion_hunter","leviathans_bane","the_unbroken_line","lorebreaker","winters_bane","company_hand","company_pillar","seasoned","first_bout","arena_contender","war_worn","camp_mentor"];
foreach(index,def in M.Catalogue) {
    check(def.id==medalOrder[index] && ["honor","mark"].find(def.family)!=null && ["service","combat","survival","enemy","story"].find(def.category)!=null,"curated medal order and fixed art vocabulary for "+def.id);
}
check(M.definition("blooded").tags.find("confidence")!=null && M.definition("scarred_once").tags.find("trauma")!=null && M.definition("twice_born").tags.find("occult-candidate")!=null,"future narrative tags describe lived experience rather than thresholds");
check(M.definition("grave_walker").family=="mark" && M.definition("grave_walker").category=="enemy" && M.definition("orcslayer").family=="honor","enemy medals preserve the specified honor-versus-mark art distinction");
local historicalRows=S.newData(309,30,1,0,1,true);S.record(historicalRows,"champion_kill",{enemy="Champion",enemyType=1},25);M.evaluate(historicalRows,0);
check(!M.has(historicalRows,"champions_bane"),"evaluation does not reconstruct an award from retained prose");
local named=S.newData(311,30,1,0,0,true);named.NotableKill={enemy="Champion by Name",xp=999};M.evaluate(named,0);
check(!M.has(named,"champions_bane"),"names and strongest-opponent XP do not prove a champion kill");
local hunt=S.newData(312,1,1,0,0,false);O.kill(hunt,0,1,"Orc Warrior",300,false,5,4,false,true,false);
check(M.has(hunt,"orcslayer") && hunt.MilestoneDetails.orcslayer.Data.enemyType==4 && S.count(hunt,"milestone")==0,"confirmed orc kill shares first-kill prose and retains structured context");
O.kill(hunt,1,2,"Unhold",200,false,6,5,false,false,true);
check(M.has(hunt,"beast_hunter") && S.count(hunt,"milestone")==1 && hunt.History.top().Data.enemy=="Unhold","major beast below the strongest kill earns one contextual story row");
O.kill(hunt,2,3,"Unhold",200,false,7,5,false,false,true);
check(S.count(hunt,"milestone")==1,"repeated major beast kills do not duplicate the medal");
local friendly=S.newData(313,1,1,0,0,false);O.kill(friendly,0,1,"Friendly",999,true,5,4,true,true,true);
check(!M.has(friendly,"orcslayer") && !M.has(friendly,"beast_hunter") && !M.has(friendly,"champions_bane"),"friendly credited kill cannot earn enemy-type medals");
local missed=S.newData(314,1,1,0,0,false);O.kill(missed,0,0,"Uncredited",999,false,5,4,true,true,true);
check(missed.Milestones.len()==0,"uncredited targets cannot earn enemy medals");
local incidents=S.newData(315,1,1,0,0,false);
O.battle(incidents,1,true,true,5,false,false,false);
check(incidents.Counters.retreats==1 && incidents.Counters.company_retreats==0,"individual withdrawal from a victory is not a company retreat");
for(local total=2;total<=4;total++)O.battle(incidents,total,false,true,total+5,true,true,true);
check(incidents.Counters.company_retreats==3 && M.has(incidents,"mark_of_flight") && incidents.Survivals==3 && M.has(incidents,"twice_born"),"third confirmed company retreat and rescue each earn a medal");
local incidentRows=S.count(incidents,"milestone");O.battle(incidents,4,false,true,99,true,true,true);
check(incidents.Counters.company_retreats==3 && incidents.Survivals==3 && S.count(incidents,"milestone")==incidentRows,"duplicate battle result cannot duplicate counters or incident medals");
for(local total=5;total<=11;total++)O.battle(incidents,total,true,false,total+5,false,false,true);
check(incidents.Counters.undead_battles==10 && M.has(incidents,"grave_walker"),"ten precisely classified undead battles qualify Grave Walker");
local injured=S.newData(316,1,1,0,0,false);
O.injury(injured,"eye","Eye",true,10);check(M.has(injured,"scarred_once") && !M.has(injured,"iron_remains"),"one permanent injury earns new Scarred without changing old scarred query");
O.injury(injured,"finger","Finger",true,11);O.injury(injured,"ear","Ear",true,12);
check(M.has(injured,"iron_remains") && injured.Milestones.iron_remains==12,"third distinct permanent injury earns Iron Remains");
local exactCounters=S.newData(317,1,1,100,100,true);exactCounters.Counters.retreats=99;M.evaluate(exactCounters,100);
check(exactCounters.Counters.company_retreats==0 && exactCounters.Counters.undead_battles==0 && !M.has(exactCounters,"mark_of_flight") && !M.has(exactCounters,"grave_walker"),"classified counters never guess from aggregate totals");
local savedMedals=S.copy(incidents);O.battle(incidents,12,true,false,50,true,true,true);incidents.Milestones.orcslayer <- 50;
incidents=S.restore(savedMedals,315);
check(!M.has(incidents,"orcslayer") && incidents.Counters.company_retreats==3 && M.has(incidents,"twice_born"),"save rollback preserves earned counters and removes future medals");
local allMedals=S.newData(318,1,1,0,0,false);foreach(def in M.Catalogue)M.award(allMedals,def.id,2,"fixture",null,false);
check(M.list(allMedals).len()==36 && allMedals.History.len()==0 && S.restore(S.copy(allMedals),318).Milestones.len()==36,"all primary medals round-trip without synthetic prose");
local oneBro=S.newData(319,1,1,0,0,false);check(!M.has(oneBro,"twice_born") && oneBro.Counters.undead_battles==0,"medals and new classified counters are independent per brother");
local P=::DynamicCharacterDossier.Presentation;
local view=S.copy(fresh);view.Name <- "Dietrich";view.DaysWithCompany <- 0;view.CurrentPermanentInjuries <- [];
check(P.summary(view).find("just joined")!=null && P.summary(view).find("No battles with the company have been recorded.")!=null && P.summary(view).find("No kills have been credited.")!=null,"new recruit summary preserves both zero totals");
view.Counters.battles=1;view.Counters.kills=1;view.DaysWithCompany=1;
check(P.summary(view).find("1 battle and claimed 1 kill.")!=null && P.summary(view).find("served for 1 day.")!=null && P.summary(view).find("1 battles")==null && P.summary(view).find("1 kills")==null,"singular summary variants");
view.Counters.battles=42;view.Counters.kills=63;view.Counters.retreats=2;view.DaysWithCompany=137;
view.NotableKill={enemy="Orc Warrior"};view.CurrentPermanentInjuries=["Missing Eye"];
check(P.summary(view).find("42 battles")!=null && P.summary(view).find("Orc Warrior")!=null && P.summary(view).find("1 lasting injury")!=null,"experienced summary");
check(P.summary(view)==P.summary(view),"deterministic summary");
check(P.describe({Type="milestone",Data={milestone="killer"}})=="Claimed his 50th kill.","milestone prose");
check(P.describe({Type="permanent_injury",Data={injury="injury.missing_eye",name="Missing Eye"}})=="Lost an eye.","injury prose without invented battle context");
check(P.describe({Type="unrecorded_permanent_injury",Data={name="Missing Eye"}})=="An old wound: Missing Eye. Injury date unknown.","old injury prose explicitly preserves its unknown injury date");
check(P.describe({Type="narrative_event",Data={event="oath",choice="bind",text="Bound himself to The Red Hand."}})=="Bound himself to The Red Hand.","authored consumer prose preserved");
check(P.describe({Type="narrative_event",Data={event="oath",choice="bind"}})=="oath: bind.","existing API record without authored text remains readable");
check(P.category({Type="champion_kill",Data={}})=="battles" && P.category({Type="permanent_injury",Data={}})=="injuries","typed category fallback for old records");
check(P.category({Type="narrative_event",Data={category="invented"}})=="events","unknown category safely falls back");
check(P.describe({Type="first_battle",Data={}})=="Faced battle beside the company." && P.describe({Type="first_victory",Data={imported=true}})=="Shared in a victory with the company.","old firsts do not claim unobserved lifetime precision");
check(P.describe({Type="first_battle",Data={imported=0}})=="Faced battle beside the company." && P.describe({Type="first_victory",Data={imported=null}})=="Shared in a victory with the company.","non-boolean provenance never claims a lifetime first");
check(P.describe({Type="first_battle",Data={imported=false}})=="Fought his first battle with the company." && P.describe({Type="first_victory",Data={imported=false}})=="Shared in his first victory with the company.","directly observed lifetime firsts keep their meaning");
check(P.describe({Type="first_observed_kill",Data={enemy="Brigand"}})=="First kill recorded in this chronicle: Brigand." && P.describe({Type="first_retreat",Data={}})=="Withdrew from battle and lived to fight another day.","recorded kill and actual retreat keep their distinct meaning");
local oldWound={Type="existing_permanent_injury",Day=12,Data={injury="injury.missing_eye",name="Missing Eye"}};
P.describe(oldWound);
check(oldWound.Day==12 && oldWound.Data.injury=="injury.missing_eye" && !("Text" in oldWound),"presentation leaves canonical old wound data and day untouched");
local permissive=S.newData(999,1,1,0,0,false);
foreach(type in ["first_kill","first_observed_kill","notable_kill","champion_kill","permanent_injury","existing_permanent_injury","unrecorded_permanent_injury","milestone"]) {
    S.record(permissive,type,{},1);
    S.record(permissive,type,{enemy=false,injury=7,name=null,milestone=true,text=17},1);
}
foreach(entry in permissive.History) {
    local rendered=P.describe(entry);
    check(typeof rendered=="string" && rendered.len()>0,"accepted flat record formats safely: "+entry.Type);
}
check(P.describe({Type="note",Data={text=false}})=="note","non-string authored text falls back safely");
check(P.describe({Type="narrative_event",Data={}})=="Played a part in the company's story.","missing recovered narrative fields do not break presentation");
P.decorate(view);check("Summary" in view && !("Summary" in fresh) && !("Text" in fresh.History[0]),"presentation never stored on source dossier");
// 0.4 progression and bounded editorial records, using the same data harness.
local deeds=S.newData(700,1,1,99,199,false);M.evaluate(deeds,249);
check(!M.has(deeds,"deaths_companion") && !M.has(deeds,"battle_hardened_100") && !M.has(deeds,"company_relic"),"new career thresholds do not award early");
O.kill(deeds,199,200,"Orc",100,false,250);O.battle(deeds,100,true,false,250);M.evaluate(deeds,250,250,"observed");
foreach(id in ["deaths_companion","battle_hardened_100","company_relic"]) check(M.has(deeds,id) && deeds.MilestoneDetails[id].day==250,"observed threshold "+id);
local deedRows=deeds.History.len();M.evaluate(deeds,250,251,"observed");check(deeds.History.len()==deedRows,"threshold checks idempotent");
local allRanks=M.list(deeds),display=M.displayList(allRanks),killRanks=0;
foreach(m in allRanks) if(m.ProgressionFamily=="kills") killRanks++;
check(killRanks==4 && M.has(deeds,"first_blood") && M.has(deeds,"killer") && M.has(deeds,"seasoned_killer"),"all prior ranks retained and queryable");
local displayedKills=0;foreach(m in display) if(m.ProgressionFamily=="kills") {displayedKills++;check(m.ID=="deaths_companion" && m.Class=="Legendary Distinction","highest kill rank and classification");}
check(displayedKills==1 && display.len()<allRanks.len(),"presentation alone hides prior ranks");
check(M.definition("battle_hardened")==null && M.definition("battle_hardened_100").threshold==100,"obsolete identifier is absent while current rank stays at 100");
local legacyDeeds=S.newData(701,300,1,150,220,true);M.evaluate(legacyDeeds,300);
foreach(id in ["deaths_companion","battle_hardened_100","company_relic"]) check(legacyDeeds.MilestoneDetails[id].day==null,"legacy career threshold has unknown date "+id);
check(legacyDeeds.History.len()==0 && !M.has(legacyDeeds,"leviathans_bane") && !M.has(legacyDeeds,"arena_blooded"),"legacy totals never invent boss or arena deeds");
local arena=S.newData(702,1,1,0,0,false);arena.LastArenaWins <- 4;arena.Counters.arena_victories=4;
foreach(total in [5,25,50]) {
    check(O.arena(arena,total,20),"native arena total advances "+total);
    local rows=arena.History.len();check(!O.arena(arena,total,20) && arena.History.len()==rows,"repeated arena callback deduplicated "+total);
}
local arenaAll=M.list(arena),arenaDisplay=M.displayList(arenaAll);
check(arenaAll.len()==5 && arenaDisplay.len()==1 && arenaDisplay[0].ID=="arena_legend" && arenaDisplay[0].Class=="Mythical Distinction","arena retains five ranks and displays one");
local arenaSaved=S.copy(arena);O.arena(arena,51,21);arena=S.restore(arenaSaved,702);
check(arena.Counters.arena_victories==50 && arena.LastArenaWins==50 && M.has(arena,"arena_legend"),"arena persistence and rollback");
local hunter=S.newData(703,1,1,0,0,false);
for(local i=1;i<=5;i++)O.kill(hunter,i-1,i,"Named foe "+i,100,false,i,1,true);
check(M.has(hunter,"champion_hunter") && S.count(hunter,"champion_kill")==5,"five actually credited champions qualify");
local myths=S.newData(704,1,1,0,0,false);
foreach(id in ["leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"]) {
    check(O.deed(myths,id,"Verified location",30),"first mythic award "+id);
    check(!O.deed(myths,id,"Verified location",30),"mythic callback idempotent "+id);
}
check(S.count(myths,"legendary_deed")==4 && S.count(myths,"milestone")==0,"one coherent row per mythic deed without duplicate medal prose");
check(!O.notableBattle(myths,7,"victory",31) && O.notableBattle(myths,8,"victory",31),"central exceptional tally threshold");
check(P.describe(myths.History.top())=="Claimed 8 kills in a single battle.","exceptional tally prose");
for(local i=0;i<S.HistoryLimit+20;i++)S.record(myths,"note",{text="Later memory"},32);
check(myths.History.len()==S.HistoryLimit && M.has(myths,"lorebreaker"),"new distinctions independent of chronicle trimming");
// Story Anchors: a hard bound, chronology unchanged and explicit author identity.
local curated=S.newData(700,1,1,0,0,false);
S.record(curated,"recruited",{},1);S.record(curated,"first_kill",{enemy="Thug"},2);
S.record(curated,"champion_kill",{enemy="Sir Roland"},3);
for(local i=0;i<252;i++) S.record(curated,"note",{text="Routine "+i},4+i);
check(curated.History.len()==255,"255-row boundary");
S.record(curated,"note",{text="Routine 252"},256);check(curated.History.len()==256,"256-row boundary");
S.record(curated,"note",{text="Routine 253"},257);
check(curated.History.len()==256 && curated.History[0].Type=="recruited" && curated.History[1].Type=="first_kill" && curated.History[2].Type=="champion_kill" && curated.History[3].Data.text=="Routine 1","oldest Ordinary removed before old anchors/notable memories");
local crowded=S.newData(701,1,1,0,0,false);
for(local i=0;i<S.HistoryLimit;i++) S.record(crowded,"champion_kill",{enemy="Champion "+i},1);
S.record(crowded,"recruited",{},1);
check(crowded.History.len()==S.HistoryLimit && crowded.History[0].Data.enemy=="Champion 1" && crowded.History.top().Type=="recruited","oldest Notable removed when no Ordinary remains, even on same day");
S.record(crowded,"note",{text="Cannot displace a notable"},2);
check(crowded.History.top().Type=="recruited" && S.count(crowded,"note")==1,"new ordinary entry cannot displace protected history; counts still retain observation");
local pathological=S.newData(702,1,1,0,0,false);
S.record(pathological,"death",{},1);
for(local i=0;i<S.HistoryLimit+4;i++) S.record(pathological,"note",{text="Anchor "+i},1,{importance="anchor"});
check(pathological.History.len()==S.HistoryLimit && pathological.History[0].Type=="death" && pathological.History[1].Data.text=="Anchor 5","all-anchor hard cap preserves a memorial's final death");
local authored=S.newData(703,1,1,0,0,false),options={importance="anchor",source="NarrativeExpansion",dedupeKey="red_oath_01"};
check(S.record(authored,"narrative_event",{event="oath",choice="keep",text="Kept the Red Oath."},1,options)!=null,"authored anchor recorded");
check(S.record(authored,"narrative_event",{event="oath",choice="break",text="Changed payload."},2,options)==null && !S.has(authored,"oath","break") && S.count(authored,"narrative_event")==1,"first write wins for identical source/key without changing facts or counts");
S.record(authored,"narrative_event",{event="oath",choice="keep",text="Kept the Red Oath."},2,{source="OtherMod",dedupeKey="red_oath_01"});
S.record(authored,"narrative_event",{event="oath",choice="keep",text="Kept the Red Oath."},3,{source="NarrativeExpansion",dedupeKey="red_oath_02"});
S.record(authored,"narrative_event",{event="oath",choice="keep",text="Kept the Red Oath."},4);
S.record(authored,"narrative_event",{event="oath",choice="keep",text="Kept the Red Oath."},5);
check(S.count(authored,"narrative_event")==5 && authored.AuthoredKeys.len()==3,"different sources/keys and unkeyed identical prose remain distinct");
local persisted=S.restore(S.copy(authored),703);for(local i=0;i<S.HistoryLimit+20;i++)S.record(persisted,"champion_kill",{enemy="Later"},6+i);
check(S.record(persisted,"note",{text="Later rewrite"},300,{source="OtherMod",dedupeKey="red_oath_01"})==null && S.count(persisted,"narrative_event")==5,"dedupe survives serialization copy and trimming independently of the row");
check(S.has(persisted,"oath","keep") && persisted.History[0].Importance==S.Importance.anchor,"durable facts and old authored anchor survive later notable rows");
local invalid=0;foreach(opts in [{importance="rare"},{importance=2},{source=""},{dedupeKey="key"},{source="author",dedupeKey=""},{unexpected="value"},"bad"]) {
    try{S.record(authored,"note",{},10,opts);}catch(e){invalid++;}
}
check(invalid==7 && S.count(authored,"note")==0,"invalid options rejected without partial history writes");
local longKey="";for(local i=0;i<65;i++)longKey+="x";
try{S.record(authored,"note",{},10,{source="author",dedupeKey=longKey});}catch(e){invalid++;}
check(invalid==8,"overlong authored keys rejected");
local oldHistory=S.newData(704,20,1,1,1,false);delete oldHistory.RetentionVersion;local denied=false;
try{S.restore(oldHistory,704);}catch(e){denied=true;}
check(denied && !("RetentionVersion" in oldHistory),"unsupported retention shape is rejected without mutation");
local episodeOnly=S.newData(800,1,1,4,40,true), journal={Rows=[]};
O.notableBattle(episodeOnly,9,"victory",9,journal);
check(!O.finishEpisode(episodeOnly,journal) && episodeOnly.History.len()==1 && episodeOnly.History[0].Type=="notable_battle","single tally stays a short typed memory");
local eventful=S.newData(801,1,1,4,40,true);journal={Rows=[]};
O.kill(eventful,40,41,"Sir Roland",1000,false,9,2,true,false,false,journal);
O.injury(eventful,"injury.missing_eye","Missing Eye",true,9,journal);
O.notableBattle(eventful,9,"victory",9,journal);
check(O.finishEpisode(eventful,journal) && eventful.History.len()==2,"tally/champion/wound composed without deleting imported first-observed kill");
local composed=eventful.History.top();
check(composed.Type=="battle_episode" && composed.Importance==S.Importance.anchor && composed.Data.champion=="Sir Roland" && composed.Data.injury=="injury.missing_eye","highest contributing importance and structured opponent/wound retained");
check(P.describe(composed)=="Claimed 9 kills, slew the champion Sir Roland and lost an eye.","concise battle prose from structured scalars");
check(P.categories(composed).find("battles")!=null && P.categories(composed).find("injuries")!=null,"composed wound visible in both relevant filters");
check(S.count(eventful,"champion_kill")==1 && S.count(eventful,"permanent_injury")==1 && M.has(eventful,"champions_bane") && M.has(eventful,"scarred_once"),"composition does not rewrite counters or medals");
check(!O.finishEpisode(eventful,journal) && eventful.History.len()==2,"battle finalization idempotent");
local combined=S.restore(S.copy(eventful),801);check(P.describe(combined.History.top())==P.describe(composed),"composed fields survive store round trip");
local championStrong=S.newData(802,1,1,4,40,true);championStrong.FirstKill={enemy="Old",day=1,first_lifetime=true};journal={Rows=[]};
O.kill(championStrong,40,41,"Sir Roland",1000,false,9,2,true,false,false,journal);
check(!O.finishEpisode(championStrong,journal) && championStrong.History.len()==1 && championStrong.NotableKill.enemy=="Sir Roland","champion plus strongest does not duplicate the named opponent");
local twoWounds=S.newData(803,1,1,4,40,true);journal={Rows=[]};
O.kill(twoWounds,40,41,"Sir Roland",1000,false,9,2,true,false,false,journal);
O.injury(twoWounds,"injury.missing_eye","Missing Eye",true,9,journal);O.injury(twoWounds,"injury.missing_hand","Missing Hand",true,9,journal);
check(!O.finishEpisode(twoWounds,journal) && S.count(twoWounds,"permanent_injury")==2 && twoWounds.History.len()==5 && M.has(twoWounds,"war_worn"),"multiple wounds keep their individual identities and separately award War-Worn");
local mythicWound=S.newData(804,1,1,4,199,true);M.evaluate(mythicWound,0);journal={Rows=[]};
O.injury(mythicWound,"injury.missing_eye","Missing Eye",true,9,journal);
O.kill(mythicWound,199,200,"Thug",100,false,9);
O.deed(mythicWound,"lorebreaker","Sunken Library",9,8);
O.finishEpisode(mythicWound,journal);
check(mythicWound.History.top().Type=="legendary_deed" && mythicWound.History.top().Importance==2 && S.count(mythicWound,"notable_battle")==0 && S.count(mythicWound,"milestone")==1,"mythic plus kill threshold preserves distinct accomplishment without redundant exceptional tally");
check(S.count(mythicWound,"permanent_injury")==1 && M.has(mythicWound,"deaths_companion"),"mythic/wound combination retains both facts");
local recovery=S.newData(805,1,1,0,0,false);journal={Rows=[]};
O.injury(recovery,"injury.missing_finger","Missing Finger",true,9,journal);
O.battle(recovery,1,true,false,9,true,false,false,journal);O.finishEpisode(recovery,journal);
check(recovery.History.top().Type=="battle_episode" && recovery.History.top().Data.firstRecovery && recovery.History.top().Importance==2 && recovery.Survivals==1,"first knockdown/wound share an anchor while severity stays native");
O.battle(recovery,2,true,false,10,true);check(recovery.History.top().Type=="recovery_again" && recovery.History.top().Importance==1 && recovery.Survivals==2,"subsequent genuine recovery becomes a notable memory");
local summary=S.copy(view);summary.Milestones={};
check(P.signature(summary)=="","ordinary experienced career does not force a signature");
summary.Milestones={leviathans_bane=10,lorebreaker=20,winters_bane=null,deaths_companion=30};
check(P.signature(summary)=="He survived the company's victory in the Sunken Library.","latest known mythic overrides career rank and unknown dates");
summary.Milestones.leviathans_bane=20;
check(P.signature(summary)=="He survived the company's victory over the Kraken.","same-day mythic tie uses curated order");
summary.Milestones={leviathans_bane=null,lorebreaker=null};check(P.signature(summary).find("Kraken")!=null,"all-unknown mythics use stable curated order without invented dates");
summary.Milestones={arena_legend=null,deaths_companion=null,survivor=10};check(P.signature(summary).find("fifty victories")!=null,"exceptional career priority precedes survival");
summary.Milestones={survivor=10};check(P.signature(summary).find("once struck down")!=null,"native recovery available as exceptional survival signature");
summary.Death <- {Kind="battle",Day=200};summary.Milestones={lorebreaker=null};
check(P.summary(summary).find("fell on Day 200")!=null && P.summary(summary).find("Sunken Library")!=null,"memorial uses the same one-deed summary without invented finisher credit");
foreach(deed in ["leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"]) {
    local remembered=P.describe({Type="legendary_deed",Data={milestone=deed,battleResult="withdrawal"}});
    check(remembered.find("Survived the company's victory")!=null,"deed copy remains true after individual withdrawal "+deed);
}
// Extension seams: envelopes are validated; presentation accepts detached state.
check(S.FieldLimit==8 && S.IdentifierLimit==64 && S.TextLimit==256,"named limits preserve the public scalar contract");
local payload={text="Remembered a promise."},envelope=S.newEntry("note",payload,20,S.Importance.anchor);
payload.text="Changed";
check(envelope.Data.text=="Remembered a promise." && envelope.Day==20 && envelope.Importance==2,"entry construction owns its bounded scalar payload");
local rejected=0;
foreach(fn in [function(){S.newEntry("",{},1);},function(){S.newEntry("note",{object={}},1);},function(){S.newEntry("note",{},1,3);},function(){S.newEntry("narrative_event",{},1);}])try{fn();}catch(e){rejected++;}
check(rejected==4,"one envelope path rejects invalid type, payload, importance and authored fact");
local seamData=S.newData(900,1,1,0,0,false);M.award(seamData,"killer",null,"explicit",null,false);
local detached=S.copy(seamData);detached.Name <- "Hermann";detached.Title <- "";detached.Background <- "Farmer";detached.DaysWithCompany <- 0;detached.CurrentPermanentInjuries <- [];
local prepared=P.prepare(detached);
check(prepared==detached && prepared.MilestoneList.len()==1 && prepared.DisplayMilestones[0].ID=="killer","shared preparation owns medal/prose payload shape without another deep copy");
check(!("Summary" in seamData) && !("DisplayMilestones" in seamData) && !("Name" in seamData),"presentation preparation never writes through a detached source to canonical state");
prepared.MilestoneList[0].Tags.clear();prepared.MilestoneList[0].Data.changed <- true;
check(M.list(seamData)[0].Tags.len()>0 && !("changed" in seamData.MilestoneDetails.killer.Data),"prepared medal context remains detached from canonical data and catalogue");
local refusedAward=S.newData(901,1,1,0,0,false);refusedAward.Counts.milestone <- S.Maximum;
local awardThrew=false;try{M.award(refusedAward,"killer",10);}catch(error){awardThrew=true;}
check(awardThrew && !M.has(refusedAward,"killer") && !("killer" in refusedAward.MilestoneDetails)
    && refusedAward.History.len()==0 && refusedAward.Counts.milestone==S.Maximum,
    "exhausted chronicle count refuses an award without granting ownership or rewards");
foreach(args in [[0,"explicit"],[-1,"explicit"],[1.5,"explicit"],[10,""],[10,17]]) {
    local invalidAward=S.newData(902,1,1,0,0,false),threw=false;
    try{M.award(invalidAward,"killer",args[0],args[1]);}catch(error){threw=true;}
    check(threw && !M.has(invalidAward,"killer") && invalidAward.History.len()==0,"invalid award provenance has no partial grant");
}
// Type admission and retained/composed history share the live observer budget.
(function(){
local full=S.newData(930,1,1,0,0,false);
for(local i=0;i<S.FactTypeLimit;i++)S.record(full,"audit_type_"+i,{text="An admitted fact."},1);
local packedBefore=::DynamicCharacterDossier.Store.copy(full),typeRefused=false;
try{S.record(full,"narrative_event",{event="unadmitted",choice="write"},2,{source="audit.types",dedupeKey="unadmitted"});}catch(e){typeRefused=true;}
check(typeRefused && full.Counts.len()==S.FactTypeLimit && !("narrative_event" in full.Counts) && full.Narrative.len()==0 && full.AuthoredKeys.len()==0,"new fact type beyond the observer budget is rejected before fact or dedupe mutation");
check(full.History.len()==packedBefore.History.len() && full.History.top().Type==packedBefore.History.top().Type,"refused distinct type cannot evict existing retained history");
check(S.record(full,"audit_type_0",{},2)!=null && S.count(full,"audit_type_0")==2 && full.Counts.len()==S.FactTypeLimit,"existing fact types can advance at the distinct-type limit");
check(S.restore(S.copy(full),930).Counts.len()==S.FactTypeLimit,"full current-schema type budget remains loadable");
local over=S.copy(full);over.Counts.unadmitted <- 1;local unchanged=over.History.len(),overRefused=false;
try{S.restore(over,930);}catch(e){overRefused=true;}
check(overRefused && over.Counts.len()==S.FactTypeLimit+1 && over.History.len()==unchanged,"over-budget saved Counts are rejected without truncation or migration");
foreach(existing in [false,true]) {
    local life=S.newData(931,1,1,0,0,false),episode={Rows=[]};
    O.remember(life,"champion_kill",{enemy="The Named Champion"},2,episode);O.remember(life,"permanent_injury",{injury="injury.eye",name="Missing Eye"},2,episode);
    if(existing)life.Counts.battle_episode <- S.Maximum;
    for(local i=life.Counts.len();i<S.FactTypeLimit;i++)life.Counts["composition_type_"+i] <- 1;
    local originalRows=clone life.History;
    check(!O.finishEpisode(life,episode) && life.History.len()==2 && life.History[0]==originalRows[0] && life.History[1]==originalRows[1],"optional battle composition preserves individual facts when "+(existing ? "its native count is exhausted" : "no distinct-type capacity remains"));
    check(life.Counts.len()==S.FactTypeLimit && (!existing || life.Counts.battle_episode==S.Maximum) && S.restore(S.copy(life),931).UID==931,"declined composition leaves current saved totals valid and bounded");
}
}).call(getroottable());
print("PASS "+checks+" dossier checks\n");
