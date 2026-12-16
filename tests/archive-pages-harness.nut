// Production codec2/page owner, actual installed MSU/native flag methods. No BB launch.
local root=vargv[0],checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(v){};::logWarning <- function(v){};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/personal_records","core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,C=D.CompactCodec,P=D.ArchivePages;
function flags(){local f=clone ::tag_collection;f.m={};return f;}
function equal(a,b){return ::DynamicCharacterDossier.ArchivePages.same(a,b);}
function normalize(snapshot){return ::DynamicCharacterDossier.Store.restore(snapshot,snapshot.UID);}
function snapshot(uid,rows=1) {
    local d=::DynamicCharacterDossier.Store.newData(uid,uid+1,uid+1,uid%7,uid*3,false);
    d.Name <- "Brother "+uid;d.NameOnly <- d.Name;d.Title <- "the Remembered";d.Level <- 3;d.DaysWithCompany <- 2;
    d.Background <- "Farmhand";d.CurrentPermanentInjuries <- [];d.FinalInjuries <- [];
    d.Departure <- {Day=uid+3,Kind="dismissed",CompensationSelected=uid%2==0,Reason="His trial ended after a short service "+uid+"."};
    d.UnknownExtra <- {Unicode="é Україна 中 🛡",Float=1.5,Zero=-0.0,Null=null,Nested=[true,false,{Value="kept"}]};
    d.UnknownExtra[1] <- "integer";d.UnknownExtra["1"] <- 1.0;
    for(local i=0;i<rows;i++)::DynamicCharacterDossier.Store.record(d,"unknown_entry",{text="A unique remembered moment "+uid+":"+i},uid+1);
    return d;
}
function crafted(raw,tokens){return {Codec=2,Tokens=tokens,Chunks=[raw],Digest=::DynamicCharacterDossier.CompactCodec.digest(tokens,[raw])};}
function codecChecks() {
    local value={Null=null,Bools=[true,false],Unicode="é Україна 中 🛡",Floats=[0.0,-0.0,1.0,1.5,0.1,-12.75,3.4028234e38,1.1754944e-38,1.40129846e-45],
        Integers=[0,1,-1,2147483647,-2147483647-1],Unknown={Same="repeat",Other="repeat"},MixedKeys={}};
    value.MixedKeys[1] <- null;value.MixedKeys["1"] <- 1.0;value.MixedKeys[-1] <- "integer";value.MixedKeys[""] <- false;
    value.Unknown.Delimiters <- "s1:p2;q3;\n"+format("%c",0);
    foreach(mode in ["tags","intern","envelopes"])check(equal(value,C.unpack(C.pack(value,mode))),"codec2 full typed equality in "+mode);
    check(equal(C.pack(value),C.pack(S.copy(value))),"literal fields and bounded dictionary traversal have stable key ordering across copies");
    check(format("%.9g",C.unpack(C.pack(-0.0)))=="-0","signed zero remains negative float");
    check(!equal(-0.0,0.0) && equal(-0.0,-0.0),"typed equality distinguishes signed zero for page migrations");
    foreach(testCase in [["p0;q0;r0;",3],["p0;q0;e0;",3],["p0;q0;i01;",3],["p0;q0;i2147483648;",3],["p0;q0;dNaN;",3],["p0;q0;d1e999;",3],
        ["p0;q0;x",3],["p0;q0;s3:ab",3],["p0;q0;nn",4],["p-1;q0;n",3],["p1;s1:aq0;r1;",4],["p0;q0;o2;s1:ans1:an",7],
        ["p0;q0;o1;tn",5],["p0;q1;a2;s1:as1:ae0;",6],["p0;q0;a2147483647;",3],["p0;q0;o2147483647;",3]])
        check(rejects(function(){C.unpack(crafted(testCase[0],testCase[1]));}),"invalid payload is rejected even with its checksum recomputed");
    local packed=C.pack(value);
    foreach(change in [function(p){p.Codec=1;},function(p){p.Codec=2.0;},function(p){p.Tokens--;},function(p){p.Tokens++;},function(p){p.Digest="a1:0:0";},
        function(p){p.Chunks.push("n");},function(p){p.Chunks[0]=p.Chunks[0].slice(0,p.Chunks[0].len()-1);},function(p){p.Chunks[0]=null;},function(p){p.Extra <- true;}]) {
        local bad=S.copy(packed);change(bad);check(rejects(function(){C.unpack(bad);}),"corrupt or ambiguous codec2 wrapper fails closed");
    }
    local changed=C.pack(true);changed.Chunks[0]="p0;q0;f";
    check(rejects(function(){C.unpack(changed);}),"checksum catches a structurally valid changed bool");
    local split={Codec=2,Tokens=3,Chunks=["p0;q0;s3:a","bc"]};split.Digest <- C.digest(split.Tokens,split.Chunks);
    check(rejects(function(){C.unpack(split);}),"complete string tokens cannot span chunks");
    local oldStrings=C.MaxStrings,oldShapes=C.MaxShapes;C.MaxStrings=2;C.MaxShapes=1;
    check(equal(value,C.unpack(C.pack(value))),"dictionary caps fall back to literals without data loss");C.MaxStrings=oldStrings;C.MaxShapes=oldShapes;
    local deep="p0;q0;";for(local i=0;i<34;i++)deep+="a1;";deep+="n";
    check(rejects(function(){C.unpack(crafted(deep,37));}),"excessive decoded nesting rejected");
    local cyclic={};cyclic.Self <- cyclic;check(rejects(function(){C.pack(cyclic);}),"cyclic source cannot produce a partial payload");
    check(rejects(function(){C.pack({Actor=function(){}});}),"closures rejected before saving");
    local boolKey={};boolKey[true] <- 1;check(rejects(function(){C.pack(boolKey);}),"non-string/non-integer keys rejected");
}
codecChecks();
local a=P.newData("former"),empty=P.pack(a);
check(P.count(a)==0 && P.maxUID(a)==0 && P.summaries(a).len()==0 && P.count(P.restore(empty,"former",normalize))==0,"empty owner roundtrip");
local first=snapshot(70),before=S.copy(first);
check(P.add(a,first) && P.contains(a,70) && P.count(a)==1,"first snapshot accepted with stable UID");first.Name="Live object changed";
check(P.get(a,70).Name==before.Name && !P.add(a,before) && P.count(a)==1,"copy isolation and duplicate first-write-wins");
local detached=P.get(a,70);detached.UnknownExtra.Nested[2].Value="changed";
check(P.get(a,70).UnknownExtra.Nested[2].Value=="kept" && P.get(a,71)==null,"nested get is detached and absent UID returns null");
local badSnapshot=S.copy(before);badSnapshot.Actor <- function(){};local saved=P.pack(a);
check(rejects(function(){P.add(a,badSnapshot);}) && equal(saved,P.pack(a)),"invalid snapshot cannot alter owner or encoded tail");
local oversized=S.copy(before),longText="";while(longText.len()<C.ChunkSize)longText+="0123456789";oversized.UnknownExtra.Long <- longText;
check(rejects(function(){P.add(a,oversized);}) && equal(saved,P.pack(a)),"oversized unknown prose rejects before mutating the tail, with no truncation");
local nested=S.copy(before),node={};nested.UnknownExtra.Deep <- node;for(local i=0;i<33;i++){local next={};node.Child <- next;node=next;}
check(rejects(function(){P.add(a,nested);}) && equal(saved,P.pack(a)),"page wrapper depth is validated before changing the tail");
local cyclicLinks=[];cyclicLinks.push(cyclicLinks);
check(rejects(function(){P.newData("memorial",cyclicLinks);}),"cyclic links reject before deep copying the owner");
for(local uid=1;uid<=95;uid++)if(uid!=70)P.add(a,snapshot(uid));
check(P.count(a)==95 && a.Records.len()<32 && a.PageState.Pages.len()==2 && P.maxUID(a)==95,"small pages seal at32 while bounded tail preserves every UID");
check(a.PageState.Cache.len()==0 && P.summaries(a,0,2)[0].UID==95 && P.summaries(a,2,2)[0].UID==93,"summary pagination reads retained newest order without decoding a page");
local summary=P.summaries(a,0,1)[0];summary.Name="changed";check(P.summaries(a,0,1)[0].Name!="changed","summary projection is detached");
check(P.summaries(a).len()==50 && P.summaries(a,50,50).len()==45,"UI summary pages have an independent50-record bound");
check(rejects(function(){P.summaries(a,-1,1);}) && rejects(function(){P.summaries(a,0,51);}),"summary request remains bounded");
local encoded=P.pack(a),sameEncoded=P.pack(a);
check(equal(encoded,sameEncoded),"unchanged save reuses stable page/tail encoding");
local calls=0,restored=P.restore(encoded,"former",function(d){calls++;return normalize(d);});
check(calls==95 && P.count(restored)==95 && restored.PageState.Cache.len()==0 && restored.Records.len()<32,"every snapshot is eagerly validated once and sealed decoded pages discarded");
check(equal(P.materialize(a),P.materialize(restored)),"complete typed archive equality including unknown extras after codec2 restore");
P.get(restored,70);P.get(restored,2);P.get(restored,34);
check(restored.PageState.Cache.len()<=P.CacheLimit && restored.PageState.LRU.len()<=P.CacheLimit,"decoded LRU stays bounded at2");
local sparse={Schema=1,Records={},Links=[null,{UID=900,Row={Name="Old",Time=3}},{UID=7,Row={Name="New",Time=8}},null],RootExtension={Extra=[1.0,-0.0,"中",null]}};
sparse.Records["900"] <- snapshot(900);sparse.Records["7"] <- snapshot(7);
local imported=P.fromPlain(sparse,"memorial"),importedRestore=P.restore(P.pack(imported),"memorial",normalize);
check(equal(P.materialize(importedRestore),sparse),"plain upgrade preserves arbitrary root extras and sparse/reordered/null native links exactly");
check(P.uids(importedRestore).len()==2 && P.maxUID(importedRestore)==900,"UID helpers span both pages and mutable tail");
check(rejects(function(){P.restore(encoded,"memorial",normalize);}),"archive kinds cannot cross namespaces");
local migration=P.restore(encoded,"former",function(d){d.NewUnknown <- {Migrated=true};return normalize(d);});
check(P.get(migration,70).NewUnknown.Migrated && P.get(P.restore(P.pack(migration),"former",normalize),70).NewUnknown.Migrated,"in-place callback migration is re-encoded without losing unknown fields");
local signedMigration=P.restore(encoded,"former",function(d){d.UnknownExtra.Zero=0.0;return normalize(d);});
check(signedMigration.PageState.DirectoryPacked==null,"normalizer changes invalidate the saved summary directory cache");
check(format("%.9g",P.get(P.restore(P.pack(signedMigration),"former",normalize),70).UnknownExtra.Zero)=="0","negative-to-positive-zero normalization is re-encoded on a sealed page");
local corruptions=[function(p){p.Kind="memorial";},function(p){p.Codec=2.0;},function(p){p.Chunks.push("n");},
    function(p){p.Chunks[0]=p.Chunks[0].slice(0,p.Chunks[0].len()-1);},function(p){p.Extra <- true;},
    function(p){local d=C.unpack(p.Directory);d.Index["70"].Summary.Name="Wrong metadata";p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Order.push(d.Order[0]);p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].Start=1;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].Rows++;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].UIDs[0]=999;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].Tail=true;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Version=1.0;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].UIDs[1]=d.Pages[0].UIDs[0];p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Index["070"] <- d.Index["70"];delete d.Index["70"];p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Index["70"].Summary.HistoryCount++;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Index["70"].Extra <- true;p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Header.Records <- {};p.Directory=C.pack(d);},
    function(p){local d=C.unpack(p.Directory);d.Pages[0].Extra <- true;p.Directory=C.pack(d);},
    function(p){p.Links=C.pack({});}];
foreach(corrupt in corruptions){local bad=S.copy(encoded);corrupt(bad);check(rejects(function(){P.restore(bad,"former",normalize);}),"corrupt page/index/range/identity/order/summary fails before exposing an owner");}
local dense=P.newData("former");P.add(dense,snapshot(1,3));P.add(dense,snapshot(2,256));P.add(dense,snapshot(3,1));
check(dense.PageState.Pages.len()==2 && dense.PageState.Pages[0].Rows==3 && dense.PageState.Pages[1].Rows==256 && dense.Records.len()==1,"a dense256-row dossier owns one bounded page without dropping earlier short records");
local lru=P.newData("former");for(local uid=1;uid<=3;uid++)P.add(lru,snapshot(uid,256));
P.get(lru,1);P.get(lru,2);P.get(lru,3);
check(lru.PageState.Cache.len()==2 && !("0" in lru.PageState.Cache) && equal(lru.PageState.LRU,["1","2"]),"third decoded page evicts only the least recently used sealed page");
P.get(lru,2);P.get(lru,1);
check(lru.PageState.Cache.len()==2 && !("2" in lru.PageState.Cache) && equal(lru.PageState.LRU,["1","0"]),"cache hit refreshes recency before the next eviction");
local altered=P.pack(lru),alteredDirectory=C.unpack(altered.Directory),firstPage=alteredDirectory.Pages[0];
local firstBlob={Codec=2,Tokens=firstPage.Tokens,Digest=firstPage.Digest,Chunks=altered.Chunks.slice(0,firstPage.Count)},firstRecords=C.unpack(firstBlob);
firstRecords["01"] <- firstRecords["1"];delete firstRecords["1"];local replacement=C.pack(firstRecords),remaining=altered.Chunks.slice(firstPage.Count);
altered.Chunks=clone replacement.Chunks;foreach(chunk in remaining)altered.Chunks.push(chunk);
local delta=replacement.Chunks.len()-firstPage.Count;firstPage.Count=replacement.Chunks.len();firstPage.Tokens=replacement.Tokens;firstPage.Digest=replacement.Digest;
for(local i=1;i<alteredDirectory.Pages.len();i++)alteredDirectory.Pages[i].Start+=delta;altered.Directory=C.pack(alteredDirectory);
check(rejects(function(){P.restore(altered,"former",normalize);}),"noncanonical snapshot record key fails even when page and directory checksums are recomputed");
local badSchema=S.copy(sparse);badSchema.Schema=1.0;
check(rejects(function(){P.restore(badSchema,"memorial",normalize);}),"plain archive schema retains its strict integer type");
local markerExtra=S.copy(sparse);markerExtra.PageState <- {OwnerVersion=1,Custom="an unknown legacy root extra"};
check(!P.isPaged(markerExtra) && equal(P.materialize(P.restore(P.pack(P.fromPlain(markerExtra,"memorial")),"memorial",normalize)),markerExtra),"a partial owner-marker-shaped unknown root extra remains lossless");
local cacheOwner=P.newData("former");P.add(cacheOwner,snapshot(1));local oldPack=C.pack,packCalls=0;
C.pack=function(v,mode="envelopes"){packCalls++;return oldPack.call(this,v,mode);};
local cachedFirst=P.pack(cacheOwner),callsAfterFirst=packCalls,directoryCache=cacheOwner.PageState.DirectoryPacked;
P.get(cacheOwner,1);local cachedAgain=P.pack(cacheOwner);
check(packCalls==callsAfterFirst+1 && equal(cachedFirst,cachedAgain) && directoryCache==cacheOwner.PageState.DirectoryPacked,"unchanged repeat/read saves encode only externally mutable links and reuse the directory");
cachedAgain.Directory.Digest="caller changed exported metadata";cachedAgain.Directory.Chunks.clear();
check(equal(P.pack(cacheOwner),cachedFirst),"exported packing cannot mutate the owner's cached directory");
check(rejects(function(){P.add(cacheOwner,oversized);}) && directoryCache==cacheOwner.PageState.DirectoryPacked,"failed add preserves the existing directory cache");
P.add(cacheOwner,snapshot(2));check(cacheOwner.PageState.DirectoryPacked==null,"successful add invalidates cached summary and page ranges");
local newCache=P.pack(cacheOwner),newDirectory=S.copy(newCache.Directory);cacheOwner.Links.push({UID=1,Unknown="native links may change independently"});
local withLinks=P.pack(cacheOwner);
check(equal(withLinks.Directory,newDirectory) && C.unpack(withLinks.Links).len()==1,"native link changes are encoded separately without rebuilding the record directory");
C.pack=oldPack;
local tailFixture={Schema=1,Records={},Links=[]};tailFixture.Records["1"] <- snapshot(1);
local tailOnly=P.restore(P.pack(P.fromPlain(tailFixture,"former")),"former",normalize);
P.add(tailOnly,snapshot(2));check(tailOnly.PageState.Pages.len()==0 && tailOnly.Records.len()==2,"restore keeps the mutable tail so frequent save/load does not seal one-record pages");
local f=flags();::CodecTestSerialization.flagSerialize("ArchivePages",encoded,f);
local count=f.m.len(),out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);f.onSerialize(out);::MSU.System.Serialization.clearFlags();
local loaded=flags();loaded.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,out.getData()));
local nativePacked=::CodecTestSerialization.flagDeserialize("ArchivePages",null,null,loaded);::MSU.System.Serialization.clearFlags();
check(equal(P.materialize(a),P.materialize(P.restore(nativePacked,"former",normalize))) && count<65535,"actual installed MSU/native flag methods preserve the full codec2 owner");
print("PASS "+checks+" archive page checks\n");
