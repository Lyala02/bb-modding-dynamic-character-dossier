// Optional production growth measurement. Run through the reference bootstrap,
// never through the game. Each row is one Squirrel clock() CPU measurement.
local root=vargv[0],profile=vargv[1],size=vargv[2].tointeger(),checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
::logInfo <- function(v){};::logWarning <- function(v){};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/fixture_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,P=D.ArchivePages,C=D.ArchiveCodec,kind=profile=="short" ? "former" : "memorial";
function flags(){local f=clone ::tag_collection;f.m={};return f;}
function bytes(p){local n=0;foreach(c in p.Chunks)n+=c.len();return n;}
function nativeRoundtrip(packed) {
    local f=flags(),began=clock();::CodecTestSerialization.flagSerialize("ProductionArchive",packed,f);
    local serializeMs=(clock()-began)*1000,flagCount=f.m.len(),out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);
    began=clock();f.onSerialize(out);local writeMs=(clock()-began)*1000,stream=out.getData();::MSU.System.Serialization.clearFlags();
    local loaded=flags();began=clock();loaded.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,stream));
    local readMs=(clock()-began)*1000;began=clock();local result=::CodecTestSerialization.flagDeserialize("ProductionArchive",null,null,loaded),deserializeMs=(clock()-began)*1000;
    ::MSU.System.Serialization.clearFlags();check(::DynamicCharacterDossier.ArchivePages.same(packed,result),"installed MSU/native methods retain packed values exactly");
    return {Packed=result,Flags=flagCount,Serialize=serializeMs,Write=writeMs,Read=readMs,Deserialize=deserializeMs};
}
local raw={Schema=1,Records={},Links=[],RootExtra={Unknown="preserved",Float=1.0,Zero=-0.0,Null=null}},owner=P.newData(kind);
owner.PageState.Header.RootExtra <- S.copy(raw.RootExtra);
local normalize=kind=="former" ? function(d){return D.FormerArchive.validateSnapshot(d);} : function(d){return D.MemorialArchive.validateView(d);};
local began=clock(),sourceRows=0;
for(local uid=1;uid<=size;uid++) {
    local d;
    if(profile=="short") {
        d=S.newData(uid,uid+1,uid+1,0,0,false);
        d.Name <- "Trial brother "+uid;d.NameOnly <- d.Name;d.Title <- "";d.Background <- "Farmhand";d.Level <- 1;d.DaysWithCompany <- 2;
        d.CurrentPermanentInjuries <- [];d.FinalInjuries <- [];
        d.FormerUID <- uid;d.OriginalDossierUID <- uid;
        d.Departure <- {Day=uid+3,Kind="dismissed",CompensationSelected=uid%2==0,Reason="Trial dismissal "+uid+" after an uneventful service."};
        S.record(d,"joined",{category="service"},uid+1);
    } else {
        d=D.FixtureArchive.snapshot(uid,"maximum",2,256);
        if(profile=="unique")foreach(index,entry in d.History)if(entry.Type=="narrative_event") {
            local text="Unique long text for UID "+uid+" entry "+index+". ";
            while(text.len()<256)text+="One distinct moment with a separate human account. ";
            entry.Data.text=text.slice(0,256);entry.Data.title="Unique title "+uid+" "+index;
        }
    }
    d.UnknownExtra <- {Unicode="é Україна 中 🛡",Float=1.5,Zero=-0.0,Null=null,Mixed={}};
    d.UnknownExtra.Mixed[1] <- "integer";d.UnknownExtra.Mixed["1"] <- 1.0;
    d=normalize(d);raw.Records[uid.tostring()] <- S.copy(d);sourceRows+=d.History.len();P.add(owner,d);
    if(kind=="memorial")raw.Links.push({UID=uid,Row={Name=d.Name,Time=d.Death.Day-1,TimeWithCompany=d.DaysWithCompany,Kills=d.Counters.kills,Battles=d.Counters.battles,KilledBy=d.Death.Cause,Expendable=false}});
}
owner.Links=S.copy(raw.Links);local buildMs=(clock()-began)*1000;
check(P.same(P.materialize(owner),raw),"complete typed source including sparse-compatible native links and unknown fields");
owner.PageState.Cache={};owner.PageState.LRU=[];collectgarbage();
began=clock();local packed=P.pack(owner),packMs=(clock()-began)*1000;
began=clock();local cached=P.pack(owner),cachedPackMs=(clock()-began)*1000;
check(P.same(packed,cached),"repeat save retains cached page payloads");
local packedBytes=bytes(packed)+bytes(packed.Directory)+bytes(packed.Links),chunks=packed.Chunks.len()+packed.Directory.Chunks.len()+packed.Links.Chunks.len(),directoryBytes=bytes(packed.Directory),linkBytes=bytes(packed.Links);
local outer=nativeRoundtrip(packed),calls=0;began=clock();local restored=P.restore(outer.Packed,kind,function(d){calls++;return normalize(d);}),restoreMs=(clock()-began)*1000;
check(calls==size && P.count(restored)==size && restored.PageState.Cache.len()==0,"all records validated eagerly and decoded sealed pages discarded");
began=clock();local one=P.get(restored,1),decodeOneMs=(clock()-began)*1000;check(P.same(one,raw.Records["1"]),"selected snapshot decodes with exact typed equality");
began=clock();local materialized=P.materialize(restored),materializeMs=(clock()-began)*1000;check(P.same(raw,materialized),"all records survive core validator plus actual installed MSU/native serialization methods");
check(P.maxUID(restored)==size && restored.PageState.Cache.len()<=2,"derived allocator and decoded cache remain bounded");
began=clock();local afterLoad=P.pack(restored),afterLoadPackMs=(clock()-began)*1000;
check(P.same(packed,afterLoad),"validated unchanged load keeps encoded pages reusable");
print(format("{\"profile\":\"%s\",\"records\":%d,\"pages\":%d,\"packedBytes\":%d,\"flags\":%d,\"packMs\":%.3f,\"cachedPackMs\":%.3f,\"eagerRestoreMs\":%.3f,\"typedEquality\":true,\"nativeFlagMethods\":true,\"checks\":%d}\n",profile,size,owner.PageState.Pages.len(),packedBytes,outer.Flags,packMs,cachedPackMs,restoreMs,checks));
print("PASS "+checks+" production growth checks\n");
