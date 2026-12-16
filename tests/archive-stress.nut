// Optional measured stress run, using installed MSU and native statistics/flags.
// clock() is the CLI interpreter clock, not the game's cached frame clock.
local root=vargv[0],size=vargv[1].tointeger(),profile=vargv[2],hooks={};
::logInfo <- function(s){};::logWarning <- function(s){};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile("C:/path/to/reference/dossier/vanilla/scripts/statistics/statistics_manager.nut");
function flags(){local f=clone ::tag_collection;f.m={};return f;}
::new <- function(path){return flags();};
dofile(root+"/tests/msu-codec-bootstrap.nut");

::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,fn){local q={getObituaryInfo=null,create=null,addFallen=null,onSerialize=null,onDeserialize=null,gatherBrothers=null};hooks[path] <- q;fn(q);}}};
::World <- {Statistics=clone ::statistics_manager};
::World.Statistics.m={Flags=flags(),Fallen=[],News=[]};::World.Statistics.setdelegate(getroottable());
foreach(file in ["core/store","core/milestones","core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage","integration/memorials","integration/fixture_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
::DynamicCharacterDossier.FormerBrothers <- {current=function(){local D=::DynamicCharacterDossier,stats=::World.Statistics;if(!("DCDFormerArchive" in stats.m))stats.m.DCDFormerArchive <- D.FormerArchive.newData();return stats.m.DCDFormerArchive;}};
local D=::DynamicCharacterDossier,S=::World.Statistics,A=D.MemorialArchive,stats=hooks["scripts/statistics/statistics_manager"];
local rows=vargv.len()>4 ? vargv[4].tointeger() : D.Store.HistoryLimit;
if(vargv.len()>3 && vargv[3]=="raw")A.project=function(snapshot){return D.Store.copy(snapshot);};
S.onSerialize=stats.onSerialize(S.onSerialize);S.onDeserialize=stats.onDeserialize(S.onDeserialize);
function save(){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);S.onSerialize(out);::MSU.System.Serialization.clearFlags();return out.getData();}
function load(stream){S.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,stream));}
local before=save(),began=clock();
for(local i=1;i<=size;i++) {
    local d=D.FixtureArchive.snapshot(i,profile,2,rows);
    A.add(D.Memorials.current(),d);
    local row={Name=d.Name,Time=d.Death.Day-1,TimeWithCompany=d.DaysWithCompany,Kills=d.Counters.kills,Battles=d.Counters.battles,KilledBy=d.Death.Cause,Expendable=false};
    S.m.Fallen.push(row);D.Memorials.current().Links.push(null);A.link(D.Memorials.current(),i-1,row,i);
}
local buildMs=(clock()-began)*1000;
began=clock();local packed=D.ArchiveStorage.pack(D.Memorials.current(),"memorial"),packMs=(clock()-began)*1000,bytes=0;
began=clock();local cached=D.ArchiveStorage.pack(D.Memorials.current(),"memorial"),cachedPackMs=(clock()-began)*1000;
if(!D.FixtureArchive.equal(cached,packed))throw "FAIL cached current output differs";
foreach(chunk in packed.Chunks) {if(chunk.len()>16384)throw "FAIL oversized chunk";bytes+=chunk.len();}
local chunkCount=packed.Chunks.len(),probe=flags();::CodecTestSerialization.flagSerialize("Probe",packed,probe);local flagCount=probe.m.len();::MSU.System.Serialization.clearFlags();
if(flagCount>=65535)throw "FAIL native flag limit";
packed=null;probe=null;
local expected=D.ArchivePages.materialize(D.Memorials.current());began=clock();local stream=save(),saveMs=(clock()-began)*1000;
began=clock();load(stream);local loadMs=(clock()-began)*1000;
if(!D.FixtureArchive.equal(expected,D.ArchivePages.materialize(D.Memorials.current())))throw "FAIL changed archived field, type or identity";
for(local i=0;i<size;i++) if(A.rowUID(D.Memorials.current(),i,S.m.Fallen[i])!=i+1)throw "FAIL wrong memorial mapping";
load(before);if(D.Memorials.current().Records.len()!=0 || S.m.Fallen.len()!=0)throw "FAIL rollback leaked archive";
print(format("{\"records\":%d,\"profile\":\"%s\",\"entriesEach\":%d,\"packedBytes\":%d,\"chunks\":%d,\"flags\":%d,\"buildMs\":%.1f,\"cachedPackMs\":%.1f,\"packMs\":%.1f,\"saveMs\":%.1f,\"loadMs\":%.1f,\"exactEquality\":true,\"mapping\":true,\"rollback\":true,\"cachedCodecBytes\":true}\n",size,profile,rows,bytes,chunkCount,flagCount,buildMs,cachedPackMs,packMs,saveMs,loadMs));
print("PASS archive stress\n");
