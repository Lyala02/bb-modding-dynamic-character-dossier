// Startup-only codec check: real installed MSU plus vanilla tag serialization.
// This does not claim that a real campaign file or game UI has been tested.
local D=::DynamicCharacterDossier, system=::MSU.System.Serialization;
local priorMeta=system.SerializationMetaData, priorCount=system.EmulatorsToClear.len();
local cleanup=function() {
    while(system.EmulatorsToClear.len()>priorCount) system.EmulatorsToClear.pop().clearFlags();
    system.SerializationMetaData=priorMeta;
};
try {
    local began=::Time.getRealTimeF();
    local meta=::MSU.Class.MetaDataEmulator();
    meta.setString(::MSU.Mod.getID()+"Version",::MSU.Mod.getVersionString());
    meta.setString(D.ID+"Version",D.Version);
    system.SerializationMetaData=meta;
    local flags=::new("scripts/tools/tag_collection");
    flags.set("DCD.UID",42);
    local data=D.Store.newData(42,7,7,2,3,false);
    local authoredOptions={importance="anchor",source="dcd.selftest",dedupeKey="saved_oath"};
    D.Store.record(data,"narrative_event",{event="selftest",choice="saved",text="Remembered the oath."},8,authoredOptions);
    for(local i=0;i<D.Store.HistoryLimit+20;i++) D.Store.record(data,"test_note",{text="Chronicle row",index=i},9+i);
    data.Counters.battles=100;data.Counters.kills=100;data.Survivals=1;
    data.PermanentInjuryIDs["injury.missing_eye"] <- true;data.PermanentInjuryIDs["injury.missing_finger"] <- true;
    D.Milestones.evaluate(data,100); // Native-total qualification deliberately has no date.
    // Codec coverage includes every primary medal and detached structured context.
    foreach(def in D.Milestones.Catalogue) D.Milestones.award(data,def.id,null,"fixture",{enemy="Fixture champion"},false);
    local expectedMilestones=D.Milestones.Catalogue.len();
    D.Mod.Serialization.flagSerialize("Dossier",data,flags);
    local out=::MSU.Class.SerializationEmulator(meta);
    flags.onSerialize(out);
    local flagCount=flags.m.len();
    local restoredFlags=::new("scripts/tools/tag_collection");
    restoredFlags.onDeserialize(::MSU.Class.DeserializationEmulator(meta,out.getData()),false);
    local restored=D.Mod.Serialization.flagDeserialize("Dossier",null,null,restoredFlags);
    D.Store.restore(restored,42);
    if (restored.History.len()!=D.Store.HistoryLimit || !D.Store.has(restored,"selftest","saved") || D.Store.count(restored,"test_note")!=D.Store.HistoryLimit+20 || restoredFlags.get("DCD.UID")!=42) throw "Dossier codec mismatch";
    if(D.Milestones.list(restored).len()!=expectedMilestones || restored.Milestones.killer!=null || restored.MilestoneDetails.killer.source!="native_total" || D.Milestones.award(restored,"killer",200)) throw "Dossier milestone codec mismatch";
    foreach(def in D.Milestones.Catalogue) if(!D.Milestones.has(restored,def.id)) throw "Dossier milestone codec mismatch: "+def.id;
    if(restored.MilestoneDetails.champions_bane.Data.enemy!="Fixture champion") throw "Dossier medal metadata codec mismatch";
    if(restored.History[0].Importance!=D.Store.Importance.anchor || restored.AuthoredKeys.len()!=1
        || D.Store.record(restored,"narrative_event",{event="selftest",choice="changed"},99,authoredOptions)!=null
        || D.Store.has(restored,"selftest","changed") || D.Store.count(restored,"narrative_event")!=1) throw "Story anchor/author identity codec mismatch";
    ::logInfo("[DCD] SELF_TEST passed=MSU_native_flags entries="+D.Store.HistoryLimit+" milestones="+expectedMilestones+" unknown_dates=true durable_fact=true story_anchor=true authored_dedupe=true flags="+flagCount+" elapsed_ms="+((::Time.getRealTimeF()-began)*1000).tointeger());
    local archive=D.MemorialArchive.newData();
    for(local i=1;i<=25;i++) {
        local snapshot=D.Store.copy(data);snapshot.UID=i;snapshot.OriginalDossierUID <- i;snapshot.MemorialUID <- i;
        snapshot.Name <- "SYNTHETIC SELF_TEST Fallen "+i;snapshot.Title <- "";snapshot.Background <- "Farmhand";
        snapshot.Level <- 1;snapshot.DaysWithCompany <- 99;snapshot.CurrentPermanentInjuries <- [];
        snapshot.Death <- {Day=99,Kind="other",Cause="Synthetic self-test"};
        D.MemorialArchive.add(archive,snapshot);
    }
    local packed=D.ArchiveStorage.pack(archive,"memorial"), archiveFlags=::new("scripts/tools/tag_collection");
    D.Mod.Serialization.flagSerialize("MemorialArchive",packed,archiveFlags);
    local archiveOut=::MSU.Class.SerializationEmulator(meta);archiveFlags.onSerialize(archiveOut);
    local archiveFlagCount=archiveFlags.m.len(), loadedFlags=::new("scripts/tools/tag_collection");
    loadedFlags.onDeserialize(::MSU.Class.DeserializationEmulator(meta,archiveOut.getData()),false);
    local loaded=D.ArchiveStorage.loadMemorial(D.ArchiveStorage.deserializeFlags("MemorialArchive",loadedFlags),[]);
    local first=D.MemorialArchive.get(loaded,1),last=D.MemorialArchive.get(loaded,25);
    if(D.MemorialArchive.count(loaded)!=25 || last.History.len()!=D.Store.HistoryLimit || D.Store.has(first,"selftest","saved") || archiveFlagCount>=65535
        || "AuthoredKeys" in first || "Source" in first.History[0] || first.History[0].Importance!=D.Store.Importance.anchor) throw "Memorial archive codec mismatch";
    ::logInfo("[DCD] SELF_TEST passed=memorial_native_flags records=25 entries="+D.Store.HistoryLimit+" chunks="+packed.Chunks.len()+" flags="+archiveFlagCount);
    // These valid synthetic departures exist only in local self-test tables;
    // they never enter campaign statistics or invoke native actor removal.
    local former=D.FormerArchive.newData();
    for(local i=1;i<=33;i++) {
        local uid=1000+i,s=D.Store.newData(uid,7,7,0,0,false);
        s.FormerUID <- uid;s.OriginalDossierUID <- uid;
        s.Name <- "SYNTHETIC SELF_TEST Former "+i;s.Title <- "";s.Background <- "Farmhand";s.Level <- 1;s.DaysWithCompany <- 2;
        s.CurrentPermanentInjuries <- [];s.Departure <- {Day=9,Kind="dismissed",CompensationSelected=i%2==0};
        if(i%3!=0)s.Departure.Reason <- "Synthetic Unicode note: é Україна.";
        s.UnknownTyped <- {Null=null,Float=1.5,Zero=-0.0,Mixed={}};s.UnknownTyped.Mixed[1] <- "integer";s.UnknownTyped.Mixed["1"] <- 1.0;
        D.Store.record(s,"recruited",{},7);D.Store.record(s,"dismissed",{compensationSelected=i%2==0},9,{importance="anchor"});
        D.FormerArchive.add(former,s);
    }
    local formerPacked=D.ArchivePages.pack(former),formerFlags=::new("scripts/tools/tag_collection");
    D.Mod.Serialization.flagSerialize("FormerArchive",formerPacked,formerFlags);
    local formerOut=::MSU.Class.SerializationEmulator(meta);formerFlags.onSerialize(formerOut);
    local formerFlagCount=formerFlags.m.len(),formerLoadedFlags=::new("scripts/tools/tag_collection");
    formerLoadedFlags.onDeserialize(::MSU.Class.DeserializationEmulator(meta,formerOut.getData()),false);
    local formerLoaded=D.ArchiveStorage.loadFormer(D.ArchiveStorage.deserializeFlags("FormerArchive",formerLoadedFlags));
    if(D.FormerArchive.count(formerLoaded)!=33 || formerLoaded.Links.len()!=0 || formerLoaded.PageState.Cache.len()!=0
        || formerLoaded.PageState.Pages.len()!=1 || formerLoaded.Records.len()!=1 || formerFlagCount>=65535)throw "Former codec2 owner mismatch";
    if(!D.ArchivePages.same(D.ArchivePages.materialize(former),D.ArchivePages.materialize(formerLoaded)))throw "Former codec2 typed snapshot mismatch";
    local sample=D.FormerArchive.get(formerLoaded,1001),summaries=D.ArchivePages.summaries(formerLoaded);
    if("Death" in sample || format("%.9g",sample.UnknownTyped.Zero)!="-0" || typeof sample.UnknownTyped.Mixed["1"]!="float"
        || summaries.len()!=33 || summaries[0].UID!=1033 || summaries[32].UID!=1001)throw "Former codec2 presentation/identity mismatch";
    sample.UnknownTyped.Mixed[1]="changed local copy";
    if(D.FormerArchive.get(formerLoaded,1001).UnknownTyped.Mixed[1]!="integer")throw "Former codec2 get retained a mutable snapshot alias";
    ::logInfo("[DCD] SELF_TEST passed=former_codec2_native_flags records=33 pages=2 flags="+formerFlagCount+" signed_zero=true unknown_fields=true detached=true");
} catch(e) { cleanup(); ::logError("[DCD] SELF_TEST failed: "+e); throw e; }
cleanup();
