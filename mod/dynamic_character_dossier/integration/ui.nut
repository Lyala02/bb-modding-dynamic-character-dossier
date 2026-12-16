// Live upkeep belongs only to the native UI projection. Do not add changing
// expenses to public API captures, canonical counters or detached memorials.
::DynamicCharacterDossier.UI <- {
    // Only quantitative stat labels become native images. Keep authored prose,
    // conditions and public API text intact; never feed user BBCode to the parser.
    StatIcons = [
        ["permanent combat perk points","perks"],["permanent combat perk point","perks"],
        ["ordinary perk points","perks"],["ordinary perk point","perks"],["perk points","perks"],["perk point","perks"],
        ["Melee Skill","melee_skill"],["Ranged Skill","ranged_skill"],
        ["Melee Defence","melee_defense"],["Ranged Defence","ranged_defense"],
        ["Maximum Fatigue","fatigue"],["Initiative","initiative"],["Resolve","bravery"],
        ["Hitpoint and armour damage","regular_damage","armor_damage"],
        ["Hitpoint damage","regular_damage"],["armour damage","armor_damage"],
        ["Hitpoints","health"],["Fatigue","fatigue"]
    ],
    plainText = function(value) {
        local out="";
        for(local i=0;i<value.len();i++) {
            local c=value.slice(i,i+1);
            switch(c) {
                case "&": out+="&amp;";break;
                case "<": out+="&lt;";break;
                case ">": out+="&gt;";break;
                case "[": out+="&#91;";break;
                case "]": out+="&#93;";break;
                default: out+=c;
            }
        }
        return out;
    },
    statText = function(value) {
        local result="",cursor=0;
        while(cursor<value.len()) {
            local next=null,icons=null,label=null;
            foreach(row in this.StatIcons) {
                local from=cursor,index=null;
                index=value.find(row[0],from);
                while(index!=null) {
                    local end=index-1;
                    foreach(qualifier in ["additional ","less ","current "])
                        if(index>=qualifier.len() && value.slice(index-qualifier.len(),index)==qualifier)end-=qualifier.len();
                    local begin=end;
                    local digit=false;
                    if(end>=0 && value.slice(end,end+1)==" ") {
                        while(begin>0 && "+-0123456789.%".find(value.slice(begin-1,begin))!=null) {
                            begin--;if("0123456789".find(value.slice(begin,begin+1))!=null)digit=true;
                        }
                        local boundary=begin==0 || "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0123456789".find(value.slice(begin-1,begin))==null;
                        local after=index+row[0].len();
                        if(digit && boundary && (after==value.len() || "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_".find(value.slice(after,after+1))==null)) {
                            if(next==null || index<next) {next=index;icons=row.slice(1);label=row[0];}
                            break;
                        }
                    }
                    from=index+row[0].len();
                    index=value.find(row[0],from);
                }
            }
            if(next==null) {result+=this.plainText(value.slice(cursor));break;}
            // Keep each quantity beside its symbol when native tooltips wrap.
            result+=this.plainText(value.slice(cursor,next-1))+"&#160;";
            foreach(index,icon in icons)result+=(index>0 ? " and " : "")+"[img]gfx/ui/icons/"+icon+".png[/img]";
            result+=" "+this.plainText(label);
            cursor=next+label.len();
        }
        return result;
    },
    benefitText = function(id,active=false) {
        local def=::DynamicCharacterDossier.Distinctions.definition(id);
        if(def==null)return "";
        local text=active ? def.ActiveText:def.PassiveText;
        local short={
            deaths_companion="+5 Melee Skill, +5 Ranged Skill. First hostile kill on own turn: recover 8 Fatigue.",
            battle_hardened_100="+5 Melee Defence. Shieldwall / Riposte: -4 Fatigue before multipliers.",
            company_pillar="+6 Resolve, +2 Fatigue recovery/turn with 2+ adjacent brothers.",
            company_relic="+6 Resolve, +4 Fatigue recovery/turn with 2+ adjacent brothers.",
            mark_of_flight="+20 Initiative; movement -1 Fatigue before multipliers.",
            lorebreaker="+17 percentage points to failed morale rerolls; 40% less miasma damage.",
            beyond_the_last_tale="Unwritten Blow: one weapon strike hits and ignores armour. +15 Fatigue; once/battle."
        };
        if(active && id in short && !("ConfiguredActiveText" in def))text=short[id];
        foreach(pair in [["An additional ",""],["an additional ",""],["additional ",""],
            ["with at least two adjacent allied brothers","with 2+ adjacent brothers"],
            ["with no adjacent allied brother","with no adjacent brother"],
            ["when attacking an enemy champion","vs champions"],["when attacked by hostile undead","vs undead attacks"],
            ["against hostile orcs","vs orcs"],["against hostile beasts","vs beasts"],["from hostile beasts","from beasts"],
            ["while at or below half Hitpoints","at half Hitpoints or less"],
            ["while current Fatigue is at least half Maximum Fatigue","at 50%+ Fatigue"],
            ["Recover 4 Fatigue per turn.","+4 Fatigue recovery/turn."]]) {
            local cursor=0,next=null;
            while((next=text.find(pair[0],cursor))!=null) {
                text=text.slice(0,next)+pair[1]+text.slice(next+pair[0].len());cursor=next+pair[1].len();
            }
        }
        local total=text.find(" (");
        if(total!=null && text.find(" total)",total)!=null)text=text.slice(0,total)+".";
        return text;
    },
    integral = function(value,minimum=0) {
        return ["integer","float"].find(typeof value)!=null && value>=minimum && value<=2147483647
            && value==value.tointeger();
    },
    currentEpoch = function(data) {
        local D=::DynamicCharacterDossier;
        return !("epoch" in data) || (this.integral(data.epoch) && "CampaignEpoch" in D && data.epoch==D.CampaignEpoch);
    },
    currentUpkeep = function(bro) {
        bro=::DynamicCharacterDossier.Characters.unwrap(bro);
        return {DailyWage=bro.getDailyCost(),DailyProvisions=bro.getDailyFood()};
    },
    tooltipView = function(data) {
        local D=::DynamicCharacterDossier;
        if(D.Loading || typeof data!="table" || !("Flags" in ::World) || ::World.Flags==null
            || !("State" in ::World) || D.Characters.unwrap(::World.State)==null) return null;
        if("memorialUID" in data && "formerUID" in data) return null;
        if("formerUID" in data) {
            if(!("FormerBrothers" in D) || !("formerEpoch" in data) || !this.integral(data.formerUID,1) || !this.integral(data.formerEpoch)) return null;
            return D.FormerBrothers.view(data.formerUID.tointeger(),data.formerEpoch.tointeger());
        }
        if("memorialUID" in data) {
            if(!("memorialEpoch" in data) || !this.integral(data.memorialUID,1) || !this.integral(data.memorialEpoch)) return null;
            return D.Memorials.view(data.memorialUID.tointeger(),data.memorialEpoch.tointeger());
        }
        if(!("entityId" in data) || !("dossierUID" in data) || !this.integral(data.entityId) || !this.integral(data.dossierUID,1) || !this.currentEpoch(data)) return null;
        foreach(bro in ::World.getPlayerRoster().getAll())
            if(bro.getID()==data.entityId && bro.getFlags().getAsInt("DCD.UID")==data.dossierUID) return D.Personalization.project(bro);
        return null;
    },
    counterTooltip = function(data) {
        local D=::DynamicCharacterDossier;
        if(D.Loading || typeof data!="table" || !("counterId" in data) || typeof data.counterId!="string"
            || !("Flags" in ::World) || ::World.Flags==null || !("State" in ::World) || D.Characters.unwrap(::World.State)==null) return [];
        local definitions={
            battles={Name="Battles",Meaning="Lifetime battles with the company."},
            victories={Name="Victories",Meaning="Recorded battles won while this brother participated and did not retreat."},
            retreats={Name="Retreats and defeats",Meaning="Recorded battles this brother withdrew from or took part in without a victory."},
            kills={Name="Kills",Meaning="Lifetime credited kills."},
            injuries={Name="Injuries",Meaning="Recorded temporary and permanent injuries. Older wounds are shown separately."},
            days={Name="Days with the company",Meaning="Days served with the company."},
            daily_wage={Name="Crowns per day",Meaning="This brother's current daily wage, including personal and company wage modifiers."},
            daily_provisions={Name="Provisions per day",Meaning="This brother's normal daily ration requirement, including personal traits. Terrain and company effects can change actual consumption. Company provisions stock is shared and is not shown here."}
        };
        if(!(data.counterId in definitions)) return [];
        local view=null,bro=null,memorial="memorialUID" in data,former="formerUID" in data;
        if(memorial && former) return [];
        if(former) {
            if(!("FormerBrothers" in D) || !("formerEpoch" in data) || !this.integral(data.formerUID,1) || !this.integral(data.formerEpoch)) return [];
            if(data.counterId=="daily_wage" || data.counterId=="daily_provisions") return [];
            view=D.FormerBrothers.view(data.formerUID.tointeger(),data.formerEpoch.tointeger());
        } else
        if(memorial) {
            if(!("memorialEpoch" in data) || !this.integral(data.memorialUID,1) || !this.integral(data.memorialEpoch)) return [];
            // A fallen brother has no current wage or ration demand.
            if(data.counterId=="daily_wage" || data.counterId=="daily_provisions") return [];
            view=D.Memorials.view(data.memorialUID.tointeger(),data.memorialEpoch.tointeger());
        } else {
            if(!("entityId" in data) || !("dossierUID" in data) || !this.integral(data.entityId) || !this.integral(data.dossierUID,1)
                || !this.currentEpoch(data)) return [];
            foreach(candidate in ::World.getPlayerRoster().getAll())
                if(candidate.getID()==data.entityId && candidate.getFlags().getAsInt("DCD.UID")==data.dossierUID) {bro=candidate;break;}
            if(bro!=null) view=D.Characters.capture(bro);
        }
        if(view==null) return [];
        local id=data.counterId,definition=definitions[id],value=null,unit="",scope="";
        if(id=="daily_wage" || id=="daily_provisions") {
            local upkeep=this.currentUpkeep(bro);
            value=id=="daily_wage" ? upkeep.DailyWage : upkeep.DailyProvisions;
            unit=id=="daily_wage" ? " crowns per day" : " provisions per day";
            scope="Current requirement; this is not a historical total paid or consumed.";
        } else {
            value=id=="days" ? view.DaysWithCompany : view.Counters[id];
            if(memorial) scope="Final record for this fallen brother.";
            if(former) scope="Record at departure.";
        }
        local number=value==value.tointeger() ? value.tointeger().tostring() : value.tostring();
        local result=[{id=1,type="title",text=definition.Name},{id=2,type="text",text=number+unit},
            {id=3,type="description",text=definition.Meaning}];
        if(scope.len()>0) result.push({id=4,type="text",text=scope});
        return result;
    }
};

// MSU supplies the native tooltip presentation. Resolve current campaign data on
// hover rather than trusting a stale browser payload across brother/save changes.
::DynamicCharacterDossier.Mod.Tooltips.setTooltips({
    DossierEntry = ::MSU.Class.CustomTooltip(function(data) {
        return [{id=1,type="title",text="Dossier"},{id=2,type="description",
            text="Milestones and memories. Alt+D."}];
    }),
    Milestone = ::MSU.Class.CustomTooltip(function(data) {
        local D=::DynamicCharacterDossier,U=D.UI;
        if (D.Loading || typeof data!="table" || !("milestoneId" in data) || typeof data.milestoneId!="string"
            || !("Flags" in ::World) || ::World.Flags==null || !("State" in ::World) || D.Characters.unwrap(::World.State)==null) return [];
        local view=U.tooltipView(data);
        if(view==null) return [];
        local milestones=view.MilestoneList;
        foreach(m in milestones) {
            if (m.ID!=data.milestoneId) continue;
            local result=[{id=1,type="title",text=U.plainText(m.Name)},
                {id=2,type="description",text=U.plainText(m.Description)}];
            if("IconFrame" in m)result.insert(1,{id=13,type="description",text=U.plainText(m.Class)});
            if("FlavorText" in m && m.FlavorText.len()>0)
                result.push({id=12,type="description",text=U.plainText(m.FlavorText)});
            local archived="memorialUID" in data || "formerUID" in data;
            local effects="Distinctions" in view ? view.Distinctions : null;
            if("Distinctions" in D) {
                local reward=D.Distinctions.definition(m.ID);
                local presented=reward!=null && !("Provider" in reward);
                if(reward!=null && !presented && effects!=null)
                    foreach(medal in effects.Medals)if(medal.ID==m.ID){presented=true;break;}
                if(presented) {
                    local pending=null;
                    if(!archived && effects!=null && effects.Locked && effects.PendingAfterBattle)
                        foreach(medal in effects.Medals)if(medal.ID==m.ID && !medal.EffectivePassive)pending=medal;
                    if(pending!=null) {
                        result.push({id=30,type="text",text="[b]In battle[/b]"+(!effects.EffectsEnabled ? ": inactive":pending.FamilyPassiveID!=null ? ": "+U.plainText(pending.FamilyPassiveName):": none")});
                        if(effects.EffectsEnabled && pending.FamilyPassiveID!=null)
                            result.push({id=31,type="text",icon="ui/icons/special.png",text=U.statText(U.benefitText(pending.FamilyPassiveID))});
                        if(effects.EffectsEnabled && effects.ActiveID!=null) {
                            local selected=D.Distinctions.definition(effects.ActiveID);
                            if(selected!=null && selected.Group==reward.Group)
                                result.push({id=32,type="text",icon="ui/icons/special.png",text="[b]When active[/b]  "+U.statText(U.benefitText(effects.ActiveID,true))});
                        }
                        result.push({id=33,type="line"});
                        result.push({id=34,type="text",text="[b]After battle[/b]"});
                    }
                    if(!("Provider" in reward || "Declarative" in reward) || reward.Passive.len()>0)
                        result.push({id=3,type="text",icon="ui/icons/special.png",text="[b]Always[/b]  "+U.statText(U.benefitText(m.ID))});
                    if(!("Provider" in reward || "Declarative" in reward) || reward.Active.len()>0)
                        result.push({id=4,type="text",icon="ui/icons/special.png",text="[b]When active[/b]  "+U.statText(U.benefitText(m.ID,true))});
                    if(archived)result.push({id=5,type="description",text="Past service; effects inactive."});
                    else if(effects!=null && !effects.EffectsEnabled)result.push({id=5,type="description",text="Effects disabled."});
                    if(D.Distinctions.Mythics.find(m.ID)!=null)
                        result.push({id=6,type="text",icon="ui/icons/perks.png",text="+1 perk point for his first Mythical distinction."});
                }
            }
            if("Benefit" in m && m.Benefit.len()>0)result.push({id=7,type="text",text=U.plainText(m.Benefit)});
            if("ProviderAvailable" in m && !m.ProviderAvailable)result.push({id=8,type="description",text="Reward provider unavailable."});
            local earlier=[];
            if(m.ProgressionFamily!=null)foreach(other in milestones)
                if(other.ProgressionFamily==m.ProgressionFamily && other.Rank<m.Rank)earlier.push(other);
            earlier.sort(function(a,b){return a.Rank<b.Rank ? -1:a.Rank>b.Rank ? 1:0;});
            if(earlier.len()>0) {
                result.push({id=9,type="line"});
                result.push({id=10,type="text",text="Earlier ranks"});
                foreach(i,other in earlier)result.push({id=20+i,type="text",icon=other.Icon,
                    text=U.plainText(other.Name)});
            }
            if(!archived && "PersonalDetails" in view && "Epithets" in view.PersonalDetails)
                foreach(choice in view.PersonalDetails.Epithets.Choices)if(choice.MilestoneID==m.ID)
                    result.push({id=11,type="description",text="Title: "+U.plainText(choice.Title)});
            return result;
        }
        return [];
    }),
    Memory = ::MSU.Class.CustomTooltip(function(data) {
        local U=::DynamicCharacterDossier.UI,view=U.tooltipView(data);
        if(view==null || !("historyIndex" in data) || !U.integral(data.historyIndex)
            || data.historyIndex>=view.History.len())return [];
        local entry=view.History[data.historyIndex],title="title" in entry.Data ? entry.Data.title : "Memory";
        local result=[{id=1,type="title",text=U.plainText(title)},
            {id=2,type="description",text=U.plainText(entry.Text)}];
        if("RelatedParticipants" in entry)foreach(i,person in entry.RelatedParticipants)
            if(person.UID!=view.UID)result.push({id=10+i,type="text",text=U.plainText(person.Name)});
        return result;
    }),
    Record = ::MSU.Class.CustomTooltip(function(data) {
        local U=::DynamicCharacterDossier.UI,view=U.tooltipView(data);
        return view==null ? []:[{id=1,type="title",text="Service"},{id=2,type="description",text=U.plainText(view.Summary)}];
    }),
    RecordDetail = ::MSU.Class.CustomTooltip(function(data) {
        local U=::DynamicCharacterDossier.UI;
        if(typeof data!="table" || !("detailId" in data) || typeof data.detailId!="string" || data.detailId.len()>256)return [];
        local view=U.tooltipView(data);
        if(view==null || !("PersonalDetails" in view))return [];
        local details=view.PersonalDetails,key=data.detailId;
        if(key.find("stat:")==0 && "Stats" in details) {
            local id=key.slice(5);
            foreach(stat in details.Stats)if(stat.ID==id) {
                local value=!("Value" in stat) || stat.Value==null ? "Not recorded":stat.Value.tostring();
                local rows=[{id=1,type="title",text=U.plainText(stat.Name)},{id=2,type="text",text=value},
                    {id=3,type="description",text=U.plainText(stat.Coverage)}];
                if(id=="current_permanent_injuries" && "CurrentPermanentInjuries" in view)
                    foreach(index,name in view.CurrentPermanentInjuries)rows.push({id=4+index,type="text",text=U.plainText(name)});
                return rows;
            }
        } else if(key=="best_battle") {
            local result=[{id=1,type="title",text="Best recorded battle"}];
            if(!("BestBattle" in details)) {
                result.push({id=2,type="description",text="Not recorded."});return result;
            }
            local best=details.BestBattle,outcomes={victory="Victory",withdrawal="Withdrawal",non_victory="No victory",unknown="Outcome unknown"};
            local outcome="Outcome" in best && best.Outcome in outcomes ? outcomes[best.Outcome]:outcomes.unknown;
            result.push({id=2,type="text",icon="ui/icons/kills.png",text=best.Kills+" credited kills"});
            result.push({id=3,type="text",text=best.Day==null ? "Date unknown":"Day "+best.Day});
            result.push({id=4,type="text",text=outcome+(best.Fatal ? " · Final battle":"")});
            if("Encounter" in best)result.push({id=5,type="description",text=U.plainText(best.Encounter)});
            result.push({id=6,type="description",text="Highest credited kills in one recorded battle. Earlier unrecorded battles are not reconstructed."});
            return result;
        } else if(key=="strongest_opponent" && "NotableKill" in view && view.NotableKill!=null) {
            local notable=view.NotableKill;
            return [{id=1,type="title",text="Strongest opponent"},{id=2,type="text",text=U.plainText(notable.enemy)},
                {id=3,type="description",text=notable.day==null ? "Native record; date unknown.":"Day "+notable.day}];
        } else if(key=="lasting_injuries" && "CurrentPermanentInjuries" in view) {
            local rows=[{id=1,type="title",text=("Former" in view && view.Former) || ("Memorial" in view && view.Memorial) ? "Final lasting injuries":"Current lasting injuries"}];
            foreach(index,name in view.CurrentPermanentInjuries)rows.push({id=index+2,type="text",text=U.plainText(name)});
            return rows;
        } else if(key=="recruitment" && "Recruitment" in details)
            return [{id=1,type="title",text="Joining the company"},{id=2,type="description",text=U.plainText(details.Recruitment)}];
        else if(key.find("extension:")==0 && "ExtensionRows" in details) {
            local id=key.slice(10);
            foreach(entry in details.ExtensionRows)if(entry.ID==id) {
                local rows=[{id=1,type="title",text=U.plainText(entry.Title)},
                    {id=2,type="description",text=U.plainText(entry.Text)},
                    {id=3,type="text",text=entry.Day==null ? "Date unknown":"Day "+entry.Day}];
                if(!entry.Enabled)rows.push({id=4,type="text",text="Benefit inactive."});
                if("Available" in entry && !entry.Available)rows.push({id=5,type="description",text="Provider unavailable."});
                return rows;
            }
        }
        return [];
    }),
    Counter = ::MSU.Class.CustomTooltip(function(data) {
        return ::DynamicCharacterDossier.UI.counterTooltip(data);
    }),
    // Retired presentation ID: in-flight requests from an old screen get no
    // aggregate metadata. Mechanical totals remain pure internal calculations.
    Bonuses = ::MSU.Class.CustomTooltip(function(data) {return [];})
});
::DynamicCharacterDossier.MH.hook("scripts/ui/global/data_helper",function(q) {
    q.convertEntityToUIData = @(__original) function(entity,activeEntity) {
        local result=__original(entity,activeEntity);
        if (!::DynamicCharacterDossier.Loading && ::DynamicCharacterDossier.Characters.active(entity)) {
            result.dossier <- ::DynamicCharacterDossier.Personalization.project(entity);
            if (!("DCDUIPayloadLogged" in entity.m) || !entity.m.DCDUIPayloadLogged) {
                entity.m.DCDUIPayloadLogged <- true;
                ::logInfo("[DCD] UI_DATA uid="+result.dossier.UID+" entries="+result.dossier.History.len());
            }
        }
        return result;
    };
});
// Factories load before the renderer installs them. No module loader or build step.
::Hooks.registerJS("ui/mods/dynamic_character_dossier/dismissal.js");
::Hooks.registerJS("ui/mods/dynamic_character_dossier/character_screen.js");
::Hooks.registerJS("ui/mods/dynamic_character_dossier/dossier_actions.js");
::Hooks.registerJS("ui/mods/dynamic_character_dossier/dossier_chronicle.js");
::Hooks.registerJS("ui/mods/dynamic_character_dossier/dossier.js");
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/dossier.css");
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/button_sizes.css");
