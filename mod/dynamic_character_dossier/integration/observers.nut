local D=::DynamicCharacterDossier;
local currentCampaign=function(epoch,flags) {
    local D=::DynamicCharacterDossier;
    return !D.Loading && D.CampaignEpoch==epoch && ::World.Flags==flags;
};
D.MH.hook("scripts/states/tactical_state",function(q) {
    q.initMap = @(__original) function() {
        local D=::DynamicCharacterDossier,epoch=D.CampaignEpoch,flags=this.isScenarioMode() ? null : ::World.Flags;
        this.m.DCDCombatContext <- null;
        local result=__original();
        if (!this.isScenarioMode() && currentCampaign(epoch,flags)) {
            try {
                this.m.DCDCombatContext=::DynamicCharacterDossier.CombatContext.capture(this);
                if("HonoursRuntime" in ::DynamicCharacterDossier)::DynamicCharacterDossier.HonoursRuntime.begin(this);
                foreach(bro in ::Tactical.Entities.getAllInstancesAsArray()) if(::DynamicCharacterDossier.Characters.active(bro)) bro.m.DCDEpisode <- {Rows=[]};
                if (::DynamicCharacterDossier.TestMode)
                    ::logInfo("[DCD] COMBAT_CONTEXT hostiles="+this.m.DCDCombatContext.Hostiles+" undead="+this.m.DCDCombatContext.UndeadHostiles+" qualified="+this.m.DCDCombatContext.Undead
                        +" deed="+(this.m.DCDCombatContext.Deed==null ? "none" : this.m.DCDCombatContext.Deed)+" participants="+this.m.DCDCombatContext.Participants.len());
            }catch(error){::logWarning("[DCD] COMBAT capture rejected: "+error);this.m.DCDCombatContext=null;}
        }
        return result;
    };
    q.gatherBrothers = @(__original) function(victory) {
        local D=::DynamicCharacterDossier;
        if (D.Loading || this.isScenarioMode()) return __original(victory);
        local epoch=D.CampaignEpoch,flags=::World.Flags;
        local retreats={},survivors={},companyRetreated=false,undead=false;
        try {
            D.Characters.ensureRoster();
            retreats={};survivors={};
            foreach(b in ::Tactical.getRetreatRoster().getAll()) retreats[b.getID()] <- true;
            // This roster means unconscious-but-rescued, not an arbitrary low-HP guess.
            foreach(b in ::Tactical.getSurvivorRoster().getAll()) survivors[b.getID()] <- true;
            companyRetreated=::Tactical.Entities.getCombatResult()==::Const.Tactical.CombatResult.PlayerRetreated;
            undead="DCDCombatContext" in this.m && this.m.DCDCombatContext!=null && this.m.DCDCombatContext.Undead;
        }catch(error){::logWarning("[DCD] BATTLE capture rejected: "+error);return __original(victory);}
        local result=__original(victory);
        try {
            // A native wrapper may load a campaign synchronously and return normally.
            // Captured retreat/survival/context evidence belongs to the prior epoch.
            if(!currentCampaign(epoch,flags))return result;
            foreach(bro in this.m.CombatResultRoster) {
                if (!D.Characters.active(bro)) continue;
                local data=bro.m.DCDData; // Prepared before native totals advance.
                local episode="DCDEpisode" in bro.m ? bro.m.DCDEpisode : null;
                // An unrescued survivor is removed by native gatherBrothers on a loss.
                // Active survivors also cover arena rescues without inferring low HP.
                if (D.Observations.battle(data,bro.getLifetimeStats().Battles,victory,bro.getID() in retreats,D.Characters.day(),bro.getID() in survivors,companyRetreated,undead,episode)) {
                    local outcome=D.Observations.battleOutcome(victory,bro.getID() in retreats,companyRetreated);
                    // Share the campaign-UID and monotone-tally guard with personal
                    // records. A reused runtime ID cannot inherit another man's deed.
                    local best=D.CombatContext.personalBest(bro,this,outcome);
                    if("Records" in D) {
                        if(best!=null) D.Records.considerBest(data,best.Kills,D.Characters.day(),false,best);
                    }
                    local context="DCDCombatContext" in this.m ? this.m.DCDCombatContext : null;
                    if(best!=null) {
                        local kills=best.Kills;
                        // The deed requires participation and survival of a company victory.
                        // Individual flight does not erase participation; native win counters
                        // retain their separate, stricter non-retreated semantics above.
                        local deed=victory && context.Deed!=null;
                        if(deed) {
                            if(D.Observations.deed(data,context.Deed,context.Location,D.Characters.day(),kills,outcome))
                                ::logInfo("[DCD] DEED uid="+data.UID+" id="+context.Deed+" location="+context.Location);
                        } else D.Observations.notableBattle(data,kills,outcome,D.Characters.day(),episode);
                    }
                    D.Observations.finishEpisode(data,episode);
                    bro.m.DCDEpisode <- null;
                    ::logInfo("[DCD] BATTLE uid="+data.UID+" total="+data.Counters.battles+" wins="+data.Counters.victories+" retreats="+data.Counters.retreats+" company_retreats="+data.Counters.company_retreats+" undead="+data.Counters.undead_battles);
                }
            }
            if("HonoursRuntime" in D)D.HonoursRuntime.observeOutcome(this,victory,retreats,companyRetreated);
        }catch(error){::logWarning("[DCD] BATTLE outcome not recorded: "+error);}
        return result;
    };
});
D.MH.hook("scripts/contracts/contract",function(q) {
    q.setScreen = @(__original) function(screen,restart=true) {
        local arena=this.getType()=="contract.arena";
        if(arena && !::DynamicCharacterDossier.Loading)try {::DynamicCharacterDossier.Characters.ensureRoster();}
            catch(error){::logWarning("[DCD] ARENA capture rejected: "+error);}
        local result=__original(screen,restart);
        if(arena && !::DynamicCharacterDossier.Loading)try {::DynamicCharacterDossier.Characters.ensureRoster();}
            catch(error){::logWarning("[DCD] ARENA outcome not recorded: "+error);}
        return result;
    };
});
D.MH.hook("scripts/entity/tactical/player",function(q) {
    q.onActorKilled = @(__original) function(target,tile,skill) {
        local D=::DynamicCharacterDossier;
        local tracked=false,epoch=D.CampaignEpoch,flags=null,data=null,before=null,facts=null;
        try {
            tracked=!D.Loading && D.Characters.active(this);flags=tracked ? ::World.Flags : null;
            data=tracked ? D.Characters.get(this) : null;before=this.getLifetimeStats().Kills;
            // Read attribution before callbacks can change target metadata.
            facts=D.CombatContext.killFacts(target);
        }catch(error){tracked=false;::logWarning("[DCD] KILL capture rejected: "+error);}
        local result=__original(target,tile,skill);
        try {
            if(!tracked || !currentCampaign(epoch,flags) || !D.Characters.active(this)
                || this.m.DCDData!=data || this.getFlags().getAsInt("DCD.UID")!=data.UID)return result;
            local episode="DCDEpisode" in this.m ? this.m.DCDEpisode : null;
            if(D.Observations.kill(data,before,this.getLifetimeStats().Kills,facts.Name,facts.XP,facts.Friendly,D.Characters.day(),facts.Type,facts.Champion,facts.Orc,facts.Beast,episode))
                ::logInfo("[DCD] KILL uid="+data.UID+" total="+data.Counters.kills+" enemy="+facts.Name+" champion="+facts.Champion+" hostile="+!facts.Friendly);
        }catch(error){::logWarning("[DCD] KILL outcome not recorded: "+error);}
        return result;
    };
});
D.MH.hook("scripts/skills/skill_container",function(q) {
    q.add = @(__original) function(skill,order=0) {
        local D=::DynamicCharacterDossier;
        local relevant=false,epoch=D.CampaignEpoch,flags=null,owner=null,data=null;
        try {
            relevant=!D.Loading && (skill.getType() & ::Const.SkillType.Injury)!=0 && D.Characters.active(this.getActor());
            flags=relevant ? ::World.Flags : null;
            local exists=false;
            if (relevant && !skill.isStacking()) {
                foreach(list in [this.m.Skills,this.m.SkillsToAdd]) foreach(s in list)
                    if (!s.isGarbage() && s.getID()==skill.getID()) exists=true;
            }
            owner=relevant && !exists ? D.Characters.unwrap(this.getActor()) : null;
            data=owner!=null ? D.Characters.get(owner) : null;
        }catch(error){data=null;::logWarning("[DCD] INJURY capture rejected: "+error);}

        local result=__original(skill,order);
        try {
            if (data!=null && currentCampaign(epoch,flags) && D.Characters.active(owner)
                && D.Characters.unwrap(this.getActor())==owner && owner.m.DCDData==data
                && owner.getFlags().getAsInt("DCD.UID")==data.UID && D.Characters.unwrap(skill.getContainer())==this
                && !skill.isGarbage() && (this.m.Skills.find(skill)!=null || this.m.SkillsToAdd.find(skill)!=null)) {
                local episode="DCDEpisode" in owner.m ? owner.m.DCDEpisode : null;
                D.Observations.injury(data,skill.getID(),skill.getNameOnly(),(skill.getType() & ::Const.SkillType.PermanentInjury)!=0,D.Characters.day(),episode);
                ::logInfo("[DCD] INJURY uid="+data.UID+" skill="+skill.getID()+" total="+data.Counters.injuries);
            }
        }catch(error){::logWarning("[DCD] INJURY outcome not recorded: "+error);}
        return result;
    };
});
