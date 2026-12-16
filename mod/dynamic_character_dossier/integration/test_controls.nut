// Explicit opt-in development tools; defaults off in both package modes.
local D=::DynamicCharacterDossier;
::include("dynamic_character_dossier/integration/test_world_ready");
::include("dynamic_character_dossier/integration/fixture_memories");
::include("dynamic_character_dossier/integration/fixture_preview");
::include("dynamic_character_dossier/integration/test_combat");
::include("dynamic_character_dossier/integration/fixture_archive");
::include("dynamic_character_dossier/integration/test_memorial");
::include("dynamic_character_dossier/integration/test_deeds");
::include("dynamic_character_dossier/integration/test_story");
D.MH.hook("scripts/states/world_state",function(q) {
    q.combat_dialog_module_onCancelPressed = @(__original) function() {
        local D=::DynamicCharacterDossier,p=this.m.CombatProperties;
        local owned=p!=null && (("DCDDeedsTestBattle" in p && p.DCDDeedsTestBattle) ||
            ("DCDMemorialTestBattle" in p && p.DCDMemorialTestBattle));
        local result=__original();
        if(owned) {D.TestDeeds.Armed=false;D.TestMemorial.Armed=false;D.TestStatus("Cancelled: the test encounter was declined. You may request it again.");}
        return result;
    };
});
D.TestFixtures <- {Seed=false,Living=false,Medals=false,Preview=false};
local page=D.Mod.ModSettings.addPage("Testing");
local status=page.addStringSetting("TestStatus","No test action requested.","Last test action",
    "Requests wait for all menus to close. Battle actions require their matching prepared fixture. This diagnostic is never saved in a campaign.");
status.setPersistence(false);status.lock("Read-only diagnostic");
D.TestStatusSetting <- status;
foreach(option in [
    {id="StoryPrepare",field="Prepare",title="Prepare Story Anchor checks",text="Disposable company only. Reuses or creates the three Deeds brothers. Rudolf receives a labelled mixed 256-row chronicle with old anchors, authored key checks and a Kraken signature. Original company brothers remain unchanged."},
    {id="StoryBattle",field="Battle",title="Run composed battle check",text="Prepared disposable Story save only. Return to the map and Engage: eight enemies resolve automatically; Bruno kills a synthetic champion and gains Missing Eye. Check the single composed battle memory, then save/reload."},
    {id="StoryMemorial",field="Memorial",title="Archive Story Anchor brother",text="Prepared disposable Story save only: supplied automatic battle kills ONLY Rudolf. His obituary should preserve the old anchors, signature, medals and final death. Save/reload, then roll back."},
    {id="StoryStress",field="Stress",title="Prepare 256-row archive stress",text="Disposable save only: adds 100 labelled memorials with full current-capacity chronicles. Use a pre-stress save for comparison and rollback. Does not kill or alter active brothers; save and report approximate pause."}
]) {
    local field=option.field,name=option.title,setting=page.addButtonSetting(option.id,null,option.title,option.text);setting.setPersistence(false);
    setting.addBeforeChangeCallback(function(){::DynamicCharacterDossier.TestRequest("TestStory",field,name);});
}
foreach(option in [
    {id="DeedsPrepare",field="Prepare",title="Prepare Deeds checks",text="Disposable small company only: add Rudolf (all distinctions/long chronicle), Bruno (99 battles/199 kills/24 arena wins), and Dietrich (reserve). Original brothers are unchanged. Return to the map, inspect, then save before testing."},
    {id="DeedsArena",field="Arena",title="Run native arena credit check",text="Prepared disposable Deeds save only: run the game's actual arena victory screen for Bruno, using an arena collar. No travel/combat needed. Confirms 24 to 25 native wins and Arena Champion; other brothers get no arena credit."},
    {id="DeedsBattle",field="Battle",title="Run Deeds victory check",text="Prepared disposable save only: automatically resolved eight-enemy scripted encounter using the exact native SunkenLibrary CombatID. Only Rudolf and Bruno deploy. Tests native context/participation, 200 kills/100 battles, and an exceptional tally without campaign grinding. This is a synthetic encounter, not the real Lorekeeper fight."},
    {id="DeedsMemorial",field="Memorial",title="Archive Deeds fixture brother",text="Prepared disposable save only: kill ONLY Rudolf through the native death path. Open his obituary Dossier; verify the new medal ranks, mythic tooltip and bounded chronicle. Save/load and then roll back to your before-test save."}
]) {
    local setting=page.addButtonSetting(option.id,null,option.title,option.text),field=option.field,name=option.title;
    setting.setPersistence(false);
    setting.addBeforeChangeCallback(function(){::DynamicCharacterDossier.TestRequest("TestDeeds",field,name);});
}
local memorialPrepare=page.addButtonSetting("MemorialPrepare",null,"Prepare Memorial brothers",
    "Disposable small save only: recruit two Hermann fixture brothers with separate UIDs, final-battle threshold checks and a long chronicle. Keeps existing brothers unchanged. Return to the world map, inspect them, then save before death.");
memorialPrepare.setPersistence(false);
memorialPrepare.addBeforeChangeCallback(function(){::DynamicCharacterDossier.TestRequest("TestMemorial","Prepare","Prepare Memorial brothers");});
local memorialBattle=page.addButtonSetting("MemorialBattle",null,"Run Memorial death battle",
    "After preparing Memorial brothers and saving: return to the map and enter the supplied encounter. It resolves automatically, killing ONLY those two disposable recruits after one final credited kill. Then inspect the obituary. No campaign grinding or manual fighting required.");
memorialBattle.setPersistence(false);
memorialBattle.addBeforeChangeCallback(function(){::DynamicCharacterDossier.TestRequest("TestMemorial","Battle","Run Memorial death battle");});
local archive=page.addBooleanSetting("ArchiveStress",false,"Prepare archive stress",
    "Disposable save only: adds 100 clearly named synthetic obituary records with 128 detailed rows and the current medals. This retained baseline allows comparison with the 256-row stress check. Does not kill or edit living brothers; keep a pre-stress save for rollback.");
archive.setPersistence(false);
archive.addBeforeChangeCallback(function(value){::DynamicCharacterDossier.TestMemorial.Archive=value;});
foreach(option in [
    {id="FormerPagination",profile="pagination",title="Prepare 52 synthetic Former records",text="Disposable save only: add 52 clearly SYNTHETIC Former archive records for 50+2 pagination, frozen Details and empty/Unicode reasons. Does not dismiss, recruit, kill, alter gold or edit living brothers. Return to the world map; save/reload, then roll back to your pre-fixture save."},
    {id="FormerGrowth",profile="growth",title="Prepare 5000 synthetic Former records",text="Disposable save only: add 5000 short, unique, clearly SYNTHETIC Former records for archive growth/save/load checks. Preparation may pause. No native dismissal, roster, gold or Fallen mutations. Keep a pre-fixture save; return to the map, save/reload, report the pause and roll back."}
]) {
    local profile=option.profile,fixture=page.addBooleanSetting(option.id,false,option.title,option.text);
    fixture.setPersistence(false);
    fixture.addBeforeChangeCallback(function(value){::DynamicCharacterDossier.TestMemorial.requestFormer(profile,value);});
}
local combat=page.addBooleanSetting("EasyCombat",false,"Boost test company",
    "Disposable saves only: very high combat skills, damage and stamina; protection from normal attack damage. Applies on returning to the world map. Temporary derived stats only; switch off here to restore normal combat. Leave off for injury, knockdown or retreat checks.");
combat.setPersistence(false);
combat.addBeforeChangeCallback(function(value){::DynamicCharacterDossier.TestCombat.request(value);});
local refresh=page.addBooleanSetting("RefreshPreview",false,"Refresh history preview",
    "Existing disposable Living Histories fixture only: replace its repeated synthetic rows with 40 distinct examples. Preserves career totals, milestones and real history. Return to the world map, then reopen Dossier.");
refresh.setPersistence(false);
refresh.addBeforeChangeCallback(function(value){local D=::DynamicCharacterDossier;if(value)D.TestRequest("TestFixtures","Preview","Prepare Preview fixture");else D.TestFixtures.Preview=false;});
local setting=page.addBooleanSetting("SeedChecks",false,"Prepare disposable test-save checks",
    "Disposable save only: add 40 chronicle rows to the first brother and Missing Eye to the second. Once per campaign; return to the world map after enabling.");
setting.setPersistence(false);
setting.addBeforeChangeCallback(function(value){local D=::DynamicCharacterDossier;if(value)D.TestRequest("TestFixtures","Seed","Prepare Seed fixture");else D.TestFixtures.Seed=false;});
local medals=page.addBooleanSetting("MedalChecks",false,"Prepare medal checks",
    "Disposable copy with 3 brothers only: fifteen milestone medals on the first, 24 battles/49 kills on the second, third unchanged. Alters career totals/injuries; once per campaign. Return to the world map, then open Dossier.");
medals.setPersistence(false);
medals.addBeforeChangeCallback(function(value){local D=::DynamicCharacterDossier;if(value)D.TestRequest("TestFixtures","Medals","Prepare Medals fixture");else D.TestFixtures.Medals=false;});
local living=page.addBooleanSetting("LivingChecks",false,"Prepare Living Histories checks",
    "Disposable copy with 3 brothers only: synthetic veteran history/milestones on the first; 9 battles/9 kills on the second; third unchanged. Alters career totals/injuries. Once per campaign; return to the world map.");
living.setPersistence(false);
living.addBeforeChangeCallback(function(value){local D=::DynamicCharacterDossier;if(value)D.TestRequest("TestFixtures","Living","Prepare Living fixture");else D.TestFixtures.Living=false;});
::logInfo("[DCD] SETTINGS testing_controls=available defaults=off persistence=false");
D.MH.hook("scripts/states/world_state",function(q){
    q.onUpdate = @(__original) function() {
        local result=__original(), D=::DynamicCharacterDossier;
        if((!D.TestFixtures.Living && !D.TestFixtures.Preview && !D.TestFixtures.Medals) || D.Loading || ::MSU.Serialization.IsLoading) return result;
        if("State" in ::Tactical && ::Tactical.State!=null) return result;
        if(!D.TestWorldReady(this) || (!D.TestFixtures.Living && !D.TestFixtures.Preview && !D.TestFixtures.Medals)) return result;
        local bros=::World.getPlayerRoster().getAll();
        if(::World.Events.m.ActiveEvent!=null) return result;
        if(D.TestFixtures.Medals && bros.len()>=3) {
            D.TestFixtures.Medals=false;
            if(!::World.Flags.get("DCD.Test.MedalsPrepared")) {
                D.Characters.ensureRoster();
                local a=bros[0], b=bros[1], d=D.Characters.get(a), day=D.Characters.day();
                d.Fixture <- "Living Histories medals — disposable validation dossier";
                a.getLifetimeStats().Battles=100;a.getLifetimeStats().Kills=100;
                d.Counters.battles=100;d.Counters.kills=100;d.LastCompletedBattles=100;
                d.Counters.victories=92;d.Counters.retreats=8;d.Counters.observed_battles=100;
                d.Counters.company_retreats=3;d.Counters.undead_battles=10;d.Survivals=3;
                d.NotableKill={enemy="Orc Warlord",xp=1000,day=null,imported=true};
                foreach(path in ["scripts/skills/injury_permanent/missing_eye_injury","scripts/skills/injury_permanent/missing_finger_injury","scripts/skills/injury_permanent/missing_nose_injury"]) a.getSkills().add(::new(path));
                foreach(index,def in D.Milestones.Catalogue) {
                    local context=def.id=="champions_bane" ? {enemy="Sir Albrecht the Red"} : def.id=="orcslayer" ? {enemy="Orc Warlord"} : def.id=="beast_hunter" ? {enemy="Lindwurm"} : {};
                    D.Milestones.award(d,def.id,index%2==0 ? null : day,"fixture",context,false);
                }
                if(D.FixturePreview.replace(d,day)>=0) d.Counts["fixture_memory"] <- 40;
                local threshold=D.Characters.get(b);b.getLifetimeStats().Battles=24;b.getLifetimeStats().Kills=49;
                threshold.Counters.battles=24;threshold.Counters.kills=49;threshold.LastCompletedBattles=24;
                threshold.Fixture <- "Medals — earn Veteran and Killer's Mark next";
                D.Characters.get(b);
                ::World.Flags.set("DCD.Test.MedalsPrepared",true);
                ::logInfo("[DCD] MEDAL_FIXTURE uid="+d.UID+" medals="+D.Milestones.list(d).len()+" threshold_uid="+threshold.UID+" untouched="+bros[2].getName());
                D.Characters.logRoster("FIXTURE");
            }
        }
        if(D.TestFixtures.Preview) {
            D.TestFixtures.Preview=false;
            foreach(bro in bros) {
                local data=D.Characters.get(bro);
                if("Fixture" in data && typeof data.Fixture=="string" && data.Fixture.find("Living Histories")==0 && data.Fixture.find("disposable")!=null) {
                    local removed=D.FixturePreview.replace(data,D.Characters.day());
                    ::logInfo("[DCD] PREVIEW_REFRESH uid="+data.UID+" replaced="+removed+" skipped="+(removed<0)+" history="+data.History.len());
                }
            }
        }
        if(!D.TestFixtures.Living || bros.len()<3) return result;
        D.TestFixtures.Living=false;
        if(::World.Flags.get("DCD.Test.LivingPrepared")) return result;
        D.Characters.ensureRoster();
        local a=bros[0], b=bros[1], d=D.Characters.get(a), day=D.Characters.day();
        d.Fixture <- "Living Histories — disposable validation dossier";
        a.getLifetimeStats().Battles=100;a.getLifetimeStats().Kills=100;
        d.Counters.battles=100;d.Counters.kills=100;d.Counters.victories=92;d.Counters.retreats=8;d.Counters.observed_battles=100;d.LastCompletedBattles=100;
        d.NotableKill={enemy="Orc Warlord",xp=1000,day=null,imported=true};
        foreach(path in ["scripts/skills/injury_permanent/missing_eye_injury","scripts/skills/injury_permanent/missing_finger_injury"]) a.getSkills().add(::new(path));
        foreach(def in D.Milestones.Catalogue) D.Milestones.award(d,def.id,null,"fixture",null,false);
        if(D.FixturePreview.replace(d,day)>=0) d.Counts["fixture_memory"] <- 40;
        local threshold=D.Characters.get(b);b.getLifetimeStats().Battles=9;b.getLifetimeStats().Kills=9;
        threshold.Counters.battles=9;threshold.Counters.kills=9;threshold.LastCompletedBattles=9;
        threshold.Fixture <- "Living Histories — earn the tenth battle or kill next";
        D.Characters.get(b);
        ::World.Flags.set("DCD.Test.LivingPrepared",true);
        ::logInfo("[DCD] LIVING_FIXTURE veteran="+a.getName()+" uid="+d.UID+" milestones="+D.Milestones.list(d).len()+" threshold="+b.getName()+" uid="+threshold.UID+" untouched="+bros[2].getName());
        D.Characters.logRoster("FIXTURE");
        return result;
    };
});
D.MH.hook("scripts/states/world_state",function(q){
    q.onUpdate = @(__original) function() {
        local result=__original();
        local D=::DynamicCharacterDossier;
        if (!D.TestFixtures.Seed || D.Loading || ::MSU.Serialization.IsLoading) return result;
        if ("State" in ::Tactical && ::Tactical.State!=null) return result;
        if(!D.TestWorldReady(this) || !D.TestFixtures.Seed) return result;
        local brothers=::World.getPlayerRoster().getAll();
        if (brothers.len()<2 || ::World.Events.m.ActiveEvent!=null) return result;
        D.TestFixtures.Seed=false;
        if (::World.Flags.get("DCD.Test.FixturePrepared")) return result;
        local a=brothers[0], b=brothers[1];
        D.Characters.ensureRoster();
        ::Dossier.record(a,"narrative_event",{event="dcd_mvp_fixture",choice="prepared",text="Prepared a dossier validation chronicle."});
        for(local i=1;i<=40;i++) ::Dossier.record(a,"test_note",{text="Chronicle scroll check "+i+" of 40."});
        if (!b.getSkills().hasSkill("injury.missing_eye")) b.getSkills().add(::new("scripts/skills/injury_permanent/missing_eye_injury"));
        if (!::Dossier.has(a,"dcd_mvp_fixture","prepared") || ::Dossier.has(b,"dcd_mvp_fixture")) throw "Dossier fixture isolation failed";
        ::World.Flags.set("DCD.Test.FixturePrepared",true);
        ::logInfo("[DCD] FIXTURE prepared first="+a.getName()+" uid="+D.Characters.uid(a)+" second="+b.getName()+" uid="+D.Characters.uid(b)+" api_query=true independent=true");
        return result;
    };
});
