// Disposable native validation. Never runs without explicit MSU opt-in.
local D=::DynamicCharacterDossier;
D.TestDeeds <- {
    Prepare=false,Battle=false,Arena=false,Memorial=false,Armed=false,
    brothers=function() {
        local result=[];
        foreach(bro in ::World.getPlayerRoster().getAll()) if(bro.getFlags().getAsInt("DCD.Test.DeedsRole")>0) result.push(bro);
        result.sort(function(a,b){return a.getFlags().getAsInt("DCD.Test.DeedsRole")-b.getFlags().getAsInt("DCD.Test.DeedsRole");});
        return result;
    },
    prepare=function() {
        local D=::DynamicCharacterDossier,roster=::World.getPlayerRoster();
        if(::World.Flags.get("DCD.Test.DeedsPrepared")) {
            D.TestStatus(this.brothers().len()==3 ? "Ready: Deeds brothers are already prepared." : "Refused: the prepared Deeds brothers are no longer all living. Reload the before-death test save.");return;
        }
        if(roster.getSize()<1 || roster.getSize()>8 || roster.getSize()+3>::World.Assets.getBrothersMax()) {
            D.TestStatus("Refused: Deeds preparation needs one to eight brothers and three free roster slots.");
            ::logWarning("[DCD] DEEDS_FIXTURE requires a disposable small company with three free roster slots");return;
        }
        for(local role=1;role<=3;role++) {
            local temporary=::World.getTemporaryRoster(),bro=temporary.create("scripts/entity/tactical/player");
            // Native setStartValuesEx adds scripts/skills/backgrounds/ itself.
            bro.setStartValuesEx(["farmhand_background"]);
            bro.setName(role==1 ? "Rudolf" : role==2 ? "Bruno" : "Dietrich");
            bro.setTitle(role==1 ? "the Remembered" : role==2 ? "at the Threshold" : "the Reserve");
            bro.getBackground().buildDescription(true);roster.add(bro);temporary.clear();bro.onHired();
            bro.getFlags().set("DCD.Test.DeedsRole",role);bro.getItems().equip(::new("scripts/items/weapons/dagger"));
            local data=D.Characters.get(bro),stats=bro.getLifetimeStats(),day=D.Characters.day();
            data.Fixture <- "Deeds — disposable validation dossier";
            if(role<3) {
                stats.Battles=role==1 ? 120 : 99;stats.Kills=role==1 ? 240 : 199;
                data.Counters.battles=stats.Battles;data.Counters.kills=stats.Kills;data.LastCompletedBattles=stats.Battles;
                bro.getFlags().set("ArenaFightsWon",role==1 ? 50 : 24);
                data.LastArenaWins <- bro.getFlags().getAsInt("ArenaFightsWon");data.Counters.arena_victories <- data.LastArenaWins;
            }
            if(role==1) {
                foreach(def in D.Milestones.Catalogue) D.Milestones.award(data,def.id,null,"fixture",{enemy="Sir Albrecht the Red"},false);
                for(local i=1;i<=D.Store.HistoryLimit+12;i++) D.Store.record(data,"test_note",{text="Deeds validation memory "+i+".",category="events"},day);
                D.Store.record(data,"legendary_deed",{milestone="leviathans_bane",location="Stone Pillars",category="battles"},day);
            }
            D.Characters.get(bro);
            ::logInfo("[DCD] DEEDS_FIXTURE role="+role+" uid="+data.UID+" battles="+data.Counters.battles+" kills="+data.Counters.kills+" arena="+data.Counters.arena_victories);
        }
        ::World.Flags.set("DCD.Test.DeedsPrepared",true);
        D.TestStatus("Ready: three Deeds brothers prepared. Inspect them and save before requesting a battle.");
    },
    startBattle=function(memorial=false,story=false) {
        local D=::DynamicCharacterDossier,brothers=this.brothers();
        if(brothers.len()!=3) {D.TestStatus("Refused: prepare Deeds checks (or Story Anchor checks) first; three living fixture brothers are required.");return false;}
        if(story && !::World.Flags.get("DCD.Test.StoryPrepared")) {D.TestStatus("Refused: prepare Story Anchor checks before the composed battle.");return false;}
        local faction=::World.FactionManager.getFactionOfType(::Const.FactionType.Bandits);
        if(faction==null) {D.TestStatus("Refused: this campaign has no native bandit faction.");return false;}
        local p=::Const.Tactical.CombatInfo.getClone(),tile=::World.State.getPlayer().getTile();
        p.CombatID=memorial ? "DCDDeedsMemorial" : "SunkenLibrary";p.DCDDeedsTestBattle <- true;p.DCDDeedsMemorial <- memorial;
        p.DCDStoryBattle <- story;if(story) p.CombatID="DCDStoryEpisode";
        p.Tile=tile;p.TerrainTemplate=::Const.World.TerrainTacticalTemplate[tile.TacticalType];
        p.IsUsingSetPlayers=true;p.Players=[brothers[0],brothers[1]];
        p.IsWithoutAmbience=true;p.IsLootingProhibited=true;p.IsFogOfWarVisible=false;
        for(local i=0;i<(memorial ? 1 : 8);i++) {
            local troop=clone ::Const.World.Spawn.Troops.BanditThug;
            troop.Faction <- faction.getID();troop.Party <- null;troop.Variant <- 0;troop.Name <- "";p.Entities.push(troop);
        }
        this.Armed=true;
        if(::World.State.startScriptedCombat(p,true,true,false)==false) {this.Armed=false;D.TestStatus("Refused: the native encounter could not be queued.");return false;}
        D.TestStatus("Ready: "+p.CombatID+" encounter queued. Close remaining menus and choose Engage.");
        ::logInfo("[DCD] DEEDS_BATTLE queued=true synthetic_encounter="+p.CombatID+" automatic_resolution=true");
        return true;
    },
    resolve=function(state) {
        if(!this.Armed)return;
        local p=state.m.StrategicProperties;
        if(p==null || !("DCDDeedsTestBattle" in p) || !p.DCDDeedsTestBattle || state.isScenarioMode()) {this.Armed=false;return;}
        if(state.isInLoadingScreen() || ::Time.getRound()<1 || state.isBattleEnded()) return;
        local bros=this.brothers();if(bros.len()!=3 || !bros[1].isPlacedOnMap()) return;
        local attack=::DynamicCharacterDossier.TestMemorial.attack(bros[1]),enemies=::Tactical.Entities.getAllHostilesAsArray();
        if(enemies.len()!=(p.DCDDeedsMemorial ? 1 : 8) || !bros[0].isPlacedOnMap()) return;
        local enemyAttack=p.DCDDeedsMemorial ? ::DynamicCharacterDossier.TestMemorial.attack(enemies[0]) : null;
        p.DCDDeedsTestBattle=false;this.Armed=false;
        if(p.DCDDeedsMemorial) {
            bros[0].kill(enemies[0],enemyAttack,::Const.FatalityType.Decapitated,true);
            enemies[0].kill(bros[1],attack,::Const.FatalityType.None,true);
            D.TestStatus("Completed: Deeds memorial battle resolved; inspect Rudolf in Fallen after combat.");
            ::logInfo("[DCD] DEEDS_MEMORIAL fixture_death=true native_tactical_path=true");return;
        }
        local story="DCDStoryBattle" in p && p.DCDStoryBattle;
        local championsBefore=story ? ::Dossier.count(bros[1],"champion_kill") : 0;
        if(story) {
            // Explicit synthetic champion for the observer/UI check, not a boss.
            enemies[0].m.IsMiniboss=true;enemies[0].setName("Sir Roland the Fixture");
            enemies[0].m.IsGeneratingKillName=false;
            // A synthetic named foe must not unlock Steam champion achievements.
            enemies[0].updateAchievement <- function(id,value,goal) {};
            bros[1].getSkills().add(::new("scripts/skills/injury_permanent/missing_eye_injury"));
        }
        foreach(enemy in enemies) enemy.kill(bros[1],attack,::Const.FatalityType.None,true);
        if(story) {
            local count=::Dossier.count(bros[1],"champion_kill");
            if(count!=championsBefore+1 || !::Dossier.hasMilestone(bros[1],"champions_bane")) throw "Story champion observation/medal check failed";
            ::logInfo("[DCD] STORY_CHAMPION uid="+::DynamicCharacterDossier.Characters.uid(bros[1])+" count="+count+" milestone=true native_credit=true");
        }
        ::logInfo("[DCD] DEEDS_BATTLE resolved=true personal_kills=8 reserve_excluded=true");
        ::DynamicCharacterDossier.TestStatus("Completed: "+(story ? "composed Story" : "Deeds victory")+" battle resolved. Inspect Bruno after combat.");
    },
    arena=function() {
        // Run the actual native success screen and its collar-based attribution,
        // without requiring travel or disrupting the company's active contract.
        local D=::DynamicCharacterDossier,bros=this.brothers();
        if(bros.len()!=3) {D.TestStatus("Refused: prepare three living Deeds brothers before the arena check.");return;}
        // A failed text-rendering phase may have already awarded the native win.
        // This control is one threshold check, not repeatable arena farming.
        if(bros[1].getFlags().getAsInt("ArenaFightsWon")>=25) {
            ::DynamicCharacterDossier.Characters.get(bros[1]);
            D.TestStatus("Completed: Bruno already has the arena threshold credit; inspect his dossier.");
            ::logInfo("[DCD] DEEDS_ARENA already_credited=true wins="+bros[1].getFlags().getAsInt("ArenaFightsWon"));return;
        }
        local settlement=null;
        foreach(city in ::World.EntityManager.getSettlements()) {settlement=city;break;}
        if(settlement==null){D.TestStatus("Refused: this campaign has no settlement for the native arena check.");return;}
        local contract=::new("scripts/contracts/contracts/arena_contract");
        // Native setScreen also formats contract text using faction and origin.
        contract.setHome(settlement);contract.setOrigin(settlement);contract.setFaction(settlement.getOwner());contract.setup();
        // This isolated check never displays a contract narrative. Preserve
        // native setScreen/start and our observer, but skip unused text parsing
        // on this disposable object (no change to normal arena contracts).
        contract.buildText <- function(text) {return text;};
        local success=null;foreach(screen in contract.m.Screens) if(screen.ID=="Success") {success=screen;break;}
        if(success==null)throw "Native arena success screen missing";
        local stash=::World.Statistics.getFlags(),priorRegular=stash.getAsInt("ArenaRegularFightsWon");
        // Avoid unrelated reward-item generation in this isolated native fixture.
        stash.set("ArenaRegularFightsWon",0);
        local previous=bros[1].getItems().getItemAtSlot(::Const.ItemSlot.Accessory);
        if(previous!=null)bros[1].getItems().unequip(previous);
        local collar=::new("scripts/items/accessory/special/arena_collar_item");bros[1].getItems().equip(collar);
        try {
            contract.setScreen(success,true);
        } catch(e) {
            stash.set("ArenaRegularFightsWon",priorRegular);bros[1].getItems().unequip(collar);if(previous!=null)bros[1].getItems().equip(previous);throw e;
        }
        stash.set("ArenaRegularFightsWon",priorRegular);bros[1].getItems().unequip(collar);if(previous!=null)bros[1].getItems().equip(previous);
        ::logInfo("[DCD] DEEDS_ARENA native_success_screen=true uid="+::DynamicCharacterDossier.Characters.uid(bros[1])+" wins="+bros[1].getFlags().getAsInt("ArenaFightsWon"));
        D.TestStatus("Completed: native arena credit check; inspect Bruno's arena wins and distinction.");
    },
    memorial=function() {
        local bros=this.brothers();if(bros.len()!=3) {::DynamicCharacterDossier.TestStatus("Refused: prepare the three living Deeds brothers before the memorial battle.");return false;}
        // actor.kill requires a tactical state. Reuse a tiny native encounter;
        // never fake that state or call combat death methods on the world map.
        this.startBattle(true);
    }
};
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function() {
        local result=__original(),D=::DynamicCharacterDossier,t=D.TestDeeds;
        if((!t.Prepare && !t.Battle && !t.Arena && !t.Memorial) || D.Loading || ::MSU.Serialization.IsLoading || ::World.Events.m.ActiveEvent!=null || ("State" in ::Tactical && ::Tactical.State!=null)) return result;
        if(!D.TestWorldReady(::World.State)) return result;
        if(t.Prepare) {t.Prepare=false;t.prepare();}
        if(t.Arena) {t.Arena=false;t.arena();}
        if(t.Memorial) {t.Memorial=false;t.Battle=false;t.memorial();}
        else if(t.Battle) {t.Battle=false;t.startBattle();}
        return result;
    };
});
D.MH.hook("scripts/states/tactical_state",function(q) {
    q.onUpdate = @(__original) function() {local result=__original();::DynamicCharacterDossier.TestDeeds.resolve(this);return result;};
});
