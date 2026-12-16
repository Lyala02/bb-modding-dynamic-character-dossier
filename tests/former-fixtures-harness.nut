// Actual default-off fixture controls/generator and startup serde in a CLI host.
// This never runs the game or simulates a native dismissal witness.
local root=vargv[0],checks=0,hooks={},settings={},logs=[];
function check(v,m){if(!v)throw "FAIL "+m;checks++;}
function rejects(fn){try{fn();return false;}catch(e){return true;}}
::logInfo <- function(v){logs.push(v);};::logWarning <- function(v){logs.push(v);};::logError <- function(v){throw v;};
::Const <- {Serialization={Version=100}};
dofile("C:/path/to/reference/dossier/vanilla/scripts/tools/tag_collection.nut");
dofile(root+"/tests/msu-codec-bootstrap.nut");::MSU.Serialization.IsLoading <- false;
::DynamicCharacterDossier <- {ID="mod_dynamic_character_dossier",Version="0.5.4",Loading=false,CampaignEpoch=1,TestMode=false,
    MH={hook=function(path,callback){local q={onUpdate=null,combat_dialog_module_onCancelPressed=null};callback(q);if(!(path in hooks))hooks[path] <- [];hooks[path].push(q);}},
    Mod={Serialization=::CodecTestSerialization,ModSettings={addPage=function(name){return {
        addBooleanSetting=function(id,value,title,text){local setting={Value=value,Title=title,Text=text,Persistent=true,Callback=null,
            setPersistence=function(v){this.Persistent=v;},addBeforeChangeCallback=function(fn){this.Callback=fn;}};settings[id] <- setting;return setting;}
        addButtonSetting=function(id,value,title,text){return this.addBooleanSetting(id,value,title,text);},
        addStringSetting=function(id,value,title,text){local s=this.addBooleanSetting(id,value,title,text);
            s.lock <- function(reason){};s.unlock <- function(){};s.set <- function(value,a,b,c,d,e){this.Value=value;};return s;}
    };}}}};
local D=::DynamicCharacterDossier;
foreach(file in ["core/store","core/milestones","core/distinctions","core/camp_mentor","core/personal_records","core/memorial_archive","integration/archive_codec","integration/compact_codec","core/archive_pages","core/former_archive","integration/archive_storage"])
    dofile(root+"/mod/dynamic_character_dossier/"+file+".nut");
check(D.Milestones.Catalogue.len()==36 && D.Milestones.definition("camp_mentor")!=null,"startup codec regression loads the complete native catalogue including six new distinctions");
local S=D.Store,P=D.ArchivePages,F=D.FormerArchive;
function flags(){local f=clone ::tag_collection;f.m={};return f;}
local livingFlags=flags();livingFlags.set("DCD.UID",800);
local living={m={DCDData={UID=900,Untouched="living"}},getFlags=function(){return livingFlags;}},roster={Brothers=[living],getAll=function(){return this.Brothers;}};
local modal={Visible=false,Animating=false,isVisible=function(){return this.Visible;},isAnimating=function(){return this.Animating;}};
::World <- {Flags=flags(),State={m={WorldMenuScreen=modal},isInputLocked=function(){return false;},isInLoadingScreen=function(){return false;}},
    Statistics={m={DCDFormerArchive=F.newData(),DCDArchive=P.newData("memorial"),Fallen=[{Name="existing native death"}]},getFallen=function(){return this.m.Fallen;}},
    Assets={Gold=913},Events={m={ActiveEvent=null}},getPlayerRoster=function(){return roster;},getTime=function(){return {Days=19};}};
::World.Flags.set("DCD.NextUID",700);P.add(::World.Statistics.m.DCDArchive,{UID=450,History=[]});
::Tactical <- {State=null};
D.Characters <- {unwrap=function(v){return v;},day=function(){return ::World.getTime().Days+1;},
    ensureRoster=function(){throw "Fixture must not reconcile living dossiers";},get=function(bro){throw "Fixture must not edit living dossiers";}};
D.Memorials <- {current=function(){return ::World.Statistics.m.DCDArchive;}};
D.FormerBrothers <- {ready=function(){return ::World.Flags!=null && ::World.State!=null && ::World.Statistics!=null;},
    current=function(){return ::World.Statistics.m.DCDFormerArchive;},dismiss=function(){throw "Synthetic fixtures must not call native dismissal";}};
// Load the actual settings file and only its relevant includes. Other fixture
// combat/recruitment helpers are covered by their existing focused harnesses.
::include <- function(path){if(["dynamic_character_dossier/integration/test_world_ready","dynamic_character_dossier/integration/test_memorial"].find(path)!=null)dofile(root+"/mod/"+path+".nut");};
dofile(root+"/mod/dynamic_character_dossier/integration/test_controls.nut");
local t=D.TestMemorial,update=hooks["scripts/states/world_state"][0].onUpdate(function(){return 17;});
local retained=t.formerSnapshot(600,"growth",99,5000,20);delete retained.Fixture;delete retained.FormerFixture;retained.Name="Existing real former";F.add(D.FormerBrothers.current(),retained);
local originalFormer=D.FormerBrothers.current(),originalPacked=P.pack(originalFormer),originalMemorial=P.pack(D.Memorials.current()),originalFallen=S.copy(::World.Statistics.m.Fallen),originalFlags=S.copy(livingFlags.m),originalLiving=S.copy(living.m),originalRoster=roster.Brothers;
check(!settings.FormerPagination.Value && !settings.FormerGrowth.Value && !settings.FormerPagination.Persistent && !settings.FormerGrowth.Persistent,"both controls default false and are explicitly nonpersistent");
check(update.call({})==17 && D.FormerBrothers.current()==originalFormer && ::World.Flags.getAsInt("DCD.NextUID")==700,"default-off world updates leave archives and allocator unchanged");
settings.FormerPagination.Callback(true);modal.Visible=true;update.call({});
check(t.FormerPagination && F.count(D.FormerBrothers.current())==1,"pagination waits for native modal close");modal.Visible=false;modal.Animating=true;update.call({});
check(t.FormerPagination && F.count(D.FormerBrothers.current())==1,"pagination waits for native menu animation");modal.Animating=false;
::World.Events.m.ActiveEvent={};update.call({});check(t.FormerPagination && F.count(D.FormerBrothers.current())==1,"active events defer fixture preparation");::World.Events.m.ActiveEvent=null;
::Tactical.State={};update.call({});check(t.FormerPagination && F.count(D.FormerBrothers.current())==1,"tactical sessions defer fixture preparation");::Tactical.State=null;
update.call({});local pagination=D.FormerBrothers.current();
check(!t.FormerPagination && t.FormerPaginationContext==null && F.count(pagination)==53 && ::World.Flags.getAsInt("DCD.NextUID")==952,"52-record batch consumes request and seeds above allocator, both owners and living data IDs");
check(P.summaries(pagination,0,50).len()==50 && P.summaries(pagination,50,50).len()==3 && P.summaries(pagination)[0].UID==952,"synthetic batch exercises newest-first50+2 pagination alongside preserved real history");
local one=F.get(pagination,901),three=F.get(pagination,903);
check(one.Name=="SYNTHETIC Former pagination #1" && one.FormerFixture.Profile=="pagination" && one.History.len()==1 && one.History[0].Type=="joined" && !("Death" in one) && !("Reason" in three.Departure),"fixtures are labelled synthetic, short and death-free, including absent reason");
check(one.Departure.Reason.find("Україна")!=null && !one.Departure.CompensationSelected && F.get(pagination,902).Departure.CompensationSelected,"fixture note Unicode and compensation choices survive strict Former validation");
check(roster.Brothers==originalRoster && P.same(living.m,originalLiving) && P.same(livingFlags.m,originalFlags) && ::World.Assets.Gold==913,"generator does not mutate roster, actor data/flags or gold");
check(P.same(P.pack(D.Memorials.current()),originalMemorial) && P.same(::World.Statistics.m.Fallen,originalFallen) && F.get(pagination,600).Name==retained.Name,"Fallen archive/native list and previous real Former snapshot remain exact");
settings.FormerPagination.Callback(true);update.call({});check(D.FormerBrothers.current()==pagination && F.count(pagination)==53 && ::World.Flags.getAsInt("DCD.NextUID")==952,"repeat request is idempotent without separate persistent completion flags");
local paginationPacked=P.pack(pagination);::World.Statistics.m.DCDFormerArchive=F.restore(paginationPacked);D.CampaignEpoch++;
settings.FormerPagination.Callback(true);update.call({});check(F.count(D.FormerBrothers.current())==53,"saved/reloaded fixture markers prevent duplicate seeding");
settings.FormerGrowth.Callback(true);D.Loading=true;update.call({});D.Loading=false;
check(!t.FormerGrowth && t.FormerGrowthContext==null && F.count(D.FormerBrothers.current())==53,"load cancels queued growth instead of applying it to the next campaign");
settings.FormerGrowth.Callback(true);::MSU.Serialization.IsLoading=true;update.call({});::MSU.Serialization.IsLoading=false;
check(!t.FormerGrowth && F.count(D.FormerBrothers.current())==53,"MSU loading cancels queued growth safely");
settings.FormerPagination.Callback(true);local stale=t.FormerPaginationContext;::World.Statistics.m.DCDFormerArchive=F.restore(originalPacked);::World.Flags.set("DCD.NextUID",700);D.CampaignEpoch++;update.call({});
check(!t.FormerPagination && F.count(D.FormerBrothers.current())==1 && t.prepareFormer("pagination",stale)==0,"rollback drops future fixtures and rejects the queued old owner/epoch");
settings.FormerPagination.Callback(true);update.call({});check(F.count(D.FormerBrothers.current())==53 && F.contains(D.FormerBrothers.current(),901) && ::World.Flags.getAsInt("DCD.NextUID")==952,"fresh opt-in after rollback safely recreates only the new timeline fixtures");
settings.FormerGrowth.Callback(true);local beforeReset=D.FormerBrothers.current();::World.Flags=flags();::World.Statistics.m.DCDFormerArchive=F.newData();D.CampaignEpoch++;update.call({});
check(!t.FormerGrowth && F.count(D.FormerBrothers.current())==0 && ::World.Flags.getAsInt("DCD.NextUID")==0,"new campaign/reset cancels request and carries no synthetic archive forward");
::World.Statistics.m.DCDFormerArchive=F.restore(originalPacked);::World.Flags.set("DCD.NextUID",2147483647-51);
local exhaustedSource=D.FormerBrothers.current(),exhaustedPacked=P.pack(exhaustedSource),context=t.formerContext();
check(rejects(function(){t.prepareFormer("pagination",context);}) && D.FormerBrothers.current()==exhaustedSource && P.same(P.pack(exhaustedSource),exhaustedPacked)
    && ::World.Flags.getAsInt("DCD.NextUID")==2147483647-51,"I32 exhaustion rejects the entire batch before publication or UID change");
::World.Flags.set("DCD.NextUID",700);local oldAdd=F.add,adds=0;
F.add=function(a,s){adds++;if(adds==17)throw "Injected mid-batch fixture failure";return oldAdd.call(this,a,s);};context=t.formerContext();
check(rejects(function(){t.prepareFormer("pagination",context);}) && D.FormerBrothers.current()==exhaustedSource && F.count(exhaustedSource)==1 && ::World.Flags.getAsInt("DCD.NextUID")==700,"mid-batch validation failure leaves original archive and allocator untouched");F.add=oldAdd;
settings.FormerGrowth.Callback(true);update.call({});local growth=D.FormerBrothers.current();
check(F.count(growth)==5001 && ::World.Flags.getAsInt("DCD.NextUID")==5900 && F.get(growth,901).FormerFixture.Size==5000 && F.get(growth,5900).FormerFixture.Ordinal==5000,"5000 unique short records are retained without roster cycles or archive pruning");
check(growth.Records.len()<32 && growth.PageState.Pages.len()==156 && growth.PageState.Cache.len()<=2 && growth.Links.len()==0,"growth fixture uses bounded production pages/tail and never native obituary links");
settings.FormerGrowth.Callback(true);update.call({});check(D.FormerBrothers.current()==growth && F.count(growth)==5001,"growth repeat is idempotent across all5000 synthetic identities");
local loadedGrowth=F.restore(P.pack(growth));check(F.count(loadedGrowth)==5001 && P.same(F.get(loadedGrowth,5900),F.get(growth,5900)),"last synthetic growth record survives strict codec2 save/restore");
::World.Statistics.m.DCDFormerArchive=F.restore(originalPacked);::World.Flags.set("DCD.NextUID",700);
settings.FormerPagination.Callback(true);settings.FormerGrowth.Callback(true);update.call({});
check(F.count(D.FormerBrothers.current())==5053 && !t.FormerPagination && !t.FormerGrowth,"both explicitly queued profiles publish sequentially in the same captured company");
check(P.same(living.m,originalLiving) && P.same(livingFlags.m,originalFlags) && ::World.Assets.Gold==913 && P.same(::World.Statistics.m.Fallen,originalFallen),"growth and combined profiles preserve all native actor/gold/Fallen effects");
// Execute the actual startup script, including installed native/MSU methods.
::MSU.Mod.getID <- function(){return "mod_msu";};::MSU.Mod.getVersionString <- function(){return "1.9.0";};
::Time <- {getRealTimeF=function(){return clock();}};
::new <- function(path){if(path=="scripts/tools/tag_collection")return flags();throw "Unexpected startup resource "+path;};
local metaBefore=::MSU.System.Serialization.SerializationMetaData,countBefore=::MSU.System.Serialization.EmulatorsToClear.len(),campaignBefore=P.pack(D.FormerBrothers.current());
dofile(root+"/mod/dynamic_character_dossier/integration/self_test.nut");
check(::MSU.System.Serialization.SerializationMetaData==metaBefore && ::MSU.System.Serialization.EmulatorsToClear.len()==countBefore,"startup selftest restores serializer metadata and emulator cleanup baseline");
check(P.same(P.pack(D.FormerBrothers.current()),campaignBefore) && P.same(::World.Statistics.m.Fallen,originalFallen),"startup codec2 Former selftest is local and cannot populate a real campaign archive");
local passed=false;foreach(line in logs)if(line.find("SELF_TEST passed=former_codec2_native_flags")!=null)passed=true;
check(passed,"actual valid codec2 Former startup selftest completes through installed MSU/native flag methods");
local fullCataloguePassed=false;foreach(line in logs)if(line.find("milestones=36 unknown_dates=true")!=null)fullCataloguePassed=true;
check(fullCataloguePassed,"startup selftest preserves all 36 current medals including Camp Mentor");
print("PASS "+checks+" former fixture checks\n");
