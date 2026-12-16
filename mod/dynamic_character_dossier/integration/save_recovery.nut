// Registered after MSU's VeryLate wrappers in that same bucket. Restoring only
// an inner onSerialize marker would restore MSU's already-set true value.
local D=::DynamicCharacterDossier;
D.SaveRecovery <- {
    snapshot = function() {
        local S=::MSU.System.Serialization;
        return {Saving=::MSU.Serialization.IsSaving,Loading=::MSU.Serialization.IsLoading,
            Before=S.IsDuringOnBeforeSerialize,SaveMeta=S.SerializationMetaData,LoadMeta=S.DeserializationMetaData,
            DCDLoading=::DynamicCharacterDossier.Loading};
    },
    recover = function(prior) {
        local D=::DynamicCharacterDossier,S=::MSU.System.Serialization;
        D.Persistence.clearPendingFlags();
        ::MSU.Serialization.IsSaving=prior.Saving;
        ::MSU.Serialization.IsLoading=prior.Loading;
        S.IsDuringOnBeforeSerialize=prior.Before;
        // Never invoke a method on metadata left behind by failed native I/O.
        // Before the operation MSU keeps an emulator (or a nested-operation
        // caller's live metadata); restore those exact prior references only.
        S.SerializationMetaData=prior.SaveMeta;
        S.DeserializationMetaData=prior.LoadMeta;
        D.Loading=prior.DCDLoading;
    }
};
D.MH.hook("scripts/states/world_state",function(q) {
    q.saveCampaign = @(__original) function(file,label=null) {
        local D=::DynamicCharacterDossier,recovery=D.SaveRecovery;
        if(D.Loading || ::MSU.Serialization.IsSaving || ::MSU.Serialization.IsLoading)
            throw "DCD cannot save during campaign serialization";
        D.Persistence.preflightCampaign();
        local prior=recovery.snapshot();
        try {return __original(file,label);} catch(e) {recovery.recover(prior);throw e;}
    };
    q.loadCampaign = @(__original) function(file) {
        local D=::DynamicCharacterDossier,recovery=D.SaveRecovery,prior=recovery.snapshot();
        try {return __original(file);} catch(e) {
            recovery.recover(prior);
            // A partially loaded campaign must not accept any old browser DTO.
            if("CampaignEpoch" in D) D.CampaignEpoch++;
            if("MemorialEpoch" in D) D.MemorialEpoch++;
            throw e;
        }
    };
});
