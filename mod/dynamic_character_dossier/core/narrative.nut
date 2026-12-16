// Narrative v1: bounded factual records and qualified descriptive awards.
// No native actors, callbacks or public handles are stored in these envelopes.
::DynamicCharacterDossier.Narrative <- {
    Version=1, MaxOutcomes=64, MaxAwards=16, MaxParticipants=8, Definitions={},
    Roles=["recipient","participant","witness","sacrifice","beneficiary","master"],
    Tiers=["Common","Notable","Renowned","Legendary","Mythical"],
    newData=function(){return {Version=1,Outcomes=[],Awards={}};},
    validateOutcome=function(owner,row) {
        local E=::DynamicCharacterDossier.Extensions;
        E.plain(row,["Event","Choice","Instance","Title","Text","Participants","Item"],"invalid narrative outcome");
        foreach(key in ["Event","Choice","Instance"])E.id(owner,row[key]);
        E.text(row.Title,80,"outcome title");E.text(row.Text,256,"outcome text");E.text(row.Item,64,"item provenance",true);
        if(typeof row.Participants!="array" || row.Participants.len()>this.MaxParticipants)E.fail("too many narrative participants");
        local seen={};
        foreach(p in row.Participants) {
            E.plain(p,["UID","Role","Name"],"invalid narrative participant");
            E.integer(p.UID,1,::DynamicCharacterDossier.Store.Maximum,"participant UID");E.text(p.Name,80,"participant name");
            if(this.Roles.find(p.Role)==null)E.fail("unknown participant role");
            local key=p.UID+":"+p.Role;if(key in seen)E.fail("duplicate narrative participant");seen[key] <- true;
        }
        return row;
    },
    validateDefinition=function(owner,id,def) {
        local E=::DynamicCharacterDossier.Extensions;E.id(owner,id);
        E.plain(def,["Name","Description","Flavor","Icon","Tier","Hidden","Title","Benefit"],"invalid story distinction");
        E.text(def.Name,80,"story distinction name");E.text(def.Description,240,"story distinction description");
        E.text(def.Flavor,240,"story distinction flavor",true);E.icon(def.Icon);
        E.text(def.Title,80,"optional earned title",true);E.text(def.Benefit,160,"story distinction benefit",true);
        if(this.Tiers.find(def.Tier)==null || typeof def.Hidden!="bool")E.fail("invalid story rarity/visibility");
        return def;
    },
    register=function(owner,id,def) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.startup();this.validateDefinition(owner,id,def);
        E.duplicate(owner,id);
        if(id in this.Definitions)E.fail("story distinction already registered");
        local count=0;foreach(key,row in this.Definitions)if(row.Owner==owner)count++;
        if(count>=this.MaxAwards)E.fail("story distinction registry full");
        E.provider(owner,true);this.Definitions[id] <- {Owner=owner,Definition=D.Store.copy(def)};return id;
    },
    validateSaved=function(data) {
        local D=::DynamicCharacterDossier,E=D.Extensions;
        if(!("StoryData" in data))E.fail("missing narrative envelope; start a new campaign");
        local s=data.StoryData;E.plain(s,["Version","Outcomes","Awards"],"invalid narrative envelope");
        if(typeof s.Version!="integer" || s.Version!=this.Version || typeof s.Outcomes!="array" || s.Outcomes.len()>this.MaxOutcomes
            || typeof s.Awards!="table" || s.Awards.getdelegate()!=null || s.Awards.len()>this.MaxAwards)E.fail("invalid narrative bounds");
        local seen={};
        foreach(row in s.Outcomes) {
            E.plain(row,["Owner","Day","Outcome"],"invalid saved narrative outcome");E.owner(row.Owner);E.day(row.Day);
            this.validateOutcome(row.Owner,row.Outcome);
            local key=this.key(row.Outcome);if(key in seen)E.fail("duplicate saved narrative outcome");seen[key] <- {Owner=row.Owner,Day=row.Day};
        }
        foreach(id,row in s.Awards) {
            E.plain(row,["Owner","Day","Definition","Proof"],"invalid saved story distinction");E.owner(row.Owner);E.day(row.Day);
            this.validateDefinition(row.Owner,id,row.Definition);E.text(row.Proof,194,"qualification proof");
            if(!(row.Proof in seen) || seen[row.Proof].Owner!=row.Owner)E.fail("story distinction lacks accepted owner narrative proof");
            if(row.Day!=null && seen[row.Proof].Day!=null && row.Day<seen[row.Proof].Day)E.fail("story distinction predates its qualification");
        }
        return s;
    },
    key=function(row){return row.Instance+"|"+row.Event+"|"+row.Choice;},
    canRecordOutcomes=function(owner,data,outcomes,day) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.requireRuntime(owner);E.day(day);
        if(typeof outcomes!="array" || outcomes.len()<1 || outcomes.len()>4)E.fail("preflight requires one to four outcomes");
        foreach(outcome in outcomes)this.validateOutcome(owner,outcome);
        local saved=this.validateSaved(data),keys={};
        foreach(row in saved.Outcomes)keys[this.key(row.Outcome)] <- true;
        foreach(outcome in outcomes)keys[this.key(outcome)] <- true;
        if(keys.len()>this.MaxOutcomes)return false;
        // Exercise the same biography admission on a detached trial. In
        // particular, duplicate proofs do not need another slot at capacity.
        local trial=D.Store.copy(data);
        foreach(outcome in outcomes) {
            local key=this.key(outcome),duplicate=false;
            foreach(row in trial.StoryData.Outcomes)if(this.key(row.Outcome)==key){duplicate=true;break;}
            if(!duplicate && !this.record(owner,trial,outcome,day))return false;
        }
        return true;
    },
    record=function(owner,data,outcome,day) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.requireRuntime(owner);E.day(day);
        this.validateOutcome(owner,outcome);local s=this.validateSaved(data),key=this.key(outcome);
        foreach(row in s.Outcomes)if(this.key(row.Outcome)==key)return false;
        if(s.Outcomes.len()>=this.MaxOutcomes)E.fail("narrative outcome storage full");
        // Stage in a detached copy: a rejected biography write cannot accept a proof.
        local trial=D.Store.copy(data);
        if(D.Store.record(trial,"narrative_outcome",{text=outcome.Text,title=outcome.Title,category="events",event=outcome.Event,choice=outcome.Choice,instance=outcome.Instance},day,
            {source=owner,importance="anchor"})==null)return false;
        trial.StoryData.Outcomes.push({Owner=owner,Day=day,Outcome=D.Store.copy(outcome)});
        data.StoryData=trial.StoryData;data.History=trial.History;data.Counts=trial.Counts;return true;
    },
    award=function(owner,data,id,proof,day) {
        local D=::DynamicCharacterDossier,E=D.Extensions;E.requireRuntime(owner);E.id(owner,id);E.day(day);
        if(!(id in this.Definitions) || this.Definitions[id].Owner!=owner)E.fail("story distinction not registered");
        E.text(proof,194,"qualification proof");local s=this.validateSaved(data);
        if(id in s.Awards)return false;
        local accepted=false;foreach(row in s.Outcomes)if(row.Owner==owner && this.key(row.Outcome)==proof
            && (day==null || row.Day==null || row.Day<=day))accepted=true;
        if(!accepted)E.fail("story distinction requires an accepted owner outcome");
        if(s.Awards.len()>=this.MaxAwards)E.fail("story distinction storage full");
        s.Awards[id] <- {Owner=owner,Day=day,Definition=D.Store.copy(this.Definitions[id].Definition),Proof=proof};return true;
    },
    list=function(data) {
        local D=::DynamicCharacterDossier,result=[];
        if(!("StoryData" in data))return result;
        foreach(id,row in this.validateSaved(data).Awards) {
            local def=row.Definition;
            result.push({ID=id,Name=def.Name,Description=def.Description,FlavorText=def.Flavor,Icon=def.Icon,
                Tier=def.Tier,Class=def.Tier+" Distinction",Rarity=def.Tier.tolower(),Family="honor",Category="story",Tags=[],
                Day=row.Day,Source=row.Owner,Data={},ProgressionFamily=null,Rank=0,DisplayHighestOnly=false,
                ProviderAvailable=D.Extensions.available(row.Owner),EarnedTitle=def.Title,Benefit=def.Benefit});
            D.Extensions.applyMilestoneSymbol(result.top(),row.Owner);
        }
        return result;
    }
};
