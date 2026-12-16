// Opt-in disposable validation only. Never targets ordinary company brothers.
local D=::DynamicCharacterDossier;
D.TestMemorial <- {
    Prepare=false,Battle=false,Archive=false,Armed=false,
    FormerPagination=false,FormerGrowth=false,FormerPaginationContext=null,FormerGrowthContext=null,
    formerField=function(profile) {
        if(profile=="pagination")return "FormerPagination";
        if(profile=="growth")return "FormerGrowth";
        throw "Unknown synthetic Former fixture profile";
    },
    formerContext=function() {
        local D=::DynamicCharacterDossier;
        if(D.Loading || ::MSU.Serialization.IsLoading || !("CampaignEpoch" in D) || !("FormerBrothers" in D) || !D.FormerBrothers.ready())return null;
        return {Epoch=D.CampaignEpoch,Flags=::World.Flags,State=D.Characters.unwrap(::World.State),Statistics=::World.Statistics,
            Roster=::World.getPlayerRoster(),Archive=D.FormerBrothers.current(),Memorial=D.Memorials.current()};
    },
    sameFormerContext=function(context) {
        if(context==null)return false;
        local now=this.formerContext();if(now==null)return false;
        foreach(key,value in now)if(!(key in context) || value!=context[key])return false;
        return true;
    },
    requestFormer=function(profile,value) {
        local field=this.formerField(profile);this[field]=false;this[field+"Context"]=null;
        if(typeof value!="bool")throw "Synthetic Former fixture request needs a boolean";
        if(!value)return;
        local context=this.formerContext();
        if(context==null){::logWarning("[DCD] FORMER_FIXTURE request rejected: load a disposable world-map company first");return;}
        this[field]=true;this[field+"Context"]=context;
    },
    clearStaleFormer=function() {
        foreach(profile in ["pagination","growth"]) {
            local field=this.formerField(profile);
            if(this[field] && !this.sameFormerContext(this[field+"Context"])) {
                this[field]=false;this[field+"Context"]=null;
                ::logWarning("[DCD] FORMER_FIXTURE cancelled stale "+profile+" request after campaign/load/reset change");
            }
        }
    },
    formerSnapshot=function(uid,profile,ordinal,total,day) {
        local D=::DynamicCharacterDossier,joined=day>2 ? day-2 : 1;
        local d=D.Store.newData(uid,day,joined,0,0,false);
        d.FormerUID <- uid;d.OriginalDossierUID <- uid;
        d.Name <- "SYNTHETIC Former "+profile+" #"+ordinal;d.NameOnly <- d.Name;d.Title <- "synthetic archive fixture";
        d.Background <- "Farmhand";d.Level <- 1+(ordinal-1)%4;d.DaysWithCompany <- day-joined;
        d.CurrentPermanentInjuries <- [];d.FinalInjuries <- [];
        d.Fixture <- "DCD Former archive — synthetic "+profile;
        d.FormerFixture <- {Profile=profile,Ordinal=ordinal,Size=total};
        d.Departure <- {Day=day,Kind="dismissed",CompensationSelected=ordinal%2==0};
        if(ordinal%3!=0)d.Departure.Reason <- "Synthetic fixture note: é Україна. Entry "+ordinal+".";
        D.Store.record(d,"joined",{category="service",text="Synthetic archive fixture; no native recruitment or dismissal occurred."},joined);
        return d;
    },
    prepareFormer=function(profile,context) {
        local D=::DynamicCharacterDossier,field=this.formerField(profile),total=profile=="pagination" ? 52 : 5000;
        if(!this.sameFormerContext(context) || !D.TestWorldReady(::World.State) || ::World.Events.m.ActiveEvent!=null
            || ("State" in ::Tactical && ::Tactical.State!=null))return 0;
        local P=D.ArchivePages,F=D.FormerArchive,source=D.FormerBrothers.current(),present={},prefix="SYNTHETIC Former "+profile+" #";
        for(local offset=0;offset<P.count(source);offset+=P.SummaryLimit)foreach(row in P.summaries(source,offset,P.SummaryLimit)) {
            if(row.Name.find(prefix)!=0)continue;
            local s=F.get(source,row.UID);
            if(!("Fixture" in s) || s.Fixture!="DCD Former archive — synthetic "+profile || !("FormerFixture" in s))continue;
            local marker=s.FormerFixture;
            if(typeof marker!="table" || !("Profile" in marker) || marker.Profile!=profile || !("Size" in marker) || typeof marker.Size!="integer" || marker.Size!=total
                || !("Ordinal" in marker) || typeof marker.Ordinal!="integer" || marker.Ordinal<1 || marker.Ordinal>total || marker.Ordinal in present)
                throw "Damaged or duplicate synthetic Former fixture marker";
            present[marker.Ordinal] <- true;
        }
        local missing=total-present.len();
        if(missing==0){::logInfo("[DCD] FORMER_FIXTURE profile="+profile+" already_prepared=true count="+total+" synthetic=true");return 0;}
        local uid=::World.Flags.getAsInt("DCD.NextUID");
        if(typeof uid!="integer" || uid<0 || uid>2147483647)throw "Invalid identity allocator for synthetic Former fixtures";
        foreach(maximum in [F.maxUID(source),D.MemorialArchive.maxUID(D.Memorials.current())])if(maximum>uid)uid=maximum;
        // Read existing identities without reconciling/allocating or editing any
        // living dossier. New real identities will see the updated world seed.
        foreach(bro in ::World.getPlayerRoster().getAll()) {
            bro=D.Characters.unwrap(bro);
            local existing=bro.getFlags().getAsInt("DCD.UID");
            if(typeof existing!="integer" || existing<0)throw "Invalid living identity for synthetic Former fixtures";
            if(existing>uid)uid=existing;
            if("DCDData" in bro.m && bro.m.DCDData!=null && "UID" in bro.m.DCDData) {
                existing=bro.m.DCDData.UID;
                if(typeof existing!="integer" || existing<1 || existing>2147483647)throw "Invalid living dossier identity for synthetic Former fixtures";
                if(existing>uid)uid=existing;
            }
        }
        if(uid>2147483647-missing)throw "No identity space for synthetic Former fixtures";
        local day=D.Characters.day();if(typeof day!="integer" || day<1 || day>2147483647)throw "Invalid world day for synthetic Former fixtures";
        // Complete the new owner off-side. An encoding/validation exception
        // cannot leave a partial fixture batch or advance the world allocator.
        local working=F.restore(source),first=uid+1;
        for(local ordinal=1;ordinal<=total;ordinal++)if(!(ordinal in present)) {
            uid++;if(!F.add(working,this.formerSnapshot(uid,profile,ordinal,total,day)))throw "Synthetic Former fixture identity collision";
        }
        if(!this.sameFormerContext(context) || D.FormerBrothers.current()!=source)return 0;
        ::World.Flags.set("DCD.NextUID",uid);::World.Statistics.m.DCDFormerArchive=working;
        // A second explicitly queued profile belongs to this same company.
        foreach(other in ["FormerPaginationContext","FormerGrowthContext"])if(this[other]!=null && this[other].Archive==source)this[other].Archive=working;
        ::logInfo("[DCD] FORMER_FIXTURE profile="+profile+" added="+missing+" total="+total+" uid_first="+first+" uid_last="+uid+" synthetic=true native_dismissals=0 roster_changed=false fallen_changed=false");
        return missing;
    },
    prepareArchive=function(rows=null,flag="DCD.Test.ArchivePrepared") {
        local D=::DynamicCharacterDossier;
        if(::World.Flags.get(flag)) return;
        D.Characters.ensureRoster();
        local uid=::Math.max(::World.Flags.getAsInt("DCD.NextUID"),D.MemorialArchive.maxUID(D.Memorials.current()));
        if("FormerBrothers" in D) uid=::Math.max(uid,D.FormerArchive.maxUID(D.FormerBrothers.current()));
        if(uid>2147483547) throw "No identity space for archive stress fixtures";
        for(local i=0;i<100;i++) {
            uid++;local snapshot=D.FixtureArchive.snapshot(uid,"maximum",2,rows);
            ::World.Statistics.addFallen({Name=snapshot.Name,Time=snapshot.Death.Day,TimeWithCompany=snapshot.DaysWithCompany,Kills=snapshot.Counters.kills,
                Battles=snapshot.Counters.battles,KilledBy=snapshot.Death.Cause,Expendable=false,DCDSnapshot=snapshot});
        }
        ::World.Flags.set("DCD.NextUID",uid);::World.Flags.set(flag,true);
        ::logInfo("[DCD] ARCHIVE_STRESS prepared=100 profile=maximum disposable=true");
    },
    validateArchive=function() {
        local D=::DynamicCharacterDossier;
        if(!D.TestMode || (!::World.Flags.get("DCD.Test.ArchivePrepared") && !::World.Flags.get("DCD.Test.StoryArchivePrepared"))) return;
        local archive=D.Memorials.current(),count=0,linked={};
        foreach(index,link in archive.Links) if(link!=null && D.MemorialArchive.rowUID(archive,index,::World.Statistics.getFallen()[index])==link.UID) linked[link.UID] <- true;
        foreach(uid in D.MemorialArchive.uids(archive)) {
            local snapshot=D.MemorialArchive.get(archive,uid);
            if(!("Fixture" in snapshot) || snapshot.Fixture!="DCD archive stress") continue;
            local catalogue="FixtureCatalogue" in snapshot ? snapshot.FixtureCatalogue : 1;
            local rows="FixtureRows" in snapshot ? snapshot.FixtureRows : null;
            if(!(snapshot.UID in linked) || !D.FixtureArchive.equal(snapshot,D.MemorialArchive.project(D.FixtureArchive.snapshot(snapshot.UID,"maximum",catalogue,rows)))) throw "Archive stress fixture changed after loading";
            count++;
        }
        local expected=(::World.Flags.get("DCD.Test.ArchivePrepared") ? 100 : 0)+(::World.Flags.get("DCD.Test.StoryArchivePrepared") ? 100 : 0);
        if(count!=expected) throw "Archive stress fixtures missing after loading";
        ::logInfo("[DCD] ARCHIVE_STRESS_LOAD records="+count+" exact=true mapping=true");
    },
    brothers=function() {
        local result=[];
        foreach(bro in ::World.getPlayerRoster().getAll()) if(bro.getFlags().getAsInt("DCD.Test.MemorialRole")>0) result.push(bro);
        result.sort(function(a,b){return a.getFlags().getAsInt("DCD.Test.MemorialRole")-b.getFlags().getAsInt("DCD.Test.MemorialRole");});
        return result;
    },
    prepare=function() {
        local D=::DynamicCharacterDossier,roster=::World.getPlayerRoster();
        if(::World.Flags.get("DCD.Test.MemorialPrepared")) {
            D.TestStatus(this.brothers().len()==2 ? "Ready: Memorial brothers are already prepared." : "Refused: the two Memorial brothers are no longer both living. Reload the before-death test save.");return;
        }
        if(roster.getSize()<1 || roster.getSize()>8 || roster.getSize()+2>::World.Assets.getBrothersMax()) {
            D.TestStatus("Refused: Legacy preparation needs one to eight brothers and two free roster slots.");
            ::logWarning("[DCD] LEGACY_FIXTURE use a disposable small company with room for two brothers");return;
        }
        for(local role=1;role<=2;role++) {
            local temporary=::World.getTemporaryRoster(),bro=temporary.create("scripts/entity/tactical/player");
            // Native setStartValuesEx adds scripts/skills/backgrounds/ itself.
            bro.setStartValuesEx(["farmhand_background"]);
            bro.setName("Hermann");bro.setTitle("");bro.getBackground().buildDescription(true);
            roster.add(bro);temporary.clear();bro.onHired();bro.getFlags().set("DCD.Test.MemorialRole",role);
            // Set-player deployment includes both fixtures without moving the user's formation.
            bro.getItems().equip(::new("scripts/items/weapons/dagger"));
            local data=D.Characters.get(bro),day=D.Characters.day(),stats=bro.getLifetimeStats();
            data.Fixture <- "Legacy — disposable memorial validation";
            stats.Battles=role==1 ? 45 : 24;stats.Kills=role==1 ? 63 : 0;
            data.Counters.battles=stats.Battles;data.LastCompletedBattles=stats.Battles;
            data.Counters.kills=stats.Kills;data.Counters.observed_battles=stats.Battles;
            data.Counters.victories=role==1 ? 42 : 20;
            bro.getSkills().add(::new("scripts/skills/injury_permanent/missing_eye_injury"));
            if(role==1) {
                data.NotableKill={enemy="Orc Warrior",xp=500,day=null,imported=true};
                for(local i=1;i<=D.Store.HistoryLimit+12;i++) D.Store.record(data,"test_note",{text="Legacy validation memory "+i+".",category="events"},day);
                D.Store.record(data,"narrative_event",{event="dcd_memorial_fixture",choice="red_oath",title="The Red Oath",text="Bound himself to the blade known as The Red Hand."},day);
                foreach(def in D.Milestones.Catalogue) D.Milestones.award(data,def.id,null,"fixture",null,false);
            }
            D.Characters.get(bro);
            ::logInfo("[DCD] LEGACY_FIXTURE role="+role+" uid="+data.UID+" name="+bro.getName()+" battles="+data.Counters.battles+" kills="+data.Counters.kills+" history="+data.History.len());
        }
        ::World.Flags.set("DCD.Test.MemorialPrepared",true);
        D.TestStatus("Ready: two Memorial brothers prepared. Inspect them and save before the death battle.");
    },
    startBattle=function() {
        local brothers=this.brothers();
        if(brothers.len()!=2 || ::World.getPlayerRoster().getSize()>10) {::DynamicCharacterDossier.TestStatus("Refused: prepare the two Memorial brothers first; the disposable company must have at most ten brothers.");return false;}
        local faction=::World.FactionManager.getFactionOfType(::Const.FactionType.Bandits);
        if(faction==null) {::DynamicCharacterDossier.TestStatus("Refused: this campaign has no native bandit faction.");return false;}
        local p=::Const.Tactical.CombatInfo.getClone(),tile=::World.State.getPlayer().getTile();
        p.CombatID="DCDMemorialFixture";p.DCDMemorialTestBattle <- true;
        p.Tile=tile;p.TerrainTemplate=::Const.World.TerrainTacticalTemplate[tile.TacticalType];
        p.IsUsingSetPlayers=true;p.Players=clone ::World.getPlayerRoster().getAll();
        p.IsWithoutAmbience=true;p.IsLootingProhibited=true;p.IsFogOfWarVisible=false;
        for(local i=0;i<2;i++) {
            local troop=clone ::Const.World.Spawn.Troops.BanditThug;
            troop.Faction <- faction.getID();troop.Party <- null;troop.Variant <- 0;troop.Name <- "";
            p.Entities.push(troop);
        }
        this.Armed=true;
        if(::World.State.startScriptedCombat(p,true,true,false)==false) {this.Armed=false;::DynamicCharacterDossier.TestStatus("Refused: the native Memorial encounter could not be queued.");return false;}
        ::DynamicCharacterDossier.TestStatus("Ready: Memorial encounter queued. Close remaining menus and choose Engage.");
        ::logInfo("[DCD] LEGACY_BATTLE queued=true automatic_resolution=true");
        return true;
    },
    attack=function(actor) {
        foreach(skill in actor.getSkills().getAllSkillsOfType(::Const.SkillType.Active)) if(skill.isAttack()) return skill;
        throw "Legacy fixture actor has no native attack skill";
    },
    resolve=function(state) {
        if(!this.Armed) return;
        local p=state.m.StrategicProperties;
        if(p==null || !("DCDMemorialTestBattle" in p) || !p.DCDMemorialTestBattle || state.isScenarioMode()) {this.Armed=false;return;}
        if(state.isInLoadingScreen() || ::Time.getRound()<1 || state.isBattleEnded()) return;
        local targets=this.brothers(),hostiles=::Tactical.Entities.getAllHostilesAsArray(),survivor=null;
        foreach(bro in ::World.getPlayerRoster().getAll()) if(!bro.getFlags().getAsInt("DCD.Test.MemorialRole") && bro.isPlacedOnMap()) {survivor=bro;break;}
        if(targets.len()!=2 || hostiles.len()!=2 || survivor==null || !targets[0].isPlacedOnMap() || !targets[1].isPlacedOnMap()) return;
        // Validate attack handles before any irreversible test outcome.
        local heroAttack=this.attack(targets[0]),enemyAttack=this.attack(hostiles[1]),survivorAttack=this.attack(survivor);
        p.DCDMemorialTestBattle=false;this.Armed=false;
        hostiles[0].kill(targets[0],heroAttack,::Const.FatalityType.None,true);
        foreach(bro in targets) bro.kill(hostiles[1],enemyAttack,::Const.FatalityType.Decapitated,true);
        hostiles[1].kill(survivor,survivorAttack,::Const.FatalityType.None,true);
        ::logInfo("[DCD] LEGACY_BATTLE resolved=true fixture_deaths=2 credited_final_kill=true");
        ::DynamicCharacterDossier.TestStatus("Completed: Legacy battle resolved with two fixture deaths. Inspect Fallen after combat.");
    }
};
D.MH.hook("scripts/states/world_state",function(q){
    q.onUpdate = @(__original) function() {
        local result=__original(),D=::DynamicCharacterDossier,t=D.TestMemorial;
        t.clearStaleFormer();
        if((!t.Prepare && !t.Battle && !t.Archive && !t.FormerPagination && !t.FormerGrowth) || D.Loading || ::MSU.Serialization.IsLoading || ::World.Events.m.ActiveEvent!=null || ("State" in ::Tactical && ::Tactical.State!=null)) return result;
        if(!D.TestWorldReady(::World.State)) return result;
        foreach(profile in ["pagination","growth"]) {
            local field=t.formerField(profile);
            if(t[field]){
                local context=t[field+"Context"];t[field]=false;t[field+"Context"]=null;
                try{t.prepareFormer(profile,context);}catch(e){::logWarning("[DCD] FORMER_FIXTURE failed profile="+profile+" error="+e);}
            }
        }
        if(t.Archive) {t.Archive=false;t.prepareArchive();}
        if(t.Prepare) {t.Prepare=false;t.prepare();}
        if(t.Battle) {t.Battle=false;t.startBattle();}
        return result;
    };
});
D.MH.hook("scripts/states/tactical_state",function(q){
    q.onUpdate = @(__original) function() {
        local result=__original();::DynamicCharacterDossier.TestMemorial.resolve(this);return result;
    };
});
