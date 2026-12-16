// Fresh adversarial production storage checks. Codec checksums are recomputed
// for semantic corruptions, so these exercise validation rather than the digest.
local root=vargv[0],checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(v){};::logWarning <- function(v){};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/presentation","core/memorial_archive","integration/archive_codec",
    "integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage","integration/fixture_archive"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,A=D.MemorialArchive,F=D.FormerArchive,P=D.ArchivePages,C=D.CompactCodec;
function former(uid=91) {
    local s=S.newData(uid,3,1,1,1,false);
    s.FormerUID <- uid;s.OriginalDossierUID <- uid;s.Name <- "Hermann";s.Title <- "the Steady";s.Background <- "Farmhand";
    s.Level <- 3;s.DaysWithCompany <- 3;s.CurrentPermanentInjuries <- [];
    s.Departure <- {Day=4,Kind="dismissed",CompensationSelected=false,Reason="His trial ended."};
    D.Milestones.award(s,"blooded",3,"observed",{enemy="Brigand Thug"},false);
    S.record(s,"dismissed",{compensationSelected=false},4);
    return F.validateSnapshot(s);
}
function memorial(uid=92) {return A.validateView(D.FixtureArchive.snapshot(uid,"representative",2,3));}
function formerNormalize(s){return F.validateSnapshot(s);}
function memorialNormalize(s){return A.validateView(s);}
// Wrap unchecked snapshots using the generic owner. Production full-load
// callbacks must reject malformed domain fields even with valid wire metadata.
function blob(snapshot,kind) {local owner=P.newData(kind);P.add(owner,snapshot);return P.pack(owner);}
function invalidFormer(change,message) {
    local s=former();change(s);
    check(rejects(function(){F.validateSnapshot(S.copy(s));}),message+" (direct)");
    local wire=blob(s,"former");
    check(rejects(function(){P.restore(wire,"former",formerNormalize);}),message+" (checksummed page)");
}
function invalidMemorial(change,message) {
    local s=memorial();change(s);
    check(rejects(function(){A.validateView(S.copy(s));}),message+" (direct)");
    local wire=blob(s,"memorial");
    check(rejects(function(){P.restore(wire,"memorial",memorialNormalize);}),message+" (checksummed page)");
}
local before=former(),valid=F.validateSnapshot(S.copy(before));
check(P.same(before,valid),"valid normalized Former life remains idempotent");
check(D.Presentation.prepare(S.copy(valid)).MilestoneList.len()==before.Milestones.len(),"valid scalar medal contexts present immediately");
invalidFormer(function(s){s.MilestoneDetails.blooded.Data={enemy={Name="nested"}};},"Former medal data requires the owned flat scalar envelope");
invalidFormer(function(s){s.MilestoneDetails.blooded.Data={a=1,b=2,c=3,d=4,e=5,f=6,g=7,h=8,i=9};},"Former medal data obeys eight-field capacity");
invalidFormer(function(s){local text="";for(local i=0;i<257;i++)text+="x";s.MilestoneDetails.blooded.Data.enemy=text;},"Former medal data obeys scalar text capacity");
invalidFormer(function(s){local name="";for(local i=0;i<65;i++)name+="k";s.MilestoneDetails.blooded.Data[name] <- 1;},"Former medal field names obey scalar identifier capacity");
foreach(schema in [1.0,true,"1",null]) {
    local saved=schema;
    invalidFormer(function(s){s.Schema=saved;},"Former dossier schema requires integer one");
    invalidMemorial(function(s){s.Schema=saved;},"Memorial dossier schema requires integer one");
}
foreach(marker in [2.0,true,"2",0,3,null]) {
    local saved=marker;invalidMemorial(function(s){s.MemorialProjection=saved;},"Memorial projection rejects invalid and unknown owned versions");
}
foreach(field in ["MemorialProjection","MemorialEpoch"]) {
    local saved=field;invalidFormer(function(s){s[saved] <- 1;},"Former lives cannot retain Memorial lifecycle markers");
}
foreach(field in ["FormerProjection","FormerEpoch"]) {
    local saved=field;invalidMemorial(function(s){s[saved] <- 1;},"Memorial lives cannot retain Former lifecycle markers");
}
// Permitted legacy projection one and absent markers both migrate honestly.
local legacy=memorial();legacy.MemorialProjection=1;
check(rejects(function(){A.validateView(legacy);}),"older projection one is rejected");
local absent=memorial();delete absent.MemorialProjection;
check(A.validateView(absent).MemorialProjection==2,"current unprojected snapshot is normalized at creation");
local unknown=former();unknown.UnknownRoot <- {Mixed=[null,1.25,-0.0,"é"]};
unknown.MilestoneDetails.future_medal <- {day=null,source="consumer",Data={text="Future context"},Extra={Preserved=true}};
local roundtrip=P.restore(blob(unknown,"former"),"former",formerNormalize);
check(P.same(P.get(roundtrip,unknown.UID),unknown),"valid unknown snapshot and medal extensions remain lossless");
// A migration callback must never repair a mismatched UID into another life.
local bad={Schema=1,Records={},Links=[]},original=former(2),callbacks=0;
bad.Records["1"] <- original;
check(rejects(function(){P.restore(bad,"former",function(s){callbacks++;s.UID=1;s.FormerUID=1;s.OriginalDossierUID=1;return s;});}) && callbacks==0,
    "plain migration rejects mismatched identity before invoking a normalizer");
foreach(schema in [2,1.0,null]) {
    local invalid={Schema=schema,Records={"91":former()},Links=[]};callbacks=0;
    check(rejects(function(){P.restore(invalid,"former",function(s){callbacks++;return s;});}) && callbacks==0,
        "plain archive validates root schema before invoking a normalizer");
}
// Preserve completed storage across failed additions at a sealing boundary.
local owner=P.newData("former");for(local i=1;i<=31;i++)P.add(owner,former(i));
local snapshot=P.materialize(owner),packed=P.pack(owner),directory=owner.PageState.DirectoryPacked;
local invalid=former(32);invalid.Extra <- function(){};
check(rejects(function(){P.add(owner,invalid);}) && P.same(P.materialize(owner),snapshot) && P.same(P.pack(owner),packed)
    && owner.PageState.DirectoryPacked==directory,"failed boundary add preserves tail, index, order and encoded directory");
P.add(owner,former(32));P.add(owner,former(33));
check(owner.PageState.Pages.len()==1 && owner.Records.len()==1 && P.count(owner)==33,"successful next additions retain the sealed page and mutable tail");
check(P.same(P.materialize(P.restore(P.pack(owner),"former",formerNormalize)),P.materialize(owner)),"post-failure successful owner save retains every completed life");
// A damaged real owner must not be imported as a plain archive containing only
// its tail, which would hide sealed lives and permit persistent UID reuse.
foreach(damage in [function(a){delete a.PageState.DirectoryPacked;},function(a){a.PageState.Index=[];},
    function(a){a.PageState.OwnerVersion=2;},function(a){a.PageState.Kind="unknown";},
    function(a){a.PageState.Cache=null;},function(a){a.Schema=2;},function(a){a.Records=null;},function(a){a.Links={};}]) {
    local broken=S.copy(owner);damage(broken);callbacks=0;
    check(!P.isPaged(broken) && P.claimsPaged(broken),"corrupt declared owner is distinguished from a plain legacy archive");
    check(rejects(function(){P.restore(broken,"former",function(s){callbacks++;return F.validateSnapshot(s);});}) && callbacks==0,
        "corrupt declared owner rejects before a tail-only normalizer import");
    check(rejects(function(){P.fromPlain(broken,"former");}),"corrupt declared owner cannot use direct plain import");
}
local oldHeader={Schema=1,Records={"91":former()},Links=[],PageState={OwnerVersion=1,Custom="Unknown old root extension"}};
check(rejects(function(){P.restore(oldHeader,"former",formerNormalize);}),"plain older root is rejected even with partial owner-shaped extension");
// Same names and identical totals cannot bind a single UID to two obituary rows.
local deaths=A.newData(2),one=memorial(100),two=memorial(101);
A.add(deaths,one);A.add(deaths,two);
local row={Name="The Same",Time=4,TimeWithCompany=3,Kills=1,Battles=1,KilledBy="His life ended.",Expendable=false};
check(A.link(deaths,0,row,100) && A.link(deaths,0,S.copy(row),100),"first exact native binding and identical repeated binding remain valid");
local mapping=S.copy(deaths.Links);
check(!A.link(deaths,1,S.copy(row),100) && P.same(mapping,deaths.Links),"same UID cannot bind a second identical-looking native row");
check(!A.link(deaths,0,S.copy(row),101) && P.same(mapping,deaths.Links),"occupied row cannot silently replace its completed life");
local altered=S.copy(row);altered.Kills++;
check(!A.link(deaths,0,altered,100) && P.same(mapping,deaths.Links),"same UID cannot silently rewrite its exact native fingerprint");
check(!A.link(deaths,1.0,row,101) && P.same(mapping,deaths.Links),"link index requires an integer before mutation");
check(A.link(deaths,1,S.copy(row),101) && A.rowUID(deaths,0,row)==100 && A.rowUID(deaths,1,row)==101,
    "two distinct identical-looking lives retain independent native mappings");
// Deterministic bounded combinations expose hash-order/key/type edge cases;
// these exercise the real writer/reader, not a second codec implementation.
local seed=53;
for(local sample=0;sample<64;sample++) {
    seed=(seed*251+37)%100000;
    local value={Integer=seed,Float=(seed%1000)*0.125,Zero=sample%2==0 ? -0.0 : 0.0,
        Text="é 中;:"+seed+format("%c",0),Flag=sample%2==0,Absent=null,Mixed={},Repeated=[]};
    value.Mixed[seed%7] <- seed;value.Mixed[(seed%7).tostring()] <- seed*0.125;
    value.Mixed[""] <- {Inner=[null,false,"delimiter;q1;s3:abc"]};
    for(local item=0;item<sample%9;item++)value.Repeated.push({Same="shared 字",Index=item,Other="shared 字"});
    foreach(mode in ["tags","intern","envelopes"])
        check(P.same(value,C.unpack(C.pack(value,mode))),"deterministic mixed typed codec combination survives "+mode);
    check(P.same(C.pack(value),C.pack(S.copy(value))),"deterministic mixed codec output is stable after deep copy");
}
local migrated=P.restore(P.pack(owner),"former",function(s){s.Name="Renormalized "+s.UID;s.UnknownMigration <- {Retained=-0.0};return F.validateSnapshot(s);});
local selected=P.get(migrated,1),resaved=P.pack(migrated),summary=P.summaries(migrated,32,1)[0];
check(selected.Name=="Renormalized 1","sealed snapshot migration retains the normalized selected name");
check(summary.Name==selected.Name,"sealed snapshot migration rebuilds the consumed name summary");
check(typeof selected.UnknownMigration.Retained=="float" && format("%.9g",selected.UnknownMigration.Retained)=="-0",
    "sealed snapshot migration retains the unknown signed-zero field");
check(P.same(P.materialize(P.restore(resaved,"former",formerNormalize)),P.materialize(migrated)),
    "migrated sealed pages retain exact normalized values after another save");
local twoShort=P.newData("former");P.add(twoShort,former(1));P.add(twoShort,former(2));local clean=P.pack(twoShort);
check(rejects(function(){P.restore(clean,"former",function(s){
    for(local i=0;i<128;i++)S.record(s,"extra_record",{text="Added by a migrating normalizer"},4);
    return F.validateSnapshot(s);
});}) && P.same(P.pack(twoShort),clean),"normalizer cannot expand one page beyond its cumulative row bound or mutate the source owner");
// Mutable link and owner state is revalidated before native save emission,
// even when all record pages have already been packed and cached.
local G=D.ArchiveStorage;
check(rejects(function(){G.pack(P.newData("former"),"memorial");}),"already-paged Former cannot be serialized as a Memorial owner");
check(rejects(function(){G.pack(P.newData("memorial"),"former");}),"already-paged Memorial cannot be serialized as a Former owner");
check(rejects(function(){G.pack(P.newData("former"),"unknown");}),"already-paged owner cannot bypass requested-kind validation");
local badFormer=P.newData("former");badFormer.Links.push(null);local formerBefore=P.materialize(badFormer);
check(rejects(function(){G.pack(badFormer,"former");}) && P.same(P.materialize(badFormer),formerBefore)
    && badFormer.PageState.DirectoryPacked==null,"Former mutable links reject before cache mutation or native save");
local badMemorial=P.newData("memorial");A.add(badMemorial,memorial(100));
badMemorial.Links=[{UID=100,Row=S.copy(row)},{UID=100,Row=S.copy(row)}];
check(rejects(function(){G.pack(badMemorial,"memorial");}),"duplicate mutable Memorial link UID rejects before native save");
badMemorial.Links.remove(1);badMemorial.Links[0].Row.Kills=1.0;
check(rejects(function(){G.pack(badMemorial,"memorial");}),"mutable Memorial fingerprint primitive types reject before native save");
badMemorial.Links[0].Row.Kills=1;local validWire=G.pack(badMemorial,"memorial");
check(P.same(P.materialize(G.loadMemorial(validWire,[row])),P.materialize(badMemorial)),"valid mutable Memorial links save and load exactly");
check(P.count(G.loadFormer(G.pack(P.newData("former"),"former")))==0,"valid empty Former owner saves and loads normally");
print("PASS "+checks+" audited storage checks\n");
