/* Chronicle wording and day groups. Loaded before dossier.js. */
window.DCDChronicle = function (api) {
    function describe(entry) {
        if (typeof entry.Text === "string") return entry.Text;
        var d = entry.Data;
        switch (entry.Type) {
        case "recruited": return "Joined the company.";
        case "tracking_started": return "His story continues with the company.";
        case "first_battle": return "Fought his first recorded battle with the company.";
        case "first_retreat": return "First recorded retreat from battle.";
        case "first_kill": return "First kill: " + d.enemy + ".";
        case "first_observed_kill": return "First kill recorded in this chronicle: " + d.enemy + ".";
        case "notable_kill": return "Vanquished " + d.enemy + ", his strongest opponent to date.";
        case "permanent_injury": return "Suffered " + d.name + ".";
        case "existing_permanent_injury": return "An older wound: " + d.name + ".";
        case "unrecorded_permanent_injury": return "An old wound: " + d.name + ". Injury date unknown.";
        case "milestone": return "Survived ten recorded battles with the company.";
        case "narrative_event": return d.text || (d.event + ": " + d.choice + ".");
        default: return d.text || entry.Type.replace(/_/g, " ");
        }
    }

    function sortChronicleEntries(entries) {
        entries.sort(function (a, b) {
            var dayA = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(a.entry.Type) ? -1 : a.entry.Day;
            var dayB = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(b.entry.Type) ? -1 : b.entry.Day;
            return dayB - dayA || b.index - a.index;
        });
    }

    function groupChronicleDay(content, state, entry) {
        var viewDay = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(entry.Type) ? null : entry.Day;
        if (!state.group || viewDay !== state.day) {
            state.day = viewDay;
            state.group = $("<div class='dcd-day-group' />").appendTo(content);
            $("<div class='dcd-day font-color-title' />").text(state.day === null ? "Date unknown" : "Day " + state.day).appendTo(state.group);
        }
        return state.group;
    }

    function renderChronicleEntry(owner, group, d, brother, item) {
        var entry = item.entry;
        if (item.note) api.renderCaptainNote(owner, group, d, item.note, true);
        else if (item.detailId) {
            var context = $("<div class='dcd-entry dcd-context-entry' />").attr("data-record-context", item.detailId).text(item.text).appendTo(group);
            api.bindRecordDetail(owner, context, d, brother, item.detailId);
        } else {
            var memory = $("<div class='dcd-entry' />").attr("data-history-index", item.index).appendTo(group);
            var visible = entry.BriefText || entry.Data && entry.Data.title || describe(entry);
            memory.text(visible);
            // A parchment copy of the same sentence adds no information.
            // Keep full accounts and other participants available on hover.
            var related = entry.RelatedParticipants || [];
            var memoryTitle = entry.Data && entry.Data.title;
            if (entry.Text && entry.Text !== visible || typeof memoryTitle === "string" && memoryTitle.length && memoryTitle !== "Memory" && memoryTitle !== visible ||
                related.some(function (person) { return person.UID !== d.UID; })) {
                var memoryTip = api.tooltipIdentity(d, brother, 'Memory'); memoryTip.historyIndex = item.index;
                api.bindDossierTooltip(owner, memory, memoryTip);
            }
            if (owner.mDCDCareerTarget && owner.mDCDCareerTarget.Index === item.index)
                memory.addClass("is-career-target").attr("tabindex", "-1");
        }
    }

    function renderChronicleRows(owner, content, d, brother, filter) {
        var shown = 0;
        var notesByID = {};
        (d.PersonalDetails && d.PersonalDetails.Notes || []).forEach(function (note) { notesByID[note.ID] = note; });
        var entries = (d.History || []).map(function (entry, index) {
            return {entry: entry, index: index, note: entry.DCDOwnedNote === true && entry.Type === "captain_note" && entry.Data ? notesByID[entry.Data.noteID] : null};
        });
        // Provider training and recruitment context belong with memories.
        // These are detached view rows, never new saved history/proof.
        var details = d.PersonalDetails || {};
        (details.ExtensionRows || []).forEach(function (entry, index) {
            entries.push({entry: {Day: entry.Day, Type: "dcd_training", Category: "events"},
                index: (d.History || []).length + index, note: null,
                detailId: "extension:" + entry.ID, text: entry.Kind === "training" ? "Kept the lessons of his training." : entry.Title});
        });
        if (details.Recruitment && !(d.History || []).some(function (entry) {return entry.Type === "recruited";})) {
            entries.push({entry: {Day: d.Recruitment && d.Recruitment.Day || null, Type: "dcd_recruitment", Category: "events"},
                index: -1, note: null, detailId: "recruitment", text: details.Recruitment});
        }
        sortChronicleEntries(entries);
        var groups = {group: null};
        entries.forEach(function (item) {
            var entry = item.entry;
            if (entry.Type === "tracking_started") return;
            if (item.note && filter !== "all") return;
            var category = entry.Category || (entry.Type === "milestone" ? "milestones" : /injury/.test(entry.Type) ? "injuries" : /kill|battle|victory|retreat/.test(entry.Type) ? "battles" : "events");
            if (filter !== "all" && category !== filter && (!entry.Categories || entry.Categories.indexOf(filter) === -1)) return;
            shown++;
            var group = groupChronicleDay(content, groups, entry);
            renderChronicleEntry(owner, group, d, brother, item);
        });
        if (!shown) $("<div class='dcd-empty' />").text("No memories yet.").appendTo(content);
    }

    return {renderRows: renderChronicleRows};
};
