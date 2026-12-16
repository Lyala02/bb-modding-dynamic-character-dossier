// Inspect extracted native flags through installed MSU and our actual codec.
// Does not reconstruct actors or load/edit a campaign in the game.
local root=vargv[0],values=dofile(vargv[1]),nativeFlags=vargv[2].tointeger();
if(vargv.len()>3) {
    local originalDofile=::dofile,reference=vargv[3],prefix="C:/path/to/reference/dossier";
    ::dofile=function(path,retval=false) {
        if(path.len()>=prefix.len() && path.slice(0,prefix.len())==prefix)path=reference+path.slice(prefix.len());
        return originalDofile(path,retval);
    };
}
::logInfo <- function(s){};::logWarning <- function(s){};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/distinctions","core/memorial_archive","core/former_archive",
    "integration/archive_codec","integration/compact_codec","core/archive_pages","integration/archive_storage","integration/fixture_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local flags=clone ::tag_collection;flags.m={};foreach(key,value in values)flags.set(key,value);
local D=::DynamicCharacterDossier,packed=D.ArchiveStorage.deserializeFlags("MemorialArchive",flags);
if(packed==null)throw "FAIL saved MSU stream absent";
if(packed.Codec!=2)throw "Unsupported older archive format; start a new campaign";
local A=D.MemorialArchive,raw=packed;
local archive=D.ArchivePages.restore(raw,"memorial",function(s){return ::DynamicCharacterDossier.MemorialArchive.validateView(s);});
local formerPacked=D.ArchiveStorage.deserializeFlags("FormerArchive",flags),former=D.ArchiveStorage.loadFormer(formerPacked);
D.ArchiveStorage.validateLinks(archive);D.ArchiveStorage.verifyDistinct(archive,former);
if(archive.Schema!=1 || nativeFlags>65535)throw "FAIL saved archive schema/capacity";
local bytes=0,chunks=0,rows=0,fixtures=0,linked={};
// Codec2 metadata lives in its own compact streams, including empty owners.
// Include directory/link streams and both owners rather than only body chunks.
local measure=null;
measure=function(value) {
    if(typeof value=="table")foreach(key,field in value) {
        if(key=="Chunks")foreach(chunk in field){bytes+=chunk.len();chunks++;}
        else if(typeof field=="table" || typeof field=="array")measure(field);
    }
    else if(typeof value=="array")foreach(field in value)measure(field);
};
measure(packed);if(formerPacked!=null)measure(formerPacked);
foreach(index,link in archive.Links) if(link!=null) {
    if(!A.contains(archive,link.UID) || link.UID in linked)throw "FAIL saved obituary UID link";
    linked[link.UID] <- true;
    // Normal native obituary times/causes need not equal display-day fields.
    // Validate stored links; exact synthetic fingerprints are checked below.
    if(A.rowUID(archive,index,link.Row)!=link.UID)throw "FAIL invalid stored obituary fingerprint";
}
foreach(uid in D.ArchivePages.uids(archive)) {
    local key=uid.tostring(),snapshot=A.get(archive,uid);
    if(snapshot.UID.tostring()!=key || snapshot.MemorialUID!=snapshot.UID || snapshot.OriginalDossierUID!=snapshot.UID
        || snapshot.History.len()>D.Store.HistoryLimit)throw "FAIL saved memorial identity/history bound";
    rows+=snapshot.History.len();
    if("Fixture" in snapshot && snapshot.Fixture=="DCD archive stress") {
        local catalogue="FixtureCatalogue" in snapshot ? snapshot.FixtureCatalogue : 1;
        local count="FixtureRows" in snapshot ? snapshot.FixtureRows : null;
        local expected=A.project(D.FixtureArchive.snapshot(snapshot.UID,"maximum",catalogue,count));
        if(!(snapshot.UID in linked) || !D.FixtureArchive.equal(snapshot,expected))throw "FAIL changed saved fixture field/type";
        local row={Name=expected.Name,Time=expected.Death.Day-1,TimeWithCompany=expected.DaysWithCompany,
            Kills=expected.Counters.kills,Battles=expected.Counters.battles,KilledBy=expected.Death.Cause,Expendable=false};
        local found=false;foreach(index,link in archive.Links) if(link!=null && link.UID==snapshot.UID) {
            if(A.rowUID(archive,index,row)!=snapshot.UID)throw "FAIL changed saved fixture fingerprint";
            found=true;break;
        }
        if(!found)throw "FAIL absent fixture fingerprint";
        fixtures++;
    }
}
print(format("{\"codec\":%d,\"records\":%d,\"formerRecords\":%d,\"historyRows\":%d,\"packedBytes\":%d,\"chunks\":%d,\"nativeFlags\":%d,\"exactFixtures\":%d,\"storedLinks\":%d}\n",
    packed.Codec,A.count(archive),D.ArchivePages.count(former),rows,bytes,chunks,nativeFlags,fixtures,linked.len()));
print("PASS saved archive inspection\n");
