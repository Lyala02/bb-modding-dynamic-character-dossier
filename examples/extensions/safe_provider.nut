// Load once at startup, before campaignReady. Dossier is the only DCD boundary.
// The host consumer serializes ledgerSnapshot() in its own campaign save owner
// and calls restoreLedger() after its own current save data has been validated.
local owner="example_provider",extension=::Dossier.getExtension(owner,1);
if(extension.ExtensionVersion!=1)throw "Example requires DCD extension version 1";
foreach(capability in ["namespaced_extensions_v1","safe_actor_handles_v1","presentation_rows_v1","lifecycle_notifications_v1","ready_campaign_v1"])
    if(!extension.hasCapability(capability))throw "Example requires capability "+capability;
local metric=owner+":lessons",milestone=owner+":scholar",presentation=owner+":training";
extension.registerMetric(metric,{Name="Lessons",Description="Observed completed lessons",Maximum=16});
extension.registerFamily(owner+":learning",{Name="Learning"});
extension.registerMilestone(milestone,{Name="Road Scholar",Description="Complete three observed lessons",Flavor="The road has become a classroom.",Icon="",Metric=metric,Threshold=3,Family=owner+":learning",Rank=1});
extension.registerPresentation(presentation,"training");
local ledger={Version=1,ByUID={}},pending=null;
local ledgerCopy=function(value){local result={Version=1,ByUID={}};foreach(uid,row in value.ByUID)result.ByUID[uid] <- {ScholarReceipt=row.ScholarReceipt};return result;};
local validateLedger=function(value){
    if(typeof value!="table" || value.getdelegate()!=null || value.len()!=2 || !("Version" in value) || value.Version!=1 || typeof value.Version!="integer"
        || !("ByUID" in value) || typeof value.ByUID!="table" || value.ByUID.getdelegate()!=null || value.ByUID.len()>128)throw "Unsupported example consumer ledger";
    foreach(uid,row in value.ByUID){
        if(typeof uid!="string" || uid.len()==0 || uid.len()>10)throw "Invalid example consumer UID";
        foreach(ch in uid)if(ch<48 || ch>57)throw "Invalid example consumer UID";
        local number=uid.tointeger();if(number<1 || number.tostring()!=uid)throw "Invalid example consumer UID";
        if(typeof row!="table" || row.getdelegate()!=null || row.len()!=1 || !("ScholarReceipt" in row) || typeof row.ScholarReceipt!="bool" || !row.ScholarReceipt)throw "Invalid example consumer effect marker";
    }
    return value;
};
local acknowledge=function(uid){
    if(typeof uid!="integer" || uid<1)return false;
    local key=uid.tostring();if(key in ledger.ByUID)return false;
    if(ledger.ByUID.len()>=128)throw "Example consumer ledger is full";
    // This example's consumer-owned effect is only an acknowledgment receipt.
    // A real consumer owns its reward transaction and saved terminal marker;
    // DCD's earned milestone or notification is never that reward authority.
    ledger.ByUID[key] <- {ScholarReceipt=true};return true;
};
extension.subscribe("milestoneEarned",function(packet){
    if(typeof packet!="table" || !("Version" in packet) || packet.Version!=1 || typeof packet.Version!="integer")return;
    if(packet.Event=="milestoneEarned" && "ID" in packet && packet.ID==milestone && "Source" in packet && packet.Source==owner && "UID" in packet)acknowledge(packet.UID);
});
foreach(event in ["campaignReset","departure"])extension.subscribe(event,function(packet){
    if(typeof packet=="table" && "Version" in packet && packet.Version==1)pending=null;
});
return {
    // Handles and callbacks remain process-only. Do not put pending in a save.
    begin=function(actor){pending=extension.capture(actor);return pending==null ? null : {UID=pending.UID,Epoch=pending.Epoch,Token=pending.Token};},
    acceptObservedLesson=function(handle){
        if(!extension.isReady() || extension.resolve(handle)==null)return false;
        // A readable handle before campaignReady still returns false here.
        // A paid consumer must defer its own consequence until readiness.
        local result=extension.increment(handle,metric,1);
        return typeof result=="table" && result.Changed;
    },
    publishTraining=function(handle,observedDay){
        if(!extension.isReady() || extension.resolve(handle)==null)return false;
        return extension.setPresentation(handle,presentation,{Title="Road Lessons",Text="Completed instruction recorded by Example Provider.",Icon="",Day=observedDay,Enabled=true});
    },
    reconcile=function(actor){
        local handle=extension.capture(actor);if(handle==null)return false;
        local progress=extension.getProgress(handle,milestone);
        return progress!=null && progress.Earned ? acknowledge(handle.UID) : false;
    },
    ledgerSnapshot=function(){return ledgerCopy(ledger);},
    restoreLedger=function(saved){validateLedger(saved);ledger=ledgerCopy(saved);pending=null;return true;},
    hasReceipt=function(uid){return uid.tostring() in ledger.ByUID;}
};
