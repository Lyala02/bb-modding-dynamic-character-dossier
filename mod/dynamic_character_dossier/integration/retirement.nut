// Native getGameFinishData(true) chooses background endings through
// addBrotherEnding and removes exactly the selected actor from its local list.
// Observe that choice; preserve native selection, prose, exclusions and fate.
local D=::DynamicCharacterDossier;
D.RetirementRuntime <- {
    Context=null,
    selected=function(before,after) {
        if(typeof after!="array" || before.len()!=after.len()+1)return null;
        local selected=null;
        foreach(bro in before) if(after.find(bro)==null) {
            if(selected!=null)return null;
            selected=bro;
        }
        return selected;
    },
    epilogue=function(bro) {
        local D=::DynamicCharacterDossier,C=D.Characters;
        bro=C.unwrap(bro);
        if(bro==null || !C.active(bro) || !C.alive(bro) || !("m" in bro)
            || !("DCDData" in bro.m) || bro.m.DCDData==null)return "";
        // Read existing earned facts only. Opening an ending must never import
        // an actor, award a distinction, change history or rewrite a background.
        local uid=C.savedUID(bro.getFlags());C.validateCached(bro,uid);
        if(uid==0)return "";
        // Inspect only the bounded current native roster. A projection must
        // refuse ambiguous identities rather than import/repair any brother.
        local roster=C.unwrap(::World.getPlayerRoster()),seen={},found=false;
        local members=roster.getAll();if(typeof members!="array")return "";
        foreach(member in members) {
            member=C.unwrap(member);if(member==null)return "";
            local memberUID=C.savedUID(member.getFlags());C.validateCached(member,memberUID);
            if(memberUID==0)continue;
            if(memberUID in seen)return "";
            seen[memberUID] <- true;
            if(member==bro && memberUID==uid)found=true;
        }
        if(!found)return "";
        return D.Retirement.epilogue(bro.m.DCDData);
    }
};
D.MH.hook("scripts/states/world/asset_manager",function(q) {
    q.getGameFinishData = @(__original) function(_gameWon) {
        local D=::DynamicCharacterDossier,R=D.RetirementRuntime,previous=R.Context;
        R.Context = _gameWon==true && !D.Loading ? {Epoch=D.CampaignEpoch,Seen=[]} : null;
        try {
            local result=__original(_gameWon);
            R.Context=previous;return result;
        } catch(error) {R.Context=previous;throw error;}
    };
    q.addBrotherEnding = @(__original) function(_brothers,_excludedBackgrounds,_isPositive) {
        local D=::DynamicCharacterDossier,R=D.RetirementRuntime,context=R.Context,before=[];
        if(context!=null && typeof _brothers=="array")foreach(bro in _brothers)before.push(bro);
        local result=__original(_brothers,_excludedBackgrounds,_isPositive);
        if(context==null || R.Context!=context || D.Loading || context.Epoch!=D.CampaignEpoch
            || typeof result!="string" || result.len()==0)return result;
        try {
            local bro=R.selected(before,_brothers);
            if(bro==null || context.Seen.find(bro)!=null)return result;
            context.Seen.push(bro);
            local text=R.epilogue(bro);
            if(D.Loading || context.Epoch!=D.CampaignEpoch || R.Context!=context)return result;
            return text.len()>0 ? result+"\n\n"+text : result;
        } catch(error) {
            ::logWarning("[DCD] RETIREMENT_MEMORY_UNAVAILABLE "+error);
            return result;
        }
    };
});
