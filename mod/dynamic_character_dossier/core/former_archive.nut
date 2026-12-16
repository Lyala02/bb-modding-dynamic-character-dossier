// Detached departures share the dossier UID namespace, never the native Fallen list.
::DynamicCharacterDossier.FormerArchive <- {
    ReasonLimit=120,
    newData=function() {
        local D=::DynamicCharacterDossier;
        return "ArchivePages" in D ? D.ArchivePages.newData("former",[]) : {Schema=1,Records={},Links=[]};
    },
    paged=function(a) {
        local D=::DynamicCharacterDossier,yes="ArchivePages" in D && D.ArchivePages.isPaged(a);
        if(typeof a!="table" || ("PageState" in a && !yes))throw "Unsupported former archive owner";
        if(yes && a.PageState.Kind!="former")throw "Wrong former archive page owner";
        return yes;
    },
    contains=function(a,uid) {
        if(typeof uid!="integer" || uid<1 || uid>2147483647) return false;
        return this.paged(a) ? ::DynamicCharacterDossier.ArchivePages.contains(a,uid) : uid.tostring() in a.Records;
    },
    count=function(a) { return this.paged(a) ? ::DynamicCharacterDossier.ArchivePages.count(a) : a.Records.len(); },
    get=function(a,uid) {
        if(!this.contains(a,uid)) return null;
        return this.paged(a) ? ::DynamicCharacterDossier.ArchivePages.get(a,uid) : ::DynamicCharacterDossier.Store.copy(a.Records[uid.tostring()]);
    },
    // Empty whitespace is absence; malformed Unicode/control paragraphs are errors.
    reason=function(value) {
        if(value==null || value=="") return null;
        if(typeof value!="string" || value.len()>this.ReasonLimit) throw "Write one paragraph of at most 120 UTF-8 bytes.";
        local nonblank=false;
        for(local i=0;i<value.len();i++) {
            local c=value[i] & 0xff;
            local point=c,extra=0,minimum=0;
            if(c>=0xc2 && c<=0xdf) {point=c & 0x1f;extra=1;minimum=0x80;}
            else if(c>=0xe0 && c<=0xef) {point=c & 0x0f;extra=2;minimum=0x800;}
            else if(c>=0xf0 && c<=0xf4) {point=c & 0x07;extra=3;minimum=0x10000;}
            else if(c>=0x80) throw "Invalid dismissal note Unicode.";
            if(i+extra>=value.len()) throw "Invalid dismissal note Unicode.";
            for(local j=0;j<extra;j++) {
                local next=value[++i] & 0xff;
                if(next<0x80 || next>0xbf) throw "Invalid dismissal note Unicode.";
                point=(point << 6) | (next & 0x3f);
            }
            if(point<minimum || point>0x10ffff || (point>=0xd800 && point<=0xdfff)) throw "Invalid dismissal note Unicode.";
            if(point<32 || (point>=0x7f && point<=0x9f) || point==0x2028 || point==0x2029) throw "Write one plain paragraph.";
            local space=point==32 || point==0xa0 || point==0x1680 || (point>=0x2000 && point<=0x200a)
                || point==0x202f || point==0x205f || point==0x3000 || point==0xfeff;
            if(!space) nonblank=true;
        }
        return nonblank ? value : null;
    },
    validateSnapshot=function(snapshot) {
        local D=::DynamicCharacterDossier;
        D.MemorialArchive.plain(snapshot);
        if(typeof snapshot!="table" || !("Schema" in snapshot) || typeof snapshot.Schema!="integer" || snapshot.Schema!=D.Store.Schema
            || !("UID" in snapshot) || typeof snapshot.UID!="integer" || snapshot.UID<1 || snapshot.UID>2147483647
            || !("FormerUID" in snapshot) || snapshot.FormerUID!=snapshot.UID || typeof snapshot.FormerUID!="integer"
            || !("OriginalDossierUID" in snapshot) || typeof snapshot.OriginalDossierUID!="integer" || snapshot.OriginalDossierUID!=snapshot.UID
            || "Death" in snapshot || "MemorialUID" in snapshot || "MemorialProjection" in snapshot || "Memorial" in snapshot || "MemorialEpoch" in snapshot
            || "Former" in snapshot || "FormerEpoch" in snapshot
            || !("Departure" in snapshot) || typeof snapshot.Departure!="table") throw "Invalid former brother identity or lifecycle";
        local departure=snapshot.Departure;
        if(!("Day" in departure) || typeof departure.Day!="integer" || departure.Day<1 || departure.Day>2147483647
            || !("Kind" in departure) || typeof departure.Kind!="string")throw "Invalid confirmed departure";
        if(departure.Kind=="dismissed") {
            foreach(key,value in departure)if(["Day","Kind","Reason","CompensationSelected"].find(key)==null)throw "Unknown departure field";
            if(!("CompensationSelected" in departure) || typeof departure.CompensationSelected!="bool")throw "Invalid confirmed departure";
        } else if(departure.Kind=="native_event") {
            foreach(key,value in departure)if(["Day","Kind","Event","Outcome"].find(key)==null)throw "Unknown native departure field";
            if(!("Event" in departure) || typeof departure.Event!="string" || departure.Event.len()<1 || departure.Event.len()>128
                || !("Outcome" in departure) || typeof departure.Outcome!="string" || departure.Outcome.len()<1 || departure.Outcome.len()>128)
                throw "Invalid native story departure";
        } else throw "Unknown confirmed departure kind";
        if("Reason" in departure && (typeof departure.Reason!="string" || this.reason(departure.Reason)==null)) throw "Invalid saved dismissal note";
        local result=D.Store.copy(snapshot);
        D.Store.restore(result,result.UID);
        if(typeof result.JoinedDay!="integer" || result.JoinedDay<1 || departure.Day<result.JoinedDay) throw "Departure precedes recruitment";
        foreach(key in ["Name","Title","Background"])if(!(key in result) || typeof result[key]!="string")throw "Invalid former brother label";
        foreach(key in ["DaysWithCompany","Level"])if(!(key in result) || typeof result[key]!="integer" || result[key]<(key=="Level"?1:0) || result[key]>2147483647)
            throw "Invalid former brother career";
        if(!("CurrentPermanentInjuries" in result) || typeof result.CurrentPermanentInjuries!="array")throw "Invalid former injuries";
        foreach(injury in result.CurrentPermanentInjuries)if(typeof injury!="string")throw "Invalid former injury label";
        if(!("NotableKill" in result) || (result.NotableKill!=null && (typeof result.NotableKill!="table" || !("enemy" in result.NotableKill) || typeof result.NotableKill.enemy!="string")))
            throw "Invalid former notable kill";
        if(!("Counters" in result) || typeof result.Counters!="table" || !("Counts" in result) || typeof result.Counts!="table")throw "Invalid former counters";
        foreach(key in ["battles","kills","victories","retreats","injuries","permanent_injuries","observed_battles"])
            if(!(key in result.Counters))throw "Missing former counter";
        foreach(value in result.Counters)if(typeof value!="integer" || value<0 || value>2147483647)throw "Invalid former counter";
        foreach(value in result.Counts)if(typeof value!="integer" || value<0 || value>2147483647)throw "Invalid former count";
        if("death" in result.Counts && result.Counts.death!=0)throw "Former brother cannot contain a death count";
        if(!("Milestones" in result) || typeof result.Milestones!="table" || !("MilestoneDetails" in result) || typeof result.MilestoneDetails!="table")throw "Invalid former medals";
        foreach(key,day in result.Milestones)if(typeof key!="string" || (day!=null && (typeof day!="integer" || day<1 || day>2147483647)))throw "Invalid former medal date";
        foreach(key,detail in result.MilestoneDetails) {
            if(typeof key!="string" || typeof detail!="table" || !("day" in detail) || (detail.day!=null && (typeof detail.day!="integer" || detail.day<1 || detail.day>2147483647))
                || !("source" in detail) || typeof detail.source!="string" || !("Data" in detail) || typeof detail.Data!="table")throw "Invalid former medal detail";
            D.Store.validateFields(detail.Data);
        }
        if("Survivals" in result && (typeof result.Survivals!="integer" || result.Survivals<0 || result.Survivals>2147483647))throw "Invalid former survival count";
        foreach(entry in result.History) {
            if(typeof entry!="table" || !("Type" in entry) || typeof entry.Type!="string" || !("Day" in entry)
                || (entry.Day!=null && (typeof entry.Day!="integer" || entry.Day<1 || entry.Day>2147483647)) || !("Data" in entry))throw "Invalid former history";
            D.Store.validateFields(entry.Data);
            if(entry.Type=="death")throw "Former brother cannot contain a death record";
        }
        if("FormerProjection" in result) {
            if(typeof result.FormerProjection!="integer" || result.FormerProjection!=1)throw "Unsupported former projection";
            if("AuthoredKeys" in result)delete result.AuthoredKeys;
            if("VanillaMemories" in result)delete result.VanillaMemories;
            foreach(entry in result.History)if("Source" in entry)delete entry.Source;
            return result;
        }
        // Reuse the accepted detached-life projection without adding any death fact.
        result=D.MemorialArchive.project(result);
        if("MemorialProjection" in result) delete result.MemorialProjection;
        result.FormerProjection <- 1;
        return result;
    },
    add=function(a,snapshot) {
        local normalized=this.validateSnapshot(snapshot),uid=normalized.UID;
        if(this.contains(a,uid)) return false;
        if(this.paged(a)) return ::DynamicCharacterDossier.ArchivePages.add(a,normalized);
        a.Records[uid.tostring()] <- normalized;
        return true;
    },
    restore=function(data) {
        local D=::DynamicCharacterDossier,A=this;
        if("ArchivePages" in D) {
            local restored=D.ArchivePages.restore(this.paged(data) ? D.ArchivePages.pack(data) : data,"former",function(s){return A.validateSnapshot(s);});
            if(restored.Links.len()!=0)throw "Former brothers cannot own obituary links";
            return restored;
        }
        D.MemorialArchive.plain(data);
        if(typeof data!="table" || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=1
            || !("Records" in data) || typeof data.Records!="table" || !("Links" in data) || typeof data.Links!="array" || data.Links.len()!=0)
            throw "Unsupported former brother archive";
        local result=D.Store.copy(data);
        foreach(key,snapshot in result.Records) {
            if(typeof key!="string" || typeof snapshot!="table" || !("UID" in snapshot) || typeof snapshot.UID!="integer" || snapshot.UID.tostring()!=key)
                throw "Invalid former archive key";
            result.Records[key]=this.validateSnapshot(snapshot);
        }
        return result;
    },
    maxUID=function(a) {
        if(this.paged(a)) return ::DynamicCharacterDossier.ArchivePages.maxUID(a);
        local maximum=0;foreach(snapshot in a.Records) if(snapshot.UID>maximum)maximum=snapshot.UID;
        return maximum;
    }
};
