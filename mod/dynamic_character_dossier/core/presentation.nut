// Deterministic views of structured facts. Nothing here is canonical save data.
::DynamicCharacterDossier.Presentation <- {
    plural = function(n,one,many) { return n+" "+(n==1 ? one : many); },
    // Public record() accepts flat scalar data for any type. Presentation must
    // not assume that a consumer supplied our internal type-specific fields.
    textField = function(data,key,fallback="") {
        return key in data && typeof data[key]=="string" && data[key].len()>0 ? data[key] : fallback;
    },
    signature = function(d) {
        if(!("Milestones" in d)) return "";
        if("beyond_the_last_tale" in d.Milestones)return "He had rejected the ending written by the nameless chronicler.";
        local deeds=[
            ["leviathans_bane","He survived the company's victory over the Kraken."],
            ["the_unbroken_line","He survived the company's victory at the Black Monolith."],
            ["lorebreaker","He survived the company's victory in the Sunken Library."],
            ["winters_bane","He survived the company's victory over the Ijirok."]
        ];
        local selected=null,latest=-1;
        foreach(item in deeds) if(item[0] in d.Milestones) {
            local day=d.Milestones[item[0]],known=typeof day=="integer" && day>0 ? day : -1;
            if(selected==null || known>latest) {selected=item[1];latest=known;}
        }
        if(selected!=null) return selected;
        foreach(item in [
            ["arena_legend","His fifty victories made him a legend of the arena."],
            ["deaths_companion","He claimed two hundred kills."],
            ["battle_hardened_100","He survived a hundred battles with the company."],
            ["company_relic","He served the company for two hundred and fifty days."],
            ["champion_hunter","Five enemy champions have fallen at his hand."],
            ["arena_champion","He claimed twenty-five victories on the arena sand."],
            ["twice_born","Three times he was struck down, and three times he returned."],
            ["survivor","He was once struck down, but lived to return to the company."]
        ]) if(item[0] in d.Milestones) return item[1];
        return "";
    },
    summary = function(d) {
        local c=d.Counters,days=d.DaysWithCompany,name=d.Name,text="",closed="Death" in d || "Departure" in d;
        if("Departure" in d) {
            text=name+(d.Departure.Kind=="dismissed" ? " was dismissed on Day " : " left the company on Day ")+d.Departure.Day+" after "+this.plural(days,"day","days")+" with the company.";
        } else if("Death" in d) {
            text=name+(d.Death.Kind=="missing" ? " went missing on Day " : " fell on Day ")+d.Death.Day+" after "+this.plural(days,"day","days")+" with the company.";
        } else text=days==0 ? name+" has just joined the company." : name+" has served for "+this.plural(days,"day","days")+".";
        local recruitment="Recruitment" in d ? d.Recruitment:null;
        if(recruitment!=null) {
            if(recruitment.Kind=="settlement" && recruitment.Settlement.len()>0)text+=" He joined at "+recruitment.Settlement+".";
            else if(recruitment.Kind=="event" && recruitment.Title.len()>0)text+=" He joined during "+recruitment.Title+".";
            else if(recruitment.Kind=="starting_company")text+=" He was a founding member.";
        }
        if(c.battles>0)text+=" "+(closed ? "He fought in ":"He has fought in ")+this.plural(c.battles,"battle","battles")+
            (c.kills>0 ? " and claimed "+this.plural(c.kills,"kill","kills"):" without a credited kill")+".";
        else {
            text+=closed ? " No battles with the company were recorded.":" No battles with the company have been recorded.";
            text+=c.kills>0 ? " "+(closed ? "He claimed ":"He has claimed ")+this.plural(c.kills,"kill","kills")+".":
                (closed ? " No kills were credited.":" No kills have been credited.");
        }
        if("Imported" in d && d.Imported)text+=" Totals include earlier service; detailed records begin on Day "+d.TrackingDay+".";
        local current="CurrentPermanentInjuries" in d ? d.CurrentPermanentInjuries.len():null,
            historical="PermanentInjuryIDs" in d ? d.PermanentInjuryIDs.len():0;
        if(current!=null && current>0)text+=closed ? " He bore "+this.plural(current,"lasting injury","lasting injuries")+" at the last recorded inspection.":" He bears "+this.plural(current,"lasting injury","lasting injuries")+".";
        if(current!=null && historical>current)text+=" Earlier lasting wounds are also recorded; some were no longer present at the last inspection.";
        local deed=this.signature(d);if(deed.len()>0)text+=" "+deed;
        else if(d.NotableKill!=null)text+=" His strongest recorded opponent was "+d.NotableKill.enemy+".";
        if("Retirement" in ::DynamicCharacterDossier) {
            local personal=::DynamicCharacterDossier.Retirement.personalMemory(d);
            if(personal!=null)text+=" "+personal.Summary;
        }
        return text;
    },
    category = function(entry) {
        local type=entry.Type, d=entry.Data;
        if(type=="captain_note" && "DCDOwnedNote" in entry && entry.DCDOwnedNote==true) return "notes";
        if("category" in d && ["battles","injuries","events","milestones"].find(d.category)!=null) return d.category;
        if(type=="milestone") return "milestones";
        if(type=="permanent_injury" || type=="existing_permanent_injury" || type=="unrecorded_permanent_injury" || type=="bodily_recovery") return "injuries";
        if(["death","first_battle","first_victory","first_retreat","first_kill","first_observed_kill","notable_kill","champion_kill","struck_down_survived","recovery_again","battle_episode"].find(type)!=null) return "battles";
        return "events";
    },
    categories = function(entry) {
        local result=[this.category(entry)];
        if(entry.Type=="battle_episode" && this.textField(entry.Data,"injury").len()>0 && result.find("injuries")==null) result.push("injuries");
        return result;
    },
    episodeText = function(d) {
        local clauses=[];
        if("personalKills" in d && typeof d.personalKills=="integer" && d.personalKills>0) clauses.push("claimed "+this.plural(d.personalKills,"kill","kills"));
        local champion=this.textField(d,"champion");
        if(champion.len()>0) clauses.push(this.championText(champion,false));
        if(this.textField(d,"injury").len()>0) {
            local wound=this.describe({Type="permanent_injury",Data=d});
            clauses.push(wound.slice(0,1).tolower()+wound.slice(1,wound.len()-1));
        }
        if("recovered" in d && d.recovered==true) clauses.push("was struck down but lived to return");
        if(clauses.len()==0) return "Stood in a battle that would be remembered.";
        local text=clauses[0];
        for(local i=1;i<clauses.len();i++) text+=(i==clauses.len()-1 ? " and " : ", ")+clauses[i];
        return text.slice(0,1).toupper()+text.slice(1)+".";
    },
    championText = function(enemy, sentence=true) {
        local generic=["", "champion", "a champion", "an enemy champion", "the champion"];
        local text=generic.find(enemy.tolower())!=null ? "slew an enemy champion" : "slew the champion "+enemy;
        return sentence ? text.slice(0,1).toupper()+text.slice(1)+"." : text;
    },
    describe = function(entry) {
        local d=entry.Data, enemy=this.textField(d,"enemy"), injuryName=this.textField(d,"name");
        switch(entry.Type) {
            case "narrative_outcome": return this.textField(d,"text");
            case "captain_note": return this.textField(d,"text","Captain's note.");
            case "name_changed":
                local before=this.textField(d,"oldName"),after=this.textField(d,"newName");
                if(before.len()==0 || after.len()==0) return this.textField(d,"text","His name changed.");
                local oldTitle=this.textField(d,"oldTitle"),newTitle=this.textField(d,"newTitle");
                before+=(oldTitle.len()>0 ? " "+oldTitle : "");after+=(newTitle.len()>0 ? " "+newTitle : "");
                local renamed="From this day, "+before+" was known as "+after+".";
                return renamed.len()<=::DynamicCharacterDossier.Store.TextLimit ? renamed
                    : this.textField(d,"text","The captain changed his name or title.");
            case "battle_episode": return this.episodeText(d);
            case "legendary_deed":
                switch(this.textField(d,"milestone")) {
                    case "leviathans_bane": return "Survived the company's victory over the Kraken.";
                    case "the_unbroken_line": return "Survived the company's victory at the Black Monolith.";
                    case "lorebreaker": return "Survived the company's victory in the Sunken Library.";
                    case "winters_bane": return "Survived the company's victory over the Ijirok.";
                }
                return "Shared in a deed that would be remembered.";
            case "notable_battle":
                if("personalKills" in d && typeof d.personalKills=="integer" && d.personalKills>0)
                    return "Claimed "+this.plural(d.personalKills,"kill","kills")+" in a single battle.";
                return "Stood in a battle that would be remembered.";
            case "death":
                local cause=this.textField(d,"cause");
                if(cause=="Left to die") return "Was left behind after the company withdrew.";
                if(cause=="Left behind after defeat") return "Was left behind after the company's defeat.";
                if(cause=="Killed in battle") return "Fell in battle.";
                if(cause=="" || cause=="unknown") return this.textField(d,"kind")=="other" ? "His life ended." : "Fell in battle.";
                return cause+(cause.slice(cause.len()-1)=="." ? "" : ".");
            case "recruited": return "Joined the company.";
            case "dismissed": return "Was dismissed from the company.";
            case "tracking_started": return "His story continues with the company.";
            case "first_battle": return "imported" in d && typeof d.imported=="bool" && !d.imported ? "Fought his first battle with the company." : "Faced battle beside the company.";
            case "first_victory": return "imported" in d && typeof d.imported=="bool" && !d.imported ? "Shared in his first victory with the company." : "Shared in a victory with the company.";
            case "first_retreat": return "Withdrew from battle and lived to fight another day.";
            case "first_kill": return enemy.len()>0 ? "Claimed his first kill: "+enemy+"." : "Claimed his first kill.";
            case "first_observed_kill": return enemy.len()>0 ? "First kill recorded in this chronicle: "+enemy+"." : "First kill recorded in this chronicle.";
            case "notable_kill": return enemy.len()>0 ? "Vanquished "+enemy+", his strongest opponent to date." : "Vanquished his strongest opponent to date.";
            case "champion_kill": return this.championText(enemy);
            case "struck_down_survived": return "Was struck down, but lived to return to the company.";
            case "recovery_again": return "Was struck down again, but lived to return to the company.";
            case "permanent_injury":
                switch(this.textField(d,"injury")) {
                    case "injury.missing_eye": return "Lost an eye.";
                    case "injury.missing_finger": return "Lost a finger.";
                    case "injury.missing_nose": return "Lost his nose.";
                    case "injury.missing_ear": return "Lost an ear.";
                    case "injury.missing_hand": return "Lost a hand.";
                }
                return injuryName.len()>0 ? "Suffered a lasting injury: "+injuryName+"." : "Suffered a lasting injury.";
            case "existing_permanent_injury":
            case "unrecorded_permanent_injury": return (injuryName.len()>0 ? "An old wound: "+injuryName+"." : "Carried an old wound.")+" Injury date unknown.";
            case "bodily_recovery": return this.textField(d,"text");
            case "narrative_event":
                local authored=this.textField(d,"text");
                if(authored.len()>0) return authored;
                local event=this.textField(d,"event"), choice=this.textField(d,"choice");
                return event.len()>0 && choice.len()>0 ? event+": "+choice+"." : "Played a part in the company's story.";
            case "milestone":
                local def=::DynamicCharacterDossier.Milestones.definition(this.textField(d,"milestone"));
                if(def==null) return "Reached a milestone.";
                if(def.metric=="kills") return def.threshold==1 ? "Claimed his first kill." : "Claimed his "+def.threshold+"th kill.";
                if(def.metric=="battles") return def.threshold==1 ? "Survived his first battle with the company." : "Survived his "+def.threshold+"th battle with the company.";
                if(def.metric=="days") return "Marked "+def.threshold+" days with the company.";
                if(def.metric=="arena_victories") return def.threshold==1 ? "Won his first arena fight." : "Claimed his "+def.threshold+"th arena victory.";
                if(def.metric=="champions") return "Claimed the lives of five enemy champions.";
                if(def.id=="iron_remains") return "Endured his third lasting injury.";
                if(def.metric=="permanent") return def.threshold==1 ? "Came to bear a lasting injury." : "Came to bear more than one lasting injury.";
                if(def.id=="twice_born") return "Returned from death's door for the third time.";
                if(def.metric=="company_retreats") return "Withdrew with the company for the third time.";
                if(def.metric=="undead_battles") return "Faced the undead in ten battles.";
                if(def.id=="orcslayer") return enemy.len()>0 ? "Slew "+enemy+", earning the name of Orcslayer." : "Earned the name of Orcslayer.";
                if(def.id=="beast_hunter") return enemy.len()>0 ? "Brought down "+enemy+", a terror of the wilds." : "Brought down a terror of the wilds.";
                if(def.id=="champions_bane") return enemy.len()>0 ? "Ended the champion "+enemy+"'s renown." : "Ended an enemy champion's renown.";
                return def.description+(def.description.len()>0 && def.description.slice(def.description.len()-1)=="." ? "" : ".");
            default: return this.textField(d,"text",entry.Type);
        }
    },
    // A chronicle records a life in short sentences, not counter labels.
    // Prefer an intact opening paragraph to a generic label. Never cut a
    // sentence or infer a deed from prose; the complete account stays on hover.
    brief = function(entry) {
        local d=entry.Data;
        if(["vanilla_event","narrative_event","narrative_outcome"].find(entry.Type)!=null) {
            local text=this.textField(d,"text"),title=this.textField(d,"title");
            if(text.len()>0 && text.len()<=240)return text;
            local end=text.find("\n\n");
            if(end!=null && end>0 && end<=240) {
                local opening=text.slice(0,end),last=opening.slice(opening.len()-1);
                if(last=="." || last=="!" || last=="?"
                    || last=="\"" && opening.len()>1 && [".","!","?"].find(opening.slice(opening.len()-2,opening.len()-1))!=null)
                    return opening;
            }
            if(title.len()>0)return title;
            if(text.len()>240)return "A shared memory.";
        }
        if(entry.Type=="recruited" && "Text" in entry && entry.Text.len()<=240)return entry.Text;
        return this.describe(entry);
    },
    decorate = function(d) {
        d.Summary <- this.summary(d);
        foreach(entry in d.History) {
            entry.Text <- entry.Type=="recruited" && "Recruitment" in d && "Recruitment" in ::DynamicCharacterDossier
                ? ::DynamicCharacterDossier.Recruitment.describe(d.Recruitment):this.describe(entry);
            entry.BriefText <- this.brief(entry);
            entry.Category <- this.category(entry);
            entry.Categories <- this.categories(entry);
            if(entry.Type=="narrative_outcome" && "StoryData" in d)foreach(row in d.StoryData.Outcomes)
                if(row.Outcome.Event==this.textField(entry.Data,"event") && row.Outcome.Choice==this.textField(entry.Data,"choice")
                    && row.Outcome.Instance==this.textField(entry.Data,"instance"))entry.RelatedParticipants <- ::DynamicCharacterDossier.Store.copy(row.Outcome.Participants);
        }
        // Links refer only to retained rows belonging to this exact dossier.
        // No second history or inferred missing beginning is manufactured.
        local families={};
        foreach(i,entry in d.History)if(entry.Type=="vanilla_event" && "family" in entry.Data
            && typeof entry.Data.family=="string" && entry.Data.family.len()>0) {
            local family=entry.Data.family;
            if(!(family in families))families[family] <- [];
            families[family].push(i);
        }
        foreach(family,indices in families)if(indices.len()>1)foreach(index in indices) {
            local entry=d.History[index];entry.RelatedHistory <- [];
            foreach(other in indices)if(other!=index)entry.RelatedHistory.push(other);
            entry.StoryFamily <- family;
        }
        return d;
    },
    // Caller supplies a detached capture, never actor/archive-owned state.
    // Living and memorial hosts share the same ranked-medal and prose contract.
    prepare = function(d) {
        local M=::DynamicCharacterDossier.Milestones;
        d.MilestoneList <- M.list(d);
        d.DisplayMilestones <- M.displayList(d.MilestoneList);
        return this.decorate(d);
    }
};
