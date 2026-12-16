local D=::DynamicCharacterDossier;
D.EpithetRuntime <- {
    canAdopt = function(bro) {
        local D=::DynamicCharacterDossier;
        return D.Personalization.ready() && "DistinctionRuntime" in D && !D.DistinctionRuntime.locked()
            && !D.DistinctionRuntime.tactical() && D.Characters.active(bro) && bro.isAlive();
    },
    projection = function(bro) {
        local D=::DynamicCharacterDossier;
        return {NameOnly=bro.getNameOnly(),CurrentTitle=bro.getTitle(),CanAdopt=this.canAdopt(bro),
            Choices=D.Epithets.choices(D.Characters.get(bro),bro.getNameOnly())};
    },
    action = function(screen,request) {
        local D=::DynamicCharacterDossier,P=D.Personalization;
        local fail=function(message){return {Success=false,Message=message};};
        if(!D.DistinctionRuntime.screenReady(screen) || D.DistinctionRuntime.tactical())
            return fail("Titles can only be adopted on the active world character screen.");
        if(typeof request!="table" || !("milestoneId" in request) || typeof request.milestoneId!="string"
            || !("name" in request) || typeof request.name!="string" || !("title" in request) || typeof request.title!="string")
            return fail("Select an earned title suggestion.");
        foreach(key in ["entityId","dossierUID","epoch"])
            if(!(key in request) || !P.integral(request[key],key=="dossierUID" ? 1 : 0))return fail("The selected brother is no longer current.");
        if(request.epoch!=D.CampaignEpoch)return fail("The campaign changed. Reopen the dossier before adopting a title.");
        local selection=D.Characters.resolveSelection(request.entityId,request.dossierUID);
        if(selection.Ambiguous)return fail("The selected identity is ambiguous.");
        local bro=selection.Brother;
        if(bro==null || !this.canAdopt(bro))return fail("The selected brother is no longer in the company.");
        if(bro.getNameOnly()!=request.name || bro.getTitle()!=request.title)
            return P.nativeReply(screen,bro,{Success=false,RefreshRequired=true,Message="His name or title changed. Review the current suggestion.",Dossier=P.project(bro)});
        local data=D.Characters.get(bro),title=D.Epithets.title(request.milestoneId,data);
        if(title==null || !D.Epithets.eligible(data,request.milestoneId))return fail("Choose the highest earned distinction.");
        if(title==bro.getTitle())return P.nativeReply(screen,bro,{Success=true,Message="This title is already in use.",Dossier=P.project(bro),Name=bro.getNameOnly(),Title=title});
        local converted=null,guard=P.captureReply(screen,bro);
        try {
            // Route through the native method and the established rename observer.
            // Do not setTitle directly or silently replace a changed custom title.
            converted=screen.general_onUpdateNameAndTitle([request.entityId.tointeger(),bro.getNameOnly(),title]);
        } catch(e) {
            // A native converter may fail after committing setters. Report the
            // actual title instead of retrying a rename which has already happened.
            ::logWarning("[DCD] EARNED_TITLE native conversion failed: "+e);
        }
        if(!P.replyCurrent(guard))
            return fail("The company changed while his title was being adopted. Reopen the dossier.");
        local success=bro.getNameOnly()==request.name && bro.getTitle()==title;
        local response={Success=success,RefreshRequired=!success,Name=bro.getNameOnly(),Title=bro.getTitle(),
            Message=success ? "Earned title adopted." : "The title could not be adopted. Review his current name.",Dossier=P.project(bro)};
        return P.nativeReply(screen,bro,response,converted,guard);
    }
};
D.MH.hook("scripts/ui/screens/character/character_screen",function(q) {
    q.onDCDEpithetAction <- function(request) {return ::DynamicCharacterDossier.EpithetRuntime.action(this,request);};
});
::Hooks.registerCSS("ui/mods/dynamic_character_dossier/epithets.css");
