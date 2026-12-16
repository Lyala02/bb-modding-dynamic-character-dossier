// Test-only presentation repair. Never records observations or changes lifetime facts.
::DynamicCharacterDossier.FixturePreview <- {
    synthetic = function(entry) {
        if (typeof entry != "table" || !("Type" in entry)) return false;
        if (entry.Type == "fixture_memory") return true; // Reserved opt-in preview type.
        if (!("Data" in entry) || typeof entry.Data != "table") return false;
        local data=entry.Data;
        if (entry.Type == "test_note" && "text" in data && typeof data.text == "string") {
            for (local n=1;n<=40;n++)
                if (data.text == "Chronicle scroll check " + n + " of 40.") return true;
        }
        return entry.Type == "narrative_event" && "event" in data && "choice" in data && "text" in data
            && data.event == "dcd_mvp_fixture" && data.choice == "prepared"
            && data.text == "Prepared a dossier validation chronicle.";
    },
    replace = function(d, day) {
        if (typeof day != "integer" || day < 1) throw "Fixture preview requires a positive company day";
        local D=::DynamicCharacterDossier, history=[], removed=0;
        foreach (entry in d.History) {
            if (this.synthetic(entry)) removed++;
            else history.push(entry);
        }
        // Never sacrifice real history to fit synthetic examples. The caller can
        // report a skipped refresh; no saved data has changed at this point.
        if (history.len() > D.Store.HistoryLimit - D.FixtureMemories.len()) return -1;
        foreach (index, data in D.FixtureMemories) {
            D.Store.validateFields(data);
            local sampleDay=day-3+index/10;
            if (sampleDay < 1) sampleDay=1;
            if (sampleDay > day) sampleDay=day;
            history.push({Type="fixture_memory",Day=sampleDay,Data=D.Store.copy(data),Importance=D.Store.Importance.ordinary});
        }
        d.History=history;
        return removed;
    }
};
