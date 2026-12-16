// Loaded only for a generated native Test session. No normal-play hooks,
// profile writes, OS control, automatic start, arbitrary eval or reward replay.
local D=::DynamicCharacterDossier;
D.NativeBatch <- {
    Sequence=0,Attempt="",Acknowledged=false,Requested=false,ReloadRequested=false,
    Running=false,Epoch=null,Flags=null,UID=null,Entity=null,Screen=null,
    Step=0,Nonce=0,Pending=null,Deadline=0.0,Started=0.0,Before=null,CheckpointEpoch=null,
    // Native getRealTime() is milliseconds; getRealTimeF() is seconds, as used
    // by vanilla timed actions. All batch deadlines use the seconds clock.
    OverallTimeoutSeconds=180.0,ReplyTimeoutSeconds=20.0,
    ActiveTarget=null,TitleTarget=null,TitleMilestone=null,
    Commands=["overview","chronicle","note-add","note-edit","note-cancel","note-delete","distinction-select","distinction-clear","title-adopt","native-tabs","save-checkpoint"],
    quote=function(value) {
        value=value.tostring();
        local out="\"";
        foreach(c in value) {
            local byte=c & 0xff;
            if(byte==34)out+="\\\"";else if(byte==92)out+="\\\\";
            else if(byte<32 || byte==127)out+=" ";else out+=format("%c",byte);
        }
        return out+"\"";
    },
    receipt=function(check,status,detail) {
        local D=::DynamicCharacterDossier,c=D.NativeBatchConfig;
        local epoch="CampaignEpoch" in D ? D.CampaignEpoch : 0;
        local uid=(check=="ne-prompt" || check=="ne-choice") ? null : this.UID;
        this.Sequence++;
        ::logInfo("[DCD_NATIVE_BATCH] {\"session\":"+this.quote(c.Session)+",\"token\":"+this.quote(c.Token)
            +",\"identity\":"+this.quote(c.Identity)+",\"attempt\":"+this.quote(this.Attempt)
            +",\"sequence\":"+this.Sequence+",\"epoch\":"+epoch+",\"check\":"+this.quote(check)
            +",\"status\":"+this.quote(status)+",\"detail\":"+this.quote(detail)
            +",\"uid\":"+(uid==null ? "null" : this.quote(uid))+"}");
    },
    stop=function(status,detail) {
        local c=::DynamicCharacterDossier.NativeBatchConfig;
        if(this.Pending!=null && this.Screen!=null && this.Screen.m.JSHandle!=null)try {
            this.Screen.m.JSHandle.asyncCall("dcdNativeBatchCancel",{Session=c.Session,Token=c.Token,UID=this.UID,Epoch=this.Epoch,Nonce=this.Nonce});
        }catch(e){}
        this.Running=false;this.Requested=false;this.ReloadRequested=false;this.Pending=null;
        this.receipt("cancel",status,detail);::DynamicCharacterDossier.TestStatus(detail);
    },
    actor=function() {
        local D=::DynamicCharacterDossier;
        if(this.Epoch!=D.CampaignEpoch || this.Flags!=::World.Flags)return null;
        foreach(bro in ::World.getPlayerRoster().getAll())
            if(bro.getID()==this.Entity && bro.getFlags().getAsInt("DCD.Test.DeedsRole")==1 && D.Characters.uid(bro)==this.UID)return bro;
        return null;
    },
    snapshot=function(bro) {
        local D=::DynamicCharacterDossier,data=D.Characters.get(bro);
        return {Notes=D.Records.notes(data),Revision="PersonalRecords" in data ? data.PersonalRecords.NotesRevision : 0,
            Name=bro.getNameOnly(),Title=bro.getTitle(),Kills=bro.getLifetimeStats().Kills,Battles=bro.getLifetimeStats().Battles,
            Active="Distinctions" in data ? data.Distinctions.ActiveID : null,
            DistinctionRevision="Distinctions" in data ? data.Distinctions.Revision : 0,Perks=bro.m.PerkPoints};
    },
    text=function(edited=false) {
        return "Native batch "+::DynamicCharacterDossier.NativeBatchConfig.Session+(edited ? " edited" : " checkpoint");
    },
    sameNative=function(a,b) {
        local ta=typeof a,tb=typeof b;
        if(["integer","float"].find(ta)!=null && ["integer","float"].find(tb)!=null)return a==b;
        if(ta!=tb)return false;
        if(ta=="table" || ta=="array") {
            if(a.len()!=b.len())return false;
            foreach(k,v in a)if(!(k in b) || !this.sameNative(v,b[k]))return false;
            return true;
        }
        return a==b;
    },
    sameStats=function(reported,authoritative) {
        if(typeof reported!="table" || typeof authoritative!="table" || reported.len()!=authoritative.len())return false;
        foreach(key,value in authoritative) {
            if(!(key in reported))return false;
            if(typeof value=="integer" || typeof value=="float") {
                local text=reported[key];
                if(typeof text!="string" || text.len()==0 || text.len()>64)return false;
                try {if(text.tofloat()!=value)return false;}catch(e){return false;}
            }else if(!this.sameNative(reported[key],value))return false;
        }
        return true;
    },
    request=function(reload=false) {
        local D=::DynamicCharacterDossier;
        if(!this.Acknowledged) {D.TestStatus("Refused: acknowledge a disposable non-Ironman test company first.");return;}
        if(this.Running || this.Requested || this.ReloadRequested) {D.TestStatus("Refused: a native batch is already active.");return;}
        if(!D.Personalization.ready() || ::World.Assets.isIronman()) {D.TestStatus("Refused: load a disposable non-Ironman company.");return;}
        if("TestRequests" in D)foreach(key,owner in D.TestRequests)if(owner.Epoch==D.CampaignEpoch && owner.Flags==::World.Flags && D[owner.Target][owner.Field]) {
            D.TestStatus("Refused: finish or cancel the already queued test route before starting a native batch.");return;
        }
        this.Epoch=D.CampaignEpoch;this.Flags=::World.Flags;
        this.Requested=!reload;this.ReloadRequested=reload;this.Started=::Time.getRealTimeF();
        D.TestStatus("Requested: native batch. Close settings and menus; return to the map.");
    },
    begin=function(state) {
        local D=::DynamicCharacterDossier;
        this.Requested=false;this.ReloadRequested=false;
        if(::World.Assets.isIronman())throw "Ironman is not a disposable batch campaign";
        if(::World.Flags.get("DCD.NativeBatch.Session"))throw "This campaign already holds a batch checkpoint. Verify reload or roll back to the clean Before save; do not replay it.";
        local originals=[];
        foreach(bro in ::World.getPlayerRoster().getAll())
            if(bro.getFlags().getAsInt("DCD.Test.DeedsRole")==0) originals.push({Actor=bro,Data=this.snapshot(bro)});
        local money=::World.Assets.getMoney();
        D.TestStory.prepare();
        local bros=D.TestDeeds.brothers();
        if(bros.len()!=3 || !::World.Flags.get("DCD.Test.StoryPrepared"))throw "Story/Deeds preparation refused; need one to eight brothers and three free slots";
        foreach(old in originals) {
            local next=this.snapshot(old.Actor);
            if(next.Name!=old.Data.Name || next.Title!=old.Data.Title || next.Kills!=old.Data.Kills || next.Battles!=old.Data.Battles
                || next.Notes.len()!=old.Data.Notes.len() || next.Revision!=old.Data.Revision)throw "Fixture changed an original brother";
        }
        if(money!=::World.Assets.getMoney())throw "Fixture changed company money";
        local bro=bros[0],data=D.Characters.get(bro);
        // Story preparation adds an earned Mythic after Deeds reconciliation.
        // Settle its production reward/effects before freezing the UI baseline;
        // the next world update must not look like an unrelated UI mutation.
        D.DistinctionRuntime.reconcile(bro);
        local view=D.Personalization.project(bro),choices=view.PersonalDetails.Epithets.Choices;
        if(!view.Distinctions.CanSelect || choices.len()==0)throw "Enable distinction effects and use an untouched Story fixture with offered titles";
        this.ActiveTarget=D.Distinctions.highest(data)[0];this.TitleTarget=choices[0].Title;this.TitleMilestone=choices[0].MilestoneID;
        this.UID=data.UID;this.Entity=bro.getID();this.Before=this.snapshot(bro);
        if(this.Before.Notes.len()!=0)throw "Fixture already has notes; reload a clean Before save";
        this.Step=0;this.Pending=null;this.Running=true;this.Started=::Time.getRealTimeF();
        this.Screen=state.m.CharacterScreen;
        this.receipt("start","INFO","Explicit disposable batch started; automated assertions do not accept human procedures.");
        this.receipt("fixture","PASS","Three isolated Story/Deeds brothers, original names/notes/totals and company money unchanged.");
        state.showCharacterScreen();
    },
    reload=function() {
        local D=::DynamicCharacterDossier,c=D.NativeBatchConfig;
        this.ReloadRequested=false;
        if(this.CheckpointEpoch==D.CampaignEpoch)throw "Reload verification requires an actual campaign deserialize or a fresh game process; saving alone is insufficient";
        if(::World.Flags.get("DCD.NativeBatch.Session")!=c.Session)throw "No matching session checkpoint in this save";
        local found=null;
        foreach(bro in D.TestDeeds.brothers())if(D.Characters.uid(bro)==::World.Flags.get("DCD.NativeBatch.UID"))found=bro;
        if(found==null)throw "Checkpoint fixture actor is absent";
        local data=D.Characters.get(found),notes=D.Records.notes(data);
        this.UID=data.UID;this.Entity=found.getID();
        if(notes.len()!=1 || notes[0].Text!=this.text() || data.PersonalRecords.NotesRevision!=::World.Flags.getAsInt("DCD.NativeBatch.Revision"))
            throw "Saved notes/revision/identity did not survive the native reload";
        if(found.getNameOnly()!=::World.Flags.get("DCD.NativeBatch.Name") || found.getTitle()!=::World.Flags.get("DCD.NativeBatch.Title")
            || found.m.PerkPoints!=::World.Flags.getAsInt("DCD.NativeBatch.Perks") || data.Distinctions.ActiveID!=null)
            throw "Saved name, adopted title, perk count or cleared active distinction changed";
        this.receipt("reload","PASS","Matching saved UID, checkpoint note/revision, original name, adopted title, perk count and cleared active survive actual reload.");
        D.TestStatus("Reload verification passed. Retain Before/After saves and the full log; native human acceptance remains pending.");
    },
    update=function(state) {
        local D=::DynamicCharacterDossier;
        if(!this.Running && !this.Requested && !this.ReloadRequested)return;
        if(this.Epoch!=D.CampaignEpoch || this.Flags!=::World.Flags) {this.stop("CANCELLED","Native batch cancelled by campaign/save change.");return;}
        if(::Time.getRealTimeF()-this.Started>this.OverallTimeoutSeconds) {this.stop("FAIL","Native batch timed out. Preserve the log and roll back; no automatic replay.");return;}
        if(D.Loading || ::MSU.Serialization.IsLoading)return;
        try {
            if(!this.Running) {
                if(!D.TestWorldReady(state) || ::World.Events.m.ActiveEvent!=null)return;
                if(this.ReloadRequested)this.reload();else this.begin(state);
                return;
            }
            if(this.actor()==null)throw "Fixture actor was removed/replaced";
            if(::World.Events.m.ActiveEvent!=null || ("State" in ::Tactical && ::Tactical.State!=null))throw "Batch interrupted by a scene or combat";
            if(!D.Personalization.screenReady(this.Screen)) {
                if(this.Pending!=null || this.Step>0)throw "Character screen closed during a batch action";
                return;
            }
            if(this.Pending!=null) {
                if(::Time.getRealTimeF()>this.Deadline)throw "Native UI receipt timed out: "+this.Pending;
                return;
            }
            if(this.Screen.isAnimating())return;
            if(this.Step>=this.Commands.len()) {
                local data=D.Characters.get(this.actor());
                ::World.Flags.set("DCD.NativeBatch.Session",D.NativeBatchConfig.Session);
                ::World.Flags.set("DCD.NativeBatch.UID",this.UID);
                ::World.Flags.set("DCD.NativeBatch.Revision",data.PersonalRecords.NotesRevision);
                ::World.Flags.set("DCD.NativeBatch.Name",this.actor().getNameOnly());
                ::World.Flags.set("DCD.NativeBatch.Title",this.actor().getTitle());
                ::World.Flags.set("DCD.NativeBatch.Perks",this.actor().m.PerkPoints);
                this.CheckpointEpoch=this.Epoch;
                this.Running=false;
                this.receipt("complete","WAIT","Save as a new After checkpoint, load a different Before save, reload After, then press Verify batch reload. Existing battle/archive routes remain separate checkpoints.");
                D.TestStatus("UI batch complete. Save a new After checkpoint, leave/reload it, then press Verify batch reload.");
                return;
            }
            this.Pending=this.Commands[this.Step];this.Nonce++;this.Deadline=::Time.getRealTimeF()+this.ReplyTimeoutSeconds;
            this.Screen.m.JSHandle.asyncCall("dcdNativeBatchStep",{Session=D.NativeBatchConfig.Session,Token=D.NativeBatchConfig.Token,
                Epoch=this.Epoch,UID=this.UID,Entity=this.Entity,Nonce=this.Nonce,Command=this.Pending,Text=this.text(this.Pending=="note-edit"),
                ActiveTarget=this.ActiveTarget,TitleTarget=this.TitleTarget,TitleMilestone=this.TitleMilestone});
        }catch(e){this.stop("FAIL","Native batch stopped: "+e);}
    },
    reply=function(screen,request) {
        local D=::DynamicCharacterDossier,c=D.NativeBatchConfig;
        if(!this.Running || typeof request!="table" || this.Pending==null || screen!=this.Screen)return;
        foreach(key in ["Session","Token","Epoch","UID","Nonce","Command","Success","Detail"])if(!(key in request))return;
        if(request.Session!=c.Session || request.Token!=c.Token || request.Epoch!=this.Epoch || request.UID!=this.UID
            || request.Nonce!=this.Nonce || request.Command!=this.Pending || !D.Personalization.screenReady(screen))return;
        try {
            local bro=this.actor();if(bro==null)throw "Reply belongs to a replaced fixture actor";
            if(request.Success!=true)throw "UI "+this.Pending+": "+request.Detail;
            local after=this.snapshot(bro),expected=this.Pending;
            if(expected=="distinction-select" || expected=="distinction-clear" || expected=="title-adopt") {
                local native=::UIDataHelper.convertEntityToUIData(bro,null);
                if(this.actor()!=bro || !D.Personalization.screenReady(screen))throw "Native owner changed during refresh verification";
                if(!("NativeStats" in request) || !("NativeCharacter" in request)
                    || !this.sameStats(request.NativeStats,native.stats)
                    || !("name" in request.NativeCharacter) || !("title" in request.NativeCharacter)
                    || request.NativeCharacter.name!=bro.getNameOnly() || request.NativeCharacter.title!=bro.getTitle())
                    throw "Visible native character datasource did not refresh to the authoritative name/title/attributes";
            }
            foreach(field in ["Name","Title","Kills","Battles","Perks"]) {
                local wanted=field=="Title" && expected=="title-adopt" ? this.TitleTarget : this.Before[field];
                if(after[field]!=wanted)throw "Actor field "+field+" changed during "+expected+" (expected "+wanted+", actual "+after[field]+")";
            }
            if(expected=="distinction-select" || expected=="distinction-clear") {
                if(after.Active!=(expected=="distinction-select" ? this.ActiveTarget : null) || after.DistinctionRevision!=this.Before.DistinctionRevision+1)
                    throw "Active distinction did not commit exactly once";
            }else if(after.Active!=this.Before.Active || after.DistinctionRevision!=this.Before.DistinctionRevision)throw "Unrelated active distinction changed";
            local revision=this.Before.Revision;
            if(expected=="note-add" || expected=="save-checkpoint") {
                if(after.Notes.len()!=1 || after.Notes[0].Text!=this.text() || after.Revision!=revision+1)throw "Native note add did not commit exactly once";
            }else if(expected=="note-edit") {
                if(after.Notes.len()!=1 || after.Notes[0].Text!=this.text(true) || after.Revision!=revision+1
                    || after.Notes[0].ID!=this.Before.Notes[0].ID)throw "Native edit identity/revision mismatch";
            }else if(expected=="note-delete") {
                if(after.Notes.len()!=0 || after.Revision!=revision+1)throw "Native delete did not commit exactly once";
            }else if(after.Notes.len()!=this.Before.Notes.len() || after.Revision!=revision
                || (after.Notes.len()>0 && after.Notes[0].Text!=this.Before.Notes[0].Text))throw "Non-mutating UI action changed notes";
            this.receipt(expected,"PASS",request.Detail);
            this.Before=after;this.Pending=null;this.Step++;
        }catch(e){this.stop("FAIL","Native batch assertion failed: "+e);}
    }
};
local B=D.NativeBatch;
B.Attempt=format("%08x-%08x-%.6f",::Math.rand(0,2147483647),::Math.rand(0,2147483647),::Time.getRealTime());
B.receipt("boot","INFO","Session-specific test helpers loaded; all actions require explicit disposable acknowledgement.");
local page=D.Mod.ModSettings.getPage("Testing");
local ack=page.addBooleanSetting("NativeBatchDisposable",false,"Acknowledge disposable native batch",
    "Use only a disposable non-Ironman company and a preserved clean Before save. The batch creates three test recruits and changes only Rudolf's notes. No automatic start. Keep this off for normal play.");
ack.setPersistence(false);ack.addBeforeChangeCallback(function(value){::DynamicCharacterDossier.NativeBatch.Acknowledged=value;});
foreach(option in [{ID="NativeBatchStart",Title="Run automated native UI batch",Reload=false},
    {ID="NativeBatchReload",Title="Verify batch reload",Reload=true}]) {
    local reload=option.Reload,button=page.addButtonSetting(option.ID,null,option.Title,"Read NATIVE_TESTING.md. Close menus after pressing. Results appear in Last test action and the session log.");
    button.setPersistence(false);button.addBeforeChangeCallback(function(){::DynamicCharacterDossier.NativeBatch.request(reload);});
}
local cancel=page.addButtonSetting("NativeBatchCancel",null,"Stop native batch","Stops future actions. Completed test changes remain: roll back to Before. No duplicate reward or note replay.");
cancel.setPersistence(false);cancel.addBeforeChangeCallback(function(){::DynamicCharacterDossier.NativeBatch.stop("CANCELLED","Stopped explicitly; preserve evidence and roll back to Before.");});
::Hooks.registerJS("ui/mods/dynamic_character_dossier/native_batch.js");
D.MH.hook("scripts/ui/screens/character/character_screen",function(q) {
    q.onDCDNativeBatchReport <- function(request){::DynamicCharacterDossier.NativeBatch.reply(this,request);};
});
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function(){local result=__original();::DynamicCharacterDossier.NativeBatch.update(this);return result;};
});
