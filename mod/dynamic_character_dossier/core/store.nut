// Plain tables only. No actors, game globals or serializer handles in saved data.
::DynamicCharacterDossier.Store <- {
    Schema = 1,
    HistoryLimit = 256,
    FieldLimit = 8,
    FactTypeLimit = 256,
    IdentifierLimit = 64,
    TextLimit = 256,
    Maximum = 2147483647,
    Importance = {ordinary=0,notable=1,anchor=2},
    newData = function(uid, day, joinedDay, battles, kills, imported) {
        local data={
            Schema = this.Schema, UID = uid, JoinedDay = joinedDay, TrackingDay = day, Imported = imported,
            Counters = { battles=battles, kills=kills, victories=0, retreats=0, injuries=0, permanent_injuries=0, observed_battles=0, company_retreats=0, undead_battles=0, arena_victories=0 },
            Counts = {}, History = [], Narrative = {}, Milestones = {}, FirstKill = null, NotableKill = null,
            RetentionVersion = 1, AuthoredKeys = {}, Recruitment = null,
            LastCompletedBattles = battles, PermanentInjuryIDs = {}, MilestoneDetails = {}, Survivals = 0
        };
        if("Extensions" in ::DynamicCharacterDossier)::DynamicCharacterDossier.Extensions.ensure(data);
        if("Narrative" in ::DynamicCharacterDossier)data.StoryData <- ::DynamicCharacterDossier.Narrative.newData();
        if("StoryRewards" in ::DynamicCharacterDossier)data.StoryRewards <- ::DynamicCharacterDossier.StoryRewards.newData();
        return data;
    },
    copy = function(value) {
        if (typeof value == "table") { local r={}; foreach(k,v in value) r[k] <- this.copy(v); return r; }
        if (typeof value == "array") { local r=[]; foreach(v in value) r.push(this.copy(v)); return r; }
        return value;
    },
    validateFields = function(data) {
        if (typeof data != "table" || data.len() > this.FieldLimit) throw "Dossier entry needs a flat table of at most 8 fields";
        foreach(k,v in data) {
            if (typeof k != "string" || k.len() > this.IdentifierLimit) throw "Invalid dossier field name";
            local t=typeof v;
            if (t != "string" && t != "integer" && t != "float" && t != "bool" && t != "null") throw "Dossier fields must be scalar";
            if (t == "string" && v.len() > this.TextLimit) throw "Dossier field exceeds 256 characters";
            if (t == "float" && !(v==v && v>=-3.402823466e+38 && v<=3.402823466e+38)) throw "Dossier fields require finite native floats";
        }
    },
    builtInImportance = function(type,data) {
        if(["recruited","first_kill","struck_down_survived","legendary_deed","death"].find(type)!=null) return this.Importance.anchor;
        if(type=="first_battle" && "imported" in data && typeof data.imported=="bool" && data.imported==false) return this.Importance.anchor;
        if(["champion_kill","notable_battle","permanent_injury","recovery_again","first_retreat"].find(type)!=null) return this.Importance.notable;
        if(type=="milestone" && "milestone" in data && "Milestones" in ::DynamicCharacterDossier) {
            local M=::DynamicCharacterDossier.Milestones,id=data.milestone,def=M.definition(id);
            if(def!=null) {
                // Arena Legend is a career distinction, not a boss deed.
                if(["leviathans_bane","the_unbroken_line","lorebreaker","winters_bane"].find(id)!=null) return this.Importance.anchor;
                if(["Legendary","Mythical"].find(M.tier(id))!=null || id=="seasoned_killer" || id=="camp_mentor") return this.Importance.notable;
            }
        }
        return this.Importance.ordinary;
    },
    trim = function(d) {
        while(d.History.len()>this.HistoryLimit) {
            local selected=null,lowest=3;
            foreach(i,entry in d.History) {
                // The completed life must retain its ending, even with 256 anchors.
                if(entry.Type=="death") continue;
                if(entry.Importance<lowest) {selected=i;lowest=entry.Importance;if(lowest==0)break;}
            }
            if(selected==null) selected=0; // Invalid all-death input still obeys the cap.
            d.History.remove(selected);
        }
    },
    options = function(options) {
        if(options==null) return {};
        if(typeof options!="table") throw "Dossier record options need a table";
        foreach(k,v in options) if(["importance","source","dedupeKey"].find(k)==null) throw "Unknown dossier record option";
        if("importance" in options && (typeof options.importance!="string" || !(options.importance in this.Importance))) throw "Invalid memory importance";
        foreach(key in ["source","dedupeKey"]) if(key in options && (typeof options[key]!="string" || options[key].len()==0 || options[key].len()>this.IdentifierLimit)) throw "Memory source/key must contain 1..64 characters";
        if("dedupeKey" in options && !("source" in options)) throw "A dedupe key requires its author's source";
        return options;
    },
    // One validated envelope for recorded facts and composed presentation rows.
    // Construction has no counts, eligibility, dedupe or retention side effects.
    newEntry = function(type,data,day,importance=null) {
        if (typeof type != "string" || type.len() == 0 || type.len() > this.IdentifierLimit) throw "Invalid dossier entry type";
        if(day!=null && (typeof day!="integer" || day<1 || day>this.Maximum)) throw "Invalid dossier memory day";
        this.validateFields(data);
        if(type=="narrative_event" && (!("event" in data) || typeof data.event!="string" || !("choice" in data) || typeof data.choice!="string")) throw "Narrative entries require event and choice strings";
        if(importance==null) importance=this.builtInImportance(type,data);
        if(typeof importance!="integer" || importance<0 || importance>this.Importance.anchor) throw "Invalid memory importance";
        return {Type=type,Day=day,Data=this.copy(data),Importance=importance};
    },
    nextCount = function(d,type) {
        if(d.Counts.len()>this.FactTypeLimit || (!(type in d.Counts) && d.Counts.len()>=this.FactTypeLimit))
            throw "Dossier fact types exceed the bounded observer capacity";
        local count=type in d.Counts ? d.Counts[type] : 0;
        if(typeof count!="integer" || count<0 || count>=this.Maximum)throw "Dossier count exceeds the native signed range";
        return count+1;
    },
    record = function(d, type, data, day, options=null) {
        local entry=this.newEntry(type,data,day);
        options=this.options(options);
        local key=null;
        if("dedupeKey" in options) {
            key=options.source.len()+":"+options.source+options.dedupeKey;
            if("AuthoredKeys" in d && key in d.AuthoredKeys) return null;
        }
        local count=this.nextCount(d,type);
        if (type == "narrative_event") {
            if (!(data.event in d.Narrative)) d.Narrative[data.event] <- [];
            if (d.Narrative[data.event].find(data.choice) == null) d.Narrative[data.event].push(data.choice);
        }
        d.Counts[type] <- count;
        if("importance" in options) entry.Importance=this.Importance[options.importance];
        if(type=="permanent_injury" && this.count(d,type)==1 && this.count(d,"existing_permanent_injury")==0 && this.count(d,"unrecorded_permanent_injury")==0
            && (!("PermanentInjuryIDs" in d) || d.PermanentInjuryIDs.len()==0)) entry.Importance=this.Importance.anchor;
        if("source" in options) entry.Source <- options.source;
        if(key!=null) {
            d.AuthoredKeys[key] <- true;
        }
        d.History.push(entry);this.trim(d);
        return entry;
    },
    increment = function(d, metric, amount=1) {
        if (!(metric in d.Counters) || typeof amount != "integer" || amount < 0) throw "Unknown dossier counter or invalid increment";
        local current=d.Counters[metric];
        if(typeof current!="integer" || current<0 || amount>this.Maximum-current)throw "Dossier counter exceeds the native signed range";
        d.Counters[metric] += amount;
        return d.Counters[metric];
    },
    count = function(d, type) { return type in d.Counts ? d.Counts[type] : 0; },
    has = function(d, event, choice=null) {
        return event in d.Narrative && (choice == null || d.Narrative[event].find(choice) != null);
    },
    validateSaved = function(data,uid) {
        if(typeof uid!="integer" || uid<1 || uid>this.Maximum || typeof data!="table" || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=this.Schema
            || !("UID" in data) || typeof data.UID!="integer" || data.UID<1 || data.UID>this.Maximum || data.UID!=uid)
            throw "Unsupported or mismatched dossier schema/identity";
        if(!("History" in data) || typeof data.History!="array" || data.History.len()>this.HistoryLimit)throw "Invalid dossier history";
        if(!("RetentionVersion" in data) || data.RetentionVersion!=1 || !("MilestoneDetails" in data)
            || !("Survivals" in data) || !("PermanentInjuryIDs" in data))throw "Unsupported older dossier format; start a new campaign";
        foreach(key in ["Counters","Counts","Narrative","Milestones"])
            if(!(key in data) || typeof data[key]!="table")throw "Invalid saved dossier owner "+key;
        if(data.Counts.len()>this.FactTypeLimit)throw "Saved dossier fact types exceed the bounded observer capacity";
        foreach(owner in [data.Counters,data.Counts])foreach(key,value in owner)
            if(typeof key!="string" || typeof value!="integer" || value<0 || value>this.Maximum)throw "Invalid saved dossier total";
        foreach(key in ["battles","kills","victories","retreats","injuries","permanent_injuries","observed_battles","company_retreats","undead_battles","arena_victories"])
            if(!(key in data.Counters))throw "Missing saved dossier counter";
        foreach(event,choices in data.Narrative) {
            if(typeof event!="string" || typeof choices!="array")throw "Invalid saved narrative facts";
            foreach(choice in choices)if(typeof choice!="string")throw "Invalid saved narrative choice";
        }
        foreach(id,day in data.Milestones)
            if(typeof id!="string" || (day!=null && (typeof day!="integer" || day<1 || day>this.Maximum)))throw "Invalid saved milestone date";
        if("MilestoneDetails" in data) {
            if(typeof data.MilestoneDetails!="table")throw "Invalid saved milestone details";
            foreach(id,day in data.Milestones)
                if("Milestones" in ::DynamicCharacterDossier && ::DynamicCharacterDossier.Milestones.definition(id)!=null && !(id in data.MilestoneDetails))
                    throw "Missing saved milestone detail";
            foreach(id,detail in data.MilestoneDetails) {
                if(typeof id!="string" || typeof detail!="table" || !("day" in detail)
                    || (detail.day!=null && (typeof detail.day!="integer" || detail.day<1 || detail.day>this.Maximum))
                    || !("source" in detail) || typeof detail.source!="string" || !("Data" in detail))
                    throw "Invalid saved milestone detail";
                if(id in data.Milestones) {
                    if(detail.day!=data.Milestones[id])throw "Saved milestone detail differs from its award date";
                } else if("Milestones" in ::DynamicCharacterDossier && ::DynamicCharacterDossier.Milestones.definition(id)!=null)
                    throw "Known saved milestone detail is missing its award";
                this.validateFields(detail.Data);
            }
        }
        foreach(key in ["JoinedDay","TrackingDay"])if(key in data && (typeof data[key]!="integer" || data[key]<1 || data[key]>this.Maximum))throw "Invalid saved dossier day";
        foreach(key in ["LastCompletedBattles","LastServedDays","LastArenaWins","Survivals"])
            if(key in data && (typeof data[key]!="integer" || data[key]<0 || data[key]>this.Maximum))throw "Invalid saved dossier baseline";
        if("Imported" in data && typeof data.Imported!="bool")throw "Invalid saved dossier import marker";
        if("RetentionVersion" in data && (typeof data.RetentionVersion!="integer" || data.RetentionVersion!=1))throw "Unsupported saved dossier retention version";
        foreach(key in ["AuthoredKeys","PermanentInjuryIDs"])if(key in data) {
            if(typeof data[key]!="table")throw "Invalid saved dossier identities";
            foreach(id,value in data[key])if(typeof id!="string" || typeof value!="bool" || !value)throw "Invalid saved dossier identity marker";
        }
        foreach(key in ["FirstKill","NotableKill"])if(key in data && data[key]!=null) {
            local kill=data[key];
            if(typeof kill!="table" || !("enemy" in kill) || typeof kill.enemy!="string")throw "Invalid saved kill record";
            if("day" in kill && kill.day!=null && (typeof kill.day!="integer" || kill.day<1 || kill.day>this.Maximum))throw "Invalid saved kill day";
            foreach(marker in ["first_lifetime","imported"])if(marker in kill && typeof kill[marker]!="bool")throw "Invalid saved kill provenance";
            if("xp" in kill && (["integer","float"].find(typeof kill.xp)==null || kill.xp<0 || !(kill.xp==kill.xp && kill.xp<=3.402823466e+38)))throw "Invalid saved kill strength";
        }
        foreach(entry in data.History) {
            if(typeof entry!="table" || !("Type" in entry) || typeof entry.Type!="string" || entry.Type.len()==0 || entry.Type.len()>this.IdentifierLimit
                || !("Day" in entry) || (entry.Day!=null && (typeof entry.Day!="integer" || entry.Day<1 || entry.Day>this.Maximum)) || !("Data" in entry))
                throw "Invalid saved memory envelope";
            this.validateFields(entry.Data);
            if(!("Importance" in entry) || typeof entry.Importance!="integer" || entry.Importance<0 || entry.Importance>2)throw "Invalid saved memory importance";
            if("Source" in entry && (typeof entry.Source!="string" || entry.Source.len()==0 || entry.Source.len()>this.IdentifierLimit))throw "Invalid saved memory author";
        }
        if("Recruitment" in data && "Recruitment" in ::DynamicCharacterDossier)::DynamicCharacterDossier.Recruitment.validate(data.Recruitment);
        if("VanillaMemories" in ::DynamicCharacterDossier)::DynamicCharacterDossier.VanillaMemories.validate(data);
        if("Narrative" in ::DynamicCharacterDossier)::DynamicCharacterDossier.Narrative.validateSaved(data);
        if("StoryRewards" in ::DynamicCharacterDossier)::DynamicCharacterDossier.StoryRewards.validate(data);
        if("Extensions" in ::DynamicCharacterDossier) {
            if(!("Extensions" in data))throw "Unsupported earlier dossier format; start a new campaign";
            ::DynamicCharacterDossier.Extensions.validateSaved(data);
        }
        return data;
    },
    restore = function(data, uid) {
        this.validateSaved(data,uid);
        if("Records" in ::DynamicCharacterDossier) ::DynamicCharacterDossier.Records.validate(data);
        if("Distinctions" in ::DynamicCharacterDossier) ::DynamicCharacterDossier.Distinctions.validate(data);
        return data;
    }
};
