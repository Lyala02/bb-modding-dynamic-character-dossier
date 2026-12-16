// Native effects always run exactly through their original callback. Owned data
// is staged only after a supported successful outcome, never from prose or fire().
local D=::DynamicCharacterDossier;
D.VanillaRuntime <- {
    Setting=null,Sequence=0,
    Stats=["MeleeSkill","MeleeDefense","Bravery","Initiative","Stamina","Hitpoints"],
    Labels={MeleeSkill="Melee Skill",MeleeDefense="Melee Defence",Bravery="Resolve",Initiative="Initiative",Stamina="Maximum Fatigue",Hitpoints="Hitpoints"},
    enabled=function(){return this.Setting==null || this.Setting.getValue();},
    ready=function(){local D=::DynamicCharacterDossier;return this.enabled() && !D.Loading && D.Personalization.ready()
        && !("Tactical" in getroottable() && "isActive" in ::Tactical && ::Tactical.isActive());},
    gate=function(def) {
        if(def.Gate=="base")return true;
        if(!("DLC" in ::Const))return false;
        if(def.Gate=="without_unhold")return "Unhold" in ::Const.DLC && !::Const.DLC.Unhold;
        if(def.Gate=="warriors")return "Wildmen" in ::Const.DLC && ::Const.DLC.Wildmen;
        if(def.Gate=="desert")return "Desert" in ::Const.DLC && ::Const.DLC.Desert;
        if(def.Gate=="unhold")return "Unhold" in ::Const.DLC && ::Const.DLC.Unhold;
        if(!("Paladins" in ::Const.DLC) || !::Const.DLC.Paladins)return false;
        return def.Gate=="paladins" || (def.Gate=="oathtakers" && ::World.Assets.getOrigin().getID()=="scenario.paladins");
    },
    begin=function(event) {
        this.Sequence=this.Sequence>=2147483647 ? 1 : this.Sequence+1;
        event.m.DCDVanillaOccurrence <- {Epoch=::DynamicCharacterDossier.CampaignEpoch,Sequence=this.Sequence,Seen={},Accepted={},Choice=null};
    },
    bounded=function(value) {
        if(typeof value!="string")return "";
        // Native names may contain multibyte UTF-8. Never split a continuation.
        if(value.len()<=220)return value;
        local end=220;while(end>0 && (value[end]&192)==128)end--;
        return value.slice(0,end)+"...";
    },
    actor=function(event,field,allowTemporary=false) {
        local D=::DynamicCharacterDossier;
        if(!(field in event.m))return null;
        local bro=D.Characters.unwrap(event.m[field]);
        if(bro==null || !D.Characters.alive(bro) || (!allowTemporary && !D.Characters.active(bro)))return null;
        return bro;
    },
    capture=function(def,event) {
        local D=::DynamicCharacterDossier,result={Epoch=D.CampaignEpoch,Day=D.Characters.day(),Flags=::World.Flags,Roster=::World.getPlayerRoster(),State=D.Characters.unwrap(::World.State),Statistics=::World.Statistics,Stash=::World.Assets.getStash(),Actors=[],Items=null,Properties=null,Trained=null,Hitpoints=null};
        result.RosterOwner <- D.Characters.rosterOwner(result.Roster);
        if(def.Kind=="lesson") {
            local teacher=this.actor(event,def.Teacher),learner=this.actor(event,def.Learner);
            if(teacher==null || learner==null || teacher==learner)return null;
            result.Actors=[{Actor=teacher,UID=D.Characters.uid(teacher),ActorFlags=teacher.getFlags(),Data=D.Characters.get(teacher),Role="teacher"},{Actor=learner,UID=D.Characters.uid(learner),ActorFlags=learner.getFlags(),Data=D.Characters.get(learner),Role="learner"}];
            result.Properties={};foreach(stat in this.Stats)result.Properties[stat] <- learner.getBaseProperties()[stat];
            result.Trained=learner.getSkills().getSkillByID("effects.trained");
            result.Hitpoints=learner.getHitpoints();
        } else {
            local bro=this.actor(event,def.Actor,def.Kind=="recruit");if(bro==null)return null;
            result.Actors=[{Actor=bro,UID=def.Kind=="recruit" ? null : D.Characters.uid(bro),ActorFlags=bro.getFlags(),Data=def.Kind=="recruit" ? bro.m.DCDData : D.Characters.get(bro),Role=def.Kind=="craft" ? "crafter" : def.Kind=="find" ? "finder" : "recruit"}];
            if(def.Kind=="recruit") {if(D.Characters.active(bro))return null;}
            else result.Items=clone ::World.Assets.getStash().getItems();
        }
        return result;
    },
    consequence=function(def,event,before) {
        local D=::DynamicCharacterDossier;
        foreach(target in before.Actors)if(!D.Characters.active(target.Actor) || !target.Actor.isAlive()
            || (target.UID!=null && D.Characters.uid(target.Actor)!=target.UID))return null;
        if(def.Kind=="recruit")return "Joined the company as an apprentice.";
        if(def.Kind=="lesson") {
            local learner=before.Actors[1].Actor,changes=[];
            foreach(stat in this.Stats) {
                local delta=learner.getBaseProperties()[stat]-before.Properties[stat];
                if(delta>0)changes.push("+"+delta+" "+this.Labels[stat]);
            }
            if(def.ID=="anatomist") {
                local trained=learner.getSkills().getSkillByID("effects.trained");
                if(before.Trained!=null || trained==null || trained.m.Duration!=3 || trained.m.XPGainMult!=1.35
                    || !learner.getFlags().has("learnedFromAnatomist"))return null;
                return "Received three days of training with 35% additional experience gain.";
            }
            local flag=def.ID=="apprentice" ? "learned" : def.ID=="brawler" ? "brawler_teaches" : "learnedFromOathtaker";
            if(changes.len()==0 || !learner.getFlags().has(flag))return null;
            local text="Gained ";foreach(i,change in changes)text+=(i>0 ? ", " : "")+change;
            local loss=before.Hitpoints-learner.getHitpoints();
            if(loss>0)text+="; lost "+loss+" current Hitpoints during training";
            return this.bounded(text+".");
        }
        local added=[];
        foreach(item in ::World.Assets.getStash().getItems())if(item!=null && before.Items.find(item)==null)added.push(item);
        if(added.len()<1 || added.len()>(def.Kind=="craft" ? 1 : 2))return null;
        if(def.Kind=="craft" && added[0].getID()!=def.ItemID)return null;
        local text=def.Kind=="craft" ? "Crafted " : "Found ";
        foreach(i,item in added)text+=(i>0 ? " and " : "")+this.bounded(item.getName());
        return this.bounded(text+".");
    },
    // Adapter 1 probes the occurrence slot with "in" and does not read the
    // roster here. Adapter 2 reads roster, flags and stash before that slot.
    // Only this shared campaign-day prefix is the same predicate.
    sameCampaignDay=function(D,before) {
        return before!=null && this.ready() && before.Epoch==D.CampaignEpoch && before.Day==D.Characters.day();
    },
    run=function(def,outcome,event,original,context) {
        local D=::DynamicCharacterDossier,before=null,occurrence="DCDVanillaOccurrence" in event.m ? event.m.DCDVanillaOccurrence : null;
        // Consume this observed callback even while disabled. Re-entering its
        // screen after enabling must never replay an already displayed outcome.
        try {
            local first=occurrence!=null && occurrence.Epoch==D.CampaignEpoch && occurrence.Seen.len()==0;
            if(first)occurrence.Seen[outcome] <- true;
            if(first && this.ready() && this.gate(def))before=this.capture(def,event);
        }catch(e){::logWarning("[DCD] VANILLA capture rejected: "+e);}
        local result=original.call(context,event); // Native errors remain native errors.
        try {
            if(!this.sameCampaignDay(D,before)
                || !("DCDVanillaOccurrence" in event.m) || event.m.DCDVanillaOccurrence!=occurrence)return result;
            local consequence=this.consequence(def,event,before);if(consequence==null)return result;
            local staged=[];
            foreach(target in before.Actors) {
                local data=D.Characters.get(target.Actor),candidate=D.Store.copy(data),peer="",peerUID="";
                foreach(other in before.Actors)if(other.Actor!=target.Actor){peer=this.bounded(other.Actor.getName());peerUID=other.UID.tostring();}
                local text=target.Role=="teacher" ? "Taught "+peer+". "+consequence : target.Role=="learner" ? "Learned from "+peer+". "+consequence : consequence;
                D.VanillaMemories.accept(candidate,def.ID+":"+target.Role,before.Day,
                    {event=def.ID,outcome=outcome,role=target.Role,peer=peerUID,consequence=consequence,text=this.bounded(text),title=def.Title,category="events"});
                D.VanillaMemories.validate(candidate);
                staged.push({Actor=target.Actor,Before=data,After=candidate});
            }
            // The pilot's supported native consequence already proves an actual
            // successful lesson, including anatomist's exact temporary training.
            if(def.Kind=="lesson" && "Extensions" in D && D.Extensions.Frozen)
                D.Extensions.recordTeaching(staged[0].After,staged[1].After,before.Day,"native:"+def.EventID);
            foreach(target in staged){D.Store.validateSaved(target.After,target.Before.UID);if("Extensions" in D)D.Extensions.validateSaved(target.After);}
            if(!this.commitReady(before,staged,event,occurrence))return result;
            // Commit all actors before observer callbacks, preserving atomicity.
            foreach(target in staged)target.Actor.m.DCDData=target.After;
            foreach(target in staged)this.adoptCommitted(target);
            if(def.Kind=="recruit" && "CompanyHistory" in D)foreach(target in staged)D.CompanyHistory.nativeRecruit(target.Actor,def.EventID,def.Title,consequence);
            if("DistinctionRuntime" in D)D.DistinctionRuntime.Pending=true;
        }catch(e){::logWarning("[DCD] VANILLA outcome not recorded: "+e);}
        return result;
    },
    attach=function(event,def) {
        if(event.m.ID!=def.EventID)return;
        if(def.Adapter==2){this.attachNative(event,def);return;}
        if(def.Adapter!=1)return;
        foreach(screen in event.m.Screens) {
            if(def.Screens.find(screen.ID)==null)continue;
            local outcome=screen.ID,runtime=this,definition=def;
            if(def.Kind=="recruit") {
                if(screen.Options.len()<=def.Option)continue;
                local option=screen.Options[def.Option],original=option.getResult;
                option.getResult=function(nativeEvent){return runtime.run(definition,"accepted",nativeEvent,original,this);};
            } else {
                local original=screen.start;
                screen.start=function(nativeEvent){return runtime.run(definition,outcome,nativeEvent,original,this);};
            }
        }
    }
};

// These snapshots witness native effects. They never select, reward, retry or
// replace a native choice, and never credit unchanged whole-roster bystanders.
D.VanillaRuntime.SnapshotStats <- ["MeleeSkill","MeleeDefense","RangedSkill","RangedDefense","Bravery","Initiative","Stamina","Hitpoints","DailyWage"];
D.VanillaRuntime.skillNames <- function(bro) {
    local result={},mask=::Const.SkillType.Trait | ::Const.SkillType.Background;
    foreach(skill in bro.getSkills().getAllSkillsOfType(mask))result[skill.getID()] <- this.bounded(skill.getName());
    return result;
};
D.VanillaRuntime.nativeActor <- function(value) {
    local D=::DynamicCharacterDossier,bro=D.Characters.unwrap(value);
    if(bro==null || !D.Characters.alive(bro))return null;
    if(!D.Characters.active(bro)) {
        if(bro==null || !D.Characters.callable(bro,"getBaseProperties") || !D.Characters.callable(bro,"getLifetimeStats") || !D.Characters.callable(bro,"getFlags"))return null;
        local temporary=::World.getTemporaryRoster().getAll();if(temporary.find(bro)==null)return null;
    }
    return bro;
};
D.VanillaRuntime.nativeCapture <- function(def,event,screen) {
    local D=::DynamicCharacterDossier,result={Epoch=D.CampaignEpoch,Flags=::World.Flags,Roster=::World.getPlayerRoster(),State=D.Characters.unwrap(::World.State),Statistics=::World.Statistics,Stash=::World.Assets.getStash(),Day=D.Characters.day(),Actors=[],Items=clone ::World.Assets.getStash().getItems(),Former="FormerBrothers" in D ? D.FormerBrothers.current() : null},seen=[];
    result.RosterOwner <- D.Characters.rosterOwner(result.Roster);
    local add=function(bro,role,named) {
        if(bro==null || seen.find(bro)!=null)return;
        local active=D.Characters.active(bro),uid=active ? D.Characters.uid(bro) : null,props={};
        foreach(stat in D.VanillaRuntime.SnapshotStats)props[stat] <- bro.getBaseProperties()[stat];
        local flagValues={};foreach(flag in def.Flags)flagValues[flag] <- bro.getFlags().get(flag);
        local saved=active ? D.Characters.capture(bro,true) : null;
        if(saved!=null)saved.Level <- bro.getLevel();
        local target={Actor=bro,Role=role,Named=named,UID=uid,ActorFlags=bro.getFlags(),Active=active,Name=bro.getName(),Properties=props,Skills=D.VanillaRuntime.skillNames(bro),Background=bro.getBackground().getID(),Flags=flagValues,Snapshot=saved,Data=active ? bro.m.DCDData : null};
        if("Reviewed075" in def && def.ID=="jousting_tournament"){target.Injuries <- {};foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.Injury))target.Injuries[skill.getID()] <- true;}
        result.Actors.push(target);seen.push(bro);
    };
    foreach(field in def.RoleScreens[screen])if(field in event.m)add(this.nativeActor(event.m[field]),field.tolower(),true);
    if(def.ObserveGroup)foreach(bro in result.Roster.getAll())add(bro,"participant",false);
    return result.Actors.len()>0 ? result : null;
};
D.VanillaRuntime.nativeDelta <- function(def,target) {
    local bro=target.Actor,parts=[];
    if(!target.Active && ::DynamicCharacterDossier.Characters.active(bro))return "Joined the company.";
    if(!::DynamicCharacterDossier.Characters.active(bro))return null;
    foreach(stat in this.SnapshotStats) {
        local delta=bro.getBaseProperties()[stat]-target.Properties[stat];
        if(delta!=0)parts.push((delta>0 ? "+" : "")+delta+" "+(stat in this.Labels ? this.Labels[stat] : stat=="DailyWage" ? "daily wage" : stat=="RangedSkill" ? "Ranged Skill" : "Ranged Defence"));
    }
    local skills=this.skillNames(bro);
    foreach(id,name in skills)if(!(id in target.Skills) && id.slice(0,6)=="trait.")parts.push("Gained "+name);
    foreach(id,name in target.Skills)if(!(id in skills) && id.slice(0,6)=="trait.")parts.push("Lost "+name);
    if(bro.getBackground().getID()!=target.Background)parts.push("Became "+bro.getBackground().getName());
    foreach(flag,value in target.Flags)if(bro.getFlags().get(flag)!=value) {
        parts.push(flag=="convincedToStayWithCompany" ? "Agreed to stay with the company"
            : flag=="aging_preview" ? "Reflected on growing older"
            : def.RecordReflection ? "Completed a personal reflection" : "Completed this personal story stage");
    }
    local text="";foreach(i,part in parts)text+=(i>0 ? "; " : "")+part;
    return text.len()==0 ? null : this.bounded(text+".");
};
D.VanillaRuntime.nativeFields <- function(def,screen,choice,target,before,consequence) {
    local peers="";
    foreach(other in before.Actors)if(other.Actor!=target.Actor && other.Named && other.UID!=null)
        peers+=(peers.len()>0 ? ", " : "")+other.UID+": "+other.Name;
    local outcome=screen+":"+def.Stage+(choice==null ? "" : ":choice"+(choice+1));
    // Choice identity remains in outcome; presentation contains the observed
    // consequence, never a numbered UI option or native callback metadata.
    local text=consequence;
    return {event=def.ID,outcome=outcome,role=target.Role,peer=this.bounded(peers),consequence=this.bounded(consequence),text=this.bounded(text),title=def.Title,family=def.Family};
};
D.VanillaRuntime.nativeDeparture <- function(def,target,fields,before) {
    local D=::DynamicCharacterDossier;
    if(target.Snapshot==null || def.Removal!="departure" || !("FormerArchive" in D) || !("FormerBrothers" in D))return null;
    // The reviewed native event callback and exact actor removal are both
    // required. Absence alone, a native obituary, or replacement UID is rejected.
    if(D.MemorialArchive.contains(D.Memorials.current(),target.UID)
        || D.FormerArchive.contains(D.FormerBrothers.current(),target.UID))return null;
    local saved=D.Store.copy(target.Snapshot);
    saved.FormerUID <- target.UID;saved.OriginalDossierUID <- target.UID;
    saved.Departure <- {Day=before.Day,Kind="native_event",Event=def.EventID,Outcome=fields.outcome};
    D.VanillaMemories.accept(saved,def.ID+":"+target.Role,before.Day,fields);
    return D.FormerArchive.validateSnapshot(saved);
};
// These six additions remember an actual attributable outcome, never a generic
// proposal, captain's wager, unchanged bystander or unrelated lasting delta.
local outcome075Text=function(runtime,def,screen,choice,event,target,before) {
    if(choice!=null || !::DynamicCharacterDossier.Characters.active(target.Actor))return null;
    local bro=target.Actor,p=bro.getBaseProperties(),skills=runtime.skillNames(bro);
    if(def.ID=="oathtakers_all_oaths_complete")return screen=="A" && p.Bravery-target.Properties.Bravery==1 ? "Fulfilled every oath of Young Anselm with the company. The accomplishment strengthened his Resolve by 1.":null;
    if(def.ID=="player_is_rich"){
        if(screen=="B" && p.DailyWage-target.Properties.DailyWage==4)return "Shared in the company's growing fortune: his daily wage permanently rose by 4 crowns.";
        if(screen=="C" && !("trait.greedy" in target.Skills) && "trait.greedy" in skills)return "Denied a share of the company's fortune, he became Greedy. Counting the captain's wealth changed how he valued his own service.";
        return null;
    }
    if(def.ID=="more_men")return screen=="G" && p.DailyWage-target.Properties.DailyWage==3 ? "Agreed to carry the burden of a smaller company for higher pay. His daily wage permanently rose by 3 crowns.":null;
    if(def.ID=="bowyer_crafts_masterwork" || def.ID=="houndmaster_tames_wolf"){
        if(!target.Named)return null;
        local expected=def.ID=="houndmaster_tames_wolf" && screen=="A" ? "accessory.warwolf" : def.ID=="bowyer_crafts_masterwork" && screen=="B" ? "weapon.masterwork_bow" : def.ID=="bowyer_crafts_masterwork" && screen=="C" ? "weapon.wonky_bow":null;
        if(expected==null)return null;
        foreach(item in ::World.Assets.getStash().getItems())if(item!=null && before.Items.find(item)==null && item.getID()==expected)
            return def.ID=="houndmaster_tames_wolf" ? "Tamed a wild wolf and brought it into the company's care. The beast stayed when he called."
                : screen=="B" ? "Made a masterwork bow for the company, marked with his own name. Years at the bowyer's bench had found their answer."
                : "Tried to make a masterwork bow for the company. The finished bow was wonky; it bore his name all the same.";
        return null;
    }
    if(def.ID=="jousting_tournament" && target.Named && "Jouster" in event.m && event.m.Jouster==bro){
        if(screen=="WinNobet" || screen=="WinBet")return "Entered the lists and won the jousting tournament. For a day, the stands shouted his name.";
        if(screen=="LoseNobet" || screen=="LoseBet")foreach(skill in bro.getSkills().getAllSkillsOfType(::Const.SkillType.Injury))if(!(skill.getID() in target.Injuries))return runtime.bounded("Lost his joust and suffered "+skill.getName()+" in the lists. He left the field to the sound of splintered lances.");
    }
    return null;
};
D.VanillaRuntime.outcome075 <- function(def,screen,choice,event,target,before) {
    return outcome075Text(this,def,screen,choice,event,target,before);
};
D.VanillaRuntime.runNative <- function(def,screen,choice,event,original,context) {
    local D=::DynamicCharacterDossier,before=null,occurrence="DCDVanillaOccurrence" in event.m ? event.m.DCDVanillaOccurrence : null,token=screen+(choice==null ? ":start" : ":choice"+choice),selected=null;
    try {
        if(occurrence!=null && occurrence.Epoch==D.CampaignEpoch && !(token in occurrence.Seen)) {
            occurrence.Seen[token] <- true;
            if(choice!=null)occurrence.Choice <- {Screen=screen,Index=choice};
            selected=choice!=null ? choice : occurrence.Choice==null ? null : occurrence.Choice.Index;
            if(this.ready() && this.gate(def))before=this.nativeCapture(def,event,screen);
        }
    }catch(e){::logWarning("[DCD] VANILLA capture rejected: "+e);}
    local result=original.call(context,event);
    try {
        if(!this.sameCampaignDay(D,before)
            || before.Flags!=::World.Flags || !D.Characters.sameRosterOwner(before.RosterOwner,D.Characters.rosterOwner(::World.getPlayerRoster()))
            || before.State!=D.Characters.unwrap(::World.State) || before.Statistics!=::World.Statistics
            || before.Stash!=::World.Assets.getStash()
            || event.m.DCDVanillaOccurrence!=occurrence)return result;
        local effects=[],departures=[],any=false;
        foreach(target in before.Actors) {
            if(target.Actor.getFlags()!=target.ActorFlags || (target.UID!=null && D.Characters.savedUID(target.Actor.getFlags())!=target.UID))return result;
            if(target.Active && target.Actor.m.DCDData!=target.Data)return result;
            local delta=this.nativeDelta(def,target),removed=target.Active && !D.Characters.active(target.Actor);
            if(delta!=null || removed)any=true;
            effects.push({Target=target,Delta=delta,Removed=removed});
        }
        local itemChanges=[];
        foreach(item in ::World.Assets.getStash().getItems())if(item!=null && before.Items.find(item)==null)itemChanges.push("Company gained "+this.bounded(item.getName()));
        foreach(item in before.Items)if(item!=null && ::World.Assets.getStash().getItems().find(item)==null)itemChanges.push("Company used or lost "+this.bounded(item.getName()));
        local itemText="";foreach(i,change in itemChanges)itemText+=(i>0 ? "; " : "")+change;
        if(itemChanges.len()>0)any=true;
        local terminal=choice!=null && result==0;
        // Native refusal/failure is recorded as the actual completed choice,
        // never as an earned lesson or invented stat/trait consequence.
        if(!any && !terminal && !("Reviewed075" in def))return result;
        local staged=[];
        foreach(effect in effects) {
            local target=effect.Target,uid=target.UID;
            if(uid==null && D.Characters.active(target.Actor))uid=D.Characters.uid(target.Actor);
            if(uid==null)continue;
            local key=uid.tostring()+":"+target.Role;
            // A later verified stage can have a different lasting consequence.
            // Only an unchanged terminal continuation is suppressed here; the
            // per-callback Seen token already prevents repeated observations.
            if(!("Reviewed075" in def) && ((key in occurrence.Accepted && !any) || (!target.Named && effect.Delta==null)))continue;
            if(effect.Removed && def.Removal=="obituary")continue; // verified obituary boundary owns this snapshot.
            if(!target.Active && !D.Characters.active(target.Actor))continue;
            local text=effect.Removed ? "Left the company after this encounter." : effect.Delta!=null ? effect.Delta
                : itemText.len()>0 ? this.bounded(itemText+".") : any ? "Was present when the matter was settled." : "The captain heard the proposal and gave his answer.";
            if("Reviewed075" in def){text=this.outcome075(def,screen,choice,event,target,before);if(text==null)continue;}
            if(!target.Active && D.Characters.active(target.Actor) && "CompanyHistory" in D)D.CompanyHistory.nativeRecruit(target.Actor,def.EventID,def.Title,text);
            local fields=this.nativeFields(def,screen,selected,target,before,text);
            if("Reviewed075" in def)fields.text=text;
            if(effect.Removed) {
                local saved=this.nativeDeparture(def,target,fields,before);if(saved!=null)departures.push({Snapshot=saved,Key=key});
            } else {
                local data=D.Characters.get(target.Actor),candidate=D.Store.copy(data);
                D.VanillaMemories.accept(candidate,def.ID+":"+target.Role,before.Day,fields);
                staged.push({Actor=target.Actor,Before=data,After=candidate,Key=key});
            }
        }
        local nextArchive=null;
        if(departures.len()>0) {
            if(D.FormerBrothers.current()!=before.Former)return result;
            nextArchive=D.Store.copy(before.Former);
            foreach(departure in departures)if(!D.FormerArchive.add(nextArchive,departure.Snapshot))return result;
        }
        this.stageTeaching(def,before,effects,staged);
        foreach(target in staged){D.Store.validateSaved(target.After,target.Before.UID);if("Extensions" in D)D.Extensions.validateSaved(target.After);}
        if(!this.commitReady(before,staged,event,occurrence))return result;
        if(nextArchive!=null && D.FormerBrothers.current()!=before.Former)return result;
        if(nextArchive!=null)::World.Statistics.m.DCDFormerArchive=nextArchive;
        foreach(target in staged){target.Actor.m.DCDData=target.After;occurrence.Accepted[target.Key] <- true;}
        foreach(departure in departures)occurrence.Accepted[departure.Key] <- true;
        foreach(target in staged)this.adoptCommitted(target);
        if("DistinctionRuntime" in D)D.DistinctionRuntime.Pending=true;
    }catch(e){::logWarning("[DCD] VANILLA outcome not recorded: "+e);}
    return result;
};
D.VanillaRuntime.attachNative <- function(event,def) {
    foreach(screen in event.m.Screens) {
        if(def.Screens.find(screen.ID)==null)continue;
        local runtime=this,definition=def,id=screen.ID,original=screen.start;
        screen.start=function(nativeEvent){return runtime.runNative(definition,id,null,nativeEvent,original,this);};
        foreach(index,option in screen.Options) {
            local native=option.getResult,selected=index;
            option.getResult=function(nativeEvent){return runtime.runNative(definition,id,selected,nativeEvent,native,this);};
        }
    }
};

foreach(def in D.VanillaCatalogue) {
    local definition=def;
    D.MH.hook(def.Path,function(q) {
        q.create = @(__original) function(){__original();::DynamicCharacterDossier.VanillaRuntime.attach(this,definition);};
        q.fire = @(__original) function(){::DynamicCharacterDossier.VanillaRuntime.begin(this);return __original();};
    });
}
local page=D.Mod.ModSettings.addPage("VanillaMemories","Life events");
D.VanillaRuntime.Setting=page.addBooleanSetting("Enabled",true,"Life events",
    "Remember curated native personal stories, lessons, transformations, recruitment and departure outcomes. Use a new campaign. Disabling preserves recorded stories and stops future observation.");

// Native lesson contributions use caller-owned staged actor data. Generic role
// labels and preparation flags have no authority to attest a completed lesson.
D.VanillaRuntime.commitReady <- function(before,staged,event,occurrence) {
    local D=::DynamicCharacterDossier;
    if(!this.ready() || before.Day!=D.Characters.day() || before.Epoch!=D.CampaignEpoch
        || before.Flags!=::World.Flags || !D.Characters.sameRosterOwner(before.RosterOwner,D.Characters.rosterOwner(::World.getPlayerRoster()))
        || before.State!=D.Characters.unwrap(::World.State) || before.Statistics!=::World.Statistics
        || before.Stash!=::World.Assets.getStash() || event.m.DCDVanillaOccurrence!=occurrence)return false;
    foreach(target in staged) {
        local captured=null;foreach(actor in before.Actors)if(actor.Actor==target.Actor){captured=actor;break;}
        if(captured==null || !D.Characters.active(target.Actor) || !D.Characters.alive(target.Actor)
            || target.Actor.getFlags()!=captured.ActorFlags || target.Actor.m.DCDData!=target.Before
            || (captured.UID!=null && captured.Data!=target.Before)
            || D.Characters.savedUID(captured.ActorFlags)!=target.Before.UID
            || (captured.UID!=null && captured.UID!=target.Before.UID))return false;
    }
    // Recheck direct candidate owners after all native membership/flag reads.
    foreach(target in staged) {
        local captured=null;foreach(actor in before.Actors)if(actor.Actor==target.Actor){captured=actor;break;}
        if(target.Actor.getFlags()!=captured.ActorFlags || !D.Characters.alive(target.Actor)
            || target.Actor.m.DCDData!=target.Before || D.Characters.savedUID(captured.ActorFlags)!=target.Before.UID)return false;
    }
    // Native actor/flag getters above may synchronously close the current
    // world, begin a load, or change the observation setting. Their admitted
    // data still belongs to the captured complete context, including its day.
    if(!this.ready() || before.Day!=D.Characters.day()
        || !D.Characters.sameRosterOwner(before.RosterOwner,D.Characters.rosterOwner(::World.getPlayerRoster())) || before.State!=D.Characters.unwrap(::World.State)
        || before.Stash!=::World.Assets.getStash())return false;
    return !D.Loading && before.Epoch==D.CampaignEpoch && before.Flags==::World.Flags
        && before.Statistics==::World.Statistics && event.m.DCDVanillaOccurrence==occurrence;
};
D.VanillaRuntime.adoptCommitted <- function(target) {
    local D=::DynamicCharacterDossier;
    if(!("ExtensionRuntime" in D) || !("adoptCommitted" in D.ExtensionRuntime))return;
    try {D.ExtensionRuntime.adoptCommitted(target.Actor,target.Before,target.After);}
    catch(e){::logWarning("[DCD] VANILLA committed notification rejected: "+e);}
};
D.VanillaRuntime.lessonBenefit <- function(def,target) {
    local properties=target.Actor.getBaseProperties();
    foreach(stat in this.SnapshotStats)if(stat!="DailyWage" && properties[stat]>target.Properties[stat])return true;
    // The actual successful education screen removes this exact hindrance;
    // a failed/refused lesson or unrelated trait transition cannot qualify.
    return def.ID=="education" && "trait.dumb" in target.Skills
        && !target.Actor.getSkills().hasSkill("trait.dumb");
};
D.VanillaRuntime.stageTeaching <- function(def,before,effects,staged) {
    local D=::DynamicCharacterDossier;
    if(!("Extensions" in D) || !D.Extensions.Frozen || !("Teaching" in def))return;
    local teacher=null;
    foreach(effect in effects)if(effect.Target.Role==def.Teaching.Teacher.tolower() && effect.Target.Named
        && effect.Target.Active && !effect.Removed){teacher=effect.Target;break;}
    if(teacher==null)return;
    local teacherStage=null;foreach(target in staged)if(target.Actor==teacher.Actor){teacherStage=target;break;}
    if(teacherStage==null)return;
    foreach(effect in effects) {
        local learner=effect.Target;
        if(learner.Actor==teacher.Actor || !learner.Active || effect.Removed || learner.UID==null
            || learner.UID==teacher.UID || effect.Delta==null
            || (def.Teaching.Learner!=null && learner.Role!=def.Teaching.Learner.tolower())
            || !this.lessonBenefit(def,learner))continue;
        local studentStage=null;foreach(target in staged)if(target.Actor==learner.Actor){studentStage=target;break;}
        if(studentStage==null || !D.Characters.active(teacher.Actor) || !D.Characters.alive(teacher.Actor)
            || !D.Characters.active(learner.Actor) || !D.Characters.alive(learner.Actor))continue;
        D.Extensions.recordTeaching(teacherStage.After,studentStage.After,before.Day,"native:"+def.EventID);
    }
};
// This reviewed native event names its teacher and permanently develops only
// actual eligible roster beneficiaries. Unchanged high-level bystanders do not
// become students, and native injury/exhaustion effects alone do not qualify.
foreach(def in D.VanillaCatalogue)if(def.ID=="combat_drill")def.Teaching <- {Teacher="Teacher",Learner=null};
