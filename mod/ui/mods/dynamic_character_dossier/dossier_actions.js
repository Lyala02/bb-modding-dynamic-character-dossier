/* Notes, titles and milestone actions. Loaded before dossier.js. */
window.DCDActions = function (api) {
    function noteText(text, limit) {
        if (typeof text !== "string") return {Error: "Write a brief note before saving."};
        if (/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(text))
            return {Error: "Use a single paragraph without line breaks."};
        text = text.replace(/^\s+|\s+$/g, "");
        if (!text.length) return {Error: "Write a brief note before saving."};
        var bytes = 0;
        for (var i = 0; i < text.length; ++i) {
            var c = text.charCodeAt(i);
            if (c >= 0xd800 && c <= 0xdbff) {
                var next = text.charCodeAt(++i);
                if (!(next >= 0xdc00 && next <= 0xdfff)) return {Error: "Please enter that text again."};
                bytes += 4;
            } else if (c >= 0xdc00 && c <= 0xdfff) return {Error: "Please enter that text again."};
            else bytes += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
        }
        return bytes > limit ? {Error: "Please shorten this note."} : {Text: text, Bytes: bytes};
    }

    function closeNoteDialog(owner) {
        owner.mDCDPersonalGeneration = (owner.mDCDPersonalGeneration || 0) + 1;
        var modal = owner.mDCDNoteDialog;
        if (!modal) return;
        owner.mDCDNoteDialog = null;
        modal.element.destroyPopupDialog();
        var ds = owner.mDataSource;
        if (ds.mSQHandle === modal.handle && typeof ds.notifyBackendPopupDialogIsVisible === "function")
            ds.notifyBackendPopupDialogIsVisible(false);
        if (modal.focus && jQuery.contains(document.documentElement, modal.focus) && $(modal.focus).is(":visible"))
            $(modal.focus).focus();
    }

    function noteDialogCurrent(owner, modal) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        return owner.mDCDNoteDialog === modal && owner.mDCDPersonalGeneration === modal.generation &&
            owner.mDCDActive && owner.mDCDPanel && owner.mDCDPanel.is(":visible") &&
            jQuery.contains(document.documentElement, modal.element[0]) && ds.mSQHandle === modal.handle &&
            d && !api.frozen(d) && brother.id === modal.entityId && d.UID === modal.uid &&
            d.PersonalDetails && d.PersonalDetails.Epoch === modal.epoch;
    }

    function validateNoteDialog(owner, modal, explain) {
        if (!noteDialogCurrent(owner, modal)) return false;
        var checked = modal.action === "delete" ? {} : noteText(modal.input.getInputText(), modal.limit);
        api.enableDossierButton(modal.element.findPopupDialogOkButton(), !modal.pending && !modal.composing && !checked.Error);
        if (explain) modal.message.text(checked.Error || "");
        return !checked.Error;
    }

    function submitPersonalAction(owner, modal) {
        if (!noteDialogCurrent(owner, modal) || modal.pending || modal.composing || !validateNoteDialog(owner, modal, true)) return;
        var ds = owner.mDataSource, request = {action: modal.action, entityId: modal.entityId,
            dossierUID: modal.uid, epoch: modal.epoch, revision: modal.revision};
        if (modal.noteId !== null) request.noteId = modal.noteId;
        if (modal.input) request.text = noteText(modal.input.getInputText(), modal.limit).Text;
        modal.pending = true;
        api.enableDossierButton(modal.element.findPopupDialogOkButton(), false);
        api.enableDossierButton(modal.element.findPopupDialogCancelButton(), false);
        if (modal.input) modal.input.attr("disabled", "disabled");
        modal.element.findPopupDialog().attr("tabindex", "-1").focus();
        modal.message.text("Saving…");
        SQ.call(modal.handle, "onDCDPersonalAction", request, function (result) {
            if (!noteDialogCurrent(owner, modal)) return;
            var brother = ds.getSelectedBrother(), current = brother.dossier.PersonalDetails;
            var response = result && result.Dossier, details = response && response.PersonalDetails;
            if (response && (response.UID !== modal.uid || api.frozen(response) || !details || details.Epoch !== modal.epoch ||
                details.NotesRevision < current.NotesRevision)) { closeNoteDialog(owner); return; }
            // A newer native actor refresh must not be overwritten by an older reply.
            if (current.NotesRevision > modal.revision && (!details || details.NotesRevision < current.NotesRevision)) {
                closeNoteDialog(owner); return;
            }
            if (result && result.Success === false && result.RefreshRequired === true && response && details.NotesRevision >= modal.revision) {
                closeNoteDialog(owner);
                brother.dossier = response;
                var state = api.personalState(owner, response);
                owner.mDCDPage = "chronicle";
                if (owner.mDCDSharedState) owner.mDCDSharedState.page = "chronicle";
                owner.mDCDFilters[response.UID] = "notes";
                state.mode = "chronicle"; state.section = "notes";
                state.notice = "Notes changed. Review the latest notes before editing again.";
                api.render(owner);
                owner.mDCDList.trigger("scroll", {top: 0});
                owner.mDCDPanel.find('[data-filter="notes"]').focus();
                return;
            }
            if (result && result.Success && response && (details.NotesRevision > modal.revision ||
                modal.action === "edit" && details.NotesRevision === modal.revision && current.NotesRevision === modal.revision)) {
                closeNoteDialog(owner);
                // updateBrother replaces every native actor field. Only our additive
                // projection changes; inventory, level-up and selection stay native.
                brother.dossier = response;
                api.render(owner);
                owner.mDCDPanel.find('[data-filter="notes"]').focus();
                return;
            }
            modal.pending = false;
            if (modal.input) modal.input.removeAttr("disabled");
            api.enableDossierButton(modal.element.findPopupDialogCancelButton(), true);
            validateNoteDialog(owner, modal, false);
            modal.message.text(result && typeof result.Message === "string" ? result.Message : "The note could not be saved. Please try again.");
            if (modal.input) modal.input.focus();
        });
    }

    function openNoteDialog(owner, action, note) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier, details = d && d.PersonalDetails;
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !details || api.frozen(d) ||
            ds.mSQHandle === null || ds.mSQHandle === undefined || ds.mIsPopupOpen || owner.mDCDNoteDialog ||
            owner.mDCDEpithetOperation || owner.mDCDDistinctionOperation ||
            typeof ds.notifyBackendPopupDialogIsVisible !== "function" || $(".popup-dialog").length) return;
        if (["add", "edit", "delete"].indexOf(action) === -1 || (action !== "add" && !note) ||
            (action === "add" && details.Notes.length >= details.NoteLimit)) return;
        var host = owner.mDCDPanel.closest(".character-screen");
        if (!host.length) host = owner.mDCDPanel.closest(".character-screen-container");
        if (!host.length) return;
        api.personalState(owner, d).notice = null;
        owner.mDCDPanel.find(".dcd-personal-notice").remove();
        closeNoteDialog(owner);
        api.hideDossierTooltips(owner, false);
        ds.notifyBackendPopupDialogIsVisible(true);
        var popup = host.createPopupDialog(action === "delete" ? "Delete Captain's Note" : action === "edit" ? "Edit Captain's Note" : "Captain's Note", null, null, "dcd-note-popup" + (action === "delete" ? " is-delete" : ""));
        var modal = owner.mDCDNoteDialog = {element: popup, handle: ds.mSQHandle, entityId: brother.id, uid: d.UID,
            epoch: details.Epoch, revision: details.NotesRevision, generation: owner.mDCDPersonalGeneration,
            action: action, noteId: note ? note.ID : null, limit: details.NoteTextLimit, input: null,
            pending: false, composing: false, compositionKey: null, focus: document.activeElement};
        popup.findPopupDialog().attr("role", "dialog").attr("aria-modal", "true").attr("aria-label", popup.findPopupDialogTitle().text());
        var content = $("<div class='dcd-note-content text-font-normal' />");
        $("<div class='dcd-note-brother font-color-title' />").text(d.Name + (d.Title ? " " + d.Title : "")).appendTo(content);
        $("<div class='dcd-note-instruction' />").text(action === "delete" ? "Remove this note from his chronicle?" : "One brief paragraph about this brother.").appendTo(content);
        modal.message = $("<div class='dcd-note-message' role='status' aria-live='polite' />");
        if (action === "delete") $("<div class='dcd-note-preview' />").text(note.Text).appendTo(content);
        else {
            var inputSlot = $("<div class='dcd-note-input-slot' />").appendTo(content);
            modal.input = inputSlot.createInput("", 0, details.NoteTextLimit, 1,
                function () { validateNoteDialog(owner, modal, true); }, "dcd-note-input",
                function () { submitPersonalAction(owner, modal); });
            modal.input.attr("aria-label", "Captain's note").off("keydown.input").off("keyup.input");
            // The native name filter rejects punctuation and several editing keys.
            // Replace it only on this new paragraph field; retain native styling.
            modal.input.on("input.dcd-note change.dcd-note", function () { validateNoteDialog(owner, modal, true); });
            // Native keyup blurs before accepting Enter. Keep an IME composition
            // focused, and only blur after our own valid submission starts.
            modal.input.on("keydown.dcd-note", function (event) {
                var input = event.originalEvent || event, code = event.which || event.keyCode;
                modal.compositionKey = modal.composing || input.isComposing || code === 229 ? code : null;
            });
            modal.input.on("keyup.dcd-note", function (event) {
                var input = event.originalEvent || event, code = event.which || event.keyCode;
                // compositionend may precede the release of the IME's Enter or
                // Escape key. Neither release is a Save/Cancel confirmation.
                var composingKey = modal.composing || input.isComposing || code === 229 ||
                    modal.compositionKey === code || modal.compositionKey === 229;
                modal.compositionKey = null;
                if ((code === 13 || code === 27) && composingKey) {
                    event.preventDefault(); event.stopPropagation(); validateNoteDialog(owner, modal, false); return;
                }
                if (code === 13) { event.preventDefault(); event.stopPropagation(); submitPersonalAction(owner, modal); }
                else validateNoteDialog(owner, modal, true);
            });
            modal.input.on("compositionstart.dcd-note", function () { modal.composing = true; validateNoteDialog(owner, modal, false); });
            modal.input.on("compositionend.dcd-note", function () { modal.composing = false; validateNoteDialog(owner, modal, true); });
            modal.input.on("paste.dcd-note", function (event) {
                var clipboard = (event.originalEvent || event).clipboardData;
                if (clipboard && noteText(clipboard.getData("text/plain"), details.NoteTextLimit).Error) {
                    event.preventDefault();
                    modal.message.text(noteText(clipboard.getData("text/plain"), details.NoteTextLimit).Error);
                }
            });
        }
        modal.message.appendTo(content);
        popup.addPopupDialogButton(action === "delete" ? "Delete" : "Save", "l-ok-button", function () { submitPersonalAction(owner, modal); }, action !== "delete");
        popup.addPopupDialogCancelButton(function () { if (!modal.pending && !modal.composing) closeNoteDialog(owner); });
        api.keyboardButton(popup.findPopupDialogOkButton());
        api.keyboardButton(popup.findPopupDialogCancelButton());
        popup.on("keydown.dcd-note", function (event) {
            if (event.which !== 9) return;
            var controls = [];
            if (modal.input && !modal.pending) controls.push(modal.input);
            [popup.findPopupDialogOkButton(), popup.findPopupDialogCancelButton()].forEach(function (button) {
                if (button.isEnabled()) controls.push(button);
            });
            event.preventDefault();
            if (!controls.length) return;
            var index = -1;
            controls.forEach(function (control, i) { if (control[0] === document.activeElement) index = i; });
            controls[index < 0 ? event.shiftKey ? controls.length - 1 : 0 : (index + (event.shiftKey ? controls.length - 1 : 1)) % controls.length].focus();
        });
        popup.addPopupDialogContent(content);
        if (modal.input) { modal.input.setInputText(note ? note.Text : ""); modal.input.focus(); }
        else popup.findPopupDialogCancelButton().focus();
    }

    function personalHeading(parent, text) {
        return $("<div class='dcd-personal-heading title-font-normal font-color-title' />").text(text).appendTo(parent);
    }

    function statText(element, value) {
        // Match the native tooltip whitelist. Construct DOM nodes, never HTML
        // from prose: names, notes and third-party data remain literal text.
        var icons = {"Melee Skill": "melee_skill", "Ranged Skill": "ranged_skill", "Melee Defence": "melee_defense",
            "Ranged Defence": "ranged_defense", "Maximum Fatigue": "fatigue", "Initiative": "initiative", "Resolve": "bravery",
            "Hitpoint and armour damage": ["regular_damage", "armor_damage"],
            "Hitpoint damage": "regular_damage", "armour damage": "armor_damage", "Hitpoints": "health", "Fatigue": "fatigue",
            "permanent combat perk points": "perks", "permanent combat perk point": "perks", "ordinary perk points": "perks",
            "ordinary perk point": "perks", "perk points": "perks", "perk point": "perks"};
        var pattern = /(^|[^A-Za-z_0-9])([+\-]?[0-9]+(?:\.[0-9]+)?%? (?:additional |less |current )?)(permanent combat perk points|permanent combat perk point|ordinary perk points|ordinary perk point|perk points|perk point|Melee Skill|Ranged Skill|Ranged Defence|Melee Defence|Maximum Fatigue|Initiative|Resolve|Hitpoint and armour damage|Hitpoint damage|armour damage|Hitpoints|Fatigue)(?=$|[^A-Za-z_])/g;
        var cursor = 0, match;
        element.empty().attr("aria-label", value);
        while ((match = pattern.exec(value)) !== null) {
            var label = match[3], start = match.index + match[0].length - label.length;
            $("<span />").text(value.slice(cursor, start)).appendTo(element);
            var images = typeof icons[label] === "string" ? [icons[label]] : icons[label];
            images.forEach(function (icon, index) {
                if (index) $("<span />").text(" and ").appendTo(element);
                $("<img class='dcd-stat-icon' />").attr("src", Path.GFX + "ui/icons/" + icon + ".png")
                    .attr("alt", images.length > 1 ? (index ? "armour damage" : "Hitpoint damage") : label)
                    .attr("title", images.length > 1 ? (index ? "armour damage" : "Hitpoint damage") : label).appendTo(element);
            });
            cursor = pattern.lastIndex;
        }
        $("<span />").text(value.slice(cursor)).appendTo(element);
        return element;
    }

    function epithetFor(d, id) {
        var result = null, offered = d.PersonalDetails && d.PersonalDetails.Epithets;
        (offered && offered.Choices || []).forEach(function (choice) { if (choice.MilestoneID === id) result = choice; });
        return result;
    }

    function actionTargetCurrent(owner, operation, selected) {
        var current = selected && selected.dossier;
        return owner.mDataSource === operation.dataSource && operation.dataSource.mSQHandle === operation.handle &&
            selected === operation.brother && owner.mDCDActive && owner.mDCDPanel && owner.mDCDPanel.is(":visible") &&
            current && !api.frozen(current) && current.UID === operation.uid && current.PersonalDetails &&
            current.PersonalDetails.Epoch === operation.epoch;
    }

    function refreshNativeBrother(ds, selected, result, response) {
        var nativeData = result.Brother, names = response.PersonalDetails && response.PersonalDetails.Epithets;
        if (!nativeData || nativeData.id !== selected.id || !nativeData.character || typeof ds.updateBrother !== "function") return false;
        if (names && (nativeData.character.name !== names.NameOnly || nativeData.character.title !== names.CurrentTitle)) return false;
        nativeData.dossier = response;
        ds.updateBrother(nativeData);
        return true;
    }

    function submitEpithet(owner, id) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        var personal = d && d.PersonalDetails, offered = personal && personal.Epithets, choice = d && epithetFor(d, id);
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !offered || !choice ||
            api.frozen(d) || !offered.CanAdopt || offered.CurrentTitle === choice.Title || owner.mDCDEpithetOperation ||
            owner.mDCDDistinctionOperation || ds.mIsPopupOpen || $(".popup-dialog").length ||
            ds.mSQHandle === null || ds.mSQHandle === undefined) return;
        var operation = owner.mDCDEpithetOperation = {handle: ds.mSQHandle, brother: brother, uid: d.UID,
            epoch: personal.Epoch, generation: owner.mDCDEpithetGeneration, dataSource: ds, title: choice.Title};
        disableMilestoneActions(owner);
        owner.mDCDPanel.find(".dcd-epithet-action").changeButtonText("Adopting…");
        SQ.call(operation.handle, "onDCDEpithetAction", {entityId: brother.id, dossierUID: operation.uid,
            epoch: operation.epoch, milestoneId: id, name: offered.NameOnly, title: offered.CurrentTitle}, function (result) {
            var selected = ds.getSelectedBrother(), current = selected && selected.dossier;
            if (owner.mDCDEpithetOperation !== operation || owner.mDCDEpithetGeneration !== operation.generation ||
                !actionTargetCurrent(owner, operation, selected)) return;
            owner.mDCDEpithetOperation = null;
            var restoreFocus = jQuery.contains(owner.mDCDPanel[0], document.activeElement) &&
                $(document.activeElement).closest(".dcd-epithet-action").length > 0;
            var response = result && result.Dossier, details = response && response.PersonalDetails, next = details && details.Epithets;
            var valid = response && response.UID === operation.uid && !api.frozen(response) && details && next &&
                details.Epoch === operation.epoch && details.NotesRevision >= current.PersonalDetails.NotesRevision &&
                (!current.Distinctions || response.Distinctions && response.Distinctions.Revision >= current.Distinctions.Revision);
            if (valid && (result.Success === true && next.CurrentTitle === operation.title ||
                result.Success === false && result.RefreshRequired === true)) {
                selected.dossier = response;
                var refreshed = refreshNativeBrother(ds, selected, result, response);
                api.personalState(owner, response).notice = result.Success ?
                    (refreshed ? null : "Reopen the character screen to refresh his name.") : result.Message;
            } else api.personalState(owner, current).notice = result && typeof result.Message === "string" ? result.Message : "The title could not be adopted. Reopen the dossier to try again.";
            api.render(owner); if (restoreFocus) focusDistinctionPage(owner);
        });
    }

    function renderEpithet(owner, parent, d, selected) {
        var offered = d.PersonalDetails && d.PersonalDetails.Epithets, choice = epithetFor(d, selected.ID);
        if (api.frozen(d) || !offered || !choice) return;
        var current = offered.CurrentTitle === choice.Title;
        var button = api.keyboardButton($("<div class='dcd-epithet-action-slot' />").appendTo(parent).createTextButton(current ? "Titled" :
            owner.mDCDEpithetOperation ? "Adopting…" : "Use title", function () {
            submitEpithet(owner, selected.ID);
        }, "dcd-note-button dcd-epithet-action", 2));
        button.attr('aria-label', choice.Title);
        var tooltip = api.tooltipIdentity(d, owner.mDataSource.getSelectedBrother(), 'Milestone');
        tooltip.milestoneId = selected.ID; api.bindDossierTooltip(owner, button, tooltip);
        api.enableDossierButton(button, offered.CanAdopt && !current && !owner.mDCDEpithetOperation && !owner.mDCDDistinctionOperation);
    }

    function distinctionFor(d, id) {
        var found = null;
        (d.Distinctions && d.Distinctions.Medals || []).forEach(function (medal) { if (medal.ID === id) found = medal; });
        return found;
    }

    function distinctionMessage(d) {
        var effects = d.Distinctions;
        if (!effects) return "Record unavailable.";
        if (api.frozen(d)) return "Past service.";
        if (!effects.EffectsEnabled) return effects.Locked && effects.PendingAfterBattle ? "Resumes after battle." : "Effects disabled.";
        if (effects.Locked) return "Locked during battle.";
        if (!effects.CanSelect) return "Select on world map.";
        return "";
    }

    function submitDistinction(owner, activeId) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        var effects = d && d.Distinctions, details = d && d.PersonalDetails;
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !effects || !details ||
            api.frozen(d) || !effects.EffectsEnabled || !effects.CanSelect || effects.Locked || owner.mDCDDistinctionOperation ||
            ds.mIsPopupOpen || owner.mDCDEpithetOperation || ds.mSQHandle === null || ds.mSQHandle === undefined || activeId === effects.ActiveID ||
            activeId !== null && (!distinctionFor(d, activeId) || distinctionFor(d, activeId).Selectable === false)) return;
        var operation = owner.mDCDDistinctionOperation = {handle: ds.mSQHandle, brother: brother, uid: d.UID,
            epoch: details.Epoch, revision: effects.Revision, generation: owner.mDCDDistinctionGeneration,
            activeId: activeId, dataSource: ds};
        disableMilestoneActions(owner);
        owner.mDCDPanel.find(".dcd-distinction-status").text("Saving distinction…").show();
        SQ.call(operation.handle, "onDCDDistinctionAction", {entityId: brother.id, dossierUID: operation.uid,
            epoch: operation.epoch, revision: operation.revision, activeId: activeId}, function (result) {
            var selected = ds.getSelectedBrother(), current = selected && selected.dossier;
            if (owner.mDCDDistinctionOperation !== operation || owner.mDCDDistinctionGeneration !== operation.generation ||
                !actionTargetCurrent(owner, operation, selected) || !current.Distinctions) return;
            owner.mDCDDistinctionOperation = null;
            var restoreFocus = jQuery.contains(owner.mDCDPanel[0], document.activeElement) &&
                $(document.activeElement).closest(".dcd-distinction-action").length > 0;
            var response = result && result.Dossier, next = response && response.Distinctions, personal = response && response.PersonalDetails;
            var valid = response && response.UID === operation.uid && !api.frozen(response) && next && personal &&
                personal.Epoch === operation.epoch && next.Revision >= operation.revision &&
                next.Revision >= current.Distinctions.Revision && personal.NotesRevision >= current.PersonalDetails.NotesRevision;
            if (valid && (result.Success === true && next.ActiveID === operation.activeId ||
                result.Success === false && result.RefreshRequired === true)) {
                selected.dossier = response;
                var refreshed = refreshNativeBrother(ds, selected, result, response);
                api.personalState(owner, response).notice = result.Success ? refreshed ? null : "Distinction saved. Reopen the character screen to refresh his attributes." : "Distinctions changed. Review the latest record before selecting again.";
                api.render(owner);
                if (restoreFocus) focusDistinctionPage(owner);
                return;
            }
            // A projection refreshed while the request was pending always wins.
            if (current.Distinctions.Revision > operation.revision || current.PersonalDetails.NotesRevision > details.NotesRevision) {
                api.render(owner);
                return;
            }
            api.personalState(owner, current).notice = result && typeof result.Message === "string" ? result.Message : "The distinction could not be changed. Please try again.";
            api.render(owner);
            if (restoreFocus) focusDistinctionPage(owner);
        });
    }

    function disableMilestoneActions(owner) {
        owner.mDCDPanel.find(".dcd-distinction-action, .dcd-epithet-action").each(function () { api.enableDossierButton($(this), false); });
    }

    function focusDistinctionPage(owner) {
        // The reply replaces the action button. Keep keyboard focus on a live
        // page control even when the newly active action is now disabled.
        var focus = owner.mDCDPanel.find('[data-page="milestones"]');
        if (!focus.length) focus = owner.mDCDPanel.find('[data-page="overview"]');
        if (focus.length) focus.focus();
    }

    function clearVisibleHonours(owner) {
        if (owner.mDCDHonoursNoticeState) owner.mDCDHonoursNoticeState.honoursNotice = null;
        owner.mDCDHonoursNoticeState = null;
    }

    function renderHonoursNotice(owner, parent, d) {
        var notice = !api.frozen(d) && d.PersonalDetails && d.PersonalDetails.HonoursNotice;
        var state = api.personalState(owner, d);
        var noticeIDs = notice && notice.MilestoneIDs, seenIDs = {};
        var validNotice = notice && typeof notice.BattleID === "number" && notice.BattleID >= 1 && notice.BattleID <= 2147483647 &&
            notice.BattleID === Math.floor(notice.BattleID) && Array.isArray(noticeIDs) && noticeIDs.length > 0 && noticeIDs.length <= (d.MilestoneList || []).length &&
            notice.MilestoneID === noticeIDs[0] && noticeIDs.every(function (id) {
                if (typeof id !== "string" || seenIDs[id] || !(d.MilestoneList || []).some(function (m) { return m.ID === id; })) return false;
                seenIDs[id] = true; return true;
            });
        if (validNotice && notice.Epoch === d.PersonalDetails.Epoch && typeof notice.Text === "string" &&
            (state.shownHonoursBattleID !== notice.BattleID || !state.shownHonoursMilestones ||
                noticeIDs.some(function (id) { return !state.shownHonoursMilestones[id]; })) &&
            owner.mDCDPanel.is(":visible") && owner.mDataSource.mSQHandle !== null && owner.mDataSource.mSQHandle !== undefined) {
            var brother = owner.mDataSource.getSelectedBrother();
            var earned = (d.MilestoneList || []).some(function (m) { return m.ID === notice.MilestoneID; });
            if (brother && earned) {
                if (state.shownHonoursBattleID !== notice.BattleID || !state.shownHonoursMilestones) state.shownHonoursMilestones = {};
                state.shownHonoursBattleID = notice.BattleID;
                noticeIDs.forEach(function (id) { state.shownHonoursMilestones[id] = true; });
                state.honoursNotice = {Text: notice.Text, MilestoneID: notice.MilestoneID, Epoch: notice.Epoch};
                owner.mDCDHonoursNoticeState = state;
                SQ.call(owner.mDataSource.mSQHandle, "onDCDHonoursNotice", {entityId: brother.id, dossierUID: d.UID,
                    epoch: notice.Epoch, battleId: notice.BattleID, milestoneIds: noticeIDs.slice()});
            }
        }
        // Keep an acknowledged notice readable during this Milestones visit even
        // if native Brother.Updated refreshes its projection. Leaving consumes
        // the local display; later opens cannot re-acknowledge the same battle.
        var visibleNotice = state.honoursNotice;
        if (visibleNotice && !api.frozen(d) && d.PersonalDetails && visibleNotice.Epoch === d.PersonalDetails.Epoch) {
            $("<div class='dcd-honours-notice dcd-personal-notice font-color-title' role='status' aria-live='polite' />")
                .text("New honours earned.").appendTo(parent);
        }
    }

    function renderCaptainNote(owner, parent, d, note, grouped) {
        var row = $("<div class='dcd-captain-note' />").attr("data-note", note.ID).appendTo(parent);
        $("<div class='font-color-title' />").text("Captain's note" + (grouped ? "" : " · Day " + note.Day) +
            (note.EditedDay !== null && note.EditedDay !== undefined ? " · edited on Day " + note.EditedDay : "")).appendTo(row);
        $("<div class='dcd-note-text' />").text(note.Text).appendTo(row);
        if (!api.frozen(d)) {
            var actions = $("<div class='dcd-note-actions' />").appendTo(row);
            api.keyboardButton($("<div class='dcd-note-action-slot' />").appendTo(actions).createTextButton("Edit", function () { openNoteDialog(owner, "edit", note); }, "dcd-note-button", 2));
            api.keyboardButton($("<div class='dcd-note-action-slot' />").appendTo(actions).createTextButton("Delete", function () { openNoteDialog(owner, "delete", note); }, "dcd-note-button", 2));
        }
    }

    function highestMilestones(d) {
        var earned = d.MilestoneList || [], highest = {};
        earned.forEach(function (m) {
            var reward = distinctionFor(d, m.ID), key = m.ProgressionFamily || reward && reward.Group || m.ID;
            var rank = m.Rank || reward && reward.Rank || 1;
            if (!highest[key] || rank > highest[key].rank) highest[key] = {medal: m, rank: rank};
        });
        return earned.filter(function (m) {
            var reward = distinctionFor(d, m.ID), key = m.ProgressionFamily || reward && reward.Group || m.ID;
            return highest[key].medal === m;
        });
    }

    function activeMilestone(d, m) {
        var effects = d.Distinctions, active = effects && effects.ActiveID;
        if (!active) return false;
        if (active === m.ID) return true;
        var selected = null;
        (d.MilestoneList || []).forEach(function (other) { if (other.ID === active) selected = other; });
        // A rank earned during combat waits for the frozen battle snapshot to
        // settle. The one visible family badge still marks that selection.
        return !!(selected && m.ProgressionFamily && selected.ProgressionFamily === m.ProgressionFamily);
    }

    function renderMilestoneActions(owner, parent, d, state) {
        api.hideDossierTooltips(owner, true, parent);
        parent.empty();
        var earned = highestMilestones(d), selected = null, effects = d.Distinctions;
        earned.forEach(function (m) { if (m.ID === state.milestone) selected = m; });
        if (!selected) {
            selected = earned.filter(function (m) { return activeMilestone(d, m); })[0] || earned[0];
            state.milestone = selected ? selected.ID : null;
        }
        if (!selected) return;
        var controls = $("<div class='dcd-selection-controls' />").appendTo(parent);
        // Frozen medals already carry their names and inactive effects on hover.
        // Retain an empty pager host for unusually large provider catalogues.
        parent.toggleClass("is-archived", api.frozen(d));
        if (api.frozen(d)) return;
        $("<span class='dcd-selected-name font-color-title' />").text(selected.Name).appendTo(controls);
        var available = effects && effects.CanSelect && !effects.Locked && effects.EffectsEnabled &&
            !owner.mDCDDistinctionOperation && !owner.mDCDEpithetOperation;
        var reward = distinctionFor(d, selected.ID);
        if (reward && reward.Selectable !== false && !activeMilestone(d, selected)) {
            var select = api.keyboardButton($("<div class='dcd-select-effect-slot' />").appendTo(controls).createTextButton("Select effect", function () {
                submitDistinction(owner, selected.ID);
            }, "dcd-note-button dcd-distinction-action dcd-select-effect", 2));
            api.enableDossierButton(select, !!available);
        }
        renderEpithet(owner, controls, d, selected);
        if (effects && effects.ActiveID) {
            var clear = api.keyboardButton($("<div class='dcd-clear-selection-slot' />").appendTo(controls).createTextButton("Clear active", function () {
                submitDistinction(owner, null);
            }, "dcd-note-button dcd-distinction-action dcd-clear-selection", 2)).attr('aria-label', 'Clear active distinction');
            api.enableDossierButton(clear, !!available);
            var clearTip = api.tooltipIdentity(d, owner.mDataSource.getSelectedBrother(), 'ClearActiveDistinction');
            clearTip.contentType = 'verbatim';
            clearTip.tooltip = [{id: 1, type: 'title', text: 'Clear active distinction'}];
            api.bindDossierTooltip(owner, clear, clearTip);
        }
        var status = owner.mDCDDistinctionOperation ? "Saving distinction…" : distinctionMessage(d);
        if (state.notice) $("<div class='dcd-epithet-status dcd-personal-notice dcd-personal-muted' role='status' aria-live='polite' />").text(state.notice).appendTo(parent);
        var statusLine = $("<div class='dcd-distinction-status dcd-personal-muted' role='status' />").text(status).appendTo(parent);
        if (!status) statusLine.hide();
        renderHonoursNotice(owner, parent, d);
    }

    function renderMilestones(owner, parent, d, state, dock) {
        var earned = highestMilestones(d), grid = $("<div class='dcd-medal-grid' role='list' aria-label='Earned milestones' />").appendTo(parent);
        // The normal catalogue plus all sixteen story awards fits one page.
        // Additional public providers share this same list through a bounded
        // page turn, never a vertical scrollbar or silently clipped awards.
        var size = 36, count = Math.max(1, Math.ceil(earned.length / size));
        if (state.gridPage === undefined) {
            var selectedID = null;earned.forEach(function (m) { if (activeMilestone(d, m)) selectedID = m.ID; });
            var index = earned.map(function (m) { return m.ID; }).indexOf(selectedID);
            state.gridPage = Math.max(0, Math.floor(index / size));
        }
        state.gridPage = Math.max(0, Math.min(count - 1, state.gridPage));
        earned.slice(state.gridPage * size, (state.gridPage + 1) * size).forEach(function (m) {
            var active = activeMilestone(d, m);
            var badge = $("<button type='button' class='dcd-medal' />").attr('data-milestone', m.ID)
                .attr('data-distinction-choice', m.ID).attr('aria-label', m.Name + (active ? ', active' : ''))
                .attr('aria-pressed', String(active)).toggleClass('is-active-medal', active).appendTo(grid);
            $("<img class='dcd-medal-hover' alt='' />").attr('src', Path.GFX + 'ui/perks/selection_frame.png').appendTo(badge);
            if (m.IconFrame) {
                badge.addClass('dcd-framed-medal').attr('data-medal-tier', m.Tier);
                var art = $("<span class='dcd-medal-image dcd-medal-symbol-art' aria-hidden='true' />").appendTo(badge);
                var aperture = $("<span class='dcd-medal-symbol-window' />").appendTo(art);
                $("<img class='dcd-medal-symbol' alt='' />").attr('src', Path.GFX + m.Icon)
                    .css('width', (m.IconInset === 0 ? 72 : 10000 / (100 - 2 * m.IconInset)) + '%').appendTo(aperture);
                $("<img class='dcd-medal-frame' alt='' />").attr('src', Path.GFX + m.IconFrame).appendTo(art);
            } else if (m.Icon) $("<img class='dcd-medal-image' alt='' />").attr('src', Path.GFX + m.Icon).appendTo(badge);
            var tooltip = api.tooltipIdentity(d, owner.mDataSource.getSelectedBrother(), 'Milestone');
            tooltip.milestoneId = m.ID; api.bindDossierTooltip(owner, badge, tooltip);
            badge.on('click.dcd', function () {
                state.milestone = m.ID;
                renderMilestoneActions(owner, dock, d, state);
            });
            badge.on('keydown.dcd', function (event) {
                if (event.which === 13 || event.which === 32) { event.preventDefault(); badge.trigger('click'); }
            });
        });
        if (!earned.length) $("<div class='dcd-empty' />").text('No deeds yet.').appendTo(parent);
        renderMilestoneActions(owner, dock, d, state);
        if (count > 1) {
            var pager = $("<div class='dcd-grid-pager' />").appendTo(dock.find('.dcd-selection-controls'));
            [-1, 1].forEach(function (direction) {
                var page = state.gridPage + direction;
                var button = $("<button type='button' />").attr('aria-label', direction < 0 ? 'Previous milestones' : 'More milestones')
                    .prop('disabled', page < 0 || page >= count).appendTo(pager);
                $("<img alt='' />").attr('src', Path.GFX + 'ui/skin/arrow_' + (direction < 0 ? 'left' : 'right') + '.png').appendTo(button);
                button.on('click.dcd', function () {
                    if (page < 0 || page >= count) return;
                    state.gridPage = page;state.milestone = earned[page * size].ID;api.render(owner);
                });
            });
        }
    }

    return {noteText: noteText, closeNoteDialog: closeNoteDialog, clearVisibleHonours: clearVisibleHonours,
        renderMilestones: renderMilestones, renderCaptainNote: renderCaptainNote, openNoteDialog: openNoteDialog,
        actionTargetCurrent: actionTargetCurrent};
};
