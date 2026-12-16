// Test-session-only shortcut to one real native event and its real player UI.
// It never writes a successful memory directly or runs in normal packages.
local D=::DynamicCharacterDossier;
D.TestNativeStory <- {
    Lesson=false,
    run=function() {
        local D=::DynamicCharacterDossier;
        if(!("TestMode" in D) || !D.TestMode || !("NativeBatch" in D) || !D.NativeBatch.Acknowledged
            || !D.Personalization.ready() || ::World.Assets.isIronman())throw "Acknowledge a disposable non-Ironman native Test session first";
        if(!::World.Flags.get("DCD.Test.StoryPrepared") || ::World.Flags.get("DCD.Test.NativeStoryAttempted"))
            throw "Run the native batch first, and use a clean Before save for another lesson attempt";
        if(!D.TestWorldReady(::World.State) || !::World.Events.canFireEvent())throw "Return to a settled map with all menus closed";
        local bros=D.TestDeeds.brothers();
        if(bros.len()!=3 || !D.Characters.active(bros[1]) || !D.Characters.active(bros[2])
            || !D.Characters.alive(bros[1]) || !D.Characters.alive(bros[2]))throw "Three living isolated Deeds brothers are required";
        local event=::World.Events.getEvent("event.swordmaster_teaches");
        if(event==null || event.m.ID!="event.swordmaster_teaches" || event.getScreen("A")==null)throw "The audited native swordmaster lesson is unavailable";
        local teacher=bros[1],learner=bros[2],teacherUID=D.Characters.uid(teacher),learnerUID=D.Characters.uid(learner);
        if(teacherUID==learnerUID || learner.getFlags().has("taughtBySwordmaster")
            || D.FormerArchive.contains(D.FormerBrothers.current(),teacherUID) || D.FormerArchive.contains(D.FormerBrothers.current(),learnerUID)
            || D.MemorialArchive.contains(D.Memorials.current(),teacherUID) || D.MemorialArchive.contains(D.Memorials.current(),learnerUID))throw "The fixture lesson has already been completed";
        // Native fire(false) runs the installed script with these isolated
        // participants, then opens the real event screen. Eligibility is bypassed
        // only for this labelled test; natural scheduling/balance stays unproven.
        ::World.Flags.set("DCD.Test.NativeStoryAttempted",true);
        event.m.Teacher=teacher;event.m.Student=learner;
        local before=learner.getBaseProperties().MeleeDefense;
        local shown=::World.Events.fire("event.swordmaster_teaches",false);
        if(!shown)throw "The native event screen refused the lesson; do not replay, reload Before";
        if(!D.Characters.active(teacher) || !D.Characters.active(learner) || D.Characters.uid(teacher)!=teacherUID
            || D.Characters.uid(learner)!=learnerUID)throw "Native lesson participant ownership changed";
        local data=D.Characters.get(learner);
        if(learner.getBaseProperties().MeleeDefense<=before || !learner.getFlags().has("taughtBySwordmaster")
            || !("VanillaMemories" in data) || !("swordmaster_teaches:student" in data.VanillaMemories.Outcomes))throw "Native benefit or observed story is absent; capture the log";
        D.NativeBatch.receipt("native-story","INFO","Actual installed swordmaster lesson opened for isolated fixture participants. Inspect Dietrich's new native story, then save/reload; human acceptance pending.");
        D.TestStatus("Native story opened: finish its choice, then inspect Dietrich's Chronicle. Save/reload to verify the memory.");
        return true;
    }
};
if("TestMode" in D && D.TestMode && "NativeBatch" in D) {
    // test_controls owns this page; MSU addPage would replace all its controls.
    local page=D.Mod.ModSettings.getPage("Testing"),button=page.addButtonSetting("NativeStoryLesson",null,"Run native story lesson",
        "After the disposable native batch: close settings and return to the map. Uses the actual installed swordmaster event and isolated Bruno/Dietrich fixture brothers. Choose its native option, inspect Dietrich, then save/reload. Does not prove natural eligibility or scheduling.");
    button.setPersistence(false);button.addBeforeChangeCallback(function(){::DynamicCharacterDossier.TestRequest("TestNativeStory","Lesson","Run native story lesson");});
    D.MH.hook("scripts/states/world_state",function(q) {
        q.onUpdate = @(__original) function() {
            local result=__original(),D=::DynamicCharacterDossier,t=D.TestNativeStory;
            if(!t.Lesson || D.Loading || ::MSU.Serialization.IsLoading || ::World.Events.m.ActiveEvent!=null
                || !D.TestWorldReady(::World.State))return result;
            t.Lesson=false;
            try {t.run();}catch(error){D.TestStatus("Refused native lesson: "+error);::logWarning("[DCD] NATIVE_STORY_TEST "+error);}
            return result;
        };
    });
}
