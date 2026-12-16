// Plain campaign data. Memorial identity shares the living dossier UID namespace.
::DynamicCharacterDossier.MemorialArchive <- {
    newData = function(rows=0) {
        local D=::DynamicCharacterDossier;
        return "ArchivePages" in D ? D.ArchivePages.newData("memorial",array(rows,null)) : {Schema=1,Records={},Links=array(rows,null)};
    },
    plain = function(value,depth=0) {
        if(depth>32) throw "Memorial data is cyclic or too deeply nested";
        local type=typeof value;
        if(type=="table") foreach(k,v in value) {
            if(typeof k!="string" && typeof k!="integer") throw "Invalid memorial key";
            this.plain(v,depth+1);
        } else if(type=="array") foreach(v in value) this.plain(v,depth+1);
        else if(["null","string","integer","float","bool"].find(type)==null) throw "Memorial data must not retain game objects";
    },
    contains = function(a,uid) {
        local D=::DynamicCharacterDossier;
        return "ArchivePages" in D && D.ArchivePages.isPaged(a) ? D.ArchivePages.contains(a,uid)
            : typeof uid=="integer" && uid>0 && uid.tostring() in a.Records;
    },
    count = function(a) {
        local D=::DynamicCharacterDossier;
        return "ArchivePages" in D && D.ArchivePages.isPaged(a) ? D.ArchivePages.count(a) : a.Records.len();
    },
    uids = function(a) {
        local D=::DynamicCharacterDossier;
        if("ArchivePages" in D && D.ArchivePages.isPaged(a)) return D.ArchivePages.uids(a);
        local result=[];foreach(key,snapshot in a.Records) result.push(snapshot.MemorialUID);
        return result;
    },
    project = function(snapshot) {
        // Actor gameplay state is deliberately absent from a read-only memorial.
        // Preserve typed readable records, rank/query identities and tooltip data.
        local S=::DynamicCharacterDossier.Store,result=S.copy(snapshot);
        if("MemorialProjection" in result && (typeof result.MemorialProjection!="integer"
            || result.MemorialProjection!=2)) throw "Unsupported memorial projection";
        // Frozen views omit live-only authored identities.
        foreach(key in ["AuthoredKeys","VanillaMemories"]) if(key in result) delete result[key];
        foreach(entry in result.History) if("Source" in entry) delete entry.Source;
        if("MemorialProjection" in result && result.MemorialProjection==2) return result;
        foreach(key in ["LastCompletedBattles","LastServedDays","LastArenaWins","TrackingDay","Imported","FirstKill"])
            if(key in result) delete result[key];
        result.Narrative <- {};
        local counts={};
        foreach(key in ["death","champion_kill"]) if(key in result.Counts) counts[key] <- result.Counts[key];
        result.Counts=counts;
        foreach(entry in result.History) {
            // Authored story remains; event eligibility and unused battle context do not.
            if(entry.Type!="narrative_event" || !("text" in entry.Data) || typeof entry.Data.text!="string" || entry.Data.text.len()==0) continue;
            local data={};foreach(key in ["text","title","category"]) if(key in entry.Data) data[key] <- entry.Data[key];
            entry.Data=data;
        }
        result.MemorialProjection <- 2;
        return result;
    },
    get = function(a,uid) {
        local D=::DynamicCharacterDossier;
        return "ArchivePages" in D && D.ArchivePages.isPaged(a) ? D.ArchivePages.get(a,uid)
            : this.contains(a,uid) ? D.Store.copy(a.Records[uid.tostring()]) : null;
    },
    validateSnapshot = function(snapshot) {
        this.plain(snapshot);
        if("Narrative" in ::DynamicCharacterDossier)::DynamicCharacterDossier.Narrative.validateSaved(snapshot);
        if(typeof snapshot!="table" || !("Schema" in snapshot) || typeof snapshot.Schema!="integer" || snapshot.Schema!=::DynamicCharacterDossier.Store.Schema
            || !("OriginalDossierUID" in snapshot) || !("MemorialUID" in snapshot) || !("UID" in snapshot)) throw "Invalid memorial identity";
        local uid=snapshot.OriginalDossierUID;
        if(typeof uid!="integer" || uid<=0 || typeof snapshot.MemorialUID!="integer" || typeof snapshot.UID!="integer"
            || snapshot.MemorialUID!=uid || snapshot.UID!=uid) throw "Invalid memorial identity";
        ::DynamicCharacterDossier.Store.restore(snapshot,uid);
        if("Death" in snapshot && typeof snapshot.Death=="table" && "BattleCredited" in snapshot.Death
            && typeof snapshot.Death.BattleCredited!="bool") throw "Invalid frozen native battle credit";
        return this.project(snapshot);
    },
    validateView = function(snapshot) {
        // Validate presentation-bearing fields during complete page loading,
        // rather than waiting until a particular fallen dossier is opened.
        local result=this.validateSnapshot(snapshot),S=::DynamicCharacterDossier.Store;
        if("Departure" in result || "FormerUID" in result || "FormerProjection" in result || "Former" in result || "FormerEpoch" in result) throw "Conflicting memorial lifecycle";
        foreach(key in ["Name","Title","Background"]) if(!(key in result) || typeof result[key]!="string") throw "Invalid memorial label";
        if(!("DaysWithCompany" in result) || typeof result.DaysWithCompany!="integer" || result.DaysWithCompany<0
            || !("Level" in result) || typeof result.Level!="integer" || result.Level<1) throw "Invalid memorial career";
        if(!("Death" in result) || typeof result.Death!="table" || !("Day" in result.Death) || typeof result.Death.Day!="integer" || result.Death.Day<1
            || !("Kind" in result.Death) || ["battle","other","missing"].find(result.Death.Kind)==null
            || !("Cause" in result.Death) || typeof result.Death.Cause!="string") throw "Invalid memorial death";
        if(!("JoinedDay" in result) || typeof result.JoinedDay!="integer" || result.JoinedDay<1 || result.Death.Day<result.JoinedDay)
            throw "Memorial death precedes recruitment";
        if(!("CurrentPermanentInjuries" in result) || typeof result.CurrentPermanentInjuries!="array") throw "Invalid memorial wounds";
        foreach(injury in result.CurrentPermanentInjuries) if(typeof injury!="string") throw "Invalid memorial wound label";
        if(!("NotableKill" in result) || (result.NotableKill!=null && (typeof result.NotableKill!="table" || !("enemy" in result.NotableKill)
            || typeof result.NotableKill.enemy!="string"))) throw "Invalid memorial notable kill";
        foreach(key in ["Counters","Counts","Milestones","MilestoneDetails"]) if(!(key in result) || typeof result[key]!="table") throw "Invalid memorial totals or medals";
        foreach(key in ["battles","kills","victories","retreats","injuries","permanent_injuries","observed_battles"])
            if(!(key in result.Counters)) throw "Missing memorial counter";
        foreach(value in result.Counters) if(typeof value!="integer" || value<0) throw "Invalid memorial counter";
        foreach(value in result.Counts) if(typeof value!="integer" || value<0) throw "Invalid memorial count";
        foreach(id,day in result.Milestones) if(typeof id!="string" || (day!=null && (typeof day!="integer" || day<1))) throw "Invalid memorial medal date";
        // Ranked-medal presentation reads these fields directly. Validate every
        // saved detail now, including medals outside the current catalogue.
        foreach(id,detail in result.MilestoneDetails) {
            if(typeof id!="string" || typeof detail!="table" || !("day" in detail)
                || (detail.day!=null && (typeof detail.day!="integer" || detail.day<1))
                || !("source" in detail) || typeof detail.source!="string" || !("Data" in detail)) throw "Invalid memorial medal detail";
            S.validateFields(detail.Data);
        }
        // The current frozen rescue counter must be a real total.
        if(!("Survivals" in result) || typeof result.Survivals!="integer" || result.Survivals<0) throw "Invalid memorial survival count";
        foreach(entry in result.History) {
            if(typeof entry!="table" || !("Type" in entry) || typeof entry.Type!="string" || !("Day" in entry)
                || (entry.Day!=null && (typeof entry.Day!="integer" || entry.Day<1)) || !("Data" in entry)) throw "Invalid memorial memory";
            S.validateFields(entry.Data);
        }
        return result;
    },
    add = function(a,snapshot) {
        local projected=this.validateSnapshot(snapshot),uid=snapshot.UID,D=::DynamicCharacterDossier;
        if(this.contains(a,uid)) return false;
        if("ArchivePages" in D && D.ArchivePages.isPaged(a)) return D.ArchivePages.add(a,projected);
        a.Records[uid.tostring()] <- projected;
        return true;
    },
    signature = function(row) {
        local result={};
        foreach(key in ["Name","Time","TimeWithCompany","Kills","Battles","KilledBy","Expendable"]) result[key] <- row[key];
        return result;
    },
    sameRow = function(a,b) {
        foreach(key in ["Name","Time","TimeWithCompany","Kills","Battles","KilledBy","Expendable"])
            if(!(key in a) || !(key in b) || a[key]!=b[key]) return false;
        return true;
    },
    link = function(a,index,row,uid) {
        if(typeof index!="integer" || index<0 || index>=a.Links.len() || !this.contains(a,uid)) return false;
        // Native rows may move when a new fallen brother is prepended, but one
        // completed life must never acquire a second row or replace a binding.
        foreach(at,link in a.Links) if(link!=null && link.UID==uid && at!=index) return false;
        if(a.Links[index]!=null) return a.Links[index].UID==uid && this.sameRow(a.Links[index].Row,row);
        a.Links[index]={UID=uid,Row=this.signature(row)};
        return true;
    },
    rowUID = function(a,index,row) {
        if(index<0 || index>=a.Links.len() || a.Links[index]==null) return null;
        local link=a.Links[index];
        return this.contains(a,link.UID) && this.sameRow(link.Row,row) ? link.UID : null;
    },
    restore = function(data,nativeRows=null) {
        this.plain(data);
        if(typeof data!="table" || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=1 || typeof data.Records!="table" || typeof data.Links!="array") throw "Unsupported memorial archive";
        foreach(key,snapshot in data.Records) {
            if(typeof key!="string" || typeof snapshot!="table" || !("MemorialUID" in snapshot) || typeof snapshot.MemorialUID!="integer" || snapshot.MemorialUID<=0
                || snapshot.MemorialUID.tostring()!=key || snapshot.OriginalDossierUID!=snapshot.MemorialUID) throw "Invalid archived identity";
            ::DynamicCharacterDossier.Store.restore(snapshot,snapshot.MemorialUID);
            if("Death" in snapshot && typeof snapshot.Death=="table" && "BattleCredited" in snapshot.Death
                && typeof snapshot.Death.BattleCredited!="bool") throw "Invalid frozen native battle credit";
        }
        foreach(link in data.Links) if(link!=null && (typeof link!="table" || !("UID" in link) || !("Row" in link) || !this.contains(data,link.UID)
            || typeof link.Row!="table" || !this.sameRow(link.Row,link.Row))) throw "Invalid obituary link";
        foreach(key,snapshot in data.Records) data.Records[key]=this.project(snapshot);
        return data;
    },
    maxUID = function(a) {
        local D=::DynamicCharacterDossier;
        if("ArchivePages" in D && D.ArchivePages.isPaged(a)) return D.ArchivePages.maxUID(a);
        local maximum=0;
        foreach(snapshot in a.Records) if(snapshot.MemorialUID>maximum) maximum=snapshot.MemorialUID;
        return maximum;
    }
};
