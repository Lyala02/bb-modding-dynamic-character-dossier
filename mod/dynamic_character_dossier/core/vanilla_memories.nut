// Fixed, bounded native-outcome facts. No actor, callback or occurrence token is saved.
::DynamicCharacterDossier.VanillaMemories <- {
    Version=2,
    MaximumOutcomes=128,Definitions={},
    register=function(event,role,screens) {
        local key=event+":"+role;
        if(this.Keys.find(key)!=null)throw "Duplicate native memory key";
        this.Keys.push(key);this.Definitions[key] <- {Event=event,Role=role,Screens=screens};
    },
    Keys=["apprentice:teacher","apprentice:learner","brawler:teacher","brawler:learner",
        "anatomist:teacher","anatomist:learner","oathtaker:teacher","oathtaker:learner",
        "net:crafter","holy_water:crafter","find:finder","recruit:recruit"],
    Medals={teacher="teacher",crafter="trade_remembered",learner="learned_on_road"},
    validate=function(data) {
        if(!("VanillaMemories" in data))return data;
        local s=data.VanillaMemories,S=::DynamicCharacterDossier.Store;
        if(typeof s!="table" || s.len()!=3 || !("Version" in s) || s.Version!=this.Version
            || typeof s.Version!="integer" || !("TrackingDay" in s) || typeof s.TrackingDay!="integer"
            || s.TrackingDay<1 || s.TrackingDay>S.Maximum || !("Outcomes" in s) || typeof s.Outcomes!="table"
            || s.Outcomes.len()>this.MaximumOutcomes)throw "Invalid saved vanilla memories";
        local totals={};
        foreach(key,row in s.Outcomes) {
            if(typeof key!="string" || this.Keys.find(key)==null || typeof row!="table" || row.len()!=4
                || !("Count" in row) || typeof row.Count!="integer" || row.Count<1 || row.Count>S.Maximum
                || !("FirstDay" in row) || typeof row.FirstDay!="integer" || row.FirstDay<s.TrackingDay
                || !("LastDay" in row) || typeof row.LastDay!="integer" || row.LastDay<row.FirstDay || row.LastDay>S.Maximum
                || !("Data" in row))throw "Invalid saved native outcome";
            S.validateFields(row.Data);
            if(row.Data.len()!=8)throw "Incomplete saved native consequence";
            foreach(field in ["event","outcome","role","peer","consequence","text","title"])
                if(!(field in row.Data) || typeof row.Data[field]!="string")throw "Invalid saved native consequence";
            local allowed=row.Data.event=="apprentice" ? ["A","B","C","D"] : row.Data.event=="brawler" ? ["B","C","D"]
                : row.Data.event=="recruit" ? ["accepted"] : ["A"];
            if(key!=row.Data.event+":"+row.Data.role)throw "Mismatched saved native consequence";
            if(key in this.Definitions) {
                if(!("family" in row.Data) || typeof row.Data.family!="string" || row.Data.family.len()==0
                    || this.Definitions[key].Screens.find(split(row.Data.outcome,":")[0])==null)throw "Unknown saved native stage";
            } else if(!("category" in row.Data) || row.Data.category!="events" || allowed.find(row.Data.outcome)==null)
                throw "Mismatched saved native consequence";
            local role=row.Data.role,total=role in totals ? totals[role] : 0;
            if(row.Count>S.Maximum-total)throw "Invalid saved native role total";
            totals[role] <- total+row.Count;
        }
        return data;
    },
    accept=function(data,key,day,fields) {
        local D=::DynamicCharacterDossier,S=D.Store;
        this.validate(data);S.validateFields(fields);
        if(this.Keys.find(key)==null || typeof day!="integer" || day<1 || day>S.Maximum)throw "Unknown native outcome";
        if(this.countRole(data,fields.role,false)>=S.Maximum)throw "Native role total is exhausted";
        if(!("VanillaMemories" in data))data.VanillaMemories <- {Version=this.Version,TrackingDay=day,Outcomes={}};
        local s=data.VanillaMemories,first=!(key in s.Outcomes);
        if(!first && s.Outcomes[key].Count>=S.Maximum)throw "Native outcome count is exhausted";
        if(day<s.TrackingDay || (!first && day<s.Outcomes[key].LastDay))throw "Native outcome precedes saved observation";
        local event="dcd.vanilla."+fields.event,choice=fields.outcome+":"+fields.role;
        // Only the fixed public pilot facts live in Narrative. The expanded
        // catalogue is represented by its bounded ledger and retained history.
        if(!(key in this.Definitions)) {
            if(!(event in data.Narrative))data.Narrative[event] <- [];
            if(data.Narrative[event].find(choice)==null)data.Narrative[event].push(choice);
        }
        if(first) {
            if(s.Outcomes.len()>=this.MaximumOutcomes) {
                local oldest=null;
                foreach(oldKey,row in s.Outcomes)if(oldKey in this.Definitions
                    && (oldest==null || row.LastDay<s.Outcomes[oldest].LastDay))oldest=oldKey;
                if(oldest==null)throw "Native outcome ledger is full";
                delete s.Outcomes[oldest];
            }
            s.Outcomes[key] <- {Count=1,FirstDay=day,LastDay=day,Data=S.copy(fields)};
            // Only the first outcome of each fixed role gets a retained row. Repeats
            // update its aggregate rather than permanent keys or repeated anchors.
            S.record(data,"vanilla_event",fields,day,{source="mod_dynamic_character_dossier",importance="notable"});
        } else {local row=s.Outcomes[key];
            if(key in this.Definitions && row.Data.outcome!=fields.outcome)
                S.record(data,"vanilla_event",fields,day,{source="mod_dynamic_character_dossier",importance="notable"});
            row.Count++;row.LastDay=day;row.Data=S.copy(fields);
        }
        if(!(key in this.Definitions) && fields.role in this.Medals)D.Milestones.award(data,this.Medals[fields.role],day,"observed",
            {event=fields.event,role=fields.role,outcome=fields.outcome,consequence=fields.consequence},false);
        return first;
    },
    roleCount=function(data,role) {
        // Reserved medal counts attest verified pilot outcomes. Expanded role
        // participation, including refusals, is still a Chronicle story.
        return this.countRole(data,role,true);
    },
    countRole=function(data,role,pilotOnly) {
        this.validate(data);local total=0;
        if("VanillaMemories" in data)foreach(key,row in data.VanillaMemories.Outcomes)
            if(key.slice(key.find(":")+1)==role && (!pilotOnly || !(role in this.Medals) || !(key in this.Definitions))) {
                if(row.Count>::DynamicCharacterDossier.Store.Maximum-total)throw "Native role total is exhausted";
                total+=row.Count;
            }
        return total;
    }
};
