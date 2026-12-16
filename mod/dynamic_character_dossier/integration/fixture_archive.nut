// Plain synthetic data for optional archive measurements; never real history.
::DynamicCharacterDossier.FixtureArchive <- {
    OriginalMedals=["veteran","old_guard","blooded","first_blood","killer","seasoned_killer","champions_bane",
        "scarred_once","iron_remains","survivor","twice_born","orcslayer","grave_walker","beast_hunter","mark_of_flight"],
    snapshot=function(uid,profile="representative",catalogue=2,rows=null) {
        local D=::DynamicCharacterDossier,d=D.Store.newData(uid,3,1,100+uid,200+uid,false);
        // Original 0.3/0.4 fixture remains reproducible; current stress can opt in
        // to the central capacity without invalidating already accepted saves.
        if(rows==null) rows=128;
        if(typeof rows!="integer" || rows<1 || rows>D.Store.HistoryLimit) throw "Invalid archive fixture row count";
        if(rows!=128) d.FixtureRows <- rows;
        local text="He stood beside the company when the fighting turned against them, and remembered the oath sworn before the march.";
        if(profile=="maximum") {while(text.len()<256)text+=" Another remembered moment.";text=text.slice(0,256);}
        d.MemorialUID <- uid;d.OriginalDossierUID <- uid;d.Name <- "Archive check "+uid;d.NameOnly <- d.Name;d.Title <- "the Remembered";
        d.Fixture <- "DCD archive stress";d.FixtureProfile <- profile;
        // Unmarked 0.3 fixtures contained the original fifteen medals only.
        // Keep their expected data reproducible after a catalogue expansion.
        if(catalogue==2) d.FixtureCatalogue <- 2;
        d.Background <- "Hedge Knight";d.Level <- 11;d.DaysWithCompany <- 200+uid;
        d.Death <- {Day=300+uid,Cause="Beheaded by an Orc Warlord",Kind="battle",Enemy="Orc Warlord",EnemyType=40};
        d.FinalInjuries <- [{ID="injury.missing_eye",Name="Missing Eye",Permanent=true},{ID="injury.broken_ribs",Name="Broken Ribs",Permanent=false}];
        d.CurrentPermanentInjuries <- ["Missing Eye"];d.PermanentInjuryIDs["injury.missing_eye"] <- true;
        d.Counters.victories=90+uid;d.Counters.retreats=10;d.Counters.injuries=30;d.Counters.permanent_injuries=1;
        d.FirstKill={enemy="Brigand Thug",day=2,imported=false};d.NotableKill={enemy="Orc Warlord",xp=750,day=250+uid,imported=false};
        for(local j=0;j<rows-1;j++) {
            local fields={event="archive_test_"+uid+"_"+j,choice="swear",text=text,title="The Red Oath "+j,category="events"};
            if(profile=="maximum") {fields.enemy <- "Sir Albrecht: é [] <>";fields.weapon <- "The Red Hand";fields.value <- j+0.5;}
            D.Store.record(d,"narrative_event",fields,j+uid);
        }
        D.Store.record(d,"death",{cause=d.Death.Cause,enemy=d.Death.Enemy,kind="battle",category="battles"},d.Death.Day);
        foreach(def in D.Milestones.Catalogue) {
            if(catalogue==1 && this.OriginalMedals.find(def.id)==null) continue;
            D.Milestones.award(d,def.id,null,"fixture",{enemy="Sir Albrecht "+uid},false);
        }
        return d;
    },
    equal=function(a,b) {
        if(typeof a!=typeof b) return false;
        if(typeof a=="table") {if(a.len()!=b.len())return false;foreach(k,v in a)if(!(k in b) || !this.equal(v,b[k]))return false;}
        else if(typeof a=="array") {if(a.len()!=b.len())return false;foreach(i,v in a)if(!this.equal(v,b[i]))return false;}
        else if(a!=b) return false;
        return true;
    }
};
