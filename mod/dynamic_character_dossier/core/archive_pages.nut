// Generic immutable-page owner. Only the small tail and two decoded pages stay
// materialized; archives retain every encoded snapshot and exact native links.
::DynamicCharacterDossier.ArchivePages <- {
    Version=1, RecordLimit=32, SummaryLimit=50, HistoryRows=256, CacheLimit=2,
    validKind=function(kind){return typeof kind=="string" && ["memorial","former"].find(kind)!=null;},
    claimsPaged=function(a){return typeof a=="table" && "PageState" in a && typeof a.PageState=="table"
        && "OwnerVersion" in a.PageState && "Kind" in a.PageState;},
    isPaged=function(a){
        if(typeof a!="table" || !("Schema" in a) || typeof a.Schema!="integer" || a.Schema!=1
            || !("Records" in a) || typeof a.Records!="table" || !("Links" in a) || typeof a.Links!="array"
            || !("PageState" in a) || typeof a.PageState!="table")return false;
        local state=a.PageState;
        if(!("OwnerVersion" in state) || typeof state.OwnerVersion!="integer" || state.OwnerVersion!=this.Version
            || !("Kind" in state) || !this.validKind(state.Kind))return false;
        foreach(key,type in {Header="table",Pages="array",Index="table",Order="array",MaximumUID="integer",Cache="table",LRU="array",TailRows="integer"})
            if(!(key in state) || typeof state[key]!=type)return false;
        return "TailPacked" in state && "DirectoryPacked" in state;
    },
    newData=function(kind,links=null) {
        if(!this.validKind(kind) || (links!=null && typeof links!="array"))throw "Invalid paged archive kind or links";
        if(links!=null)this.plain(links);
        return {Schema=1,Records={},Links=links==null ? [] : ::DynamicCharacterDossier.Store.copy(links),
            PageState={OwnerVersion=this.Version,Kind=kind,Header={},Pages=[],Index={},Order=[],ServiceDays={},MaximumUID=0,Cache={},LRU=[],TailPacked=null,TailRows=0,DirectoryPacked=null}};
    },
    plain=function(value,depth=0) {
        if(depth>32)throw "Archive page value is cyclic or too deeply nested";
        local type=typeof value;
        if(type=="table")foreach(key,field in value) {
            if(typeof key!="string" && typeof key!="integer")throw "Invalid archive page key";
            this.plain(key,depth+1);this.plain(field,depth+1);
        } else if(type=="array")foreach(field in value)this.plain(field,depth+1);
        else if(["null","string","integer","float","bool"].find(type)==null)throw "Archive pages require plain values";
        else if(type=="float" && !::DynamicCharacterDossier.ArchiveCodec.finite(value))throw "Invalid archive page float";
        else if(type=="integer" && (value<(-2147483647-1) || value>2147483647))throw "Archive integer exceeds the native signed range";
        else if(type=="string" && value.len()+value.len().tostring().len()+2>::DynamicCharacterDossier.CompactCodec.ChunkSize)
            throw "Archive string exceeds the complete-token chunk boundary";
    },
    validateSnapshot=function(snapshot) {
        // One wrapper level is required by the packed page's UID table. Reject
        // values the codec cannot encode before changing a live mutable tail.
        this.plain(snapshot,1);
        if(typeof snapshot!="table" || !("UID" in snapshot) || typeof snapshot.UID!="integer" || snapshot.UID<1 || snapshot.UID>2147483647
            || !("History" in snapshot) || typeof snapshot.History!="array" || snapshot.History.len()>this.HistoryRows)
            throw "Invalid archive page snapshot";
    },
    same=function(a,b) {
        if(typeof a!=typeof b)return false;
        if(typeof a=="table"){if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b) || !this.same(v,b[k]))return false;}
        else if(typeof a=="array"){if(a.len()!=b.len())return false;foreach(i,v in a)if(!this.same(v,b[i]))return false;}
        else if(typeof a=="float" && a==0.0 && b==0.0){if(format("%.9g",a)!=format("%.9g",b))return false;}
        else if(a!=b)return false;
        return true;
    },
    text=function(data,key,fallback=""){return typeof data=="table" && key in data && typeof data[key]=="string" ? data[key] : fallback;},
    summary=function(snapshot) {
        local event="Departure" in snapshot ? snapshot.Departure : "Death" in snapshot ? snapshot.Death : null;
        local counters="Counters" in snapshot && typeof snapshot.Counters=="table" ? snapshot.Counters : {};
        return {UID=snapshot.UID,Name=this.text(snapshot,"Name",this.text(snapshot,"NameOnly")),Title=this.text(snapshot,"Title"),
            Level="Level" in snapshot && typeof snapshot.Level=="integer" ? snapshot.Level : null,
            Day=typeof event=="table" && "Day" in event && typeof event.Day=="integer" && event.Day>0 ? event.Day : null,
            Reason=this.text(event,"Reason",this.text(event,"Cause")),
            Kills="kills" in counters && typeof counters.kills=="integer" ? counters.kills : null,
            Battles="battles" in counters && typeof counters.battles=="integer" ? counters.battles : null,HistoryCount=snapshot.History.len()};
    },
    // Derived only while an admitted snapshot is available; never packed in
    // Index/Summary or the directory. Older runtime owners may omit this map.
    rememberService=function(state,snapshot) {
        if(!("ServiceDays" in state) || typeof state.ServiceDays!="table")state.ServiceDays <- {};
        state.ServiceDays[snapshot.UID.tostring()] <- "DaysWithCompany" in snapshot && typeof snapshot.DaysWithCompany=="integer"
            && snapshot.DaysWithCompany>=0 ? snapshot.DaysWithCompany : null;
    },
    count=function(a){return this.isPaged(a) ? a.PageState.Order.len() : a.Records.len();},
    contains=function(a,uid){return typeof uid=="integer" && uid>0
        && (this.isPaged(a) ? uid.tostring() in a.PageState.Index : uid.tostring() in a.Records);},
    uids=function(a) {
        if(this.isPaged(a))return clone a.PageState.Order;
        local result=[];foreach(key,snapshot in a.Records)result.push(snapshot.UID);return result;
    },
    maxUID=function(a){if(this.isPaged(a))return a.PageState.MaximumUID;
        local result=0;foreach(uid in this.uids(a))if(uid>result)result=uid;return result;},
    page=function(a,index) {
        local state=a.PageState,key=index.tostring();
        if(key in state.Cache) {local at=state.LRU.find(key);if(at!=null)state.LRU.remove(at);state.LRU.push(key);return state.Cache[key];}
        if(index<0 || index>=state.Pages.len())throw "Invalid archive page index";
        local decoded=::DynamicCharacterDossier.CompactCodec.unpack(state.Pages[index].Packed);
        state.Cache[key] <- decoded;state.LRU.push(key);
        while(state.LRU.len()>this.CacheLimit){local old=state.LRU.remove(0);delete state.Cache[old];}
        return decoded;
    },
    get=function(a,uid) {
        if(!this.contains(a,uid))return null;
        if(!this.isPaged(a))return ::DynamicCharacterDossier.Store.copy(a.Records[uid.tostring()]);
        local item=a.PageState.Index[uid.tostring()],snapshot=item.Page<0 ? a.Records[uid.tostring()] : this.page(a,item.Page)[uid.tostring()];
        return ::DynamicCharacterDossier.Store.copy(snapshot);
    },
    seal=function(a) {
        if(a.Records.len()==0)return;
        local state=a.PageState,ids=[];
        foreach(uid in state.Order)if(uid.tostring() in a.Records)ids.push(uid);
        local packed=state.TailPacked==null ? ::DynamicCharacterDossier.CompactCodec.pack(a.Records) : state.TailPacked;
        local index=state.Pages.len();state.Pages.push({Packed=packed,UIDs=ids,Rows=state.TailRows});
        foreach(uid in ids)state.Index[uid.tostring()].Page=index;
        a.Records={};state.TailPacked=null;state.TailRows=0;state.DirectoryPacked=null;
    },
    add=function(a,snapshot) {
        if(!this.isPaged(a))throw "Archive add requires a paged owner";
        this.validateSnapshot(snapshot);
        if(this.contains(a,snapshot.UID))return false;
        local saved=::DynamicCharacterDossier.Store.copy(snapshot),state=a.PageState,rows=saved.History.len();
        if(a.Records.len()>0 && (a.Records.len()>=this.RecordLimit || state.TailRows+rows>this.HistoryRows))this.seal(a);
        local key=saved.UID.tostring();a.Records[key] <- saved;
        state.Index[key] <- {Page=-1,Summary=this.summary(saved)};state.Order.push(saved.UID);state.TailRows+=rows;state.TailPacked=null;state.DirectoryPacked=null;
        this.rememberService(state,saved);
        if(saved.UID>state.MaximumUID)state.MaximumUID=saved.UID;
        if(a.Records.len()>=this.RecordLimit || state.TailRows>=this.HistoryRows)this.seal(a);
        return true;
    },
    summaries=function(a,offset=0,limit=50) {
        if(typeof offset!="integer" || offset<0 || typeof limit!="integer" || limit<0 || limit>this.SummaryLimit)throw "Invalid archive summary page";
        if(!this.isPaged(a))throw "Archive summaries require a paged owner";
        local result=[],order=a.PageState.Order;
        for(local at=order.len()-1-offset;at>=0 && result.len()<limit;at--)result.push(::DynamicCharacterDossier.Store.copy(a.PageState.Index[order[at].tostring()].Summary));
        return result;
    },
    fromPlain=function(data,kind) {
        if(this.isPaged(data)){if(data.PageState.Kind!=kind)throw "Mismatched archive owner kind";return data;}
        if(this.claimsPaged(data))throw "Unsupported or corrupt paged archive owner";
        this.plain(data);
        if(typeof data!="table" || !("Schema" in data) || typeof data.Schema!="integer" || data.Schema!=1 || typeof data.Records!="table" || typeof data.Links!="array")throw "Unsupported plain archive";
        local a=this.newData(kind,data.Links),ordered=[];
        foreach(key,field in data)if(["Schema","Records","Links"].find(key)==null)a.PageState.Header[key] <- ::DynamicCharacterDossier.Store.copy(field);
        this.plain(a.PageState.Header,1);
        foreach(key,snapshot in data.Records) {
            this.validateSnapshot(snapshot);
            if(typeof key!="string" || key!=snapshot.UID.tostring())throw "Invalid plain archive identity";
            ordered.push(snapshot);
        }
        local self=this;
        ordered.sort(function(x,y){local dx=self.summary(x).Day,dy=self.summary(y).Day;dx=dx==null ? 0 : dx;dy=dy==null ? 0 : dy;
            return dx<dy ? -1 : dx>dy ? 1 : x.UID<y.UID ? -1 : x.UID>y.UID ? 1 : 0;});
        foreach(snapshot in ordered)this.add(a,snapshot);
        return a;
    },
    materialize=function(a) {
        if(!this.isPaged(a))return ::DynamicCharacterDossier.Store.copy(a);
        local result=::DynamicCharacterDossier.Store.copy(a.PageState.Header);result.Schema <- a.Schema;result.Records <- {};result.Links <- ::DynamicCharacterDossier.Store.copy(a.Links);
        foreach(uid in a.PageState.Order)result.Records[uid.tostring()] <- this.get(a,uid);
        return result;
    },
    pack=function(a) {
        if(!this.isPaged(a))throw "Archive packing requires a paged owner";
        local C=::DynamicCharacterDossier.CompactCodec,S=::DynamicCharacterDossier.Store,state=a.PageState,chunks=[];
        if(state.DirectoryPacked!=null) {
            foreach(page in state.Pages)foreach(chunk in page.Packed.Chunks)chunks.push(chunk);
            if(state.TailPacked!=null)foreach(chunk in state.TailPacked.Chunks)chunks.push(chunk);
            return {Codec=2,Kind=state.Kind,Directory=S.copy(state.DirectoryPacked),Links=C.pack(a.Links),Chunks=chunks};
        }
        local pages=[],index=S.copy(state.Index);
        local append=function(page,tail) {
            local packed=page.Packed;
            pages.push({Start=chunks.len(),Count=packed.Chunks.len(),Tokens=packed.Tokens,Digest=packed.Digest,UIDs=clone page.UIDs,Rows=page.Rows,Tail=tail});
            foreach(chunk in packed.Chunks)chunks.push(chunk);
        };
        foreach(page in state.Pages)append(page,false);
        if(a.Records.len()>0) {
            if(state.TailPacked==null)state.TailPacked=::DynamicCharacterDossier.CompactCodec.pack(a.Records);
            local ids=[];foreach(uid in state.Order)if(uid.tostring() in a.Records){ids.push(uid);index[uid.tostring()].Page=pages.len();}
            append({Packed=state.TailPacked,UIDs=ids,Rows=state.TailRows},true);
        }
        local directory={Version=this.Version,Header=::DynamicCharacterDossier.Store.copy(state.Header),Pages=pages,Index=index,Order=clone state.Order};
        state.DirectoryPacked=C.pack(directory);
        return {Codec=2,Kind=state.Kind,Directory=S.copy(state.DirectoryPacked),Links=C.pack(a.Links),Chunks=chunks};
    },
    restore=function(packed,kind,normalize) {
        if(!this.validKind(kind) || typeof normalize!="function")throw "Invalid archive restore kind or normalizer";
        if(this.isPaged(packed))return this.restore(this.pack(packed),kind,normalize);
        if(this.claimsPaged(packed))throw "Unsupported or corrupt paged archive owner";
        if(typeof packed!="table" || !("Codec" in packed) || typeof packed.Codec!="integer" || packed.Codec!=2
            || !("Kind" in packed) || packed.Kind!=kind || !("Directory" in packed) || !("Links" in packed)
            || !("Chunks" in packed) || typeof packed.Chunks!="array")throw "Unsupported paged archive packing";
        foreach(key,field in packed)if(["Codec","Kind","Directory","Links","Chunks"].find(key)==null)throw "Unknown paged archive packing field";
        local C=::DynamicCharacterDossier.CompactCodec,directory=C.unpack(packed.Directory),links=C.unpack(packed.Links);
        if(typeof directory!="table" || !("Version" in directory) || typeof directory.Version!="integer" || directory.Version!=this.Version || typeof directory.Header!="table"
            || typeof directory.Pages!="array" || typeof directory.Index!="table" || typeof directory.Order!="array" || typeof links!="array")throw "Invalid archive directory";
        foreach(key,field in directory)if(["Version","Header","Pages","Index","Order"].find(key)==null)throw "Unknown archive directory field";
        foreach(key,field in directory.Header)if(["Schema","Records","Links"].find(key)!=null)throw "Reserved archive header field";
        local a=this.newData(kind,links),state=a.PageState,seen={},cursor=0,ordered=[],tailSeen=false,unchanged=true;
        state.Header=::DynamicCharacterDossier.Store.copy(directory.Header);
        foreach(pageIndex,page in directory.Pages) {
            if(typeof page!="table")throw "Invalid archive page directory entry";
            foreach(key,field in page)if(["Start","Count","Tokens","Digest","UIDs","Rows","Tail"].find(key)==null)throw "Unknown archive page directory entry field";
            if(typeof page.Start!="integer" || page.Start!=cursor || typeof page.Count!="integer" || page.Count<1 || page.Count>packed.Chunks.len()-cursor
                || typeof page.Tokens!="integer" || typeof page.Digest!="string" || typeof page.UIDs!="array" || page.UIDs.len()<1 || page.UIDs.len()>this.RecordLimit
                || typeof page.Rows!="integer" || page.Rows<0 || page.Rows>this.HistoryRows || typeof page.Tail!="bool" || tailSeen
                || (page.Tail && pageIndex!=directory.Pages.len()-1))throw "Invalid archive page bounds";
            local blob={Codec=2,Tokens=page.Tokens,Chunks=packed.Chunks.slice(cursor,cursor+page.Count),Digest=page.Digest},records=C.unpack(blob),rows=0,normalizedRows=0,changed=false,normalized={};
            if(typeof records!="table" || records.len()!=page.UIDs.len())throw "Invalid archive page record count";
            foreach(uid in page.UIDs) {
                if(typeof uid!="integer" || uid<1 || uid.tostring() in seen || !(uid.tostring() in records) || !(uid.tostring() in directory.Index))throw "Invalid archive page UID";
                local key=uid.tostring(),snapshot=records[key],item=directory.Index[key];this.validateSnapshot(snapshot);
                if(snapshot.UID!=uid || typeof item!="table" || item.len()!=2 || !("Page" in item) || typeof item.Page!="integer" || item.Page!=pageIndex
                    || !("Summary" in item) || !this.same(item.Summary,this.summary(snapshot)))throw "Archive directory snapshot metadata mismatch";
                rows+=snapshot.History.len();seen[key] <- true;ordered.push(uid);
                local value=normalize(::DynamicCharacterDossier.Store.copy(snapshot));this.validateSnapshot(value);if(value.UID!=uid)throw "Normalizer changed archive identity";
                if(!this.same(records[key],value))changed=true;normalized[key] <- value;
                normalizedRows+=value.History.len();
                state.Index[key] <- {Page=page.Tail ? -1 : state.Pages.len(),Summary=this.summary(value)};
                this.rememberService(state,value);
                if(uid>state.MaximumUID)state.MaximumUID=uid;
            }
            if(rows!=page.Rows)throw "Archive directory row total mismatch";
            if(normalizedRows>this.HistoryRows)throw "Normalized archive page exceeds its history-row bound";
            // A validator may normalize a current saved record. Re-encode that page so
            // future selected reads use the exact validated normalized value.
            if(changed){blob=C.pack(normalized);unchanged=false;}
            if(page.Tail){a.Records=normalized;state.TailRows=0;foreach(record in normalized)state.TailRows+=record.History.len();state.TailPacked=blob;tailSeen=true;}
            else state.Pages.push({Packed=blob,UIDs=clone page.UIDs,Rows=normalizedRows});
            cursor+=page.Count;
        }
        if(cursor!=packed.Chunks.len() || directory.Index.len()!=seen.len() || directory.Order.len()!=seen.len())throw "Archive directory cardinality mismatch";
        local orderSeen={};foreach(uid in directory.Order) {
            if(typeof uid!="integer" || uid<1 || !(uid.tostring() in seen) || uid.tostring() in orderSeen)throw "Invalid archive order";
            orderSeen[uid.tostring()] <- true;state.Order.push(uid);
        }
        // Page UID order is the retained insertion order, not guessed native IDs.
        if(!this.same(ordered,state.Order))throw "Archive page order mismatch";
        if(unchanged)state.DirectoryPacked=::DynamicCharacterDossier.Store.copy(packed.Directory);
        return a;
    }
};
