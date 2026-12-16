// Run the actual native initializer/onHired and our world-update/actor wrappers.
// Only actor creation, random selection and engine services are boundary facades.
local root=vargv[0],checks=0,hooks={},created=0,paths=[],warnings=[];
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
::inherit <- function(path,definition){return definition;};
::Const <- {SkillType={PermanentInjury=2},XP={MaxLevelWithPerkpoints=11},FatalityType={None=0},MoraleCheckType={Default=0}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/entity/tactical/player.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/weak_table_ref.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,CampaignEpoch=0,MH={hook=function(path,fn){
    local q={onUpdate=null,onHired=null,onSerialize=null,onDeserialize=null,initMap=null,gatherBrothers=null,setScreen=null,onActorKilled=null,add=null};hooks[path] <- q;fn(q);
}}};
::MSU <- {Serialization={IsLoading=false}};
::Math <- {rand=function(a,b){return a;},max=function(a,b){return a>b?a:b;}};
::Time <- {getVirtualTimeF=function(){return 1000.0;}};
::logInfo <- function(s){};::logWarning <- function(s){warnings.push(s);};
function flags(){return {values={},has=function(k){return k in this.values;},get=function(k){return k in this.values?this.values[k]:false;},getAsInt=function(k){return k in this.values?this.values[k]:0;},set=function(k,v){this.values[k] <- v;},increment=function(k,v){this.set(k,this.getAsInt(k)+v);}};}
local roster={brothers=[],getAll=function(){return clone this.brothers;},getSize=function(){return this.brothers.len();},add=function(bro){this.brothers.push(bro);}};
::Tactical <- {State=null};
::World <- {Flags=flags(),State={},Events={m={ActiveEvent=null}},Assets={getBrothersMax=function(){return 12;},getOrigin=function(){return null;}},
    getTime=function(){return {Days=1};},getPlayerRoster=function(){return roster;}};
foreach(file in ["core/store","core/milestones","core/distinctions","core/camp_mentor","core/observations","integration/characters","integration/persistence"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,hired=hooks["scripts/entity/tactical/player"].onHired(::player.onHired);
::new <- function(path){
    paths.push(path);
    if(path=="scripts/skills/backgrounds/farmhand_background")return {
        m={Names=["Native farmer"]},getEthnicity=function(){return 0;},buildAttributes=function(){},buildDescription=function(extended=false){},
        addEquipment=function(){},setAppearance=function(){},getID=function(){return "background.farmhand";},getName=function(){return "Farmhand";}
    };
    if(path=="scripts/items/weapons/dagger")return {getID=function(){return "weapon.dagger";},getSlot=function(){return 1;}};
    if(path=="scripts/skills/injury_permanent/missing_eye_injury")return {getID=function(){return "injury.missing_eye";},getNameOnly=function(){return "Missing Eye";}};
    throw "Invalid native fixture resource: "+path;
};
function brother(){
    local f=flags(),id=++created;
    local b={m={Name="",Title="",Background=null,Ethnicity=0,Hitpoints=0,CurrentProperties={Hitpoints=60},HireTime=0.0},id=id,
        stats={Battles=0,Kills=0,MostPowerfulVanquishedXP=0},talents=false,levels=0,items=[],
        isSomethingToSee=function(){return false;},setStartValuesEx=::player.setStartValuesEx,setName=::player.setName,setTitle=::player.setTitle,
        getID=function(){return this.id;},getFlags=function(){return f;},getBackground=function(){return this.m.Background;},getSkills=function(){return this.m.Skills;},
        getNameOnly=function(){return this.m.Name;},getName=function(){return this.m.Name+" "+this.m.Title;},getTitle=::player.getTitle,
        getLifetimeStats=function(){return this.stats;},getDaysWithCompany=function(){return 0;},improveMood=function(value,reason){},
        fillTalentValues=function(){this.talents=true;},fillAttributeLevelUpValues=function(count){this.levels=count;},onHired=hired,
        getItems=function(){local owner=this;return {equip=function(item){owner.items.push(item);},unequip=function(item){local index=owner.items.find(item);if(index!=null)owner.items.remove(index);},getItemAtSlot=function(slot){foreach(item in owner.items)if(item.getSlot()==slot)return item;return null;}};}
    };
    b.m.Skills <- {skills=[],add=function(skill){this.skills.push(skill);},update=function(){},getAllSkillsOfType=function(type){return [];},hasSkill=function(id){return false;}};
    return b.setdelegate(getroottable());
}
local temporary={brothers=[],create=function(path){if(path!="scripts/entity/tactical/player")throw "Unexpected fixture actor";local b=brother();this.brothers.push(b);return b;},clear=function(){this.brothers.clear();}};
::World.getTemporaryRoster <- function(){return temporary;};
function resetCompany(){
    roster.brothers.clear();::World.Flags=flags();temporary.clear();
    for(local i=0;i<3;i++){local b=brother();b.setStartValuesEx(["farmhand_background"]);roster.add(b);b.onHired();}
}
resetCompany();
foreach(bro in roster.brothers) {
    local record=D.Characters.get(bro);
    check(D.Characters.day()==1 && record.JoinedDay==1 && record.TrackingDay==1,"native Day 1 recruitment has Day 1 joined/tracking dates");
}
local original=clone roster.brothers,invalid=brother(),rejected=false;
try{invalid.setStartValuesEx(["scripts/skills/backgrounds/farmhand_background"]);}catch(e){rejected=true;}
check(rejected && invalid.m.Background==null,"native initializer rejects the old doubled-prefix argument before adding a background");
dofile(root+"/mod/dynamic_character_dossier/integration/test_world_ready.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/test_deeds.nut");
local deedsUpdate=hooks["scripts/states/world_state"].onUpdate(function(){return 17;});
local t=D.TestDeeds,baseline=created;
check(deedsUpdate.call({})==17 && created==baseline,"default-off Deeds preparation creates no actors");
t.Prepare=true;D.Loading=true;deedsUpdate.call({});D.Loading=false;
check(t.Prepare && created==baseline,"loading defers the pending preparation");
local modal={backsteps=true,visible=true,animating=false,locked=false,loading=false};
::World.State.m <- {MenuStack={hasBacksteps=function(){return modal.backsteps;}},WorldMenuScreen={isVisible=function(){return modal.visible;},isAnimating=function(){return modal.animating;}}};
::World.State.isInputLocked <- function(){return modal.locked;};
::World.State.isInLoadingScreen <- function(){return modal.loading;};
local nativeWorldState=::World.State;
::World.State=::WeakTableRef(nativeWorldState);
check(!("m" in ::World.State) && !("isInputLocked" in ::World.State) && !D.TestWorldReady(::World.State),"native weak-reference state still blocks an open modal menu");
check(!D.TestWorldReady(::WeakTableRef(null)),"expired native world state cannot run test actions");
deedsUpdate.call({});check(t.Prepare && created==baseline,"open native menu stack preserves the pending request");
modal.backsteps=false;deedsUpdate.call({});check(t.Prepare && created==baseline,"visible pause menu blocks test actions after stack pop");
modal.visible=false;modal.animating=true;deedsUpdate.call({});check(t.Prepare && created==baseline,"menu closing animation still defers preparation");
modal.animating=false;modal.locked=true;deedsUpdate.call({});check(t.Prepare && created==baseline,"native input lock defers preparation");
modal.locked=false;modal.loading=true;deedsUpdate.call({});check(t.Prepare && created==baseline,"native world loading screen defers preparation");modal.loading=false;
check(deedsUpdate.call({})==17 && !t.Prepare,"native world-update wrapper consumes the preparation and preserves its result");
check(roster.getSize()==6 && created==baseline+3 && temporary.brothers.len()==0,"three initialized actors transfer to the company and temporary roster is cleared");
check(::World.Flags.get("DCD.Test.DeedsPrepared"),"campaign guard is written after successful preparation");
local recruits=t.brothers(),names=["Rudolf","Bruno","Dietrich"],uids={};
foreach(index,b in recruits){
    local data=D.Characters.get(b);
    check(b.getNameOnly()==names[index] && b.getFlags().getAsInt("DCD.Test.DeedsRole")==index+1,"prepared recruit name/role "+index);
    check(b.m.Background.getID()=="background.farmhand" && b.m.Hitpoints==60 && b.talents && b.levels==10,"native background/stat/talent initialization "+index);
    check(b.m.HireTime==1000.0 && D.Store.count(data,"recruited")==1 && !data.Imported,"native onHired and actual persistence wrapper record recruitment "+index);
    check(b.items.len()==1 && b.items[0].getID()=="weapon.dagger","prepared recruit equipment "+index);
    check(!(data.UID in uids),"prepared recruit UID is unique "+index);uids[data.UID] <- true;
}
check(recruits.len()==3 && D.Milestones.list(D.Characters.get(recruits[0])).len()==36 && D.Characters.get(recruits[0]).History.len()==D.Store.HistoryLimit,"experienced fixture has all primary medals and bounded history");
check(D.Milestones.displayList(D.Milestones.list(D.Characters.get(recruits[0]))).len()==19,"highest-only medal band retains all earned ranks alongside three story medals");
check(recruits[0].stats.Battles==120 && recruits[0].stats.Kills==240 && recruits[0].getFlags().getAsInt("ArenaFightsWon")==50,"experienced native counters");
check(recruits[1].stats.Battles==99 && recruits[1].stats.Kills==199 && recruits[1].getFlags().getAsInt("ArenaFightsWon")==24,"threshold fixture starts below intended thresholds");
check(recruits[2].stats.Battles==0 && recruits[2].stats.Kills==0 && D.Characters.get(recruits[2]).Milestones.len()==0,"reserve has no fabricated career or medals");
foreach(index,b in original)check(roster.brothers[index]==b && b.stats.Battles==0 && b.stats.Kills==0,"original company brother remains unchanged "+index);
baseline=created;t.Prepare=true;deedsUpdate.call({});
check(created==baseline && roster.getSize()==6,"repeated preparation cannot duplicate recruits");

// Execute native setScreen/start and the observer, without the unused contract
// narrative formatter that depends on the active contract's UI environment.
dofile("C:/path/to/reference/dossier/vanilla/scripts/contracts/contract.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/contracts/contracts/arena_contract.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/observers.nut");
local screenWrapper=hooks["scripts/contracts/contract"].setScreen(::contract.setScreen),factory=::new,probe=null,nativeBuildText=::contract.buildText;
::Const.ItemSlot <- {Accessory=0};
::Const.Strings <- {CharacterNames=["Name"],KnightNames=["Knight"],Amount=["none"],AmountC=["None"]};
local statsFlags=flags();statsFlags.set("ArenaRegularFightsWon",7);
::World.Statistics <- {getFlags=function(){return statsFlags;}};
::World.Assets.getName <- function(){return "Disposable company";};
local cities=[{getName=function(){return "First town";},getNameOnly=function(){return "First town";},getOwner=function(){return 1;},getProduceAsString=function(){return "grain";}},
    {getName=function(){return "Other town";},getNameOnly=function(){return "Other town";}}];
::World.EntityManager <- {getSettlements=function(){return cities;}};
::World.FactionManager <- {getFaction=function(id){return id==1 ? {getName=function(){return "Town faction";}} : null;}};
::Math.rand=function(a,b){return b;}; // Select the other town in native buildText.
::new=function(path){
    if(path=="scripts/items/accessory/special/arena_collar_item")return {getID=function(){return "accessory.arena_collar";},getSlot=function(){return 0;}};
    if(path!="scripts/contracts/contracts/arena_contract")return factory(path);
    local c={m=D.Store.copy(::contract.m),getType=function(){return "contract.arena";},setHome=::contract.setHome,setOrigin=::contract.setOrigin,setFaction=::contract.setFaction,
        onHomeSet=::contract.onHomeSet,onOriginSet=::contract.onOriginSet,setScreen=screenWrapper,buildText=::contract.buildText,
        onPrepareVariables=::arena_contract.onPrepareVariables,buildTextFromTemplate=function(text,vars){throw "Unused narrative formatting must not run in an isolated arena check";},
        setup=function(){this.m.Flags.set("Number",0);::arena_contract.createScreens.call(this);foreach(screen in this.m.Screens)screen.setdelegate(getroottable());}}
        .setdelegate(getroottable());
    c.m.Flags=flags();c.m.TempFlags=flags();c.m.Payment={MaxCount=0,getOnCompletion=function(){return 0;},getInAdvance=function(){return 0;},getPerCount=function(){return 0;}};
    probe=c;return c;
};
local existingAccessory={getID=function(){return "accessory.test";},getSlot=function(){return 0;}};
recruits[1].items.push(existingAccessory);t.Arena=true;deedsUpdate.call({});
check(!t.Arena && recruits[1].getFlags().getAsInt("ArenaFightsWon")==25,"actual arena control completes native Success without unused narrative formatting");
check(::contract.buildText==nativeBuildText && probe.buildText("fixture")=="fixture","fixture formatter override is local to its disposable contract");
check(probe.m.Faction==1 && probe.m.Home.getName()=="First town" && probe.m.Origin.getName()=="First town","arena control supplies native contract context");
check(probe.m.ActiveScreen.ID=="Success" && probe.m.ActiveScreen.Options.len()==1,"native arena screen is initialized without activating a company contract");
check(D.Characters.get(recruits[1]).Counters.arena_victories==25 && D.Milestones.has(D.Characters.get(recruits[1]),"arena_champion"),"actual observer recognizes the native 24 to 25 arena crossing");
check(recruits[0].getFlags().getAsInt("ArenaFightsWon")==50 && recruits[2].getFlags().getAsInt("ArenaFightsWon")==0,"arena native collar attribution excludes other fixtures");
check(statsFlags.getAsInt("ArenaRegularFightsWon")==7 && recruits[1].getItems().getItemAtSlot(0)==existingAccessory,"arena fixture restores campaign rewards and previous equipment");
local arenaHistory=D.Characters.get(recruits[1]).History.len();t.Arena=true;deedsUpdate.call({});
check(recruits[1].getFlags().getAsInt("ArenaFightsWon")==25 && D.Characters.get(recruits[1]).History.len()==arenaHistory,"repeated arena control cannot duplicate native credit or milestone prose");
t.Battle=true;modal.backsteps=true;deedsUpdate.call({});
check(t.Battle && !t.Armed,"combat request remains queued while the native menu is open");t.Battle=false;modal.backsteps=false;
::Math.rand=function(a,b){return a;};

// The previous memorial fixture used the same incorrect native argument.
resetCompany();baseline=created;
dofile(root+"/mod/dynamic_character_dossier/integration/test_memorial.nut");
local memorialUpdate=hooks["scripts/states/world_state"].onUpdate(function(){return 19;});
D.TestMemorial.Prepare=true;
modal.visible=true;memorialUpdate.call({});check(D.TestMemorial.Prepare && roster.getSize()==3,"Memorial control also waits for the pause menu to close");modal.visible=false;
check(memorialUpdate.call({})==19 && roster.getSize()==5 && created==baseline+2,"Memorial control also recruits through the native initializer");
local memorial=D.TestMemorial.brothers();
check(memorial.len()==2 && memorial[0].getNameOnly()=="Hermann" && memorial[1].getNameOnly()=="Hermann" && D.Characters.uid(memorial[0])!=D.Characters.uid(memorial[1]),"duplicate-name Memorial fixtures have independent dossiers");
check(memorial[0].stats.Battles==45 && memorial[0].stats.Kills==63 && memorial[1].stats.Battles==24 && memorial[1].stats.Kills==0,"Memorial native counters preserved");
check(D.Characters.get(memorial[0]).History.len()==D.Store.HistoryLimit && D.Milestones.list(D.Characters.get(memorial[0])).len()==36,"Memorial fixture prepares its full bounded dossier");
check(::World.Flags.get("DCD.Test.MemorialPrepared") && temporary.brothers.len()==0,"Memorial preparation finishes with a durable guard and empty temporary roster");
baseline=created;D.TestMemorial.Prepare=true;memorialUpdate.call({});
check(created==baseline && roster.getSize()==5,"Memorial preparation is idempotent");
resetCompany();roster.brothers.resize(10,roster.brothers[0]);baseline=created;
D.TestDeeds.Prepare=true;deedsUpdate.call({});D.TestMemorial.Prepare=true;memorialUpdate.call({});
check(created==baseline && warnings.len()==2 && !::World.Flags.get("DCD.Test.DeedsPrepared") && !::World.Flags.get("DCD.Test.MemorialPrepared"),"full company is rejected without partial recruitment or a success guard");
// Story fixtures use the public API and the same proven modal/recruitment path.
resetCompany();baseline=created;local beforeStory=clone roster.brothers;
dofile(root+"/mod/dynamic_character_dossier/api.nut");
dofile(root+"/mod/dynamic_character_dossier/integration/test_story.nut");
local storyUpdate=hooks["scripts/states/world_state"].onUpdate(function(){return 23;});
D.TestStory.Prepare=true;modal.visible=true;storyUpdate.call({});
check(D.TestStory.Prepare && created==baseline,"Story action stays pending while the native menu is visible");modal.visible=false;
check(storyUpdate.call({})==23 && roster.getSize()==6 && !D.TestStory.Prepare,"Story control creates only the three native initialized fixture brothers");
local storyBros=D.TestDeeds.brothers(),storyData=D.Characters.get(storyBros[0]),anchorCount=0;
foreach(row in storyData.History)if(row.Importance==D.Store.Importance.anchor)anchorCount++;
check(storyData.History.len()==D.Store.HistoryLimit && anchorCount==6 && storyData.History[0].Type=="recruited","full-capacity Story fixture retains six early anchors");
check(storyData.AuthoredKeys.len()==2 && D.Store.count(storyData,"narrative_event")==2 && D.Store.has(storyData,"dcd_story_oath","kept"),"fixture exercises keyed authored writes without duplicate facts or rows");
check(storyData.Milestones.leviathans_bane==1 && storyData.MilestoneDetails.leviathans_bane.day==1,"fixture signature has one explicitly known synthetic deed date");
foreach(index,b in beforeStory)check(roster.brothers[index]==b && b.stats.Battles==0 && b.stats.Kills==0,"Story preparation preserves original brother "+index);
local preserved=D.Store.copy(storyData);
storyBros[0].m.DCDData=D.Store.restore(D.Store.copy(storyData),storyData.UID);
D.TestStory.Prepare=true;storyUpdate.call({});storyData=D.Characters.get(storyBros[0]);
check(storyData.History.len()==D.Store.HistoryLimit && storyData.AuthoredKeys.len()==2 && D.Store.count(storyData,"narrative_event")==2 && !D.Store.has(storyData,"dcd_story_oath","changed"),"repeat Story request after restore validates first-write-wins without resetting the dossier");
check(created==baseline+3 && storyData.History[0].Day==preserved.History[0].Day,"replay keeps actors and chronology unchanged");
::Const.FactionType <- {Bandits=1};::Const.World <- {TerrainTacticalTemplate=["fixture-terrain"],Spawn={Troops={BanditThug={Type=1}}}};
::Const.Tactical <- {CombatInfo={getClone=function(){return {Entities=[],CombatID="",Tile=null,TerrainTemplate="",IsUsingSetPlayers=false,Players=[],IsWithoutAmbience=false,IsLootingProhibited=false,IsFogOfWarVisible=true};}}};
::World.FactionManager.getFactionOfType <- function(type){return {getID=function(){return 1;}};};
local combatProbe=null;
nativeWorldState.getPlayer <- function(){return {getTile=function(){return {TacticalType=0};}};};
nativeWorldState.startScriptedCombat <- function(p,a,b,c){combatProbe=p;};
D.TestStory.Battle=true;modal.backsteps=true;storyUpdate.call({});
check(D.TestStory.Battle && combatProbe==null,"Story battle cannot open behind the pause menu");modal.backsteps=false;
storyUpdate.call({});
check(!D.TestStory.Battle && combatProbe.CombatID=="DCDStoryEpisode" && combatProbe.DCDStoryBattle && combatProbe.Entities.len()==8,"native Story queue marks an ordinary synthetic encounter rather than awarding a mythical deed");
check(combatProbe.Players.len()==2 && combatProbe.Players[0]==storyBros[0] && combatProbe.Players[1]==storyBros[1],"only two supplied Story brothers participate; reserve and originals are excluded");
resetCompany();D.TestDeeds.Armed=false;D.TestDeeds.prepare();storyBros=D.TestDeeds.brothers();
local currentShape=D.Store.copy(D.Characters.get(storyBros[0]));
dofile(root+"/mod/dynamic_character_dossier/integration/fixture_archive.nut");
// Force a later failure after successful writes: every byte of the previous
// dossier must survive, and a retry must remain possible without new actors.
::World.Flags.set("DCD.Test.StoryPrepared",false);
storyBros[0].m.DCDData=D.Store.restore(D.Store.copy(currentShape),currentShape.UID);
local originalStory=storyBros[0].m.DCDData,originalCopy=D.Store.copy(originalStory),nativeRecord=::Dossier.record,recordCalls=0,failed=false;
::Dossier.record=function(bro,type,data,options=null){
    local result=nativeRecord.call(::Dossier,bro,type,data,options);
    recordCalls++;if(recordCalls==2)throw "Injected fixture failure after a write";return result;
};
try{D.TestStory.prepare();}catch(e){failed=true;}
::Dossier.record=nativeRecord;
check(failed && recordCalls==2 && storyBros[0].m.DCDData==originalStory && D.FixtureArchive.equal(originalCopy,originalStory),"failed preparation rolls back partial history/facts/medal changes to the original data object");
check(!::World.Flags.get("DCD.Test.StoryPrepared") && originalStory.AuthoredKeys.len()==0,"failed preparation neither sets success nor changes the current save's authored ledger");
local actorCount=created;
check(D.TestStory.prepare() && created==actorCount,"retry after failure succeeds without duplicate recruits");
storyData=storyBros[0].m.DCDData;
check(storyData.History.len()==D.Store.HistoryLimit && storyData.History[0].Type=="recruited" && storyData.AuthoredKeys.len()==2,"retry publishes only the complete checked fixture");
// An inconsistent saved test guard must also fail without writing a new choice.
local inconsistent=D.Store.copy(storyData);delete inconsistent.AuthoredKeys;
storyBros[0].m.DCDData=inconsistent;originalCopy=D.Store.copy(inconsistent);failed=false;
try{D.TestStory.prepare();}catch(e){failed=true;}
check(failed && storyBros[0].m.DCDData==inconsistent && D.FixtureArchive.equal(inconsistent,originalCopy),"failed replay cannot overwrite history or create a changed narrative fact");
storyBros[0].m.DCDData=storyData;
check(D.TestStory.prepare() && D.Store.count(storyBros[0].m.DCDData,"narrative_event")==2,"valid replay remains idempotent after rollback protection");
print("PASS "+checks+" native recruitment checks\n");
