// Execute production lifecycle/actions with exact actor, skill and world
// facades. These checks establish logic, not native gameplay or UI geometry.
local root=vargv[0],checks=0,hooks={},setting=null,day=20,tactical=false;
seterrorhandler(function(e){
    if(["native start error","native setter failed after assignment","native skill update failed","native reward tag failed"].find(e)==null)
    {
        print("AN ERROR HAS OCCURED ["+e+"]\n");
        for(local level=1;level<12;level++){local frame=getstackinfos(level);if(frame==null)break;print(frame.src+":"+frame.line+" "+frame.func+"\n");}
    }
});
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function throws(callback,message){local rejected=false;try{callback();}catch(e){rejected=true;}check(rejected,message);}
function equal(a,b) {
    if(typeof a!=typeof b)return false;
    if(typeof a=="table" || typeof a=="array") {
        if(a.len()!=b.len())return false;
        foreach(key,value in a)if(!(key in b) || !equal(value,b[key]))return false;
        return true;
    }
    return a==b;
}
::Math <- {max=function(a,b){return a>b?a:b;},min=function(a,b){return a<b?a:b;}};
::Const <- {SkillType={PermanentInjury=2},MoraleCheckType={Default=0}};
::logInfo <- function(text){};::logWarning <- function(text){};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
::UIDataHelper <- {convertEntityToUIData=function(bro,active){return {id=bro.getID(),character={name=bro.getNameOnly(),title=bro.getTitle()},stats={nativeMarker=17}};}};
function flags(){return {values={},FailRewardOnce=false,has=function(key){return key in this.values;},get=function(key){return key in this.values?this.values[key]:false;},
    getAsInt=function(key){return key in this.values?this.values[key]:0;},set=function(key,value){this.values[key] <- value;},
    remove=function(key){if(key in this.values)delete this.values[key];},
    increment=function(key,amount){this.set(key,this.getAsInt(key)+amount);}};}
local roster={Brothers=[],getAll=function(){return this.Brothers;}},bindingRead={},bindingWrite={};
class NativeRoster {
    Source=null; __getTable=null; __setTable=null;
    constructor(source,read,write){this.Source=source;this.__getTable=read;this.__setTable=write;}
    function getAll(){return this.Source.Brothers;}
}
local screen={m={JSHandle={},JSDataSourceHandle={}},visible=true,stash=true,
    isVisible=function(){return this.visible;},isInStashMode=function(){return this.stash;}};
::World <- {Flags=flags(),State={m={CharacterScreen=screen}},getPlayerRoster=function(){return NativeRoster(roster,bindingRead,bindingWrite);},
    getTime=function(){return {Days=day};}};
::Tactical <- {isActive=function(){return tactical;},getEntityByID=function(id){foreach(bro in roster.Brothers)if(bro.getID()==id)return bro;return null;}};
::DynamicCharacterDossier <- {Loading=false,TestMode=false,
    MH={hook=function(path,callback) {
        local q={show=null,onUpdate=null,startCombat=null,startScriptedCombat=null,onCombatFinished=null,onSerialize=null,onDeserialize=null,initMap=null,onHired=null,setScreen=null,
            onTurnStart=null,checkMorale=null,buildPropertiesForUse=null,buildPropertiesForDefense=null,buildPropertiesForBeingHit=null,
            general_onUpdateNameAndTitle=null,create=null,convertEntityToUIData=null};
        if(!(path in hooks))hooks[path] <- [];hooks[path].push(q);callback(q);
    }},Mod={ModSettings={addPage=function(name){return {addBooleanSetting=function(id,value,title,description){
        setting={Value=value,Callbacks=[],getValue=function(){return this.Value;},
            addAfterChangeCallback=function(callback){this.Callbacks.push(callback);},
            set=function(value){local old=this.Value;this.Value=value;foreach(callback in this.Callbacks)callback(old);}};
        return setting;
    }};}}}};
::new <- function(path) {
    check(path=="scripts/skills/effects/dcd_distinction_effect","only the owned hidden effect is created");
    return {Snapshot=null,ConfigureCount=0,KillSpent=true,ID="effects.dcd_distinction",
        configure=function(snapshot){::DynamicCharacterDossier.Distinctions.validateSnapshot(snapshot);this.Snapshot=::DynamicCharacterDossier.Store.copy(snapshot);this.ConfigureCount++;},
        getID=function(){return this.ID;}};
};
foreach(file in ["core/store","core/milestones","core/distinctions","core/personal_records","core/observations","core/presentation",
    "integration/characters","api","integration/personalization","integration/persistence"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier;
D.UI <- {currentUpkeep=function(bro){return {DailyWage=12,DailyProvisions=2};}};
dofile(root+"/mod/dynamic_character_dossier/integration/distinctions.nut");
local R=D.DistinctionRuntime;
function brother(id) {
    local f=flags(),skills={Values={},Updates=0,FailOnce=false,FailAddOnce=false,
        getSkillByID=function(id){return id in this.Values?this.Values[id]:null;},
        add=function(skill){this.Values[skill.getID()] <- skill;if(this.FailAddOnce){this.FailAddOnce=false;throw "native skill update failed";}},
        update=function(){this.Updates++;if(this.FailOnce){this.FailOnce=false;throw "native skill update failed";}},
        getAllSkillsOfType=function(type){return [];}};
    local actor={m={DCDData=null},id=id,points=0,spent=10,days=20,alive=true,SetterFails=false,
        stats={Battles=0,Kills=1,MostPowerfulVanquishedXP=0},
        getID=function(){return this.id;},getFlags=function(){return f;},getLifetimeStats=function(){return this.stats;},
        getNameOnly=function(){return "Hermann";},getTitle=function(){return "";},getName=function(){return this.getNameOnly();},
        getBackground=function(){return {getName=function(){return "Farmhand";}};},getDaysWithCompany=function(){return this.days;},
        getDailyCost=function(){return 12;},getDailyFood=function(){return 2;},
        getSkills=function(){return skills;},getPerkPoints=function(){return this.points;},getPerkPointsSpent=function(){return this.spent;},
        setPerkPoints=function(value){this.points=value;if(this.SetterFails){this.SetterFails=false;throw "native setter failed after assignment";}},
        isAlive=function(){return this.alive;}};
    local inherited={getBackground=actor.getBackground,isAlive=actor.isAlive};
    delete actor.getBackground;delete actor.isAlive;return actor.setdelegate(inherited);
}
local a=brother(101),b=brother(102);roster.Brothers=[a,b];D.Characters.ensureRoster();
check(!("getBackground" in a) && !("isAlive" in a),"native actor methods are inherited through delegates");
local data=D.Characters.get(a),uid=data.UID;
function request(id,revision){return {entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,revision=revision,activeId=id};}
function currentRevision(){return "Distinctions" in data?data.Distinctions.Revision:0;}
function award(id){return D.Milestones.award(data,id,day,"test");}
check(setting.getValue() && setting.Callbacks.len()==1,"normal MSU setting defaults on with after-change callback");
local before=D.Store.copy(data),publicBefore=::Dossier.get(a),view=D.Personalization.project(a);
check(equal(before,data) && !("Distinctions" in data),"UI projection never initializes gameplay ledger");
check(equal(publicBefore,::Dossier.get(a)) && !("Distinctions" in publicBefore),"public API remains descriptive and excludes the operational ledger");
check(view.Distinctions.Revision==0 && view.Distinctions.ActiveID==null && view.Distinctions.CanSelect,"legacy living DTO is ready without save migration");
award("leviathans_bane");before=D.Store.copy(data);view=D.Personalization.project(a);
check(a.points==0 && equal(before,data) && !view.Distinctions.PerkAwarded,"reading earned mythical medal does not grant a perk");
check(R.reconcileRoster() && a.points==1 && data.Distinctions.PerkAwarded && data.Distinctions.PerkMilestoneID=="leviathans_bane"
    && data.Distinctions.PerkDay==day,"settled reconciliation grants one ordinary perk with current honest grant day");
check(a.getFlags().get(D.Persistence.RewardAnchor)==true,"new ordinary perk has an independent durable native anchor");
local savedData=D.Store.copy(data),savedPoints=a.points;
for(local i=0;i<12;i++)R.reconcileRoster();
check(a.points==1 && equal(savedData,data),"repeated settlement, views and save-era reconciliation cannot regrant");
award("lorebreaker");award("arena_legend");R.reconcileRoster();
check(a.points==1 && data.Distinctions.PerkMilestoneID=="leviathans_bane","later mythical medals do not each add a perk");
check(!("Distinctions" in ::Dossier.get(a)) && "Distinctions" in D.Characters.capture(a,true),"only internal captures retain frozen gameplay ledger");
local response=R.action(screen,request("first_blood",0));
check(response.Success && data.Distinctions.ActiveID=="first_blood" && data.Distinctions.Revision==1,"world action selects one earned distinction");
check(response.Dossier.Distinctions.ActiveName=="First Blood" && a.points==1,"selection returns detached matching UI and never grants a perk");
check(response.Brother.id==a.getID() && response.Brother.stats.nativeMarker==17 && response.Brother.character.name=="Hermann",
    "selection returns authoritative native character/stats DTO after skill update");
response.Dossier.Distinctions.Medals[0].PassiveText="browser overwrite";
check(D.Personalization.project(a).Distinctions.Medals[0].PassiveText!="browser overwrite","bonus DTO is detached from reward definitions");
response=R.action(screen,request("leviathans_bane",0));
check(!response.Success && response.RefreshRequired && response.Dossier.Distinctions.Revision==1 && data.Distinctions.ActiveID=="first_blood","CAS conflict returns current record without selecting stale request");
response=R.action(screen,request("first_blood",1));check(response.Success && currentRevision()==1,"same selection is idempotent");
response=R.action(screen,request(null,1));check(response.Success && data.Distinctions.ActiveID==null && currentRevision()==2 && a.points==1,"clearing only active selection preserves lifetime perk grant");
check(!R.action(screen,request("winters_bane",2)).Success && currentRevision()==2,"unearned medal is rejected");
foreach(value in [false,7,{},[]])check(!R.action(screen,request(value,2)).Success,"wrong active-ID types are rejected");
foreach(key in ["entityId","dossierUID","epoch","revision","activeId"]) {
    local bad=request("first_blood",2);delete bad[key];check(!R.action(screen,bad).Success,"missing action field rejected "+key);
}
foreach(key in ["entityId","dossierUID","epoch","revision"])foreach(value in [-1,0.5,"1",true,null]) {
    local bad=request("first_blood",2);bad[key]=value;check(!R.action(screen,bad).Success,"malformed action identity rejected "+key);
}
local bad=request("first_blood",2);bad.epoch++;
check(!R.action(screen,bad).Success,"stale campaign epoch is rejected");
bad=request("first_blood",2);bad.dossierUID=D.Characters.get(b).UID;
check(!R.action(screen,bad).Success,"same-name brother cannot receive another dossier action");
screen.visible=false;check(!R.action(screen,request("first_blood",2)).Success,"hidden screen cannot mutate distinction");screen.visible=true;
screen.m.JSDataSourceHandle=null;check(!R.action(screen,request("first_blood",2)).Success,"disconnected screen cannot mutate distinction");screen.m.JSDataSourceHandle={};
screen.stash=false;check(!R.action(screen,request("first_blood",2)).Success,"battle-preparation or ground character screen cannot mutate distinction");screen.stash=true;
::World.State.m.CharacterScreen={};check(!R.action(screen,request("first_blood",2)).Success,"unrelated visible character screen cannot mutate distinction");::World.State.m.CharacterScreen=screen;
a.alive=false;check(!R.action(screen,request("first_blood",2)).Success,"dead brother cannot select active distinction");a.alive=true;
D.Loading=true;check(!R.action(screen,request("first_blood",2)).Success && !R.reconcileRoster(),"loading blocks actions and reconciliation");D.Loading=false;
check(R.action(screen,request("first_blood",2)).Success,"valid world selection remains usable after rejected requests");
local revision=currentRevision(),effect=a.getSkills().getSkillByID(R.SkillID),oldConfigured=effect.ConfigureCount;
R.reconcileRoster();check(effect.ConfigureCount==oldConfigured,"unchanged reconciliation avoids repeated derived skill updates");
delete a.getSkills().Values[R.SkillID];R.reconcileRoster();effect=a.getSkills().getSkillByID(R.SkillID);
check(effect.Snapshot!=null && effect.Snapshot.ActiveID=="first_blood","recreating a removed skill always configures its current snapshot");
local settledUpdates=a.getSkills().Updates;a.m.DCDDistinctionConfigured <- null;a.getSkills().FailOnce=true;
throws(function(){R.reconcile(a);},"settled native derived-property failure is preserved");
check(a.m.DCDDistinctionConfigured==null,"failed settled native update does not publish a successful configuration cache");
R.reconcile(a);check(a.getSkills().Updates==settledUpdates+2 && a.m.DCDDistinctionConfigured.ActiveID=="first_blood",
    "next settled reconciliation retries the failed native derived-property update");
delete a.getSkills().Values[R.SkillID];a.getSkills().FailAddOnce=true;
throws(function(){R.reconcile(a);},"owned effect add failing after native insertion is preserved");
effect=a.getSkills().getSkillByID(R.SkillID);
check(effect!=null && effect.Snapshot==null && a.m.DCDDistinctionConfigured==null,"partially inserted effect cannot reuse an older successful cache");
R.reconcile(a);check(effect.Snapshot.ActiveID=="first_blood" && a.m.DCDDistinctionConfigured.ActiveID=="first_blood",
    "next settled reconciliation configures a partially inserted owned effect");
R.beginBattle();tactical=true;
check(R.CombatLocked && a.m.DCDDistinctionSnapshot.ActiveID=="first_blood" && !R.action(screen,request(null,revision)).Success,"deployment snapshot locks selection through outcome");
a.stats.Kills=50;D.Characters.get(a);
check("killer" in data.Milestones && effect.Snapshot.ActiveID=="first_blood" && effect.Snapshot.MedalIDs.find("killer")==null,"newly earned medal does not change battle properties");
view=D.Personalization.project(a);
check(view.Distinctions.Locked && !view.Distinctions.CanSelect && view.Distinctions.ActiveID=="first_blood" && view.Distinctions.PendingAfterBattle,"battle DTO keeps deployment active and reports pending rank upgrade");
local pendingRankView=D.Store.copy(view);
foreach(medal in view.Distinctions.Medals)if(medal.ID=="killer")check(!medal.EffectivePassive,"new passive is not presented as applied in the current fight");
foreach(medal in view.Distinctions.Medals)if(medal.ID=="killer" || medal.ID=="first_blood")
    check(medal.FamilyPassiveID=="first_blood" && medal.FamilyPassiveText==D.Distinctions.definition("first_blood").PassiveText,
        "battle comparison uses the deployed passive rather than a pending higher rank");
setting.set(false);check(!effect.Snapshot.Enabled && effect.KillSpent,"disabling effects immediately gates the frozen skill without rearming turn guard");
setting.set(true);check(!effect.Snapshot.Enabled && effect.Snapshot.ActiveID=="first_blood" && effect.KillSpent,
    "reenabling after a disable waits for battle outcome without admitting new medals or rearming guard");
check(!D.Personalization.project(a).Distinctions.EffectsEnabled && D.Personalization.project(a).Distinctions.PendingAfterBattle,
    "battle DTO truthfully reports latched disabled effects awaiting outcome despite enabled global preference");
tactical=false;R.clearBattle();R.reconcileRoster();
check(data.Distinctions.ActiveID=="killer" && currentRevision()==revision+1 && effect.Snapshot.ActiveID=="killer","settled world upgrades selected family and increments CAS once");
local highestRevision=currentRevision();response=R.action(screen,request("first_blood",highestRevision));
check(!response.Success && currentRevision()==highestRevision && data.Distinctions.ActiveID=="killer","superseded active requests are refused without changing selected highest tier");
setting.set(false);local disabledBro=brother(103);roster.Brothers.push(disabledBro);local disabledData=D.Characters.get(disabledBro);
D.Milestones.award(disabledData,"winters_bane",day,"test");R.reconcileRoster();
check(disabledBro.points==0 && !("Distinctions" in disabledData) && !disabledBro.getSkills().getSkillByID(R.SkillID).Snapshot.Enabled,"disabled system leaves new lifetime grant pending and gates passives");
R.beginBattle();tactical=true;setting.set(true);
check(!disabledBro.getSkills().getSkillByID(R.SkillID).Snapshot.Enabled && disabledBro.points==0,"battle started disabled stays disabled until outcome and cannot grant");
tactical=false;R.clearBattle();R.reconcileRoster();
check(disabledBro.points==1 && disabledData.Distinctions.PerkAwarded,"enabling after battle grants the pending earned reward exactly once");
setting.set(false);setting.set(true);R.reconcileRoster();check(disabledBro.points==1,"settings toggles do not undo or regrant ordinary perk point");
local capacityBro=brother(104);roster.Brothers.push(capacityBro);local capacityData=D.Characters.get(capacityBro);
D.Milestones.award(capacityData,"lorebreaker",day,"test");capacityBro.points=245;capacityBro.spent=10;
check(!R.grant(capacityBro,capacityData) && !("Distinctions" in capacityData) && capacityBro.points==245,"native lifetime U8 capacity defers reward instead of wrapping");
capacityBro.points=244;check(R.grant(capacityBro,capacityData) && capacityBro.points==245,"last safe native lifetime point is granted");
local failBro=brother(105);roster.Brothers.push(failBro);local failData=D.Characters.get(failBro);
D.Milestones.award(failData,"the_unbroken_line",day,"test");failBro.SetterFails=true;
throws(function(){R.grant(failBro,failData);},"native setter exception is preserved");
check(failBro.points==0 && !("Distinctions" in failData),"failed grant rolls native points back and never commits ledger");
check(!failBro.getFlags().has(D.Persistence.RewardAnchor),"failed native point setter publishes no native reward anchor");
check(R.grant(failBro,failData) && failBro.points==1,"a failed uncommitted grant remains retryable exactly once");
local tagBro=brother(107);roster.Brothers.push(tagBro);local tagData=D.Characters.get(tagBro);
D.Milestones.award(tagData,"winters_bane",day,"test");local tagFlags=tagBro.getFlags(),ordinarySet=tagFlags.set;
tagFlags.FailRewardOnce=true;
tagFlags.set=function(key,value) {
    ordinarySet.call(this,key,value);
    if(key==D.Persistence.RewardAnchor && this.FailRewardOnce) {this.FailRewardOnce=false;throw "native reward tag failed";}
};
throws(function(){R.grant(tagBro,tagData);},"native tag failure after assignment is preserved");
check(tagBro.points==0 && !("Distinctions" in tagData) && !tagFlags.has(D.Persistence.RewardAnchor),
    "native tag failure rolls point and anchor back without an awarded ledger");
check(R.grant(tagBro,tagData) && tagBro.points==1,"rolled-back tag transaction can grant exactly once on retry");
local earlyLedger=D.Store.copy(data.Distinctions);a.getFlags().remove(D.Persistence.RewardAnchor);
R.reconcile(a);
check(a.points==1 && equal(earlyLedger,data.Distinctions) && a.getFlags().get(D.Persistence.RewardAnchor),
    "accepted early awarded ledger is anchored at settlement without a point or chronological rewrite");
local missingLedger=D.Store.copy(data);delete missingLedger.Distinctions;
throws(function(){R.grant(a,missingLedger);},"durable native anchor rejects a replaced whole perk ledger instead of regranting");
check(a.points==1 && !("Distinctions" in missingLedger),"missing anchored ledger never invents grant chronology");
local rollbackBro=brother(106);roster.Brothers.push(rollbackBro);local rollbackData=D.Characters.get(rollbackBro);
D.Milestones.award(rollbackData,"arena_legend",day,"test");local preGrant=D.Store.copy(rollbackData),prePoints=rollbackBro.points;
R.reconcile(rollbackBro);check(rollbackBro.points==1,"rollback fixture initially receives point");
rollbackBro.m.DCDData=D.Store.copy(preGrant);rollbackBro.points=prePoints;rollbackBro.getFlags().remove(D.Persistence.RewardAnchor);R.reconcile(rollbackBro);
check(rollbackBro.points==1 && rollbackBro.m.DCDData.Distinctions.PerkAwarded,"rolling both native actor and ledger to earlier save replays award once");
local preSelection=D.Store.copy(data.Distinctions);a.getSkills().FailOnce=true;
throws(function(){R.action(screen,request("leviathans_bane",currentRevision()));},"native property update failure rejects selection");
check(equal(data.Distinctions,preSelection) && effect.Snapshot.ActiveID==preSelection.ActiveID,"selection failure restores durable selection and effect snapshot");
local frozen=D.Characters.capture(a,true);frozen.Former <- true;frozen.FormerUID <- uid;
local frozenView=D.Presentation.prepare(D.Store.copy(frozen)),frozenBefore=D.Store.copy(frozen);
frozenView.PersonalDetails <- D.Personalization.details(frozen,frozenView);
check(!frozenView.Distinctions.CanSelect && frozenView.Distinctions.Locked && !frozenView.Distinctions.EffectsEnabled
    && frozenView.Distinctions.PerkAwarded && frozenView.Distinctions.ActiveID==data.Distinctions.ActiveID,"former record projects last active and immutable lifetime award as inactive reference");
frozenView.PersonalDetails=D.Personalization.details(frozenView,frozenView);
check(equal(frozenBefore,frozen),"repeated archived Details projection never rewrites saved reward ledger");
local fatal=D.Store.copy(frozen);fatal.Former=false;fatal.Memorial <- true;
fatal.Distinctions.ActiveID="first_blood";local fatalView=D.Presentation.prepare(D.Store.copy(fatal));
fatalView.PersonalDetails <- D.Personalization.details(fatal,fatalView);
check(fatalView.Distinctions.ActiveID=="first_blood" && fatalView.Distinctions.ActiveName=="First Blood",
    "fatal rank earned before death does not invent a higher final active which never applied");
local worldHook=hooks["scripts/states/world_state"].top();
a.m.DCDDistinctionConfigured <- null;a.getSkills().FailOnce=true;
local failedFreeze=D.Store.copy(data.Distinctions);
throws(function(){R.beginBattle();},"native freeze property failure is preserved before deployment");
check(!R.CombatLocked && R.Pending && equal(failedFreeze,data.Distinctions),"failed freeze releases deployment lock without changing selection ledger");
foreach(bro in roster.Brothers)check(!("DCDDistinctionSnapshot" in bro.m) && bro.m.DCDDistinctionConfigured==null,
    "failed freeze removes every partial runtime snapshot and schedules a fresh property update");
R.reconcileRoster();check(!R.Pending && a.getSkills().getSkillByID(R.SkillID).Snapshot.ActiveID==data.Distinctions.ActiveID,
    "next settled tick can recover a rejected freeze and remains usable");
local failedStart=worldHook.startCombat(function(pos){check(R.CombatLocked,"start locks before native autosave/deployment");return false;});
check(!failedStart.call(::World.State,0) && !R.CombatLocked,"empty failed native start unlocks without a phantom battle");
local throwingStart=worldHook.startCombat(function(pos){throw "native start error";});
throws(function(){throwingStart.call(::World.State,0);},"native start error remains visible");
check(!R.CombatLocked,"failed start with no tactical state releases lock");
local dialogue=worldHook.startScriptedCombat(function(properties,initiated,visible,formation) {
    check(properties!=null && !R.CombatLocked,"scripted properties/dialogue phase does not lock before the player commits");
    check(!initiated && !visible && !formation,"scripted dialogue preserves every native optional argument");return "dialogue";
});
check(dialogue.call(::World.State,{},false,false,false)=="dialogue" && !R.CombatLocked,"scripted dialogue return and cancellation remain native");
local scriptedFailure=worldHook.startScriptedCombat(function(properties,initiated,visible,formation) {
    check(properties==null && R.CombatLocked,"scripted actual deployment locks before native autosave");return false;
});
check(!scriptedFailure.call(::World.State) && !R.CombatLocked,"scripted empty deployment releases the lock");
local scriptedThrow=worldHook.startScriptedCombat(function(properties,initiated,visible,formation){throw "native start error";});
throws(function(){scriptedThrow.call(::World.State);},"scripted native deployment exception remains visible");
check(!R.CombatLocked,"scripted failed deployment cannot leave a phantom combat lock");
local started=worldHook.startCombat(function(pos){tactical=true;return true;});
check(started.call(::World.State,0) && R.CombatLocked,"successful start retains deployment lock");
local outcome=worldHook.onCombatFinished(function(){tactical=false;return "native result";});
check(outcome.call(::World.State)=="native result" && !R.CombatLocked && !("DCDDistinctionSnapshot" in a.m),"outcome finalizer clears runtime snapshot after native outcome");
R.CombatLocked=true;tactical=false;local deserialize=worldHook.onDeserialize(function(input){return "native loaded";});
check(deserialize.call(::World.State,0)=="native loaded" && !R.CombatLocked && R.Pending,"loading clears old battle runtime and queues safe settlement");
local update=worldHook.onUpdate(function(){return "native tick";});
check(update.call(::World.State)=="native tick" && !R.Pending && R.LastDay==day,"first settled world tick reconciles the pending loaded roster");
local lastUpdates=a.getSkills().Updates;update.call(::World.State);
check(a.getSkills().Updates==lastUpdates,"steady world ticks do not rescan or update the roster each frame");

// Native QuitToMenu skips world onCombatFinished. The following campaign
// constructs fresh statistics instead of deserializing the abandoned battle.
local statsHooks=hooks["scripts/statistics/statistics_manager"],oldEpoch=D.CampaignEpoch,
    resetLedger=D.Store.copy(data),resetPoints=a.points,resetUpdates=a.getSkills().Updates;
R.CombatLocked=true;R.Pending=false;R.LastDay=day;
local createStats=function(){return "new native statistics";};
foreach(q in statsHooks)if(q.create!=null)createStats=q.create(createStats);
check(createStats.call({})=="new native statistics","new campaign statistics wrappers preserve native construction return");
check(!R.CombatLocked && R.Pending && R.LastDay==null && D.CampaignEpoch==oldEpoch+1,"new campaign resets an abandoned battle lock and day cache alongside its new epoch");
check(equal(resetLedger,data) && a.points==resetPoints && a.getSkills().Updates==resetUpdates,"statistics construction resets transient state without awarding points or updating an old roster");
check(update.call(::World.State)=="native tick" && !R.Pending && R.LastDay==day && a.points==resetPoints,"first settled tick remains usable and cannot duplicate the existing lifetime reward");

local bPoints=b.points,bUpdates=b.getSkills().Updates;
check(::Dossier.addMilestone(b,"winters_bane") && R.Pending && b.points==bPoints && b.getSkills().Updates==bUpdates,
    "public mythical attestation queues same-day settlement without mutating native rewards during API call");
check(update.call(::World.State)=="native tick" && !R.Pending && b.points==bPoints+1 && D.Characters.get(b).Distinctions.PerkAwarded,
    "next settled same-day tick applies a newly attested mythical reward exactly once");
check(!::Dossier.addMilestone(b,"winters_bane") && !R.Pending && b.points==bPoints+1,
    "duplicate public attestation cannot request another roster reconciliation or perk point");
b.stats.Kills=50;local oldSnapshot=D.Store.copy(b.m.DCDDistinctionConfigured);
::Dossier.get(b);
check(R.Pending && equal(oldSnapshot,b.m.DCDDistinctionConfigured),"newly recognized native kill threshold queues effects while public read stays gameplay-free");
update.call(::World.State);
check(!R.Pending && b.m.DCDDistinctionConfigured.MedalIDs.find("killer")!=null && b.points==bPoints+1,
    "settled same-day update publishes earned passive after a native threshold observation");
::Dossier.get(b);check(!R.Pending,"unchanged repeated public reads do not rescan the roster every frame");
day++;update.call(::World.State);check(R.LastDay==day,"daily settled update observes service progression");
local actorHook=hooks["scripts/entity/tactical/player"].top(),actorLoad=actorHook.onDeserialize(function(input){return true;});
a.m.DCDDistinctionSnapshot <- {Enabled=true,ActiveID=null,MedalIDs=[]};actorLoad.call(a,0);
check(a.m.DCDDistinctionConfigured==null && !("DCDDistinctionSnapshot" in a.m),"actor load discards old nonserialized configured snapshot");
local ledgerBad=D.Store.copy(data);ledgerBad.Distinctions.PerkAwarded=false;
throws(function(){D.Store.restore(ledgerBad,uid);},"restore rejects inconsistent permanent grant ledger instead of resetting and regranting");
local tooltips=null;
D.Mod.Tooltips <- {setTooltips=function(definitions){tooltips=definitions;}};
::MSU <- {Class={CustomTooltip=function(callback){return callback;}}};
::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
dofile(root+"/mod/dynamic_character_dossier/integration/ui.nut");
local actualTooltipView=D.UI.tooltipView;
D.UI.tooltipView=function(request){return pendingRankView;};
local pendingRows=tooltips.Milestone({milestoneId="killer"}),present=false,future=false,deployedPassive=false;
foreach(row in pendingRows)if("text" in row) {
    if(row.id==30)present=row.text.find("In battle")!=null && row.text.find("First Blood")!=null;
    if(row.id==31)deployedPassive=row.text==D.UI.statText(D.UI.benefitText("first_blood"));
    if(row.id==34)future=row.text.find("After battle")!=null;
}
check(present && future && deployedPassive,"real mid-battle rank-up tooltip distinguishes deployed lower effects from pending highest effects");
D.UI.tooltipView=actualTooltipView;
local entry=tooltips.DossierEntry(null);
check(entry.len()==2 && entry[0].text=="Dossier" && entry[1].text.find("Alt+D")!=null,"compact native entry has a static native-tooltip title and shortcut");
local tooltip=tooltips.Milestone({entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,milestoneId="killer"}),passive=false,active=false;
foreach(row in tooltip) {
    if(row.id==3)passive=row.text=="[b]Always[/b]  +2&#160;[img]gfx/ui/icons/melee_skill.png[/img] Melee Skill and +1&#160;[img]gfx/ui/icons/ranged_skill.png[/img] Ranged Skill.";
    if(row.id==4)active=row.text=="[b]When active[/b]  +4&#160;[img]gfx/ui/icons/melee_skill.png[/img] Melee Skill and +4&#160;[img]gfx/ui/icons/ranged_skill.png[/img] Ranged Skill.";
}
check(passive && active,"native medal hover includes accurate passive and selected-benefit reference");
local bonusRows=tooltips.Bonuses({entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,statLabel="Melee Skill"}),totalShown=false;
foreach(row in bonusRows)if("text" in row && row.text.find("Total passive:")!=null)totalShown=true;
check(!totalShown && bonusRows.len()==0,"retired aggregate tooltip publishes no bonus metadata");
check(tooltips.Bonuses({entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,statLabel="Unknown"}).len()==0
    && tooltips.Bonuses({entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch,statLabel="Melee Skill",milestoneId="killer"}).len()==0,
    "malformed and ambiguous bonus queries fail closed");
check(tooltips.Bonuses({entityId=a.id,dossierUID=uid,epoch=D.CampaignEpoch+1,statLabel="Melee Skill"}).len()==0,
    "bonus breakdown cannot cross the campaign epoch");
D.FormerBrothers <- {view=function(id,epoch){return id==uid?frozenView:null;}};
tooltip=tooltips.Milestone({formerUID=uid,formerEpoch=D.CampaignEpoch,milestoneId="killer"});
local inactive=false;foreach(row in tooltip)if(row.id==5)inactive=row.text.find("inactive")!=null;
check(inactive,"archived medal hover explicitly marks gameplay benefits inactive");
local converter=::UIDataHelper.convertEntityToUIData,oldEpoch=D.CampaignEpoch;
::UIDataHelper.convertEntityToUIData=function(bro,active){D.CampaignEpoch++;return {id=bro.getID(),character={name=bro.getNameOnly(),title=bro.getTitle()}};};
local late=D.Personalization.nativeReply(screen,a,{Success=true,Dossier=D.Personalization.project(a)});
check(!late.Success && !("Brother" in late),"conversion cannot publish a native reply across campaign replacement");
D.CampaignEpoch=oldEpoch;::UIDataHelper.convertEntityToUIData=converter;
D.Records.ensure(a.m.DCDData);
foreach(kind in ["data","notes","distinction","js-handle","datasource-handle"]) {
    local originalData=a.m.DCDData,originalNotes=D.Store.copy(originalData.PersonalRecords),
        originalDistinction=D.Store.copy(originalData.Distinctions),originalJS=screen.m.JSHandle,originalSource=screen.m.JSDataSourceHandle;
    local reply={Success=true,Dossier=D.Personalization.project(a)};
    ::UIDataHelper.convertEntityToUIData=function(bro,active) {
        if(kind=="data")bro.m.DCDData=D.Store.copy(bro.m.DCDData);
        else if(kind=="notes")bro.m.DCDData.PersonalRecords.NotesRevision++;
        else if(kind=="distinction")bro.m.DCDData.Distinctions.Revision++;
        else if(kind=="js-handle")screen.m.JSHandle={};
        else screen.m.JSDataSourceHandle={};
        return converter(bro,active);
    };
    local stale=D.Personalization.nativeReply(screen,a,reply);
    check(!stale.Success && !("Brother" in stale) && !("Dossier" in stale),"same-epoch "+kind+" change refuses stale publication");
    a.m.DCDData=originalData;originalData.PersonalRecords=originalNotes;originalData.Distinctions=originalDistinction;
    screen.m.JSHandle=originalJS;screen.m.JSDataSourceHandle=originalSource;
}
::UIDataHelper.convertEntityToUIData=converter;
local plainRosterGetter=::World.getPlayerRoster;
::World.getPlayerRoster=function(){return {__getTable=roster,__setTable=roster,getAll=function(){return roster.Brothers;}};};
local nativeRefresh=D.Personalization.nativeReply(screen,a,{Success=true,Dossier=D.Personalization.project(a)});
check(nativeRefresh.Success && "Brother" in nativeRefresh && nativeRefresh.Brother.stats.nativeMarker==17,
    "native facades publish authoritative stats through the normal character refresh");
local currentActive=data.Distinctions.ActiveID,nextActive=currentActive==null ? "first_blood" : null;
local nativeAction=R.action(screen,request(nextActive,data.Distinctions.Revision));
check(nativeAction.Success && "Brother" in nativeAction && data.Distinctions.ActiveID==nextActive,
    "selection through a fresh native facade commits and returns a complete actor refresh");
::World.getPlayerRoster=plainRosterGetter;
local nativeGuard=D.Personalization.captureReply(screen,a),savedNativeGetter=::World.getPlayerRoster;
check(::World.getPlayerRoster()!=::World.getPlayerRoster(),"distinction fixture returns fresh native instances");
::World.getPlayerRoster=function(){return NativeRoster(roster,bindingRead,bindingWrite);};
check(!D.Personalization.replyCurrent(nativeGuard),"changed native getter cannot publish stale distinction stats despite identical members");
::World.getPlayerRoster=savedNativeGetter;
check(D.Personalization.replyCurrent(nativeGuard),"fresh native instances accept authoritative distinction stats without reopening");

// Execute the real batch begin/reply around the real production reward path.
// Story adds its Mythic after Deeds setup; an ordinary world settlement follows
// before the first UI reply, just as it did in the captured home failure.
delete D.FormerBrothers; // End the earlier archived-tooltip-only stand-in.
local fixture=brother(300),secondFixture=brother(301),thirdFixture=brother(302);
roster.Brothers=[fixture,secondFixture,thirdFixture];
foreach(i,b in roster.Brothers){b.getFlags().set("DCD.Test.DeedsRole",i+1);b.getFlags().set("DCD.UID",100000+i);}
fixture.m.PerkPoints <- fixture.getPerkPoints();
local nativePerkSetter=fixture.setPerkPoints;
fixture.setPerkPoints=function(value){nativePerkSetter.call(this,value);this.m.PerkPoints=value;};
::World.Assets <- {isIronman=function(){return false;},getMoney=function(){return 900;}};
setting.Value=true;tactical=false;R.CombatLocked=false;D.Loading=false;
screen.visible=true;::World.State.m.CharacterScreen=screen;
::Time <- {getRealTime=function(){return 10000;},getRealTimeF=function(){return 10.0;}};
::Math.rand <- function(a,b){return 1;};::Hooks <- {registerJS=function(path){},registerCSS=function(path){}};
dofile(root+"/mod/dynamic_character_dossier/core/epithets.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/epithets.nut");
local batchPage={addBooleanSetting=function(id,value,title,text){return {setPersistence=function(v){},addBeforeChangeCallback=function(cb){}};},
    addButtonSetting=function(id,value,title,text){return this.addBooleanSetting(id,value,title,text);}};
D.Mod.ModSettings.getPage <- function(id){return batchPage;};
D.NativeBatchConfig <- {Session="baseline-contract",Token="token",Identity="identity"};
D.TestStatus <- function(message){};
D.TestDeeds <- {brothers=function(){return roster.Brothers;}};
D.TestStory <- {prepare=function(){
    D.Milestones.award(D.Characters.get(fixture),"leviathans_bane",day,"test");
    ::World.Flags.set("DCD.Test.StoryPrepared",true);
}};
local batchPath=vargv.len()>1 ? vargv[1] : root+"/mod/dynamic_character_dossier/integration/native_batch.nut";
dofile(batchPath);
local batch=D.NativeBatch;batch.Epoch=D.CampaignEpoch;batch.Flags=::World.Flags;
local testState={m={CharacterScreen=screen},showCharacterScreen=function(){}};
batch.begin(testState);
local baselinePoints=batch.Before.Perks;
R.reconcileRoster();
batch.Pending="overview";batch.Nonce=1;
batch.reply(screen,{Session="baseline-contract",Token="token",Epoch=D.CampaignEpoch,UID=batch.UID,Nonce=1,
    Command="overview",Success=true,Detail="native overview inspected"});
check(batch.Running && batch.Step==1 && baselinePoints==1 && fixture.getPerkPoints()==1,
    "Story Mythic settles before the real native batch baseline and first UI reply");
check(D.Characters.get(fixture).Distinctions.PerkAwarded && D.Characters.get(fixture).Distinctions.PerkMilestoneID=="leviathans_bane",
    "batch preparation uses the production durable one-time reward ledger");
R.reconcileRoster();R.reconcile(fixture);
check(fixture.getPerkPoints()==1 && batch.Before.Perks==1,"later world ticks cannot duplicate the settled fixture perk");
check(secondFixture.getPerkPoints()==0 && thirdFixture.getPerkPoints()==0 && ::World.Assets.getMoney()==900,
    "settling the Story fixture does not grant other brothers or spend company crowns");
print("PASS "+checks+" distinction integration checks\n");
