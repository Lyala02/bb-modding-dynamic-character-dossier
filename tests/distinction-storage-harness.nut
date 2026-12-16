// New optional reward supplement through actual detached-life validators and
// compact paged archives. Valid checksums deliberately do not hide semantic faults.
local root=vargv[0],checks=0;
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(v){};::logWarning <- function(v){};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {};
foreach(file in ["core/store","core/milestones","core/distinctions","core/personal_records","core/presentation","core/memorial_archive",
    "integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
local D=::DynamicCharacterDossier,S=D.Store,A=D.MemorialArchive,F=D.FormerArchive,P=D.ArchivePages;
function life(uid,kind,withRewards=true) {
    local d=S.newData(uid,2,1,50,100,false);
    d.OriginalDossierUID <- uid;d.Name <- "Hermann";d.Title <- "the Remembered";d.Background <- "Farmhand";
    d.Level <- 11;d.DaysWithCompany <- 10;d.CurrentPermanentInjuries <- [];
    D.Milestones.award(d,"killer",2,"observed",{},false);
    D.Milestones.award(d,"arena_legend",7,"observed",{},false);
    if(withRewards) {
        local r=D.Distinctions.ensure(d);r.ActiveID="killer";r.Revision=3;r.PerkAwarded=true;r.PerkMilestoneID="arena_legend";r.PerkDay=8;
    }
    if(kind=="former") {
        d.FormerUID <- uid;d.Departure <- {Day=11,Kind="dismissed",CompensationSelected=false,Reason="His watch ended."};
        S.record(d,"dismissed",{compensationSelected=false},11);return F.validateSnapshot(d);
    }
    d.MemorialUID <- uid;d.Death <- {Day=11,Kind="other",Cause="His life ended."};
    S.record(d,"death",{cause=d.Death.Cause,kind="other"},11);return A.validateView(d);
}
function normalize(s,kind){return kind=="former" ? F.validateSnapshot(s) : A.validateView(s);}
function blob(s,kind){local owner=P.newData(kind);P.add(owner,s);return P.pack(owner);}
foreach(kind in ["former","memorial"]) {
    local original=life(91,kind),roundtrip=P.restore(blob(original,kind),kind,function(s){return normalize(s,kind);});
    check(P.same(P.get(roundtrip,91),original),"frozen raw selection and permanent ledger retain every field through "+kind+" compact archive");
    local stored=P.get(roundtrip,91),view=D.Distinctions.projection(stored,true);
    view.ActiveID=null;view.General.clear();view.Medals.clear();
    check(P.get(roundtrip,91).Distinctions.ActiveID=="killer" && P.get(roundtrip,91).Distinctions.PerkAwarded,
        "detached reward UI changes cannot mutate "+kind+" owner or ledger");
    local legacy=life(92,kind,false),old=P.restore(blob(legacy,kind),kind,function(s){return normalize(s,kind);});
    check(!("Distinctions" in P.get(old,92)),"genuine old "+kind+" remains absent rather than fabricated awarded/unawarded ledger");
    foreach(field in ["Schema","ActiveID","Revision","PerkAwarded","PerkMilestoneID","PerkDay"]) {
        local broken=S.copy(original);delete broken.Distinctions[field];
        check(rejects(function(){normalize(S.copy(broken),kind);}),"missing owned ledger field rejects direct "+kind);
        local wire=blob(broken,kind);
        check(rejects(function(){P.restore(wire,kind,function(s){return normalize(s,kind);});}),"missing owned ledger field rejects checksummed "+kind);
    }
    foreach(change in [function(s){s.Distinctions.Schema=1.0;},function(s){s.Distinctions.ActiveID="unearned";},
        function(s){s.Distinctions.Revision=-1;},function(s){s.Distinctions.PerkAwarded=false;},
        function(s){s.Distinctions.PerkDay=0;},function(s){s.Distinctions.PerkMilestoneID="killer";},
        function(s){delete s.Milestones.arena_legend;},function(s){s.Distinctions.EffectsEnabled <- true;}]) {
        local broken=S.copy(original);change(broken);local wire=blob(broken,kind);
        check(rejects(function(){P.restore(wire,kind,function(s){return normalize(s,kind);});}),
            "checksummed "+kind+" rejects semantic ledger corruption instead of resetting/regranting");
    }
    local owner=P.newData(kind);
    for(local uid=1;uid<=65;uid++)P.add(owner,life(uid,kind,uid%2==0));
    local sealed=P.restore(P.pack(owner),kind,function(s){return normalize(s,kind);});
    check(P.count(sealed)==65 && sealed.PageState.Pages.len()==2,"two sealed pages and mutable tail retain mixed old/new "+kind+" lives");
    check(P.same(P.materialize(sealed),P.materialize(owner)),"all mixed reward and legacy "+kind+" data remain lossless at sealing boundaries");
    local corrupt=P.newData(kind);
    for(local uid=1;uid<=65;uid++) {
        local s=life(uid,kind);if(uid==64)s.Distinctions.PerkMilestoneID="killer";P.add(corrupt,s);
    }
    check(rejects(function(){P.restore(P.pack(corrupt),kind,function(s){return normalize(s,kind);});}),
        "late semantically corrupt sealed "+kind+" page rejects before publishing a decoded archive");
}
print("PASS "+checks+" distinction storage checks\n");
