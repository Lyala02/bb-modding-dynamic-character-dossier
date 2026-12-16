// Exercise the real native upkeep getters and DCD UI/tooltip bridges. No game
// launch, payroll simulation, save-schema change or historical expense ledger.
local root=vargv[0],hooks={},checks=0,tooltipDefinitions=null;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function same(a,b) {
    if(typeof a!=typeof b) return false;
    if(typeof a=="table" || typeof a=="array") {
        if(a.len()!=b.len()) return false;
        foreach(key,value in a) if(!(key in b) || !same(value,b[key])) return false;
        return true;
    }
    return a==b;
}
function contains(rows,text){foreach(row in rows)if("text" in row && row.text.find(text)!=null)return true;return false;}
::inherit <- function(path,definition){return definition;};
::Math <- {max=function(a,b){return a>b?a:b;},maxf=function(a,b){return a>b?a:b;}};
::Const <- {SkillType={Injury=1,PermanentInjury=2},FatalityType={None=0},MoraleCheckType={Default=0},XP={MaxLevelWithPerkpoints=11}};
::logInfo <- function(text){};::logWarning <- function(text){};
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/player.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={Tooltips={setTooltips=function(definitions){tooltipDefinitions=definitions;}}},
    MH={hook=function(path,callback){
        local q={convertEntityToUIData=null,getObituaryInfo=null,create=null,addFallen=null,onSerialize=null,onDeserialize=null,gatherBrothers=null,general_onUpdateNameAndTitle=null};
        hooks[path] <- q;callback(q);
    }}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
function flags(){return {values={},has=function(key){return key in this.values;},get=function(key){return key in this.values?this.values[key]:false;},
    getAsInt=function(key){return key in this.values?this.values[key]:0;},set=function(key,value){this.values[key] <- value;},
    increment=function(key,amount){this.set(key,this.getAsInt(key)+amount);}};}
local rosterReads=0,upkeepReads=0;
local roster={Brothers=[],getAll=function(){rosterReads++;return this.Brothers;}};
local stockReads=0;
::World <- {Flags=flags(),State={},Assets={m={DailyWageMult=1.0},getFood=function(){stockReads++;return 9999;}},
    Statistics={m={Fallen=[]},getFallen=function(){return this.m.Fallen;}},
    getPlayerRoster=function(){return roster;},getTime=function(){return {Days=50};}};
function brother(id) {
    local f=flags();
    return {m={DCDData=null,CurrentProperties={DailyWage=37.0,DailyWageMult=1.0,DailyFood=2.0}},id=id,days=15,
        stats={Battles=12,Kills=45,MostPowerfulVanquishedXP=0},
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
        getName=function(){return "Brother "+this.id;},getNameOnly=function(){return this.getName();},getTitle=function(){return "";},
        getBackground=function(){return {getName=function(){return "Farmhand";}};},getDaysWithCompany=function(){return this.days;},
        getSkills=function(){return {getAllSkillsOfType=function(type){return [];}};},
        getDailyCost=function(){upkeepReads++;return ::player.getDailyCost.call(this);},
        getDailyFood=function(){upkeepReads++;return ::player.getDailyFood.call(this);}
    }.setdelegate(getroottable());
}
foreach(file in ["core/store","core/personal_records","core/milestones","core/distinctions","core/observations","core/presentation","core/memorial_archive",
    "integration/characters","api","integration/memorials","integration/personalization","integration/ui"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,a=brother(101),b=brother(102);
roster.Brothers=[a,b];D.Characters.ensureRoster();
local originalCalls=0;
local convert=hooks["scripts/ui/global/data_helper"].convertEntityToUIData(function(entity,activeEntity){
    originalCalls++;return {entityID=entity.getID(),nativeMarker=activeEntity};
});
local sourceBefore=D.Store.copy(D.Characters.get(a)),publicBefore=::Dossier.get(a);
local nativeView=convert.call({},a,true);
check(originalCalls==1 && nativeView.entityID==101 && nativeView.nativeMarker,"native converter is called and its fields survive");
check(nativeView.dossier.CurrentUpkeep.DailyWage==a.getDailyCost() && nativeView.dossier.CurrentUpkeep.DailyProvisions==a.getDailyFood(),"internal live view uses exact native getters");
check(!("CurrentUpkeep" in ::Dossier.get(a)) && same(publicBefore,::Dossier.get(a)),"public API capture remains unchanged");
check(!("CurrentUpkeep" in D.Characters.get(a)) && same(sourceBefore,D.Characters.get(a)),"UI upkeep does not persist in canonical history or counters");
check(D.Characters.get(a).Counters.len()==sourceBefore.Counters.len() && !("daily_wage" in D.Characters.get(a).Counters),"no economy counter is added to the canonical counter table");
nativeView.dossier.CurrentUpkeep.DailyWage=9999;
check(a.getDailyCost()==37.0 && convert.call({},a,false).dossier.CurrentUpkeep.DailyWage==37.0,"editing the browser view cannot modify native wages");
local weak=convert.call({},::WeakTableRef(a),true);
check(weak.dossier.CurrentUpkeep.DailyWage==a.getDailyCost(),"native weak-reference actors resolve current upkeep");
local outsider=brother(999);
check(!("dossier" in convert.call({},outsider,false)),"non-company actors receive no dossier or upkeep");
local reusedActor=brother(a.id);reusedActor.getFlags().set("DCD.UID",D.Characters.uid(a));
local beforeDetachedUpkeep=upkeepReads;
check(!("dossier" in convert.call({},reusedActor,true)) && reusedActor.m.DCDData==null && upkeepReads==beforeDetachedUpkeep,
    "same runtime ID and UID on another actor cannot expose or initialize a dossier/upkeep projection");

// Player deserialization clears DCDData before native flags/skills are restored.
// UI requests during that phase must not reconcile or import the partial actor.
local savedActorData=a.m.DCDData,loadingUID=a.getFlags().getAsInt("DCD.UID"),allocator=::World.Flags.getAsInt("DCD.NextUID");
a.m.DCDData=null;D.Loading=true;
foreach(action in [function(){::Dossier.get(a);},function(){::Dossier.record(a,"note",{text="stale"});},
    function(){::Dossier.increment(a,"retreats");},function(){::Dossier.addMilestone(a,"killer");},
    function(){::Dossier.getMilestones(a);},function(){::Dossier.has(a,"old_scene");}]) {
    local refused=false;try{action();}catch(error){refused=true;}
    check(refused && a.m.DCDData==null && ::World.Flags.getAsInt("DCD.NextUID")==allocator,
        "public API refuses partial campaign loading before identity or store initialization");
}
foreach(row in D.UI.StatIcons) {
    local expected="+5&#160;";foreach(index,icon in row.slice(1))expected+=(index>0?" and ":"")+"[img]gfx/ui/icons/"+icon+".png[/img]";
    local actual=D.UI.statText("+5 "+row[0]);
    check(actual==expected+" "+row[0],"quantified native stat icon: "+row[0]+" got "+actual);
    check(D.UI.statText(row[0])==row[0],"unquantified prose remains legible: "+row[0]);
}
check(D.UI.statText("+3 Resolve and +1 Melee Defence.")=="+3&#160;[img]gfx/ui/icons/bravery.png[/img] Resolve and +1&#160;[img]gfx/ui/icons/melee_defense.png[/img] Melee Defence.",
    "multiple bonuses retain amounts, punctuation and native icons");
check(D.UI.statText("[img]evil[/img] <b>& +1 Resolve")=="&#91;img&#93;evil&#91;/img&#93; &lt;b&gt;&amp; +1&#160;[img]gfx/ui/icons/bravery.png[/img] Resolve",
    "user BBCode and HTML never become executable stat markup");
check(D.UI.statText("x5 Resolve; +5 Resolves")=="x5 Resolve; +5 Resolves","embedded numbers and longer words are not stats");
check(D.UI.statText("Recover 3 additional Fatigue; costs 3 less Fatigue.")
    =="Recover 3 additional&#160;[img]gfx/ui/icons/fatigue.png[/img] Fatigue; costs 3 less&#160;[img]gfx/ui/icons/fatigue.png[/img] Fatigue.",
    "recovery and cost qualifiers preserve mechanical meaning beside the native icon");
check(D.UI.statText("Receive 3% less Hitpoint and armour damage.")=="Receive 3% less&#160;[img]gfx/ui/icons/regular_damage.png[/img] and [img]gfx/ui/icons/armor_damage.png[/img] Hitpoint and armour damage.",
    "shared damage reduction keeps one percentage and both native damage icons");
local beforeRosterReads=rosterReads,beforeUpkeepReads=upkeepReads,beforeOriginalCalls=originalCalls;
local loadingView=convert.call({},a,true);
check(originalCalls==beforeOriginalCalls+1 && loadingView.entityID==a.getID() && loadingView.nativeMarker && !("dossier" in loadingView),"loading preserves original native UI fields and omits dossier/upkeep");
check(tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=loadingUID,milestoneId="veteran"}).len()==0
    && tooltipDefinitions.Counter({entityId=a.getID(),dossierUID=loadingUID,counterId="daily_wage"}).len()==0,"living milestone and counter tooltips fail closed during loading");
check(a.m.DCDData==null && a.getFlags().getAsInt("DCD.UID")==loadingUID && ::World.Flags.getAsInt("DCD.NextUID")==allocator,"loading UI cannot initialize the actor store or alter campaign identity");
check(rosterReads==beforeRosterReads && upkeepReads==beforeUpkeepReads,"loading UI and hover do not scan the roster or read native upkeep");
a.m.DCDData=savedActorData;D.Loading=false;
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyWage==a.getDailyCost() && same(sourceBefore,D.Characters.get(a)),"living UI resumes after loading with the restored actor record intact");
check(tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=loadingUID,milestoneId="blooded"}).len()>0
    && tooltipDefinitions.Counter({entityId=a.getID(),dossierUID=loadingUID,counterId="battles"}).len()>=3,"milestone and counter hover resume after loading completes");
local actualMilestoneTooltip=tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=loadingUID,milestoneId="blooded"});
check(contains(actualMilestoneTooltip,"+1&#160;[img]gfx/ui/icons/bravery.png[/img] Resolve")
    && contains(actualMilestoneTooltip,"+5&#160;[img]gfx/ui/icons/bravery.png[/img] Resolve"),"actual earned medal hover formats both passive and active bonuses");

// These current properties represent the same inputs supplied by Greedy,
// Paymaster, Gluttonous and Spartan. Calculations themselves remain native.
a.m.CurrentProperties.DailyWageMult=1.15;::World.Assets.m.DailyWageMult=0.85;
local discounted=convert.call({},a,true).dossier.CurrentUpkeep;
check(discounted.DailyWage==a.getDailyCost() && discounted.DailyWage!=discounted.DailyWage.tointeger(),"personal and company wage modifiers retain native fractional precision");
a.m.CurrentProperties.DailyFood=3.0;
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyProvisions==a.getDailyFood(),"gluttonous ration properties come through the native food getter");
a.m.CurrentProperties.DailyFood=1.0;
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyProvisions==a.getDailyFood(),"spartan ration properties come through the native food getter");
a.m.CurrentProperties.DailyWage=0.0;a.m.CurrentProperties.DailyFood=0.0;
local free=convert.call({},a,true).dossier.CurrentUpkeep;
check(free.DailyWage==0 && free.DailyProvisions==0,"zero wage and zero food remain valid visible values");
a.m.CurrentProperties.DailyWage=-100.0;a.m.CurrentProperties.DailyFood=-5.0;
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyWage==0 && convert.call({},a,true).dossier.CurrentUpkeep.DailyProvisions==0,"native non-negative clamps are retained");
a.m.CurrentProperties.DailyWage=12345.625;a.m.CurrentProperties.DailyFood=2.5;
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyWage==a.getDailyCost() && convert.call({},a,true).dossier.CurrentUpkeep.DailyProvisions==2.5,"large and fractional native requirements survive the UI projection");
local dailyCost=a.getDailyCost,dailyFood=a.getDailyFood;
a.getDailyCost=function(){return 41.125;};a.getDailyFood=function(){return 1.375;};
check(convert.call({},a,true).dossier.CurrentUpkeep.DailyWage==41.125 && convert.call({},a,true).dossier.CurrentUpkeep.DailyProvisions==1.375,"third-party native getter overrides are honored without copied arithmetic");
a.getDailyCost=dailyCost;a.getDailyFood=dailyFood;
check(stockReads==0,"personal food projection never reads shared company stock");
local counter=tooltipDefinitions.Counter,uid=D.Characters.uid(a);
function live(id){return counter({counterId=id,entityId=a.getID(),dossierUID=uid});}
local wage=live("daily_wage"),food=live("daily_provisions");
check(wage.len()==4 && wage[0].text=="Crowns per day" && contains(wage,"personal and company") && contains(wage,"not a historical"),"wage tooltip explains the current personal scope and modifiers");
check(food.len()==4 && food[0].text=="Provisions per day" && contains(food,"Terrain and company") && contains(food,"stock is shared"),"food tooltip distinguishes nominal ration demand from actual drain and shared stock");
foreach(id in ["battles","victories","retreats","kills","injuries","days"]) check(live(id).len()>=3,"career tooltip resolves "+id);
check(live("battles")[1].text=="12" && live("kills")[1].text=="45" && live("days")[1].text=="15","career tooltips use native reconciled totals and service duration");
check(contains(live("battles"),"Lifetime battles") && contains(live("kills"),"Lifetime credited kills"),"counter tooltips explain gameplay totals without developer tracking copy");
check(contains(live("victories"),"participated") && contains(live("injuries"),"Older wounds") &&
    live("retreats")[0].text=="Retreats and defeats" && contains(live("retreats"),"without a victory"),
    "the mixed counter names both withdrawals and battles without a victory");
a.stats.Kills=87;a.m.CurrentProperties.DailyFood=3.0;
check(live("kills")[1].text=="87" && live("daily_provisions")[1].text=="3 provisions per day","hover resolves current authoritative values rather than stale browser numbers");
check(stockReads==0,"food tooltip does not fetch company stock");
check(counter({counterId="kills",entityId=a.getID().tofloat(),dossierUID=uid.tofloat()}).len()>0,"exact integral JSON number identities are accepted");
local currentCampaignEpoch=D.CampaignEpoch;
check(counter({counterId="kills",entityId=a.getID(),dossierUID=uid,epoch=currentCampaignEpoch}).len()>0
    && tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=uid,milestoneId="blooded",epoch=currentCampaignEpoch}).len()>0,"bound living tooltip payloads accept the exact current campaign epoch");
D.Personalization.advanceEpoch();
check(counter({counterId="kills",entityId=a.getID(),dossierUID=uid,epoch=currentCampaignEpoch}).len()==0
    && tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=uid,milestoneId="blooded",epoch=currentCampaignEpoch}).len()==0,
    "campaign rollback cannot resolve a bound tooltip with reused native ID and UID");
foreach(badEpoch in [-1,0.5,1e30,"bad",null])check(counter({counterId="kills",entityId=a.getID(),dossierUID=uid,epoch=badEpoch}).len()==0
    && tooltipDefinitions.Milestone({entityId=a.getID(),dossierUID=uid,milestoneId="blooded",epoch=badEpoch}).len()==0,"malformed bound tooltip epoch fails closed");
check(counter({counterId="kills",entityId=a.getID(),dossierUID=uid+1}).len()==0 && counter({counterId="kills",entityId=a.getID()+500,dossierUID=uid}).len()==0,"stale UID or entity ID cannot expose another actor's counter");
check(counter({counterId="kills",entityId=a.getID()+0.5,dossierUID=uid}).len()==0 && counter({counterId="kills",entityId=a.getID(),dossierUID=uid+0.5}).len()==0,"fractional actor identities are rejected");
foreach(data in [null,17,"stale",{}, {counterId=17},{counterId="unknown",entityId=a.getID(),dossierUID=uid},
    {counterId="kills",entityId="101",dossierUID=uid},{counterId="kills",entityId=a.getID()}])
    check(counter(data).len()==0,"malformed or unknown counter request is harmless");

local frozen=D.Characters.capture(a);
frozen.MemorialUID <- uid;frozen.OriginalDossierUID <- uid;frozen.Death <- {Day=50,Cause="Slain",Kind="other"};
frozen.FinalInjuries <- [];frozen.Level <- 3;
D.MemorialArchive.add(D.Memorials.current(),frozen);local epoch=D.MemorialEpoch;
roster.Brothers.remove(0);
check(live("kills").len()==0 && live("daily_wage").len()==0,"removed brothers cannot be resolved as living expenses");
local memorial=D.Memorials.view(uid,epoch);
check(!("CurrentUpkeep" in memorial),"detached memorial contains no current upkeep");
function dead(id){return counter({counterId=id,memorialUID=uid,memorialEpoch=epoch});}
foreach(id in ["battles","victories","retreats","kills","injuries","days"])
    check(dead(id).len()>=3 && contains(dead(id),"Final record"),"memorial tooltip resolves frozen "+id);
b.stats.Kills=999;b.days=999;
check(dead("kills")[1].text=="87" && dead("days")[1].text=="15","memorial values do not come from the active roster");
check(dead("daily_wage").len()==0 && dead("daily_provisions").len()==0,"memorial upkeep requests return no tooltip");
check(!contains(dead("victories"),"Day 50") && !contains(dead("victories"),"tracking"),"projected memorial does not invent a removed tracking-start date");
check(counter({counterId="kills",memorialUID=uid.tofloat(),memorialEpoch=epoch.tofloat()}).len()>0,"exact integral memorial JSON identities are accepted");
check(counter({counterId="kills",memorialUID=uid,memorialEpoch=epoch+1}).len()==0 && counter({counterId="kills",memorialUID=uid+0.5,memorialEpoch=epoch}).len()==0,"stale or fractional memorial identities are rejected");
check(counter({counterId="kills",memorialUID=uid,memorialEpoch=epoch+0.5}).len()==0 && counter({counterId="kills",memorialUID=uid}).len()==0,"fractional or missing memorial epochs are rejected");
// Focused DTO stand-in at the existing resolver seam; execute the actual native
// tooltip callbacks for details moved off fixed Record/Chronicle surfaces.
local resolver=D.UI.tooltipView;
local detailView={UID=19,CurrentPermanentInjuries=["Missing <eye>"],History=[
    {Text="He kept the full account.",Data={title="A true memory"},RelatedParticipants=[{UID=19,Name="Owner"},{UID=20,Name="Hermann"},{UID=21,Name="<b>Bruno</b>"}]}],
    PersonalDetails={Stats=[{ID="arena",Name="Arena victories",Value=null,Coverage="Earlier tally not recorded."}],
        BestBattle={Kills=8,Day=null,Outcome="unknown",Fatal=true,Encounter="<img> an old battle"},
        ExtensionRows=[{ID="ne:training",Title="<b>Shield Drill</b>",Text="Knock Back costs 3 less Fatigue.",Day=7,Enabled=true,Available=true}]}};
D.UI.tooltipView=function(data){return detailView;};
local detailCopy=D.Store.copy(detailView),record=tooltipDefinitions.RecordDetail;
local unknown=record({detailId="stat:arena"});check(contains(unknown,"Not recorded")&&!contains(unknown,"0"),"unknown arena total remains unknown on native hover");
local legacyBest=record({detailId="best_battle"});check(contains(legacyBest,"8 credited kills")&&contains(legacyBest,"Date unknown")&&contains(legacyBest,"Outcome unknown")&&contains(legacyBest,"Final battle")&&contains(legacyBest,"&lt;img&gt;"),"native best record keeps exact kills, unknown date/outcome, fatal status and plain encounter");
local fullMemory=tooltipDefinitions.Memory({historyIndex=0});check(contains(fullMemory,"He kept the full account.")&&contains(fullMemory,"Hermann")&&contains(fullMemory,"&lt;b&gt;Bruno&lt;/b&gt;")&&!contains(fullMemory,"Owner"),"native full memory preserves other participants by UID and escapes their names");
check(same(detailView,detailCopy),"native details do not mutate retained facts");
foreach(enabled in [true,false])foreach(available in [true,false]) {
    local training=detailView.PersonalDetails.ExtensionRows[0];training.Enabled=enabled;training.Available=available;
    local before=D.Store.copy(detailView),rows=record({detailId="extension:ne:training"});
    check(contains(rows,"&lt;b&gt;Shield Drill&lt;/b&gt;")&&contains(rows,"Knock Back costs 3 less Fatigue.")&&contains(rows,"Day 7"),"native training retains full literal provider title, rules and date");
    check(contains(rows,"Benefit inactive.")==!enabled&&contains(rows,"Provider unavailable.")==!available,"native training explains exactly current enabled/provider state");
    check(same(detailView,before),"native training hover is read-only");
}
detailView.PersonalDetails.ExtensionRows[0].Day=null;check(contains(record({detailId="extension:ne:training"}),"Date unknown"),"unknown training date never becomes zero");
foreach(invalid in [null,{}, {detailId=17},{detailId="unknown"},{detailId="extension:missing"}])check(record(invalid).len()==0,"malformed or unavailable detail fails closed");
D.UI.tooltipView=resolver;
D.Loading=true;
check(counter({counterId="kills",entityId=b.getID(),dossierUID=D.Characters.uid(b)}).len()==0 && dead("kills").len()==0,"save loading suppresses living and memorial counter tooltips");
D.Loading=false;::World.State=null;
check(dead("kills").len()==0 && counter({counterId="kills",entityId=b.getID(),dossierUID=D.Characters.uid(b)}).len()==0,"closed campaign suppresses counter tooltips");
check(D.UI.currentUpkeep(a).DailyWage==a.getDailyCost(),"native getter's no-world-state fallback remains unchanged");
::World.State=::WeakTableRef(null);
check(dead("kills").len()==0 && tooltipDefinitions.Milestone({memorialUID=uid,memorialEpoch=epoch,milestoneId="blooded"}).len()==0
    && D.Memorials.view(uid,epoch)==null,"expired native weak campaign state cannot reopen a detached record or tooltip");
print("PASS "+checks+" UI projection checks\n");
