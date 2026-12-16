// Complete production archive adapters plus installed MSU/native statistics and
// flags. Current codec2, two owners, UID seeding and rollback included.
local root=vargv[0],checks=0,hooks={};
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(s){};::logWarning <- function(s){};::logError <- function(s){throw s;};
::Math <- {max=function(a,b){return a>b?a:b;}};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
function flags(){local f=clone ::tag_collection;f.m={};return f;}
::new <- function(path){return flags();};
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,fn){
    local q={getObituaryInfo=null,create=null,addFallen=null,onSerialize=null,onDeserialize=null,gatherBrothers=null};hooks[path] <- q;fn(q);
}}};
local roster={Brothers=[],getAll=function(){return this.Brothers;}};
::World <- {Flags=flags(),State={},Statistics=clone ::statistics_manager,getPlayerRoster=function(){return roster;},getTime=function(){return {Days=21};}};
::World.Statistics.m={Flags=flags(),Fallen=[],News=[]};::World.Statistics.setdelegate(getroottable());
foreach(file in ["core/store","core/milestones","core/extensions","core/distinctions","core/camp_mentor","core/personal_records","core/presentation","core/observations","core/memorial_archive","integration/characters",
    "integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage","integration/memorials","integration/fixture_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,P=D.ArchivePages,A=D.MemorialArchive,F=D.FormerArchive,S=::World.Statistics;
D.Extensions.registerPresentation("storage_audit","storage_audit:training","training");D.Extensions.freeze();
D.FormerBrothers <- {current=function(){if(!("DCDFormerArchive" in S.m))S.m.DCDFormerArchive <- F.newData();return S.m.DCDFormerArchive;}};
local q=hooks["scripts/statistics/statistics_manager"];
S.create=q.create(S.create);S.onSerialize=q.onSerialize(S.onSerialize);S.onDeserialize=q.onDeserialize(S.onDeserialize);
function save(){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);S.onSerialize(out);::MSU.System.Serialization.clearFlags();return out.getData();}
function load(stream){S.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,stream));}
function row(s){return {Name=s.Name,Time=s.Death.Day-1,TimeWithCompany=s.DaysWithCompany,Kills=s.Counters.kills,Battles=s.Counters.battles,KilledBy=s.Death.Cause,Expendable=false};}
function former(uid) {
    local d=D.Store.newData(uid,2,2,0,0,false);
    d.Name <- "Same Name";d.Title <- "the Eyeless";d.Level <- 1;d.Background <- "Farmhand";d.DaysWithCompany <- 3;
    d.CurrentPermanentInjuries <- [];d.NotableKill=null;d.FormerUID <- uid;d.OriginalDossierUID <- uid;
    d.Departure <- {Day=5,Kind="dismissed",CompensationSelected=false,Reason="His trial ended "+uid};
    D.Store.record(d,"recruited",{},2);D.Store.record(d,"dismissed",{compensationSelected=false},5,{importance="anchor"});
    d.Unknown <- {Exact=-0.0,Extra=[null,1.5,true,"é Україна"]};
    return d;
}
local empty=save();
check(A.count(D.Memorials.current())==0 && F.count(D.FormerBrothers.current())==0,"new campaigns own two empty independent paged archives");
local legacy=A.newData(3),one=D.FixtureArchive.snapshot(1000,"maximum",2),two=D.FixtureArchive.snapshot(1003,"maximum",2);
D.Extensions.setPresentation("storage_audit",one,"storage_audit:training",{Title="Shield Drill",Text="Actual recorded training provenance.",Icon="ui/skills/active_10.png",Day=2,Enabled=false});
A.add(legacy,one);A.add(legacy,two);
local phantom=row(one);phantom.Name="Untracked native death";
S.m.Fallen=[phantom,row(two),row(one)];A.link(legacy,2,S.m.Fallen[2],1000);A.link(legacy,1,S.m.Fallen[1],1003);
legacy.PageState.Header.ExtraHeader <- {Preserved="current extension",Zero=-0.0};
local legacyPacked=D.ArchiveStorage.pack(legacy,"memorial"),upgraded=D.ArchiveStorage.loadMemorial(legacyPacked,S.m.Fallen);
check(P.isPaged(upgraded) && A.count(upgraded)==2 && P.same(P.materialize(upgraded),P.materialize(legacy)),"current codec2 retains all fields and types");
check(A.rowUID(upgraded,0,S.m.Fallen[0])==null && A.rowUID(upgraded,1,S.m.Fallen[1])==1003 && A.rowUID(upgraded,2,S.m.Fallen[2])==1000,"legacy sparse reordered obituary links retain exact native indexes");
check(format("%.9g",P.materialize(upgraded).ExtraHeader.Zero)=="-0","current codec2 preserves signed zero");
S.m.DCDArchive=upgraded;
for(local i=1;i<=70;i++)F.add(D.FormerBrothers.current(),former(i));
check(F.count(D.FormerBrothers.current())==70 && D.FormerBrothers.current().Records.len()<32,"former tail stays bounded without dropping dismissed brothers");
local expectedM=P.materialize(upgraded),expectedF=P.materialize(D.FormerBrothers.current()),saved=save();
load(saved);
check(P.same(P.materialize(D.Memorials.current()),expectedM) && P.same(P.materialize(D.FormerBrothers.current()),expectedF),"two archives preserve every field/type through actual MSU/native statistics save/load");
check(A.get(D.Memorials.current(),1000).Extensions.Providers.storage_audit.Presentations["storage_audit:training"].Enabled==false
    && A.get(D.Memorials.current(),1000).Extensions.Providers.storage_audit.Presentations["storage_audit:training"].Day==2,"current typed Training ownership, disabled status and actual date survive archived MSU/native framing");
check(F.count(D.FormerBrothers.current())==70 && A.rowUID(D.Memorials.current(),1,S.m.Fallen[1])==1003,"former storage does not alter native Fallen identity or count");
local packed=P.pack(D.FormerBrothers.current());
check(packed.Codec==2 && P.same(packed,P.pack(D.FormerBrothers.current())),"unchanged pages and tail save deterministically with cached bytes");
local firstPage=P.summaries(D.FormerBrothers.current(),0,50),lastPage=P.summaries(D.FormerBrothers.current(),50,50);
check(firstPage.len()==50 && firstPage[0].UID==70 && lastPage.len()==20 && lastPage.top().UID==1,"summary pagination keeps newest-first identical-name identities");
for(local i=1;i<=70;i++)F.get(D.FormerBrothers.current(),i);
check(D.FormerBrothers.current().PageState.Cache.len()<=2,"browsing retains at most two decoded sealed pages");
local invalid=D.Store.copy(packed);invalid.Kind="memorial";
check(rejects(function(){D.ArchiveStorage.loadFormer(invalid);}),"wrong owner kind fails closed");
check(rejects(function(){D.ArchiveStorage.loadMemorial(packed,S.m.Fallen);}),"former packing cannot load as Fallen");
local colliding=F.newData();F.add(colliding,former(1000));
check(rejects(function(){D.ArchiveStorage.verifyDistinct(D.Memorials.current(),colliding);}),"shared dossier UID cannot be both fallen and dismissed");
local broFlags=flags(),bro={getFlags=function(){return broFlags;}};roster.Brothers=[bro];::World.Flags.set("DCD.NextUID",0);
check(D.Characters.uid(bro)==1004,"allocation reconciles living and both archived identity namespaces");
local otherFlags=flags(),other={getFlags=function(){return otherFlags;}};roster.Brothers.push(other);::World.Flags.set("DCD.NextUID",2147483647);
check(rejects(function(){D.Characters.uid(other);}) && !otherFlags.has("DCD.UID"),"exhausted signed native UID never wraps or allocates a duplicate");
load(empty);
check(A.count(D.Memorials.current())==0 && F.count(D.FormerBrothers.current())==0 && S.m.Fallen.len()==0,"rollback to pre-departure save removes all future archive records");
load(saved);
S.create();check(A.count(D.Memorials.current())==0 && F.count(D.FormerBrothers.current())==0,"native new statistics create clears both campaign archive owners");
// Retired wire format is refused before decoding.
check(rejects(function(){D.ArchiveStorage.loadMemorial({Codec=1,Tokens=0,Chunks=[]},S.m.Fallen);}),"codec1 is unsupported");
local originalDeserialize=::MSU.Serialization.deserialize,deserializations=0;
// Native MSU returns null on missing data: distinguish that from a truly absent
// mod owner, and validate its allocating outer envelope before decoding.
function envelope(value,id="FormerArchive") {
    local f=flags(),out=::MSU.Class.FlagSerializationEmulator(::CodecTestMod,id,f);
    ::MSU.Serialization.serialize(value,out);out.storeDataInFlagContainer();return f;
}
local prefix="MSU.mod_dynamic_character_dossier.FormerArchive";
local clean=envelope(packed);
check(P.same(D.ArchiveStorage.deserializeFlags("FormerArchive",clean),packed),"strict native envelope reads valid codec2 through installed MSU");
check(D.ArchiveStorage.deserializeFlags("FormerArchive",flags())==null,"truly absent legacy owner remains supported");
foreach(part in [".data.0",".type.0",""]) {
    local broken=envelope(packed);broken.remove(prefix+part);
    check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",broken);}),"missing native envelope part fails closed "+part);
}
local extras=envelope(packed);extras.set(prefix+".data.99999",true);
check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",extras);}),"trailing orphan flags cannot be ignored");
local barePrefix=flags();barePrefix.set(prefix+".",true);
check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",barePrefix);}),"bare trailing-dot owner prefix is corrupt data, not an absent legacy archive");
foreach(length in [-1,0,1.5,32768]) {
    local broken=envelope(packed);broken.set(prefix,length);
    check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",broken);}),"invalid native length fails before hydration");
}
local forged=envelope([]);forged.set(prefix+".data.5",2147483647);forged.set(prefix+".type.5",::MSU.Serialization.DataType.U32);
deserializations=0;::MSU.Serialization.deserialize=function(input){deserializations++;return originalDeserialize(input);};
check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",forged);}) && deserializations==0,"outer huge array rejected before MSU allocation");
local badPrimitive=envelope(packed);badPrimitive.set(prefix+".data.0",true);
check(rejects(function(){D.ArchiveStorage.deserializeFlags("FormerArchive",badPrimitive);}) && deserializations==0,"typed flag corruption is explicitly rejected before MSU logging-only validators");
::MSU.Serialization.deserialize=originalDeserialize;
local nativeRead=::statistics_manager.onDeserialize;
local incomplete=q.onDeserialize(function(input){nativeRead.call(this,input);this.getFlags().remove(prefix+".data.0");});
// CLI reports this expected callback error despite the outer catch. Uncaught
// failures still omit PASS and fail the runner.
seterrorhandler(function(error){});
check(rejects(function(){incomplete.call(S,::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,saved));})
    && A.count(D.Memorials.current())==0 && F.count(D.FormerBrothers.current())==0,"incomplete second owner rejects entire load without publishing the first");
local badLinks=D.Store.copy(expectedM);badLinks.Links[1].Row.Name=false;
check(rejects(function(){D.ArchiveStorage.loadMemorial(P.pack(P.fromPlain(badLinks,"memorial")),S.m.Fallen);}),"owned native fingerprint validates consumed string fields");
badLinks=D.Store.copy(expectedM);badLinks.Links[1].Row.Kills=-1;
check(rejects(function(){D.ArchiveStorage.loadMemorial(P.pack(P.fromPlain(badLinks,"memorial")),S.m.Fallen);}),"owned native fingerprint rejects negative totals");
badLinks=D.Store.copy(expectedM);badLinks.Links[0]=D.Store.copy(badLinks.Links[1]);
check(rejects(function(){D.ArchiveStorage.loadMemorial(P.pack(P.fromPlain(badLinks,"memorial")),S.m.Fallen);}),"one memorial cannot bind multiple obituary indexes even with valid recomputed checksums");
load(saved);
local badRaw=P.materialize(D.Memorials.current());
badRaw.Records["1000"].Background={Unexpected="object"};
local badOwner=P.fromPlain(badRaw,"memorial"),badPacking=P.pack(badOwner);
check(rejects(function(){D.ArchiveStorage.loadMemorial(badPacking,S.m.Fallen);}),"whole archive validation catches malformed presentation even with valid recomputed checksums");
local nativeWrites=0;
D.Persistence <- {clearPendingFlags=function(){::MSU.System.Serialization.clearFlags();}};
local beforeFlags=flags();S.m.Flags=beforeFlags;
for(local i=0;i<65535;i++)beforeFlags.set("AnotherOwner"+i,true);
local guarded=q.onSerialize(function(out){nativeWrites++;});
// The CLI prints callback exceptions even when caught. Missing PASS still makes
// an unexpected uncaught failure fail the aggregate; mute expected injection.
seterrorhandler(function(error){});
check(rejects(function(){guarded.call(S,null);}) && nativeWrites==0,"combined archive capacity guard refuses overflow before statistics native serialization");
check(beforeFlags.m.len()==65535 && ::MSU.System.Serialization.EmulatorsToClear.len()==0,"capacity failure clears both staged archives and preserves unrelated flags");
print("PASS "+checks+" archive storage checks\n");
