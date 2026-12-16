// Production codec, pages, player persistence, installed MSU and native flags.
// Disposable offline state only. clock() CPU samples are not native game latency.
local root=vargv[0],checks=0,hooks={},logs=[],nativeWrites=0,saveFailure=null;
function check(value,message){if(!value)throw "FAIL "+message;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(value){logs.push(value);};::logWarning <- function(value){logs.push(value);};::logError <- function(value){logs.push(value);};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");
::DynamicCharacterDossier <- {Loading=false,TestMode=false,Mod={Serialization=::CodecTestSerialization},MH={hook=function(path,callback){
    local q={onHired=null,onSerialize=null,onDeserialize=null};hooks[path] <- q;callback(q);
}}};
local D=::DynamicCharacterDossier;
foreach(file in ["core/store","core/milestones","core/distinctions","core/personal_records","integration/archive_codec","integration/compact_codec","core/archive_pages","integration/archive_storage"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
dofile(root+"/mod/dynamic_character_dossier/core/extensions.nut");
local S=D.Store,E=D.Extensions,C=D.CompactCodec,P=D.ArchivePages,M=D.Milestones;
D.Characters <- {active=function(actor){return true;},get=function(actor){return actor.m.DCDData;}};
dofile(root+"/mod/dynamic_character_dossier/integration/persistence.nut");
local player=hooks["scripts/entity/tactical/player"],prefix="MSU.mod_dynamic_character_dossier.Dossier";
function flags(){local f=clone ::tag_collection;f.m={};return f;}
function actor(data=null,f=null){
    if(f==null)f=flags();local result={m={DCDData=data,DCDEpisode={Stale=true},DCDUIPayloadLogged=true},getFlags=function(){return f;}};
    result.onSerialize <- player.onSerialize(function(out){nativeWrites++;if(saveFailure!=null)throw saveFailure;this.getFlags().onSerialize(out);});
    result.onDeserialize <- player.onDeserialize(function(input){check(D.Loading,"native player read is guarded as loading");this.getFlags().onDeserialize(input);});
    return result;
}
function read(actor,stream){actor.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,stream));}
function save(actor){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);actor.onSerialize(out);local stream=out.getData();::MSU.System.Serialization.clearFlags();return stream;}
function envelope(data){local f=flags();f.set("DCD.UID",data.UID);local out=::MSU.Class.FlagSerializationEmulator(::CodecTestMod,"Dossier",f);::MSU.Serialization.serialize(data,out);out.storeDataInFlagContainer();return f;}
function streamFlags(f){local out=::MSU.Class.SerializationEmulator(::MSU.System.Serialization.SerializationMetaData);f.onSerialize(out);return out.getData();}
function padded(seed,size){local value=seed+" ";while(value.len()<size)value+="0123456789abcdefghijklmno ";return value.slice(0,size);}
function identifier(seed,size){local value=seed;while(value.len()<size)value+="x";return value.slice(0,size);}
function semantic(owner,kind,index){local value=owner+":"+kind+index+"_";while(value.len()<64)value+="x";return value;}
function bytes(packed){local value=0;foreach(chunk in packed.Chunks)value+=chunk.len();return value;}
local neOwner="mod_narrative_expansion_stage1",owners=["ne",neOwner];for(local i=1;i<7;i++)owners.push(identifier("provider_"+i+"_",32));
function rowID(owner,index){return owner=="mod_narrative_expansion_stage1" && index==0 ? owner+":training" : semantic(owner,"row",index);}
// Maximum field lengths, unique owner/id-specific text and all bounded slots.
foreach(owner in owners){
    for(local i=0;i<16;i++)E.registerMetric(owner,semantic(owner,"metric",i),{Name=padded(owner+" metric "+i,80),Description=padded(owner+" metric description "+i,240),Maximum=S.Maximum});
    for(local i=0;i<8;i++)E.registerFamily(owner,semantic(owner,"family",i),{Name=padded(owner+" family "+i,80)});
    for(local i=0;i<16;i++)E.registerMilestone(owner,semantic(owner,"milestone",i),{Name=padded(owner+" milestone "+i,80),Description=padded(owner+" milestone description "+i,240),Flavor=padded(owner+" flavor "+i,240),Icon="ui/"+identifier(owner+"asset"+i,153)+".png",Metric=semantic(owner,"metric",i/2),Threshold=i%2+1,Family=semantic(owner,"family",i/2),Rank=i%2+1});
    for(local i=0;i<4;i++)E.registerPresentation(owner,rowID(owner,i),i==0 ? "training" : "text");
}
E.freeze();
local baseline=S.newData(41,7,1,0,0,false);
for(local i=0;i<12;i++)S.record(baseline,"observed_memory",{text="A common bounded memory "+i},i+1);
local typical=S.copy(baseline);
E.increment("ne",typical,semantic("ne","metric",0),1,7);E.increment("ne",typical,semantic("ne","metric",1),3,7);
E.setPresentation("ne",typical,semantic("ne","row",0),{Title="Shield Drill",Text="Knock Back costs 3 less Fatigue.",Icon="ui/milestones/ne/shield_drill.png",Day=7,Enabled=true});
local typicalNE=S.copy(baseline);
E.setPresentation(neOwner,typicalNE,neOwner+":training",{Title="Shield Drill",Text="Knock Back costs 3 less Fatigue. Taught in The Shield and the Door.",Icon="ui/skills/active_10.png",Day=7,Enabled=true});
local worst=S.copy(baseline);
foreach(owner in owners){
    for(local i=0;i<16;i++)E.increment(owner,worst,semantic(owner,"metric",i),S.Maximum,7);
    for(local i=0;i<4;i++)E.setPresentation(owner,worst,rowID(owner,i),{Title=padded(owner+" row title "+i,80),Text=padded(owner+" row text "+i,240),Icon="ui/"+identifier(owner+"row"+i,153)+".png",Day=7,Enabled=i%2==0});
}
worst.Extensions.Students={};foreach(uid in [101,102,103])worst.Extensions.Students[uid.tostring()] <- true;
check(worst.Extensions.Providers.len()==8 && worst.Milestones.len()==128 && worst.History.len()==140,"worst fixture saturates eight owners and all 128 earned fallback milestones within the native history bound");
foreach(owner,state in worst.Extensions.Providers)check(state.Metrics.len()==16 && state.MilestoneFallbacks.len()==16 && state.Presentations.len()==4,"each worst owner fills all saved metric, fallback and typed-row slots");
check(rejects(function(){E.registerPresentation("ne","ne:overflow","text");}),"benchmark registry remains startup-frozen");
function benchmark(name,data){
    local expected=S.copy(data),began=clock(),packed=C.pack(data),packMs=(clock()-began)*1000;
    began=clock();local decoded=C.unpack(packed),unpackMs=(clock()-began)*1000;
    check(P.same(decoded,expected),name+" compact pack/unpack retains exact values and scalar types");
    check(P.same(packed,C.pack(data)),name+" compact output is deterministic");
    local live=actor(data);live.getFlags().set("DCD.UID",data.UID);
    local originalNative=live.onSerialize,flagCount=0;
    live.onSerialize=player.onSerialize(function(out){flagCount=this.getFlags().m.len();this.getFlags().onSerialize(out);});
    began=clock();local stream=save(live),saveMs=(clock()-began)*1000,loaded=actor({Stale=true});
    began=clock();read(loaded,stream);local loadMs=(clock()-began)*1000;
    check(P.same(loaded.m.DCDData,expected),name+" actual persistence/MSU/native flag framing retains the full extension owner");
    check(flagCount<=65535 && live.getFlags().m.len()==1 && loaded.getFlags().m.len()==1,name+" owner staging consumes only its temporary flags and fits a native collection");
    local owner=P.newData("former");P.add(owner,data);
    began=clock();local archive=P.pack(owner),archivePackMs=(clock()-began)*1000;
    local archiveFlags=flags();::CodecTestSerialization.flagSerialize("ExtensionArchive",archive,archiveFlags);local archiveFlagCount=archiveFlags.m.len();
    local archiveStream=streamFlags(archiveFlags);::MSU.System.Serialization.clearFlags();
    local restoredFlags=flags();restoredFlags.onDeserialize(::MSU.Class.DeserializationEmulator(::MSU.System.Serialization.DeserializationMetaData,archiveStream));
    local outer=D.ArchiveStorage.deserializeFlags("ExtensionArchive",restoredFlags);
    began=clock();local restored=P.restore(outer,"former",function(value){return S.restore(value,value.UID);}),archiveRestoreMs=(clock()-began)*1000;
    check(P.same(P.get(restored,data.UID),expected),name+" real page restore validates and retains every extension field");
    check(archiveFlagCount<=65535 && restoredFlags.m.len()==0,name+" compact archive consumes only its owned flag envelope");
    print(format("{\"case\":\"%s\",\"historyRows\":%d,\"providers\":%d,\"milestones\":%d,\"compactBytes\":%d,\"compactTokens\":%d,\"compactChunks\":%d,\"livingNativeFlags\":%d,\"archiveBytes\":%d,\"archiveNativeFlags\":%d,\"packCpuMs\":%.3f,\"unpackCpuMs\":%.3f,\"saveCpuMs\":%.3f,\"loadCpuMs\":%.3f,\"archivePackCpuMs\":%.3f,\"archiveRestoreCpuMs\":%.3f}\n",name,data.History.len(),data.Extensions.Providers.len(),data.Milestones.len(),bytes(packed),packed.Tokens,packed.Chunks.len(),flagCount,bytes(archive)+bytes(archive.Directory)+bytes(archive.Links),archiveFlagCount,packMs,unpackMs,saveMs,loadMs,archivePackMs,archiveRestoreMs));
    return stream;
}
local baselineStream=benchmark("baseline",baseline),typicalNEStream=benchmark("typical_ne",typicalNE),typicalStream=benchmark("sample_extension",typical),worstStream=benchmark("bounded_worst",worst);
// Progress/facts must copy only bounded projections, never the whole life.
local nativeCopy=S.copy,copyCalls=0;
S.copy=function(value){if(value==worst || value==worst.History)throw "Query copied an entire life";copyCalls++;return nativeCopy(value);};
local progress=E.getProgress("ne",worst,semantic("ne","milestone",0)),facts=E.getFacts("ne",worst),rows=E.getRows("ne",worst);
S.copy=nativeCopy;
check(progress.Earned && facts.Metrics.len()==16 && rows.len()==4 && copyCalls>0,"thin progress/fact/row queries return detached bounded state without a full-history or actor-data copy");
facts.Metrics[semantic("ne","metric",0)]=0;rows[0].Text="changed";
check(E.getCounter("ne",worst,semantic("ne","metric",0))==S.Maximum && !P.same(rows,E.getRows("ne",worst)),"copied facts and rows cannot mutate saved state");
local later=S.copy(typical);E.increment("ne",later,semantic("ne","metric",0),1,8);local laterActor=actor(later);laterActor.getFlags().set("DCD.UID",41);local laterStream=save(laterActor);
local rolledBack=actor();read(rolledBack,laterStream);read(rolledBack,typicalStream);
check(P.same(rolledBack.m.DCDData,typical) && E.getCounter("ne",rolledBack.m.DCDData,semantic("ne","metric",0))==1 && !(semantic("ne","milestone",1) in rolledBack.m.DCDData.Milestones),"loading an earlier save rolls back later counters, fallbacks, award facts and earned milestones exactly");
function invalid(change,message,baseData=null){
    local damaged=S.copy(baseData==null ? typical : baseData);change(damaged);local f=envelope(damaged),loaded=actor({Stale=true});
    check(rejects(function(){read(loaded,streamFlags(f));}),message);
    check(loaded.m.DCDData==null && loaded.m.DCDEpisode==null && !loaded.m.DCDUIPayloadLogged && !D.Loading,"rejected extension load publishes no stale actor data or loading cache");
}
seterrorhandler(function(error){});
foreach(change in [function(d){delete d.Extensions;},function(d){d.Extensions.Version=2;},function(d){d.Extensions.Version=1.0;},function(d){delete d.Extensions.Version;},function(d){d.Extensions.Extra <- true;},
    function(d){d.Extensions.Providers.ne.Metrics[semantic("ne","metric",0)]=-1;},function(d){d.Extensions.Providers.ne.Metrics[semantic("ne","metric",0)]=1.0;},
    function(d){d.Extensions.Providers.ne.Presentations[semantic("ne","row",0)].Day=0;},function(d){d.Extensions.Providers.ne.Presentations[semantic("ne","row",0)].Kind="native_bonus";},
    function(d){d.Extensions.Providers.ne.Presentations[semantic("ne","row",0)].Text=padded("oversize",241);},
    function(d){d.Extensions.Students={};foreach(uid in [101,102,103,104])d.Extensions.Students[uid.tostring()] <- true;},
    function(d){d.Extensions.Students["41"] <- true;},function(d){d.Extensions.Providers.ne.Metrics["ne:kills"] <- 1;},
    function(d){delete d.Milestones[semantic("ne","milestone",0)];},function(d){d.Extensions.Providers.ne.MilestoneFallbacks[semantic("ne","milestone",0)].Rank=17;}])
    invalid(change,"malformed, future or missing current extension data fails closed through actual player persistence");
invalid(function(d){d.Extensions.Providers.ninth <- {Metrics={},MilestoneFallbacks={},Presentations={}};},"a ninth saved provider fails closed through native flag framing",worst);
invalid(function(d){d.Extensions.Providers.ne.Metrics[semantic("ne","metric",16)] <- 1;},"a seventeenth saved metric fails closed through native flag framing",worst);
invalid(function(d){d.Extensions.Providers.ne.MilestoneFallbacks[semantic("ne","milestone",16)] <- S.copy(d.Extensions.Providers.ne.MilestoneFallbacks[semantic("ne","milestone",0)]);},"a seventeenth fallback milestone fails closed through native flag framing",worst);
invalid(function(d){d.Extensions.Providers.ne.Presentations[semantic("ne","row",4)] <- {Kind="text",Title="Extra",Text="Extra",Icon="",Day=7,Enabled=true};},"a fifth typed presentation fails closed through native flag framing",worst);
foreach(change in [function(d){delete d.Extensions.Providers.ne.MilestoneFallbacks[semantic("ne","milestone",0)];},function(d){delete d.Extensions.Providers.ne;},
    function(d){d.Extensions.Providers.ne.MilestoneFallbacks[semantic("ne","milestone",0)].Rank=0.0;},
    function(d){d.MilestoneDetails[semantic("ne","milestone",0)].source="other";},
    function(d){d.MilestoneDetails[semantic("ne","milestone",0)].Data.metric=semantic("ne","metric",1);},
    function(d){d.MilestoneDetails[semantic("ne","milestone",0)].Data.value=1.0;},
    function(d){d.MilestoneDetails[semantic("ne","milestone",0)].Data.value=0;},
    function(d){d.MilestoneDetails[semantic("ne","milestone",0)].Data.value=2;}])
    invalid(change,"corrupt foreign ownership fallback/evidence fails closed through the actual current player load");
local invalidLive=S.copy(typical);invalidLive.Extensions.Version=2;
local refused=actor(invalidLive);refused.getFlags().set("DCD.UID",41);refused.getFlags().set("OtherOwner.keep",true);
check(rejects(function(){save(refused);}) && refused.getFlags().m.len()==2 && !refused.getFlags().has(prefix),"current save preflight rejects future extension state before staging any owned native flags");
local registered=E.Providers.ne;delete E.Providers.ne;
local foreign=[];foreach(index,definition in M.Catalogue)if("extensionOwner" in definition && definition.extensionOwner=="ne")foreign.push(index);
for(local index=foreign.len()-1;index>=0;index--)M.Catalogue.remove(foreign[index]);
local absentActor=actor();read(absentActor,typicalStream);
local absentFacts=E.getFacts("ne",absentActor.m.DCDData),absentRows=E.getRows("ne",absentActor.m.DCDData);
check(P.same(absentActor.m.DCDData,typical) && !absentFacts.Available && absentRows.len()==1 && !absentRows[0].Enabled && absentRows[0].Icon=="","a missing provider retains exact saved data and readable fallback presentation while its rows stay inactive");
check(rejects(function(){E.increment("ne",absentActor.m.DCDData,semantic("ne","metric",0),1,8);}) && P.same(absentActor.m.DCDData,typical),"missing-provider state cannot advance or earn from a stale registry");
local absentSaved=save(absentActor),absentLoaded=actor();read(absentLoaded,absentSaved);
check(P.same(absentLoaded.m.DCDData,typical),"missing-provider retention remains lossless on another save/load");
E.Providers.ne <- registered;
local error={Exact="injected native serialization failure"},failed=actor(S.copy(worst));failed.getFlags().set("DCD.UID",41);failed.getFlags().set("OtherOwner.keep",true);saveFailure=error;
local caught=null;try{save(failed);}catch(e){caught=e;}
saveFailure=null;
check(caught==error && failed.getFlags().m.len()==2 && failed.getFlags().get("OtherOwner.keep") && !failed.getFlags().has(prefix),"failed native save preserves exception identity and clears staged extension flags without touching other owners");
local crowded=flags();crowded.set("DCD.UID",41);for(local i=0;i<65534;i++)crowded.set("AnotherOwner"+i,true);
local overflow=actor(S.copy(worst),crowded),writesBefore=nativeWrites;
check(rejects(function(){save(overflow);}) && nativeWrites==writesBefore && crowded.m.len()==65535 && !crowded.has(prefix),"the 65535 collection cap rejects extension save overflow before native framing and cleans only temporary flags");
check(::MSU.System.Serialization.EmulatorsToClear.len()==0,"benchmark and fault paths leave no pending staged serializer handles");
print("PASS extension storage "+checks+" checks\n");
