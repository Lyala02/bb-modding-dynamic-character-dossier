// Opt-in synthetic story data; the tested API path is the production record API.
local D=::DynamicCharacterDossier;
D.TestStory <- {
    Prepare=false,Battle=false,Memorial=false,Stress=false,
    prepare=function() {
        local D=::DynamicCharacterDossier;
        local replay=::World.Flags.get("DCD.Test.StoryPrepared");
        if(!replay)D.TestDeeds.prepare();
        local bros=D.TestDeeds.brothers();
        if(bros.len()!=3) {
            D.TestStatus("Refused: Story preparation needs three living Deeds brothers. Check the roster capacity or reload the before-death save.");
            ::logWarning("[DCD] STORY_FIXTURE requires the three living disposable Deeds brothers");return false;
        }
        local bro=bros[0],original=D.Characters.get(bro),d=D.Store.copy(original),day=D.Characters.day();
        // The public API must see its actor's candidate, but a failed test action
        // must not leave the known-good dossier partially cleared or rewritten.
        bro.m.DCDData=d;
        try {
            if(replay) {
                local before=d.History.len(),count=D.Store.count(d,"narrative_event");
                local repeated=::Dossier.record(bro,"narrative_event",{event="dcd_story_oath",choice="changed",text="A repeated author request must not overwrite this memory."},
                    {importance="anchor",source="dcd.story.fixture",dedupeKey="red_oath"});
                if(repeated || d.History.len()!=before || D.Store.count(d,"narrative_event")!=count || D.Store.has(d,"dcd_story_oath","changed")) throw "Saved story author identity was lost";
                D.TestStatus("Completed: Story replay preserves the original anchors and deduplication.");
                ::logInfo("[DCD] STORY_REPLAY uid="+d.UID+" history="+before+" dedupe=true original_fact=true");return true;
            }
            d.Fixture <- "Story Anchors — disposable synthetic chronicle";
            d.History=[];d.Counts={};d.Narrative={};d.AuthoredKeys <- {};
            D.Store.record(d,"recruited",{},1);
            D.Store.record(d,"first_kill",{enemy="Brigand Thug"},1);
            D.Store.record(d,"permanent_injury",{injury="injury.missing_eye",name="Missing Eye"},1,{importance="anchor"});
            D.Store.record(d,"legendary_deed",{milestone="leviathans_bane",location="Stone Pillars"},1);
            d.Milestones.leviathans_bane=1;d.MilestoneDetails.leviathans_bane.day=1;
            foreach(memory in [
                {key="red_oath",event="dcd_story_oath",title="The Red Oath",text="Kept the Red Oath when the road grew hard."},
                {key="quiet_watch",event="dcd_story_watch",title="A Quiet Watch",text="Kept watch beside an injured brother until dawn."}
            ]) {
                local data={event=memory.event,choice="kept",title=memory.title,text=memory.text},options={importance="anchor",source="dcd.story.fixture",dedupeKey=memory.key};
                if(!::Dossier.record(bro,"narrative_event",data,options) || ::Dossier.record(bro,"narrative_event",data,options)) throw "Story fixture author dedupe failed";
            }
            for(local i=1;i<=D.Store.HistoryLimit+20;i++) {
                local category=i%4==0 ? "battles" : i%4==1 ? "injuries" : i%4==2 ? "milestones" : "events";
                D.Store.record(d,"test_note",{text="Story retention check "+i+".",category=category},day,{importance=i%12==0 ? "notable" : "ordinary"});
            }
            if(d.History.len()!=D.Store.HistoryLimit || d.History[0].Type!="recruited" || d.AuthoredKeys.len()!=2) throw "Story fixture retention failed";
            ::World.Flags.set("DCD.Test.StoryPrepared",true);
            D.TestStatus("Ready: Story anchors prepared. Inspect Rudolf and save before the composed battle or memorial.");
            ::logInfo("[DCD] STORY_FIXTURE uid="+d.UID+" history="+d.History.len()+" anchors=6 authored_keys=2 dedupe=true signature=kraken disposable=true");
            return true;
        } catch(e) {
            bro.m.DCDData=original;
            ::logWarning("[DCD] STORY_FIXTURE failed=true preserved_history="+original.History.len()+" reason="+e);
            D.TestStatus("Failed: Story preparation preserved the original chronicle; capture the log and reload the before-test save.");
            throw e;
        }
    }
};
D.MH.hook("scripts/states/world_state",function(q) {
    q.onUpdate = @(__original) function() {
        local result=__original(),D=::DynamicCharacterDossier,t=D.TestStory;
        if((!t.Prepare && !t.Battle && !t.Memorial && !t.Stress) || D.Loading || ::MSU.Serialization.IsLoading
            || ::World.Events.m.ActiveEvent!=null || ("State" in ::Tactical && ::Tactical.State!=null) || !D.TestWorldReady(::World.State)) return result;
        if(t.Prepare) {t.Prepare=false;t.prepare();}
        if(t.Stress) {t.Stress=false;D.TestMemorial.prepareArchive(D.Store.HistoryLimit,"DCD.Test.StoryArchivePrepared");}
        if(t.Memorial) {
            t.Memorial=false;t.Battle=false;
            if(!::World.Flags.get("DCD.Test.StoryPrepared"))D.TestStatus("Refused: prepare Story Anchor checks before its memorial battle.");
            else D.TestDeeds.memorial();
        }
        else if(t.Battle) {t.Battle=false;D.TestDeeds.startBattle(false,true);}
        return result;
    };
});
