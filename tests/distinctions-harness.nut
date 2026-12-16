// Pure reward projections plus actual hidden skill callbacks and installed
// native property clones. Offline evidence; this is not a game launch.
local root=vargv[0],checks=0;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
function same(a,b){
    if(typeof a!=typeof b)return false;
    if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b)||!same(v,b[k]))return false;return true;}
    if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!same(v,b[i]))return false;return true;}
    return a==b;
}
::Math <- {min=function(a,b){return a<b?a:b;},max=function(a,b){return a>b?a:b;},floor=floor,ceil=ceil};
::Const <- {};
::createColor <- function(value){return value;};
::createVec <- function(a,b){return {X=a,Y=b};};
::isSteamBuild <- function(){return true;};
::World <- {getTime=function(){return {SecondsPerDay=86400};}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/global.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/factions.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/config/character.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/skill.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/skills/skill_container.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/distinctions","core/camp_mentor"]) dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,R=D.Distinctions,S=D.Store;
function data(ids=[]){local d=::DynamicCharacterDossier.Store.newData(1,1,1,0,0,false);foreach(id in ids)d.Milestones[id]<-1;return d;}
function props(){return ::Const.CharacterProperties.getClone();}
local empty=data(),before=S.copy(empty);
check(R.Catalogue.len()==36,"all current native medals, including Camp Mentor, have rewards");
local names={},groups={};
foreach(def in R.Catalogue){
    check(!(def.ID in names) && D.Milestones.definition(def.ID)!=null,"reward IDs are unique approved medals");names[def.ID]<-true;
    check(def.Passive.len()>0 && def.PassiveText.len()>0 && def.ActiveText.len()>0,"every medal has an explicit passive and selected benefit");
    foreach(e in def.Passive)check(e.Stat!="Hitpoints" && e.Stat!="ActionPoints","no passive HP maximum or AP refunds");
    foreach(e in def.Active)check(e.Stat!="Hitpoints" && e.Stat!="ActionPoints","no selected HP maximum or AP refunds");
    check(typeof def.Rank=="integer" && def.Rank>0,"positive reward rank");
    groups[def.Group]<-true;
}
check(R.snapshot(empty).MedalIDs.len()==0 && R.projection(empty).General.len()==0 && same(empty,before),"reading legacy dossiers does not initialize or alter their save supplement");
check(R.firstMythic(empty)==null,"no mythic means no entitlement");
local total=data();foreach(def in R.Catalogue)total.Milestones[def.ID]<-1;
local all=R.snapshot(total),universal=0;
foreach(row in R.projection(total).General)universal+=row.Value;
check(universal==25,"all completed independent families have twenty-five universal attribute passive points");
check(all.MedalIDs.len()==19,"actual progression groups replace their earlier ranks alongside three native-story distinctions");
foreach(id in ["first_blood","killer","seasoned_killer","veteran","old_guard","arena_blooded","arena_champion","champions_bane","scarred_once","survivor","teacher"])
    check(all.MedalIDs.find(id)==null,"obsolete earned ranks do not contribute");
foreach(id in ["deaths_companion","battle_hardened_100","company_relic","arena_legend","champion_hunter","iron_remains","twice_born","camp_mentor"])
    check(all.MedalIDs.find(id)!=null,"highest actual family rank contributes");
local decorated=R.projection(total);
foreach(row in decorated.Medals)check(row.EffectivePassive==(all.MedalIDs.find(row.ID)!=null) && row.Selectable==row.EffectivePassive,"selection and contributions agree on highest rank only");
local previewBefore=S.copy(total);
foreach(row in decorated.Medals) {
    local family=R.definition(R.effectiveID(total,row.ID));
    check(row.FamilyPassiveID==family.ID && row.FamilyPassiveName==family.Name && row.FamilyPassiveText==family.PassiveText,
        "inspection retains the actual highest family passive, including when highlighting an earlier rank");
    check(row.ActiveText==R.definition(row.ID).ActiveText,"selected comparison copy comes from the effect-owning definition");
}
check(same(previewBefore,total),"all benefit comparisons are detached reads without selection, rank or perk awards");
local previewCareer=data(["old_guard","company_pillar","company_relic","arena_champion","arena_legend"]);
R.ensure(previewCareer).ActiveID="company_relic";
local fixed=S.copy(previewCareer),passives=R.totals(R.snapshot(previewCareer),"general",{AdjacentAllies=2});
foreach(row in R.projection(previewCareer).Medals)if(row.ID=="arena_legend") {
    check(row.ActiveText.find("no adjacent allied brother")!=null && row.FamilyPassiveID=="arena_legend",
        "conditional isolation comparison never describes its bonus as unconditional");
}
check(same(fixed,previewCareer) && R.totals(R.snapshot(previewCareer),"general",{AdjacentAllies=2}).Bravery==passives.Bravery,
    "highlighting another family cannot trade away existing fixed family passives");
local reward={first_blood="deaths_companion",veteran="battle_hardened_100",old_guard="company_relic",arena_blooded="arena_legend",champions_bane="champion_hunter",scarred_once="iron_remains",survivor="twice_born",teacher="camp_mentor"};
foreach(id,highest in reward)check(R.effectiveID(total,id)==highest,"old selection resolves to highest earned member of its reward family");
check(R.effectiveID(empty,"deaths_companion")==null && R.effectiveID(total,"unrecognized")==null,"unknown or unearned selection cannot become effective");
local saved=R.ensure(total);saved.ActiveID="first_blood";
check(R.snapshot(total).ActiveID=="deaths_companion" && saved.ActiveID=="first_blood","effective projection does not mutate persisted selection or CAS revision");
local snap=R.snapshot(total),copy=S.copy(snap);snap.MedalIDs.clear();
check(R.snapshot(total).MedalIDs.len()==19 && same(total.Distinctions,saved),"snapshot list is detached");
local pdto=R.projection(total);pdto.General.clear();pdto.Medals[0].PassiveText="changed";
check(R.projection(total).General.len()>0 && R.definition("blooded").PassiveText!="changed","UI projections cannot alter reward definitions or ownership");
local p=props(),baseline=S.copy(p);
// Check the researched twenty-six-medal numeric regression map. The complete
// thirty-medal universal budget is checked above; native story combinations
// and recomputation are checked independently in the 0.5.8 outcome harness.
foreach(id in ["teacher","camp_mentor","trade_remembered","learned_on_road"]){local found=copy.MedalIDs.find(id);if(found!=null)copy.MedalIDs.remove(found);}
copy.ActiveID=null; // This map characterizes universal passives, not the selected kill reward.
R.applyProperties(R.snapshot(total,false),p,{AdjacentAllies=0,LowHealth=true,HighFatigue=true});
R.applyTargetProperties(R.snapshot(total,false),p,{Orc=true,Beast=true,Champion=true});
check(same(p,baseline),"disabled snapshots apply no passive or selected reward");
local ctx={AdjacentAllies=1,LowHealth=false,HighFatigue=false};
R.applyProperties(copy,p,ctx);
check(p.MeleeSkill==baseline.MeleeSkill+3 && p.RangedSkill==baseline.RangedSkill+3 && p.Stamina==baseline.Stamina+10 && p.Bravery==baseline.Bravery+4 && p.Initiative==baseline.Initiative+5,"only highest universal passives stack across independent groups");
check(p.Hitpoints==baseline.Hitpoints && p.ActionPoints==baseline.ActionPoints,"property application preserves HP and AP maxima");
foreach(c in [{AdjacentAllies=0,LowHealth=false,HighFatigue=false},{AdjacentAllies=2,LowHealth=true,HighFatigue=true}]){
    local properties=props();R.applyProperties(copy,properties,c);
    check(properties.MeleeDefense==baseline.MeleeDefense+(c.AdjacentAllies==0?3:0),"arena passive requires tactical isolation");
    check(properties.Bravery==baseline.Bravery+4+(c.AdjacentAllies>=2?5:0)+(c.LowHealth?4:0),"formation and injury conditionals remain separate from universal totals");
    check(properties.Initiative==baseline.Initiative+5+(c.HighFatigue?8:0)+(c.AdjacentAllies==0?5:0),"winter fatigue and arena isolation Initiative use their separate documented conditions");
}
local dates=data(["arena_legend","leviathans_bane","lorebreaker"]);dates.Milestones.arena_legend=null;dates.Milestones.leviathans_bane=211;dates.Milestones.lorebreaker=200;
check(R.firstMythic(dates)=="lorebreaker","first mythic picks earliest known observation before an imported unknown day");
dates.Milestones.lorebreaker=null;dates.Milestones.leviathans_bane=null;
check(R.firstMythic(dates)=="arena_legend","all unknown dates have a stable catalogue fallback without invented award day");
local ledger=data(["arena_legend"]),state=R.ensure(ledger);state.PerkAwarded=true;state.PerkMilestoneID="arena_legend";state.PerkDay=19;
check(R.validate(ledger)==ledger,"honest earned mythical perk ledger validates");
foreach(field,value in {Schema=2,ActiveID="orcslayer",Revision=-1,PerkAwarded=1,PerkMilestoneID="killer",PerkDay=0}){
    local broken=S.copy(ledger);broken.Distinctions[field]=value;
    check(rejects(function(){R.validate(broken);}),"typed ownership and entitlement fields reject corruption");
}
foreach(field in ["Schema","ActiveID","Revision","PerkAwarded","PerkMilestoneID","PerkDay"]){local broken=S.copy(ledger);delete broken.Distinctions[field];check(rejects(function(){R.validate(broken);}),"missing owned supplement fields reject partial saves");}
local invalid=data();R.ensure(invalid);invalid.Distinctions.Future<-true;
check(rejects(function(){R.validate(invalid);}),"unknown owned supplement fields fail rather than being silently erased");
invalid=data();invalid.FutureConsumerData<-{Value=4};R.ensure(invalid);check(R.validate(invalid).FutureConsumerData.Value==4,"unknown outer plain data remains preserved");
foreach(s in [{Enabled=1,ActiveID=null,MedalIDs=[]},{Enabled=true,ActiveID="killer",MedalIDs=[]},{Enabled=true,ActiveID=null,MedalIDs=["killer","deaths_companion"]},{Enabled=true,ActiveID=null,MedalIDs=["legacy_future"]}])
    check(rejects(function(){R.validateSnapshot(s);}),"battle snapshot rejects malformed gates, selection and duplicate family ranks");
function selected(id,ids=null){local d=data(ids!=null?ids:[id]);::DynamicCharacterDossier.Distinctions.ensure(d).ActiveID=id;return ::DynamicCharacterDossier.Distinctions.snapshot(d);}
// Career upgrades keep the predecessor's useful selected contribution. These
// tests use real awards/projections/restore; native costs and refund callbacks
// below remain independent, with no new turn or payment mechanism.
foreach(spec in [
    {Before="seasoned",After="battle_hardened_100",Stat="MeleeDefense",Value=5},
    {Before="seasoned_killer",After="deaths_companion",Stat="MeleeSkill",Value=8},
    {Before="seasoned_killer",After="deaths_companion",Stat="RangedSkill",Value=8}
]){
    local career=S.newData(1,1,1,0,0,false),M=D.Milestones;
    M.award(career,spec.Before,10,"test_upgrade",null,false);local selection=R.ensure(career);selection.ActiveID=spec.Before;
    local previous=props();R.applyProperties(R.snapshot(career),previous,{AdjacentAllies=0});
    M.award(career,spec.After,20,"test_upgrade",null,false);local upgraded=R.snapshot(career),current=props();
    R.applyProperties(upgraded,current,{AdjacentAllies=0});
    check(upgraded.MedalIDs.len()==1 && upgraded.ActiveID==spec.After && selection.ActiveID==spec.Before,"career upgrade follows the one selected family without rewriting its saved choice");
    check(current[spec.Stat]==baseline[spec.Stat]+spec.Value && current[spec.Stat]>=previous[spec.Stat],"career upgrade retains the predecessor's selected defence/accuracy");
    if(spec.After=="deaths_companion")check(current.MeleeSkill==baseline.MeleeSkill+8 && current.RangedSkill==baseline.RangedSkill+8,"selected Death's Companion totals eight of each accuracy without stacking Reaper");
    else check(current.Stamina==baseline.Stamina+3,"battle upgrade keeps its single highest-family fatigue passive");
    local restored=S.restore(S.copy(career),1),loaded=props();R.applyProperties(R.snapshot(restored),loaded,{AdjacentAllies=0});
    check(same(current,loaded) && restored.Milestones[spec.After]==20,"earned upgrade and selected projection survive current-schema restore");
    selection.ActiveID=null;local unselected=props();R.applyProperties(R.snapshot(career),unselected,{AdjacentAllies=0});
    check(spec.After=="deaths_companion" ? unselected.MeleeSkill==baseline.MeleeSkill+3 && unselected.RangedSkill==baseline.RangedSkill+3 : unselected.MeleeDefense==baseline.MeleeDefense,"unselected upgrade has only its highest-family passive");
    selection.ActiveID=spec.Before;local disabled=props();R.applyProperties(R.snapshot(career,false),disabled,{AdjacentAllies=0});
    check(same(disabled,baseline) && R.firstMythic(career)==null,"disabled upgrade applies nothing and creates no mythical entitlement");
}
local service=S.newData(1,1,1,0,0,false),serviceChoice=R.ensure(service);serviceChoice.ActiveID="old_guard";
foreach(spec in [{ID="old_guard",Day=100,Resolve=8,Recovery=15},{ID="company_pillar",Day=150,Resolve=9,Recovery=17},{ID="company_relic",Day=250,Resolve=9,Recovery=19}]){
    D.Milestones.award(service,spec.ID,spec.Day,"test_upgrade",null,false);
    foreach(neighbours in [0,1,2]){
        local current=props(),snapshot=R.snapshot(service);R.applyProperties(snapshot,current,{AdjacentAllies=neighbours});
        local passive=spec.ID=="old_guard" ? 2:3;
        check(snapshot.MedalIDs.len()==1 && snapshot.ActiveID==spec.ID && serviceChoice.ActiveID=="old_guard","service upgrades keep one effective family and the saved original selection");
        check(current.Bravery==baseline.Bravery+(neighbours>=2 ? spec.Resolve:passive) && current.FatigueRecoveryRate==(neighbours>=2 ? spec.Recovery:15),"service Resolve/recovery use the same exact two-brother formation boundary");
        local again=props();R.applyProperties(snapshot,again,{AdjacentAllies=neighbours});check(same(current,again),"fresh repeated projections do not accumulate service bonuses");
    }
    local projection=R.projection(service),currentDTO=null;foreach(row in projection.Medals)if(row.ID==spec.ID)currentDTO=row;
    if(spec.ID!="old_guard")check(currentDTO.ActiveText.find("+6 Resolve")!=null,"upgraded service copy discloses its retained selected Resolve");
    serviceChoice.ActiveID=null;local unselected=props();R.applyProperties(R.snapshot(service),unselected,{AdjacentAllies=2});
    check(unselected.Bravery==baseline.Bravery+(spec.ID=="old_guard" ? 2:3) && unselected.FatigueRecoveryRate==15,"unselected service family grants no selected Resolve/recovery");
    serviceChoice.ActiveID="old_guard";local disabled=props();R.applyProperties(R.snapshot(service,false),disabled,{AdjacentAllies=2});
    check(same(disabled,baseline),"disabled service family grants neither passive nor selected bonuses");
}
check(R.definition("battle_hardened_100").ActiveText.find("+5 Melee Defence")!=null && R.definition("deaths_companion").ActiveText.find("+5 Ranged Skill")!=null,"late-career tooltips disclose the retained selected defence and accuracy");
local orc=selected("orcslayer");p=props();p.DamageArmorMult=1.25;R.applyTargetProperties(orc,p,{Orc=true});
check(fabs(p.DamageArmorMult-1.5625)<0.0001,"orc passive and selected contribution sum exactly twenty-five percent and preserve external multiplier");
p=props();R.applyTargetProperties(orc,p,{Orc=false});check(p.DamageArmorMult==1.0,"orc bonus cannot leak into other opponents");
local beast=selected("beast_hunter");p=props();R.applyTargetProperties(beast,p,{Beast=true});check(fabs(p.DamageRegularMult-1.25)<0.0001 && p.DamageArmorMult==1.0,"beast specialization only changes HP damage");
local champion=selected("champion_hunter",["champions_bane","champion_hunter"]);p=props();R.applyTargetProperties(champion,p,{Champion=true});check(p.MeleeSkill==12 && p.RangedSkill==12,"champion passive and selected contribution total twelve accuracy points");
local sea=selected("leviathans_bane");p=props();R.applyDamageProperties(sea,p,{Beast=true});check(fabs(p.DamageReceivedRegularMult-0.8)<0.0001 && fabs(p.DamageReceivedArmorMult-0.8)<0.0001,"leviathan damage reduction totals twenty percent");
p=props();R.applyDamageProperties(sea,p,{Beast=false});check(p.DamageReceivedRegularMult==1.0 && p.DamageReceivedArmorMult==1.0,"leviathan reduction cannot become universal");
local arena=selected("arena_legend");p=props();R.applyProperties(arena,p,{AdjacentAllies=0});check(p.MeleeDefense==10 && p.Initiative==20,"arena active and highest passive total ten defence and twenty Initiative");
p=props();R.applyProperties(arena,p,{AdjacentAllies=-1});check(p.MeleeDefense==0 && p.Initiative==0,"unplaced actor never counts as isolated");
local lore=selected("lorebreaker");p=props();R.applyProperties(lore,p,{});check(p.RerollMoraleChance==25 && fabs(p.DamageReceivedMiasmaMult-0.6)<0.0001,"lorebreaker is a reroll and miasma specialization without fear immunity");
p=props();p.RerollMoraleChance=95;R.applyProperties(lore,p,{});check(p.RerollMoraleChance==100,"morale chance clamps at native percent range");
check(R.killFatigue(selected("deaths_companion"))==8 && R.killFatigue(selected("killer"))==0,"kill refund belongs only to selected Death's Companion");
local hard=selected("battle_hardened_100");check(R.fatigueReduction(hard,"actives.shieldwall")==4 && R.fatigueReduction(hard,"actives.riposte")==4 && R.fatigueReduction(hard,"actives.spearwall")==0,"battle-hardened cost reductions use the precise two skill IDs");
local winter=selected("winters_bane");p=props();R.applyProperties(winter,p,{HighFatigue=false});
check(p.Stamina==4 && p.Initiative==0 && p.FatigueRecoveryRate==19,"winter always contributes four Maximum Fatigue and selected recovery without inventing its conditional Initiative");
p=props();R.applyProperties(winter,p,{HighFatigue=true});
check(p.Stamina==4 && p.Initiative==8 && p.FatigueRecoveryRate==19,"winter adds eight Initiative only at the current native high-fatigue boundary");
local line=selected("the_unbroken_line");p=props();R.applyProperties(line,p,{AdjacentAllies=2});
check(p.Bravery==5 && p.MeleeDefense==7 && p.RangedDefense==7,"unbroken line offers meaningful formation Resolve and one selected defensive reward");
p=props();R.applyProperties(line,p,{AdjacentAllies=1});
check(p.Bravery==0 && p.MeleeDefense==0 && p.RangedDefense==0,"unbroken line rewards require two adjacent allied brothers");
local teaching=data(["teacher"]),teachingState=R.ensure(teaching);teachingState.ActiveID="teacher";
local initialTeaching=R.snapshot(teaching);p=props();R.applyProperties(initialTeaching,p,{AdjacentAllies=2});
check(p.Bravery==7 && p.MeleeDefense==0 && p.RangedDefense==0,"selected Teacher contributes two passive plus five selected formation Resolve before the upgrade");
teachingState.ActiveID=null;p=props();R.applyProperties(R.snapshot(teaching),p,{AdjacentAllies=2});
check(p.Bravery==2,"unselected Teacher has exactly its original two formation Resolve");
teaching.Milestones.camp_mentor <- 3;teachingState.ActiveID="teacher";
local upgradedTeaching=R.snapshot(teaching);
check(upgradedTeaching.MedalIDs.len()==1 && upgradedTeaching.MedalIDs[0]=="camp_mentor" && upgradedTeaching.ActiveID=="camp_mentor" && teachingState.ActiveID=="teacher","Camp Mentor replaces only its lower teaching family and resolves a saved Teacher selection without rewriting it");
p=props();R.applyProperties(upgradedTeaching,p,{AdjacentAllies=2});
check(p.Bravery==12 && p.MeleeDefense==2 && p.RangedDefense==2 && p.Hitpoints==baseline.Hitpoints && p.ActionPoints==baseline.ActionPoints,"selected Camp Mentor totals twelve Resolve and two of each defence without double-counting Teacher or changing HP/AP");
foreach(adjacentCount in [-1,0,1]){p=props();R.applyProperties(upgradedTeaching,p,{AdjacentAllies=adjacentCount});check(p.Bravery==0 && p.MeleeDefense==0 && p.RangedDefense==0,"Camp Mentor requires two actual adjacent allied brothers");}
teachingState.ActiveID=null;p=props();R.applyProperties(R.snapshot(teaching),p,{AdjacentAllies=2});
check(p.Bravery==4 && p.MeleeDefense==0 && p.RangedDefense==0,"unselected Camp Mentor contributes four formation Resolve, replacing Teacher's two");
local teachingDTO=R.projection(teaching),mentorDTO=null,teacherDTO=null;
foreach(medal in teachingDTO.Medals){if(medal.ID=="camp_mentor")mentorDTO=medal;if(medal.ID=="teacher")teacherDTO=medal;}
check(mentorDTO!=null && mentorDTO.EffectivePassive && mentorDTO.Selectable && !teacherDTO.EffectivePassive && !teacherDTO.Selectable,"copied tooltip eligibility exposes only the highest earned teaching rank");
check(mentorDTO.PassiveText.find("+4 Resolve")!=null && mentorDTO.ActiveText.find("+8 Resolve")!=null && mentorDTO.ActiveText.find("+2 Melee Defence")!=null && mentorDTO.ActiveText.find("+2 Ranged Defence")!=null,"Camp Mentor tooltip values describe the actual additional passive/selected formulas");
mentorDTO.ActiveText="caller changed";mentorDTO.PassiveText="caller changed";
check(R.definition("camp_mentor").PassiveText.find("+4 Resolve")!=null && R.definition("camp_mentor").ActiveText.find("+8 Resolve")!=null,"copied Camp Mentor tooltips cannot change canonical reward definitions");
check(R.firstMythic(teaching)==null && !teachingState.PerkAwarded && R.Mythics.find("camp_mentor")==null,"Renowned Camp Mentor creates no additional mythical perk entitlement");
local mentorAndMythic=data(["teacher","camp_mentor","arena_legend"]),mythicState=R.ensure(mentorAndMythic);mythicState.PerkAwarded=true;mythicState.PerkMilestoneID="arena_legend";mythicState.PerkDay=1;mythicState.ActiveID="camp_mentor";
local preservedPerk=S.copy(mythicState);R.snapshot(mentorAndMythic);R.projection(mentorAndMythic);
check(R.firstMythic(mentorAndMythic)=="arena_legend" && same(mythicState,preservedPerk),"teaching specialization preserves the one existing mythic award ledger exactly");

// Actual native baseline skill and new effect, with disposable actors/tiles only.
local msuSkill=null;
::Const.ItemActionOrder <- {Any=0};
::Hooks <- {getMod=function(id){return {getVersion=function(){return 2;}};},SQClass={ModVersion=function(value){return 1;}}};
::MSU <- {QueueBucket={VeryLate=[]},MH={hookTree=function(path,fn){},hook=function(path,fn){local q=clone ::skill;q.m=clone ::skill.m;fn(q);msuSkill=q;}}};
dofile("C:/path/to/reference/dossier/msu/msu/utils/skills.nut");
dofile("C:/path/to/reference/dossier/msu/msu/hooks/skills/skill.nut");
::skill.ClassName <- "skill";
function costs(id,value){local result={m=clone ::skill.m,skill=::skill,ClassName="test_cost_skill",SuperName="skill",getID=function(){return this.m.ID;}};result.setdelegate(::skill);result.m.ID=id;result.m.Type=::Const.SkillType.Active;result.m.FatigueCost=value;result.m.IsBaseValuesSaved<-false;result.saveBaseValues<-msuSkill.saveBaseValues;result.softReset<-msuSkill.softReset;result.saveBaseValues();return result;}
::inherit <- function(path,value){local result=clone ::skill;result.m=clone ::skill.m;foreach(k,v in value)if(k!="m")result[k]<-v;foreach(k,v in value.m)result.m[k]<-v;return result;};
dofile(root+"/mod/scripts/skills/effects/dcd_distinction_effect.nut");
local actor={m={Kills=20,Fatigue=20,Placed=true,HP=30,MaxHP=60,MaxFatigue=100,Dirty=false},getID=function(){return 7;},getLifetimeStats=function(){return {Kills=this.m.Kills};},getFatigue=function(){return this.m.Fatigue;},setFatigue=function(v){this.m.Fatigue=v;},getFatigueMax=function(){return this.m.MaxFatigue;},getHitpoints=function(){return this.m.HP;},getHitpointsMax=function(){return this.m.MaxHP;},isPlacedOnMap=function(){return this.m.Placed;},isAlliedWith=function(other){return other.Allied;},setDirty=function(v){this.m.Dirty=v;},getTile=function(){return this.Tile;}};
local active=actor;
::Tactical <- {TurnSequenceBar={getActiveEntity=function(){return active;}}};
local target={Allied=false,m={IsMiniboss=false},XP=10,Type=::Const.EntityType.OrcWarrior,getType=function(){return this.Type;},getXPValue=function(){return this.XP;}};
local shield=costs("actives.shieldwall",20),riposte=costs("actives.riposte",25),spear=costs("actives.spearwall",30);
local container={m={Skills=[shield,riposte,spear]},getActor=function(){return actor;},query=::skill_container.query,compareSkillsByOrder=::skill_container.compareSkillsByOrder};
local effect=clone ::dcd_distinction_effect;effect.m=clone ::dcd_distinction_effect.m;effect.m.Container=container;effect.create();effect.onAdded();
check(effect.m.IsHidden && !effect.m.IsSerialized && effect.m.Order>::Const.SkillOrder.Last,"derived effect is hidden, recreated after load, and follows native credited kills");
effect.configure(selected("deaths_companion"));effect.onCombatStarted();
actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12 && effect.m.KillSpent && actor.m.Dirty,"first actual credited hostile kill refunds eight fatigue");
actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12,"further credited kills during the same turn do not refund");
effect.configure(selected("deaths_companion"));actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12,"configure and settings refresh cannot re-arm spent turn reward");
effect.onTurnStart();actor.m.Kills++;target.Allied=true;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12 && !effect.m.KillSpent,"friendly credited kill neither refunds nor consumes hostile allowance");target.Allied=false;
target.XP=0;actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12 && !effect.m.KillSpent,"zero-XP decorative targets do not refund");target.XP=10;
effect.onTargetKilled(target,null);check(actor.m.Fatigue==12 && !effect.m.KillSpent,"uncredited repeated callback cannot manufacture a refund");
active=null;actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==12 && !effect.m.KillSpent,"off-turn credited kills cannot refund");active=actor;
actor.m.Fatigue=3;actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==0 && effect.m.KillSpent,"refund clamps at zero without creating negative fatigue");
effect.onCombatFinished();check(!effect.m.KillSpent && effect.m.LastKills==actor.m.Kills,"battle outcome clears only runtime allowance");
local disabled=selected("deaths_companion");disabled.Enabled=false;effect.configure(disabled);effect.onTurnStart();actor.m.Fatigue=20;actor.m.Kills++;effect.onTargetKilled(target,null);check(actor.m.Fatigue==20 && !effect.m.KillSpent,"effects switch blocks refunds");
effect.configure(hard);
for(local i=0;i<12;i++){
    // Execute the installed MSU implementation instead of mirroring its reset.
    shield.softReset();riposte.softReset();spear.softReset();effect.onAfterUpdate(props());
    check(shield.m.FatigueCost==16 && riposte.m.FatigueCost==21 && spear.m.FatigueCost==30,"repeated reset/update never accumulates reductions or alters other skills");
}
shield.m.FatigueCost=2;effect.onAfterUpdate(props());check(shield.m.FatigueCost==0,"other reductions cannot drive skill cost negative");
effect.configure(orc);p=props();effect.onAnySkillUsed({isAttack=function(){return true;}},target,p);check(fabs(p.DamageArmorMult-1.25)<0.0001,"native per-use callback applies classified hostile orc modifier");
target.Allied=true;p=props();effect.onAnySkillUsed({isAttack=function(){return true;}},target,p);check(p.DamageArmorMult==1.0,"friendly target receives no racial damage bonus");target.Allied=false;
p=props();effect.onAnySkillUsed({isAttack=function(){return false;}},target,p);check(p.DamageArmorMult==1.0,"support skills receive no attack modifier");
target.Type=::Const.EntityType.Unhold;effect.configure(sea);p=props();effect.onBeforeDamageReceived(target,null,{},p);check(fabs(p.DamageReceivedRegularMult-0.8)<0.0001,"native before-damage callback applies hostile beast reduction");
target.Type=::Const.EntityType.SkeletonHeavy;effect.configure(selected("grave_walker"));p=props();effect.onBeingAttacked(target,null,p);check(p.MeleeDefense==9 && p.RangedDefense==6,"native defense callback distinguishes undead bonuses");
local adjacent=[];actor.Tile<-{hasNextTile=function(i){return i<adjacent.len();},getNextTile=function(i){return {IsOccupiedByActor=true,getEntity=function(){return adjacent[i];}};}};
function neighbour(type,allied=true,controlled=true){return {Allied=allied,isAlive=function(){return true;},isPlayerControlled=function(){return controlled;},isNonCombatant=function(){return false;},getType=function(){return type;}};}
adjacent.push(neighbour(::Const.EntityType.Wardog));check(effect.context().AdjacentAllies==0,"allied dog does not disable brother-isolation condition");
adjacent.push(neighbour(::Const.EntityType.Player));adjacent.push(neighbour(::Const.EntityType.Player));check(effect.context().AdjacentAllies==2,"two actual allied brothers satisfy formation threshold");
effect.configure(upgradedTeaching);p=props();effect.onUpdate(p);
check(p.Bravery==12 && p.MeleeDefense==2 && p.RangedDefense==2,"actual hidden effect uses the selected Camp Mentor formulas beside two native player neighbours");
adjacent.remove(2);p=props();effect.onUpdate(p);
check(p.Bravery==0 && p.MeleeDefense==0 && p.RangedDefense==0,"actual Camp Mentor effect drops its formation bonuses when one brother moves away");
adjacent.push(neighbour(::Const.EntityType.Player));
adjacent.push(neighbour(::Const.EntityType.OrcYoung,false));check(effect.context().InMelee,"hostile adjacent actor is tactical melee context");
actor.m.Placed=false;check(effect.context().AdjacentAllies==-1,"world actor has no invented tactical adjacency");
actor.m.Placed=true;actor.m.Fatigue=50;check(effect.context().LowHealth && effect.context().HighFatigue,"half-health and half-fatigue thresholds are inclusive");
local allRanks=::DynamicCharacterDossier.Store.newData(99,1,1,0,0,false),M=::DynamicCharacterDossier.Milestones;
foreach(def in M.Catalogue)M.award(allRanks,def.id,1,"fixture",null,false);
local highestIDs=R.highest(allRanks),grouped=0;
foreach(item in M.list(allRanks)) {
    local reward=R.definition(item.ID);
    if(item.ProgressionFamily==null)continue;
    grouped++;
    check(reward!=null && reward.Rank==item.Rank,"UI rank is the authoritative reward rank: "+item.ID);
    local family=null;foreach(spec in M.Families)if(spec.ID==item.ProgressionFamily)family=spec;
    check(family!=null && family.Group==reward.Group,"UI family is the authoritative reward group: "+item.ID);
}
check(grouped==25 && highestIDs.len()==19 && M.displayList(M.list(allRanks)).len()==19,"all 36 owned distinctions retain nineteen effective rewards and twenty-five grouped rank members");
foreach(item in M.list(allRanks)) {
    check(item.Class==M.tier(item.ID)+" Distinction" && item.Tier==M.tier(item.ID),"one canonical tier supplies the displayed classification "+item.ID);
    check(item.Icon=="ui/milestones/dcd_0614/"+item.ID+".png","canonical tier assets are used "+item.ID);
}
check(M.tier("deaths_companion")=="Legendary" && M.tier("camp_mentor")=="Renowned" && M.tier("seasoned_killer")=="Renowned","ordinary career ranks use their approved tier");
check(R.Mythics.len()==5,"six intermediate distinctions add no mythical perk entitlement");
foreach(id in ["company_hand","company_pillar","seasoned","first_bout","arena_contender","war_worn"]) {
    local def=M.definition(id),d=S.newData(100,1,1,0,0,false),days=1;
    if(def.metric=="days")days=def.threshold-1;
    else if(def.metric=="permanent")for(local i=0;i<def.threshold-1;i++)d.PermanentInjuryIDs["injury."+i] <- true;
    else d.Counters[def.metric]=def.threshold-1;
    M.evaluate(d,days,40,"test_boundary");check(!M.has(d,id),"no early award "+id);
    if(def.metric=="days")days++;
    else if(def.metric=="permanent")d.PermanentInjuryIDs["injury.new"] <- true;
    else d.Counters[def.metric]++;
    M.evaluate(d,days,41,"test_boundary");check(M.has(d,id) && d.MilestoneDetails[id].day==41,"exact threshold and observed day "+id);
    local rows=d.History.len(),saved=S.copy(d);M.evaluate(d,days,42,"test_boundary");
    check(d.History.len()==rows && d.MilestoneDetails[id].day==41,"repeat boundary is idempotent "+id);
    d=S.restore(saved,100);check(M.has(d,id) && d.MilestoneDetails[id].day==41,"new award survives restore "+id);
    check(R.firstMythic(d)==null,"new rank is not mythical "+id);
}
foreach(chain in [["company_hand","old_guard","company_pillar","company_relic"],["veteran","seasoned","battle_hardened_100"],["first_bout","arena_blooded","arena_contender","arena_champion","arena_legend"],["scarred_once","war_worn","iron_remains"]]) {
    local d=data(),priorRank=0;foreach(id in chain) {
        M.award(d,id,1,"test_upgrade",null,false);local reward=R.definition(id);
        check(reward.Rank>priorRank,"rank order "+id);priorRank=reward.Rank;
        check(R.highest(d).len()==1 && R.highest(d)[0]==id,"earlier passives replaced "+id);
        local selection=R.ensure(d);selection.ActiveID=chain[0];
        check(R.snapshot(d).ActiveID==id,"earlier active selection follows the earned upgrade "+id);
        check(M.displayList(M.list(d)).len()==1,"highest display matches reward ownership "+id);
    }
}
print("PASS distinctions "+checks+" checks\n");
