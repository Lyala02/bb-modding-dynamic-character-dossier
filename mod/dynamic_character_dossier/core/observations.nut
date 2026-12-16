::DynamicCharacterDossier.Observations <- {
    NotableKillThreshold = 8,
    remember = function(d,type,data,day,episode=null) {
        local entry=::DynamicCharacterDossier.Store.record(d,type,data,day);
        if(episode!=null && entry!=null) episode.Rows.push(entry);
        return entry;
    },
    finishEpisode = function(d,episode) {
        if(episode==null || episode.Rows.len()==0) return false;
        local rows=episode.Rows;episode.Rows=[];
        local retained=[];
        foreach(row in rows) if(d.History.find(row)!=null) retained.push(row);
        local champions=[],wounds=[],recoveries=[],tallies=[];
        foreach(row in retained) {
            if(row.Type=="champion_kill") champions.push(row);
            if(row.Type=="permanent_injury") wounds.push(row);
            if(["struck_down_survived","recovery_again"].find(row.Type)!=null) recoveries.push(row);
            if(row.Type=="notable_battle") tallies.push(row);
        }
        // Several named champions/wounds deserve their own short records; do not
        // lose identity/context by cramming arbitrary arrays into the public format.
        if(champions.len()>1 || wounds.len()>1 || recoveries.len()>1) return false;
        local selected=[];
        foreach(group in [champions,wounds,recoveries,tallies]) foreach(row in group) selected.push(row);
        if(selected.len()<2) return false;
        local data={},importance=0,position=-1,day=null;
        foreach(row in selected) {
            local index=d.History.find(row);
            if(index>position) {position=index;day=row.Day;}
            if(row.Importance>importance) importance=row.Importance;
            if(row.Type=="champion_kill") {
                if("enemy" in row.Data) data.champion <- row.Data.enemy;
                if("enemyType" in row.Data) data.championType <- row.Data.enemyType;
            }
            if(row.Type=="permanent_injury") {
                if("injury" in row.Data) data.injury <- row.Data.injury;
                if("name" in row.Data) data.name <- row.Data.name;
            }
            if(row.Type=="notable_battle") data.personalKills <- row.Data.personalKills;
            if(["struck_down_survived","recovery_again"].find(row.Type)!=null) {
                data.recovered <- true;data.firstRecovery <- row.Type=="struck_down_survived";
            }
            if("battleResult" in row.Data) data.battleResult <- row.Data.battleResult;
        }
        // Eight bounded scalars even in the richest supported combination.
        local S=::DynamicCharacterDossier.Store;
        if(data.len()>S.FieldLimit) return false;
        local composedCount=null;
        // Composition is optional presentation. Keep its original individual
        // facts if another distinct type or count would exceed saved limits.
        try {composedCount=S.nextCount(d,"battle_episode");}catch(e){return false;}
        local result=S.newEntry("battle_episode",data,day,importance),history=[];
        foreach(i,row in d.History) {
            if(i==position) history.push(result);
            if(selected.find(row)==null) history.push(row);
        }
        d.History=history;
        d.Counts.battle_episode <- composedCount;
        return true;
    },
    arena = function(d,totalWins,day) {
        if(totalWins<=d.LastArenaWins) return false;
        d.LastArenaWins=totalWins;d.Counters.arena_victories=totalWins;
        ::DynamicCharacterDossier.Milestones.evaluate(d,0,day,"observed");
        return true;
    },
    battleOutcome = function(victory,retreated,companyRetreated=false) {
        return retreated || companyRetreated ? "withdrawal" : victory ? "victory" : "non_victory";
    },
    deed = function(d,id,location,day,personalKills=0,outcome="victory") {
        if(["victory","withdrawal"].find(outcome)==null)throw "Invalid observed legendary-deed result";
        local M=::DynamicCharacterDossier.Milestones;
        if(!M.award(d,id,day,"observed",{location=location,battleResult=outcome},false)) return false;
        ::DynamicCharacterDossier.Store.record(d,"legendary_deed",{milestone=id,location=location,battleResult=outcome,personalKills=personalKills,category="battles"},day);
        return true;
    },
    notableBattle = function(d,personalKills,outcome,day,episode=null) {
        if(personalKills<this.NotableKillThreshold) return false;
        if(typeof outcome!="string" || ["victory","withdrawal","non_victory"].find(outcome)==null)throw "Invalid observed notable-battle result";
        this.remember(d,"notable_battle",{personalKills=personalKills,battleResult=outcome,category="battles"},day,episode);
        return true;
    },
    battle = function(d, totalBattles, victory, retreated, day, survived=false, companyRetreated=false, undead=false,episode=null) {
        if (totalBattles <= d.LastCompletedBattles) return false;
        local S=::DynamicCharacterDossier.Store;
        d.LastCompletedBattles=totalBattles; d.Counters.battles=totalBattles;
        S.increment(d,"observed_battles");
        if (d.Counters.observed_battles==1) S.record(d,"first_battle",{category="battles",imported=d.Imported},day);
        local outcome=this.battleOutcome(victory,retreated,companyRetreated);
        if (outcome=="victory") {
            if (d.Counters.victories==0) S.record(d,"first_victory",{category="battles",battleResult="victory",imported=d.Imported},day);
            S.increment(d,"victories");
        }
        else S.increment(d,"retreats");
        // The displayed retreat total also includes defeats; only witnessed
        // personal/company flight establishes the first withdrawal memory.
        if((retreated || companyRetreated) && S.count(d,"first_retreat")==0) S.record(d,"first_retreat",{},day);
        // New precisely attributed facts never reuse the old mixed retreat total.
        if(companyRetreated) S.increment(d,"company_retreats");
        if(undead) S.increment(d,"undead_battles");
        if (survived) {
                this.remember(d,d.Survivals==0 ? "struck_down_survived" : "recovery_again",{category="battles",battleResult=outcome},day,episode);
            d.Survivals++;
        }
        ::DynamicCharacterDossier.Milestones.evaluate(d,0,day,"observed");
        return true;
    },
    kill = function(d, before, totalKills, enemy, xp, playerControlled, day, enemyType=null, champion=false, orc=false, beast=false,episode=null) {
        if (totalKills<=before) return false;
        local S=::DynamicCharacterDossier.Store;
        d.Counters.kills=totalKills;
        local firstRecorded=d.FirstKill==null;
        if (firstRecorded) {
            d.FirstKill={enemy=enemy,day=day,first_lifetime=before==0};
            S.record(d,before==0 ? "first_kill" : "first_observed_kill",{enemy=enemy,enemyType=enemyType,category="battles"},day);
        }
        local strongest=!playerControlled && (d.NotableKill==null || xp>d.NotableKill.xp);
        if (!playerControlled && champion)
            this.remember(d,"champion_kill",{enemy=enemy,enemyType=enemyType,category="battles",xp=xp},day,episode);
        if (strongest) {
            d.NotableKill={enemy=enemy,xp=xp,day=day,imported=false};
            // First-kill/champion prose already names this opponent.
            if (!firstRecorded && !champion) S.record(d,"notable_kill",{enemy=enemy,enemyType=enemyType,xp=xp,category="battles"},day);
        }
        if(!playerControlled) {
            local M=::DynamicCharacterDossier.Milestones, context={enemy=enemy,enemyType=enemyType};
            // Existing typed kill prose already tells this moment where possible.
            local shared=firstRecorded || champion || strongest;
            if(champion) M.award(d,"champions_bane",day,"observed",context,false);
            if(orc) M.award(d,"orcslayer",day,"observed",context,!shared);
            if(beast) M.award(d,"beast_hunter",day,"observed",context,!shared);
        }
        ::DynamicCharacterDossier.Milestones.evaluate(d,0,day,"observed");
        return true;
    },
    injury = function(d, id, name, permanent, day,episode=null) {
        local S=::DynamicCharacterDossier.Store;
        S.increment(d,"injuries");
        if (permanent) {
            S.increment(d,"permanent_injuries"); this.remember(d,"permanent_injury",{injury=id,name=name,category="injuries"},day,episode);
            d.PermanentInjuryIDs[id] <- true;
            ::DynamicCharacterDossier.Milestones.evaluate(d,0,day,"observed");
        }
        // Temporary injuries are counted; no repetitive chronicle entries.
    }
};
