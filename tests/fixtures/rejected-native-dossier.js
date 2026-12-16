/* Additive pseudo-tab. Keep native character modules and backend selection intact. */
(function () {
    "use strict";
    var proto = CharacterScreenRightPanelModule.prototype;
    var register = proto.registerModules, unregister = proto.unregisterModules;
    var inventory = proto.switchToInventory, perks = proto.switchToPerks;
    var tooltipBindings = {}, nextTooltipToken = 0;
    var releaseDismissal = null;
    function frozen(d) { return d.Memorial === true || d.Former === true; }

    function tooltipBindingCurrent(binding) {
        var owner = binding.owner;
        if (binding.data.elementId === "DossierEntry") return owner.mDCDButton && binding.element[0] === owner.mDCDButton[0] &&
            binding.element.is(":visible") && jQuery.contains(document.documentElement, binding.element[0]) &&
            owner.mDataSource === binding.dataSource && owner.mDataSource.mSQHandle === binding.handle;
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") ||
            !jQuery.contains(document.documentElement, binding.element[0])) return false;
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier, data = binding.data;
        if (!d || ds !== binding.dataSource || ds.mSQHandle !== binding.handle || d !== binding.dossier ||
            (d.PersonalDetails && d.PersonalDetails.Epoch) !== binding.personalEpoch) return false;
        if (data.formerUID !== undefined) return d.Former === true && d.Memorial !== true && d.Kind === "former" && d.UID === data.formerUID && d.FormerUID === data.formerUID && d.FormerEpoch === data.formerEpoch;
        return data.memorialUID !== undefined ? d.Memorial && d.Former !== true && d.UID === data.memorialUID && d.MemorialUID === data.memorialUID && d.MemorialEpoch === data.memorialEpoch :
            !frozen(d) && brother.id === data.entityId && d.UID === data.dossierUID;
    }

    // Native showTooltip has no cancellation check after its asynchronous query.
    // Keep the installed MSU/native routing, guarding only our own bound replies.
    if (typeof TooltipModule !== "undefined") {
        var tooltipProto = TooltipModule.prototype, queryTooltip = tooltipProto.notifyBackendQueryTooltipData;
        tooltipProto.notifyBackendQueryTooltipData = function (data, callback) {
            var tooltip = this, generation = this.mDCDQueryGeneration = (this.mDCDQueryGeneration || 0) + 1;
            if (!data || data.modId !== "mod_dynamic_character_dossier" || typeof data.dcdTooltipToken !== "number")
                return queryTooltip.apply(this, arguments);
            var binding = tooltipBindings[data.dcdTooltipToken], epoch = binding && binding.owner.mDCDTooltipEpoch;
            return queryTooltip.call(this, data, function (result) {
                if (result && result.length && binding && tooltipBindings[data.dcdTooltipToken] === binding && binding.data === data &&
                    tooltip.mDCDQueryGeneration === generation && binding.owner.mDCDTooltipEpoch === epoch && tooltipBindingCurrent(binding))
                    callback(result);
            });
        };
        ["hideTooltip", "hideUITooltip"].forEach(function (name) {
            var hide = tooltipProto[name];
            tooltipProto[name] = function () {
                // This serial only cancels DCD replies; other native tooltips
                // retain their original callbacks and behavior.
                this.mDCDQueryGeneration = (this.mDCDQueryGeneration || 0) + 1;
                return hide.apply(this, arguments);
            };
        });
    }

    function bindDossierTooltip(owner, element, data) {
        var token = ++nextTooltipToken, ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        data.dcdTooltipToken = token;
        tooltipBindings[token] = {owner: owner, element: element, data: data, dataSource: ds, handle: ds.mSQHandle,
            dossier: d, personalEpoch: d && d.PersonalDetails && d.PersonalDetails.Epoch};
        element.data("dcd-tooltip-token", token).bindTooltip(data);
    }

    function detach(dataSource, channel, callback) {
        // Vanilla removeListener uses Array.remove, absent in the installed Coherent VM.
        // Remove only our own callback; do not patch the global array or native method.
        var listeners = dataSource.mEventListener[channel];
        if (!listeners) return;
        var index = jQuery.inArray(callback, listeners);
        if (index !== -1) listeners.splice(index, 1);
    }

    function describe(entry) {
        if (typeof entry.Text === "string") return entry.Text;
        var d = entry.Data;
        switch (entry.Type) {
        case "recruited": return "Joined the company.";
        case "tracking_started": return "Detailed history begins here. Earlier career totals were imported.";
        case "first_battle": return "Fought his first recorded battle with the company.";
        case "first_retreat": return "First recorded retreat from battle.";
        case "first_kill": return "First kill: " + d.enemy + ".";
        case "first_observed_kill": return "First kill recorded in this chronicle: " + d.enemy + ".";
        case "notable_kill": return "Vanquished " + d.enemy + ", his strongest opponent to date.";
        case "permanent_injury": return "Suffered " + d.name + ".";
        case "existing_permanent_injury": return "Already bearing " + d.name + " when tracking began.";
        case "unrecorded_permanent_injury": return "Already bearing " + d.name + " when the dossier was updated. Injury date unknown.";
        case "milestone": return "Survived ten recorded battles with the company.";
        case "narrative_event": return d.text || (d.event + ": " + d.choice + ".");
        default: return d.text || entry.Type.replace(/_/g, " ");
        }
    }

    function clearChronicle(owner) {
        if (!owner.mDCDList) return;
        rememberScroll(owner);
        owner.mDCDList.destroyList();
        owner.mDCDList = null;
        owner.mDCDPendingScroll = null;
    }

    function hideDossierTooltips(owner, unbind) {
        if (!owner.mDCDPanel) return;
        owner.mDCDTooltipEpoch = (owner.mDCDTooltipEpoch || 0) + 1;
        owner.mDCDPanel.find(".dcd-medal, .dcd-counter").each(function () {
            // Native unbind alone leaves a not-yet-shown hover timer alive.
            // Its hide-tooltip event cancels both pending and visible tooltips.
            $(this).trigger("hide-tooltip");
            if (unbind) {
                delete tooltipBindings[$(this).data("dcd-tooltip-token")];
                $(this).removeData("dcd-tooltip-token").unbindTooltip();
            }
        });
    }

    function personalState(owner, d) {
        if (!owner.mDCDModes) owner.mDCDModes = {};
        var key = (d.Former ? "former:" : d.Memorial ? "memorial:" : "living:") + d.UID;
        var epoch = d.Former ? d.FormerEpoch : d.Memorial ? d.MemorialEpoch : d.PersonalDetails && d.PersonalDetails.Epoch;
        var state = owner.mDCDModes[key];
        if (!state || state.epoch !== epoch) {
            if (state) {
                owner.mDCDPage = "overview";
                if (owner.mDCDSharedState) owner.mDCDSharedState.page = "overview";
                Object.keys(owner.mDCDPositions).forEach(function (position) {
                    if (position.indexOf(key + ":") === 0) delete owner.mDCDPositions[position];
                });
                delete owner.mDCDFilters[d.UID];
            }
            state = owner.mDCDModes[key] = {epoch: epoch, mode: "overview", section: "distinctions", milestone: null};
        }
        return state;
    }

    function changeMode(owner, mode, section, milestone) {
        var brother = owner.mDataSource.getSelectedBrother(), d = brother && brother.dossier;
        if (!d) return;
        var state = personalState(owner, d);
        // Notes belong to the full Chronicle page, including conflict recovery.
        if (mode === "details" && section === "notes") {
            mode = "chronicle";
            owner.mDCDFilters[d.UID] = "notes";
        }
        owner.mDCDPage = mode === "chronicle" ? "chronicle" : "overview";
        if (owner.mDCDSharedState) owner.mDCDSharedState.page = owner.mDCDPage;
        state.mode = mode;
        state.notice = null;
        if (mode !== "overview") clearVisibleHonours(owner);
        if (section) state.section = section;
        if (milestone) state.milestone = milestone;
        render(owner);
        var focus = owner.mDCDPanel.find(mode === "overview" ? '[data-page="overview"]' : '[data-filter="' + (mode === "chronicle" ? owner.mDCDFilters[d.UID] || "all" : state.section) + '"]');
        if (focus.length) focus.focus();
    }

    function keyboardButton(button) {
        button.attr("tabindex", "0").attr("role", "button").attr("aria-disabled", String(!button.isEnabled()));
        button.on("keydown.dcd", function (event) {
            if (event.which === 13 || event.which === 32) { event.preventDefault(); button.trigger("click"); }
        });
        return button;
    }

    function enableDossierButton(button, enabled) {
        return button.enableButton(enabled).attr("aria-disabled", String(!enabled)).attr("tabindex", enabled ? "0" : "-1");
    }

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
            d && !frozen(d) && brother.id === modal.entityId && d.UID === modal.uid &&
            d.PersonalDetails && d.PersonalDetails.Epoch === modal.epoch;
    }

    function validateNoteDialog(owner, modal, explain) {
        if (!noteDialogCurrent(owner, modal)) return false;
        var checked = modal.action === "delete" ? {} : noteText(modal.input.getInputText(), modal.limit);
        enableDossierButton(modal.element.findPopupDialogOkButton(), !modal.pending && !modal.composing && !checked.Error);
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
        enableDossierButton(modal.element.findPopupDialogOkButton(), false);
        enableDossierButton(modal.element.findPopupDialogCancelButton(), false);
        if (modal.input) modal.input.attr("disabled", "disabled");
        modal.element.findPopupDialog().attr("tabindex", "-1").focus();
        modal.message.text("Saving…");
        SQ.call(modal.handle, "onDCDPersonalAction", request, function (result) {
            if (!noteDialogCurrent(owner, modal)) return;
            var brother = ds.getSelectedBrother(), current = brother.dossier.PersonalDetails;
            var response = result && result.Dossier, details = response && response.PersonalDetails;
            if (response && (response.UID !== modal.uid || frozen(response) || !details || details.Epoch !== modal.epoch ||
                details.NotesRevision < current.NotesRevision)) { closeNoteDialog(owner); return; }
            // A newer native actor refresh must not be overwritten by an older reply.
            if (current.NotesRevision > modal.revision && (!details || details.NotesRevision < current.NotesRevision)) {
                closeNoteDialog(owner); return;
            }
            if (result && result.Success === false && result.RefreshRequired === true && response && details.NotesRevision >= modal.revision) {
                closeNoteDialog(owner);
                brother.dossier = response;
                var state = personalState(owner, response);
                owner.mDCDPage = "chronicle";
                if (owner.mDCDSharedState) owner.mDCDSharedState.page = "chronicle";
                owner.mDCDFilters[response.UID] = "notes";
                state.mode = "chronicle"; state.section = "notes";
                state.notice = "Notes changed. Review the latest notes before editing again.";
                render(owner);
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
                render(owner);
                owner.mDCDPanel.find('[data-filter="notes"]').focus();
                return;
            }
            modal.pending = false;
            if (modal.input) modal.input.removeAttr("disabled");
            enableDossierButton(modal.element.findPopupDialogCancelButton(), true);
            validateNoteDialog(owner, modal, false);
            modal.message.text(result && typeof result.Message === "string" ? result.Message : "The note could not be saved. Please try again.");
            if (modal.input) modal.input.focus();
        });
    }

    function openNoteDialog(owner, action, note) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier, details = d && d.PersonalDetails;
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !details || frozen(d) ||
            ds.mSQHandle === null || ds.mSQHandle === undefined || ds.mIsPopupOpen || owner.mDCDNoteDialog || owner.mDCDEpithetOperation ||
            typeof ds.notifyBackendPopupDialogIsVisible !== "function" || $(".popup-dialog").length) return;
        if (["add", "edit", "delete"].indexOf(action) === -1 || (action !== "add" && !note) ||
            (action === "add" && details.Notes.length >= details.NoteLimit)) return;
        var host = owner.mDCDPanel.closest(".character-screen");
        if (!host.length) host = owner.mDCDPanel.closest(".character-screen-container");
        if (!host.length) return;
        personalState(owner, d).notice = null;
        owner.mDCDPanel.find(".dcd-personal-notice").remove();
        closeNoteDialog(owner);
        hideDossierTooltips(owner, false);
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
        keyboardButton(popup.findPopupDialogOkButton());
        keyboardButton(popup.findPopupDialogCancelButton());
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

    function epithetFor(d, id) {
        var result = null, offered = d.PersonalDetails && d.PersonalDetails.Epithets;
        (offered && offered.Choices || []).forEach(function (choice) { if (choice.MilestoneID === id) result = choice; });
        return result;
    }

    function submitEpithet(owner, id) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        var personal = d && d.PersonalDetails, offered = personal && personal.Epithets, choice = d && epithetFor(d, id);
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !offered || !choice ||
            frozen(d) || !offered.CanAdopt || offered.CurrentTitle === choice.Title || owner.mDCDEpithetOperation ||
            owner.mDCDDistinctionOperation || ds.mIsPopupOpen || $(".popup-dialog").length ||
            ds.mSQHandle === null || ds.mSQHandle === undefined) return;
        var operation = owner.mDCDEpithetOperation = {handle: ds.mSQHandle, brother: brother, dossier: d, uid: d.UID,
            epoch: personal.Epoch, generation: owner.mDCDEpithetGeneration, dataSource: ds, title: choice.Title};
        owner.mDCDPanel.find(".dcd-epithet-action").each(function () { enableDossierButton($(this), false); });
        owner.mDCDPanel.find(".dcd-epithet-status").text("Adopting title…");
        SQ.call(operation.handle, "onDCDEpithetAction", {entityId: brother.id, dossierUID: operation.uid,
            epoch: operation.epoch, milestoneId: id, name: offered.NameOnly, title: offered.CurrentTitle}, function (result) {
            var selected = ds.getSelectedBrother(), current = selected && selected.dossier;
            if (owner.mDCDEpithetOperation !== operation || owner.mDCDEpithetGeneration !== operation.generation ||
                owner.mDataSource !== operation.dataSource || ds.mSQHandle !== operation.handle || selected !== operation.brother ||
                !owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !current || frozen(current) ||
                current.UID !== operation.uid || !current.PersonalDetails || current.PersonalDetails.Epoch !== operation.epoch) return;
            owner.mDCDEpithetOperation = null;
            var restoreFocus = jQuery.contains(owner.mDCDPanel[0], document.activeElement) &&
                $(document.activeElement).closest(".dcd-epithet-action").length > 0;
            var response = result && result.Dossier, details = response && response.PersonalDetails, next = details && details.Epithets;
            var valid = response && response.UID === operation.uid && !frozen(response) && details && next &&
                details.Epoch === operation.epoch && details.NotesRevision >= current.PersonalDetails.NotesRevision;
            if (valid && (result.Success === true && next.CurrentTitle === operation.title ||
                result.Success === false && result.RefreshRequired === true)) {
                selected.dossier = response;
                // Refresh native roster/header names through its normal datasource.
                // A failed native converter still leaves a confirmed title: update
                // only those fields, retaining every unrelated native actor field.
                var nativeData = result.Brother;
                if (nativeData && nativeData.id === selected.id && nativeData.name === next.NameOnly &&
                    nativeData.title === next.CurrentTitle && typeof ds.updateBrother === "function") {
                    nativeData.dossier = response;
                    ds.updateBrother(nativeData);
                } else {
                    selected.name = next.NameOnly; selected.title = next.CurrentTitle;
                    if (typeof ds.notifyEventListener === "function") ds.notifyEventListener(CharacterScreenDatasourceIdentifier.Brother.Updated, selected);
                }
                personalState(owner, response).notice = result.Success ? "Earned title adopted." : result.Message;
            } else personalState(owner, current).notice = result && typeof result.Message === "string" ? result.Message : "The title could not be adopted. Reopen the dossier to try again.";
            render(owner); if (restoreFocus) focusDistinctionPage(owner);
        });
    }

    function renderEpithet(owner, parent, d, selected) {
        var offered = d.PersonalDetails && d.PersonalDetails.Epithets, choice = epithetFor(d, selected.ID);
        if (frozen(d) || !offered || !choice) return;
        var box = $("<div class='dcd-epithet-offer' />").appendTo(parent);
        personalHeading(box, "Earned title");
        $("<div class='dcd-epithet-preview font-color-title' />").text(choice.Preview).appendTo(box);
        var current = offered.CurrentTitle === choice.Title;
        $("<div class='dcd-epithet-status dcd-personal-muted' role='status' />").text(current ? "This title is already in use." :
            offered.CurrentTitle ? "Adopting this title replaces “" + offered.CurrentTitle + "”." : "An optional title earned through his service.").appendTo(box);
        var button = keyboardButton($("<div class='dcd-epithet-action-slot' />").appendTo(box).createTextButton(current ? "Title in use" : "Use this title", function () {
            submitEpithet(owner, selected.ID);
        }, "dcd-note-button dcd-epithet-action", 2));
        enableDossierButton(button, offered.CanAdopt && !current);
        if (!offered.CanAdopt) $("<div class='dcd-personal-muted' />").text("Titles can be adopted on the world map after battle.").appendTo(box);
    }

    function distinctionFor(d, id) {
        var found = null;
        (d.Distinctions && d.Distinctions.Medals || []).forEach(function (medal) { if (medal.ID === id) found = medal; });
        return found;
    }

    function distinctionMessage(d) {
        var effects = d.Distinctions;
        if (!effects) return "Gameplay distinctions are unavailable for this record.";
        if (frozen(d)) return "Historical record. Distinctions cannot be changed.";
        if (!effects.EffectsEnabled) return effects.Locked && effects.PendingAfterBattle ? "Distinction effects resume after battle." : "Distinction effects are disabled in the mod settings.";
        if (effects.Locked) return "Selection is locked during battle preparation and combat. Newly earned bonuses apply after battle.";
        if (!effects.CanSelect) return "Distinctions can be selected on the world map.";
        return "Select one earned distinction. Its active benefit is added to your earned passives.";
    }

    function submitDistinction(owner, activeId) {
        var ds = owner.mDataSource, brother = ds.getSelectedBrother(), d = brother && brother.dossier;
        var effects = d && d.Distinctions, details = d && d.PersonalDetails;
        if (!owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !effects || !details ||
            frozen(d) || !effects.EffectsEnabled || !effects.CanSelect || effects.Locked || owner.mDCDDistinctionOperation ||
            ds.mIsPopupOpen || owner.mDCDEpithetOperation || ds.mSQHandle === null || ds.mSQHandle === undefined || activeId === effects.ActiveID ||
            activeId !== null && (!distinctionFor(d, activeId) || distinctionFor(d, activeId).Selectable === false)) return;
        var operation = owner.mDCDDistinctionOperation = {handle: ds.mSQHandle, brother: brother, uid: d.UID,
            epoch: details.Epoch, revision: effects.Revision, generation: owner.mDCDDistinctionGeneration,
            activeId: activeId, dataSource: ds};
        owner.mDCDPanel.find(".dcd-distinction-action").each(function () { enableDossierButton($(this), false); });
        owner.mDCDPanel.find(".dcd-distinction-status").text("Saving distinction…");
        SQ.call(operation.handle, "onDCDDistinctionAction", {entityId: brother.id, dossierUID: operation.uid,
            epoch: operation.epoch, revision: operation.revision, activeId: activeId}, function (result) {
            var selected = ds.getSelectedBrother(), current = selected && selected.dossier;
            if (owner.mDCDDistinctionOperation !== operation || owner.mDCDDistinctionGeneration !== operation.generation ||
                owner.mDataSource !== operation.dataSource || ds.mSQHandle !== operation.handle || selected !== operation.brother ||
                !owner.mDCDActive || !owner.mDCDPanel || !owner.mDCDPanel.is(":visible") || !current || frozen(current) ||
                current.UID !== operation.uid || !current.PersonalDetails || !current.Distinctions || current.PersonalDetails.Epoch !== operation.epoch) return;
            owner.mDCDDistinctionOperation = null;
            var restoreFocus = jQuery.contains(owner.mDCDPanel[0], document.activeElement) &&
                $(document.activeElement).closest(".dcd-distinction-action").length > 0;
            var response = result && result.Dossier, next = response && response.Distinctions, personal = response && response.PersonalDetails;
            var valid = response && response.UID === operation.uid && !frozen(response) && next && personal &&
                personal.Epoch === operation.epoch && next.Revision >= operation.revision &&
                next.Revision >= current.Distinctions.Revision && personal.NotesRevision >= current.PersonalDetails.NotesRevision;
            if (valid && (result.Success === true && next.ActiveID === operation.activeId ||
                result.Success === false && result.RefreshRequired === true)) {
                selected.dossier = response;
                personalState(owner, response).notice = result.Success ? null : "Distinctions changed. Review the latest record before selecting again.";
                render(owner);
                if (!result.Success && owner.mDCDList) owner.mDCDList.trigger("scroll", {top: 0});
                if (restoreFocus) focusDistinctionPage(owner);
                return;
            }
            // A projection refreshed while the request was pending always wins.
            if (current.Distinctions.Revision > operation.revision || current.PersonalDetails.NotesRevision > details.NotesRevision) return;
            personalState(owner, current).notice = result && typeof result.Message === "string" ? result.Message : "The distinction could not be changed. Please try again.";
            render(owner);
            if (owner.mDCDList) owner.mDCDList.trigger("scroll", {top: 0});
            if (restoreFocus) focusDistinctionPage(owner);
        });
    }

    function focusDistinctionPage(owner) {
        // The reply replaces the action button. Keep keyboard focus on a live
        // page control even when the newly active action is now disabled.
        var focus = owner.mDCDPanel.find('[data-filter="distinctions"]');
        if (!focus.length) focus = owner.mDCDPanel.find('[data-page="overview"]');
        if (focus.length) focus.focus();
    }

    function distinctionAction(owner, parent, d, id, label) {
        var effects = d.Distinctions;
        var button = keyboardButton($("<div class='dcd-distinction-action-slot' />").appendTo(parent).createTextButton(label, function () {
            submitDistinction(owner, id);
        }, "dcd-note-button dcd-distinction-action", 2));
        var medal = id === null ? null : distinctionFor(d, id);
        enableDossierButton(button, !!effects && !frozen(d) && effects.EffectsEnabled && effects.CanSelect && !effects.Locked &&
            effects.ActiveID !== id && (id === null || medal && medal.Selectable !== false));
        return button;
    }

    function renderBonuses(parent, d, compact) {
        var effects = d.Distinctions;
        personalHeading(parent, frozen(d) ? "Earned passive bonuses" : "Total passive bonuses");
        if (!effects) { $("<div class='dcd-personal-muted' />").text("Gameplay bonuses were not recorded for this dossier.").appendTo(parent); return; }
        if (frozen(d)) $("<div class='dcd-personal-muted' />").text("Historical earned benefits are shown for reference. They are no longer applied.").appendTo(parent);
        if (!effects.EffectsEnabled && !frozen(d)) $("<div class='dcd-personal-muted' />").text(effects.Locked && effects.PendingAfterBattle ? "Effects resume after battle · earned bonuses below are currently inactive." : "Effects disabled · earned bonuses below are inactive.").appendTo(parent);
        var rows = $("<div class='dcd-bonus-totals' />").appendTo(parent);
        (effects.General || []).forEach(function (bonus) {
            $("<div class='dcd-bonus-total' />").text(bonus.Text || bonus.Label + ": " + formatNumber(bonus.Value)).appendTo(rows);
        });
        if (!rows.children().length) $("<div class='dcd-personal-muted' />").text("No general passive bonuses earned yet.").appendTo(rows);
        (effects.Conditional || []).forEach(function (bonus) {
            $("<div class='dcd-conditional-bonus' />").text(bonus.Text || bonus.Label).appendTo(parent);
        });
        $("<div class='dcd-personal-muted' />").text("Highest earned rank contributes within each progression. Active benefits are shown separately.").appendTo(parent);
        if (!compact) {
            personalHeading(parent, "Passive contributions");
            (effects.Medals || []).forEach(function (medal) {
                if (!medal.EffectivePassive) return;
                $("<div class='dcd-bonus-contribution' />").text(medal.Name + " — " + medal.PassiveText).appendTo(parent);
            });
        }
        if (effects.PerkAwarded) {
            var mythic = null;
            (d.MilestoneList || []).forEach(function (medal) { if (medal.ID === effects.PerkMilestoneID) mythic = medal; });
            $("<div class='dcd-perk-award font-color-title' />").text("Mythical reward: +1 permanent combat perk point" +
                (mythic ? " · " + mythic.Name : "") + (effects.PerkDay === null || effects.PerkDay === undefined ? " · date not recorded" : " · Day " + effects.PerkDay) + ". Awarded once per brother.").appendTo(parent);
        }
    }

    function clearVisibleHonours(owner) {
        if (owner.mDCDHonoursNoticeState) owner.mDCDHonoursNoticeState.honoursNotice = null;
        owner.mDCDHonoursNoticeState = null;
    }

    function renderActiveDistinction(owner, parent, d) {
        var effects = d.Distinctions;
        var card = $("<div class='dcd-active-card' />").appendTo(parent);
        var notice = !frozen(d) && d.PersonalDetails && d.PersonalDetails.HonoursNotice;
        var state = personalState(owner, d);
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
        // Keep an acknowledged notice readable during this Overview visit even
        // if native Brother.Updated refreshes its projection. Leaving consumes
        // the local display; later opens cannot re-acknowledge the same battle.
        var visibleNotice = state.honoursNotice;
        if (visibleNotice && !frozen(d) && d.PersonalDetails && visibleNotice.Epoch === d.PersonalDetails.Epoch) {
            $("<div class='dcd-honours-notice dcd-personal-notice font-color-title' role='status' aria-live='polite' />").text(visibleNotice.Text).appendTo(card);
            keyboardButton($("<div class='dcd-distinction-action-slot' />").appendTo(card).createTextButton("Inspect earned distinction", function () {
                changeMode(owner, "details", "distinctions", visibleNotice.MilestoneID);
            }, "dcd-note-button", 2));
        }
        personalHeading(card, frozen(d) ? "Last selected distinction" : "Active distinction");
        if (!effects) { $("<div class='dcd-personal-muted' />").text("No active distinction was recorded.").appendTo(card); return; }
        var active = distinctionFor(d, effects.ActiveID), milestone = null;
        (d.MilestoneList || []).forEach(function (medal) { if (medal.ID === effects.ActiveID) milestone = medal; });
        var row = $("<div class='dcd-distinction-card' />").appendTo(card);
        if (milestone) $("<img class='dcd-inspector-art' />").attr("src", Path.GFX + milestone.Icon).attr("alt", milestone.Name).appendTo(row);
        var words = $("<div class='dcd-distinction-words' />").appendTo(row);
        $("<div class='font-color-title' />").text(active ? active.Name : effects.ActiveName || "None selected").appendTo(words);
        if (active) $("<div />").text(active.ActiveText).appendTo(words);
        $("<div class='dcd-distinction-status dcd-personal-muted' role='status' />").text(distinctionMessage(d)).appendTo(card);
        var actions = $("<div class='dcd-note-actions' />").appendTo(card);
        keyboardButton($("<div class='dcd-distinction-action-slot' />").appendTo(actions).createTextButton(frozen(d) ? "Inspect distinctions" : "Choose distinction", function () {
            changeMode(owner, "details", "distinctions", effects.ActiveID);
        }, "dcd-note-button", 2));
        if (!frozen(d) && effects.ActiveID) distinctionAction(owner, actions, d, null, "Clear active");
    }

    function renderCaptainNote(owner, parent, d, note) {
        var row = $("<div class='dcd-captain-note' />").attr("data-note", note.ID).appendTo(parent);
        $("<div class='font-color-title' />").text("Captain's note · Day " + note.Day +
            (note.EditedDay !== null && note.EditedDay !== undefined ? " · edited on Day " + note.EditedDay : "")).appendTo(row);
        $("<div class='dcd-note-text' />").text(note.Text).appendTo(row);
        if (!frozen(d)) {
            var actions = $("<div class='dcd-note-actions' />").appendTo(row);
            keyboardButton($("<div class='dcd-note-action-slot' />").appendTo(actions).createTextButton("Edit", function () { openNoteDialog(owner, "edit", note); }, "dcd-note-button", 2));
            keyboardButton($("<div class='dcd-note-action-slot' />").appendTo(actions).createTextButton("Delete", function () { openNoteDialog(owner, "delete", note); }, "dcd-note-button", 2));
        }
    }

    function renderPersonalDetails(owner, parent, d, state) {
        var details = d.PersonalDetails;
        if (state.section === "distinctions") {
            var earned = d.MilestoneList || [], selected = null;
            earned.forEach(function (m) { if (m.ID === state.milestone) selected = m; });
            if (!selected) selected = (d.DisplayMilestones || earned)[0];
            if (!selected) { $("<div class='dcd-empty' />").text("No distinctions have been recorded yet.").appendTo(parent); return; }
            state.milestone = selected.ID;
            var card = $("<div class='dcd-distinction-card' />").appendTo(parent);
            $("<img class='dcd-inspector-art' />").attr("src", Path.GFX + selected.Icon).attr("alt", selected.Name).appendTo(card);
            var words = $("<div class='dcd-distinction-words' />").appendTo(card);
            personalHeading(words, selected.Name);
            $("<div />").text(selected.FlavorText || "").appendTo(words);
            $("<div class='dcd-personal-muted' />").text(selected.Description).appendTo(words);
            $("<div class='dcd-personal-muted' />").text(selected.Day === null ? "Date not recorded" : "Earned on Day " + selected.Day).appendTo(words);
            var reward = distinctionFor(d, selected.ID);
            if (reward) {
                personalHeading(parent, "Passive benefit");
                $("<div />").text(reward.PassiveText).appendTo(parent);
                if (!reward.EffectivePassive) $("<div class='dcd-personal-muted' />").text("A higher earned rank replaces this passive benefit.").appendTo(parent);
                personalHeading(parent, "Active benefit");
                $("<div />").text(reward.ActiveText).appendTo(parent);
                if (!frozen(d)) distinctionAction(owner, parent, d, selected.ID, d.Distinctions.ActiveID === selected.ID ? "Currently active" : "Set active");
                $("<div class='dcd-distinction-status dcd-personal-muted' role='status' />").text(distinctionMessage(d)).appendTo(parent);
            }
            var ranks = [], family = null;
            renderEpithet(owner, parent, d, selected);
            if (selected.ProgressionFamily) {
                earned.forEach(function (m) { if (m.ProgressionFamily === selected.ProgressionFamily) ranks.push(m); });
                ranks.sort(function (a, b) { return a.Rank - b.Rank; });
                (details && details.Families || []).forEach(function (f) { if (f.ID === selected.ProgressionFamily) family = f; });
            }
            if (ranks.length) {
                personalHeading(parent, "Earned distinctions");
                ranks.forEach(function (m) {
                    var row = $("<div class='dcd-earned-rank' />").appendTo(parent);
                    $("<img alt='' />").attr("src", Path.GFX + m.Icon).appendTo(row);
                    $("<span />").text(m.Name + " · " + (m.Day === null ? "date not recorded" : "Day " + m.Day)).appendTo(row);
                });
            }
            if (family && !frozen(d) && family.NextID) {
                family.Ranks.forEach(function (rank) {
                    if (rank.ID !== family.NextID) return;
                    personalHeading(parent, "Next distinction");
                    $("<div class='dcd-next-rank' />").text(rank.Name + " · " + (family.Value === null || family.Value === undefined ? "Progress not recorded" : formatNumber(family.Value) + " / " + formatNumber(rank.Threshold) + " " + family.Unit)).appendTo(parent);
                });
            } else if (family && !frozen(d) && family.Ranks.length && family.Ranks.every(function (rank) { return rank.Earned; }))
                $("<div class='dcd-personal-muted' />").text("All distinctions in this progression have been earned.").appendTo(parent);
        } else if (state.section === "bonuses") {
            renderBonuses(parent, d, false);
        } else if (state.section === "records") {
            personalHeading(parent, "Best recorded battle");
            var best = details && details.BestBattle;
            if (!best) $("<div class='dcd-personal-muted' />").text("No personal battle record has been recorded yet.").appendTo(parent);
            else {
                var text = formatNumber(best.Kills) + (best.Kills === 1 ? " credited kill" : " credited kills") + " · " + (best.Day === null ? "date not recorded" : "Day " + best.Day);
                if (best.Outcome) text += " · " + ({victory: "Victory", withdrawal: "Withdrawal", non_victory: "No victory", unknown: "Outcome not recorded"}[best.Outcome] || "Outcome not recorded");
                if (best.Fatal) text += " · Final battle";
                $("<div class='dcd-personal-record' />").text(text).appendTo(parent);
                if (best.Encounter) $("<div />").text(best.Encounter).appendTo(parent);
                $("<div class='dcd-personal-muted' />").text(best.Source === "legacy_history" ? "Recovered from retained battle memories; earlier battles may be missing." : "Highest personal tally recorded while battle tracking was active.").appendTo(parent);
            }
            personalHeading(parent, "Company record");
            var stats = $("<div class='dcd-personal-stats' />").appendTo(parent);
            (details && details.Stats || []).forEach(function (stat) {
                var row = $("<div class='dcd-personal-stat' />").attr("data-personal-stat", stat.ID).appendTo(stats);
                $("<div class='font-color-title' />").text(stat.Name + ": " + (stat.Value === null || stat.Value === undefined ? "Not recorded" : formatNumber(stat.Value))).appendTo(row);
                $("<div class='dcd-personal-muted' />").text(stat.Coverage).appendTo(row);
            });
            if (!stats.children().length) $("<div class='dcd-personal-muted' />").text("Additional records are unavailable for this dossier.").appendTo(parent);
        } else {
            personalHeading(parent, "Captain's notes");
            var notes = details && details.Notes || [];
            if (details && !frozen(d)) {
                var add = keyboardButton($("<div class='dcd-note-add-slot' />").appendTo(parent).createTextButton("Add note", function () { openNoteDialog(owner, "add", null); }, "dcd-note-button", 2));
                enableDossierButton(add, notes.length < details.NoteLimit);
                if (notes.length >= details.NoteLimit) $("<div class='dcd-personal-muted' />").text("Edit or remove a note before adding another.").appendTo(parent);
            }
            if (!notes.length) $("<div class='dcd-personal-muted' />").text("No Captain's notes have been recorded.").appendTo(parent);
            for (var i = notes.length - 1; i >= 0; --i) renderCaptainNote(owner, parent, d, notes[i]);
        }
    }

    function formatNumber(value) {
        // Use the native hire-screen formatter. The fallback retains old
        // standalone UI fixtures; current native tooltips own exact values.
        return typeof Helper !== "undefined" && typeof Helper.numberWithCommas === "function" ? Helper.numberWithCommas(value) : String(value);
    }

    function tooltipIdentity(d, brother, elementId) {
        var tooltip = {contentType: "msu-generic", modId: "mod_dynamic_character_dossier", elementId: elementId};
        if (d.Former) { tooltip.formerUID = d.FormerUID; tooltip.formerEpoch = d.FormerEpoch; }
        else if (d.Memorial) { tooltip.memorialUID = d.MemorialUID; tooltip.memorialEpoch = d.MemorialEpoch; }
        else { tooltip.entityId = brother.id; tooltip.dossierUID = d.UID; if (d.PersonalDetails) tooltip.epoch = d.PersonalDetails.Epoch; }
        return tooltip;
    }

    function counter(owner, parent, d, brother, id, name, value, icon, daily) {
        // Native F32 wage modifiers can serialize long decimal tails. Keep the
        // small daily cell readable; aria and authoritative hover retain raw data.
        var text = formatNumber(daily ? Math.round(value * 100) / 100 : value) + (daily ? "/day" : "");
        var cell = $("<div class='dcd-counter' tabindex='0' />").attr("data-counter", id).attr("aria-label", name + ": " + formatNumber(value) + (daily ? " per day" : "")).appendTo(parent);
        if (icon) {
            var slot = $("<span class='dcd-counter-icon' />").toggleClass("is-battles", id === "battles").appendTo(cell);
            $("<img alt='' />").attr("src", Path.GFX + icon).appendTo(slot);
        } else $("<span class='dcd-counter-label' />").text(name).appendTo(cell);
        $("<span class='dcd-counter-value' />").text(text).appendTo(cell);
        var tooltip = tooltipIdentity(d, brother, "Counter");
        tooltip.counterId = id;
        bindDossierTooltip(owner, cell, tooltip);
    }

    function rememberScroll(owner) {
        var viewport = owner.mDCDList.aciScrollBar("container");
        // Hidden screen refreshes must not overwrite a saved position with zero.
        if (owner.mDCDPendingScroll === null && viewport[0].clientHeight > 0)
            owner.mDCDPositions[owner.mDCDScrollKey] = viewport.scrollTop();
    }

    function bindWheel(list, layout) {
        // Coherent/device wheel deltas can be much larger than browser +/-1.
        // Replace only this widget's wheel callbacks, keeping its native drag/track.
        list.add(list.aciScrollBar("vertical")).off("mousewheel.aciScrollBar").on("mousewheel.dcd", function (event, delta) {
            var movement;
            if (delta && typeof delta === "object") {
                // The native arrows/track use deliberate programmatic line/page deltas.
                movement = -delta.delta * list.aciScrollBar("options").delta;
            } else {
                var input = event.originalEvent || event;
                if (typeof delta !== "number") delta = input.wheelDelta || -input.detail || 0;
                movement = -Math.max(-1, Math.min(1, delta)) * (parseFloat(layout.css("font-size")) || 14) * 2;
            }
            if (isFinite(movement) && movement !== 0) {
                list.trigger("scroll", {top: Math.max(0, list.aciScrollBar("container").scrollTop() + movement)});
            }
            event.preventDefault();
            event.stopPropagation();
            return false;
        });
    }

    function careerEpoch(d) {
        return d.Former ? d.FormerEpoch : d.Memorial ? d.MemorialEpoch : d.PersonalDetails && d.PersonalDetails.Epoch;
    }

    function careerTargetCurrent(owner, target) {
        var ds = owner.mDataSource, brother = ds && ds.getSelectedBrother(), d = brother && brother.dossier;
        return target && brother && d && owner.mDCDActive && owner.mDCDPanel === target.Panel && owner.mDCDPanel.is(":visible") &&
            ds === target.DataSource && ds.mSQHandle === target.Handle && d === target.Dossier &&
            brother.id === target.EntityID && d.UID === target.UID && careerEpoch(d) === target.Epoch;
    }

    function focusCareerTarget(owner) {
        var target = owner.mDCDCareerTarget;
        if (!target || !owner.mDCDList || owner.mDCDPendingScroll !== null) return;
        if (!careerTargetCurrent(owner, target)) { owner.mDCDCareerTarget = null; return; }
        var viewport = owner.mDCDList.aciScrollBar("container"), entry = owner.mDCDPanel.find('[data-history-index="' + target.Index + '"]');
        if (!entry.length) { owner.mDCDCareerTarget = null; return; }
        if (!(viewport[0].clientHeight > 0)) return;
        var position = entry.offset(), origin = viewport.offset();
        if (position && origin && isFinite(position.top) && isFinite(origin.top))
            owner.mDCDList.trigger("scroll", {top: Math.max(0, viewport.scrollTop() + position.top - origin.top - 8)});
        entry.focus();
        owner.mDCDCareerTarget = null;
    }

    function openTurningPoint(owner, d, point, element, binding) {
        var ds = owner.mDataSource, brother = ds && ds.getSelectedBrother(), index = point.HistoryIndex;
        if (!careerTargetCurrent(owner, binding) ||
            !jQuery.contains(document.documentElement, element[0]) || !brother || brother.dossier !== d ||
            typeof index !== "number" || index < 0 || index !== Math.floor(index) || !d.History || index >= d.History.length ||
            !d.History[index] || d.History[index].Type !== point.Kind) return;
        owner.mDCDFilters[d.UID] = "all";
        owner.mDCDCareerTarget = {Dossier: d, UID: d.UID, Epoch: careerEpoch(d), Index: index,
            DataSource: ds, Handle: ds.mSQHandle, EntityID: brother.id, Panel: owner.mDCDPanel};
        changeMode(owner, "chronicle");
        // changeMode normally focuses the filter toolbar. A deliberate career
        // jump instead leaves keyboard focus on the highlighted memory.
        var opened = owner.mDCDPanel.find('[data-history-index="' + index + '"]');
        if (opened.length && opened.hasClass("is-career-target") && owner.mDCDList.aciScrollBar("container")[0].clientHeight > 0) opened.focus();
    }

    function renderTurningPoints(owner, parent, d) {
        var offered = d.PersonalDetails && d.PersonalDetails.TurningPoints;
        if (!Array.isArray(offered)) return;
        var card = $("<div class='dcd-turning-points' />").appendTo(parent);
        personalHeading(card, "Career turning points");
        // Pin the rendered evidence before a click: a reused projection must
        // not acquire a new actor, campaign epoch or backend handle implicitly.
        var ds = owner.mDataSource, brother = ds && ds.getSelectedBrother();
        var binding = {Dossier: d, UID: d.UID, Epoch: careerEpoch(d), DataSource: ds,
            Handle: ds && ds.mSQHandle, EntityID: brother && brother.id, Panel: owner.mDCDPanel};
        var shown = 0, links = 0;
        offered.slice(0, 5).forEach(function (point) {
            if (!point || typeof point.Title !== "string" || typeof point.Text !== "string") return;
            var index = point.HistoryIndex, linked = typeof index === "number" && index >= 0 && index === Math.floor(index) &&
                d.History && index < d.History.length && d.History[index] && d.History[index].Type === point.Kind &&
                d.History[index].Type !== "tracking_started";
            var row = $("<div class='dcd-turning-point' />").toggleClass("is-linked", !!linked).appendTo(card);
            var heading = $("<div class='dcd-turning-point-heading' />").appendTo(row);
            var day = point.Day === null || point.Day === undefined ? "Date unknown" : "Day " + point.Day;
            $("<span class='dcd-turning-point-day' />").text(day).appendTo(heading);
            $("<span class='dcd-turning-point-title font-color-title' />").text(point.Title).appendTo(heading);
            $("<div class='dcd-turning-point-text' />").text(point.Text).appendTo(row);
            if (linked) {
                links++;
                row.attr("tabindex", "0").attr("role", "button").attr("aria-label", point.Title + ", " + day + ". Open this memory in the Chronicle.");
                row.on("click.dcd", function () { openTurningPoint(owner, d, point, row, binding); });
                row.on("keydown.dcd", function (event) {
                    if (event.which === 13 || event.which === 32) {
                        event.preventDefault(); event.stopPropagation(); row.trigger("click");
                    }
                });
            }
            shown++;
        });
        if (!shown) $("<div class='dcd-personal-muted' />").text("No major turning points have been recorded yet.").appendTo(card);
        else if (links) $("<div class='dcd-career-hint dcd-personal-muted' />").text("Select a memory to read its Chronicle entry.").appendTo(card);
    }

    function renderOverview(owner, parent, d, brother) {
        var summary = $("<div class='dcd-summary' />").appendTo(parent);
        if (frozen(d)) {
            var fallen = $("<div class='dcd-fallen' />").appendTo(summary);
            $("<div class='dcd-heading' />").text(d.Name + (d.Title ? " " + d.Title : "")).appendTo(fallen);
            if (d.Former) {
                $("<div class='dcd-death-line' />").text("Dismissed — Day " + d.Departure.Day).appendTo(fallen);
                if (d.Departure.Reason) $("<div class='dcd-departure-reason' />").text("“" + d.Departure.Reason + "”").appendTo(fallen);
            } else $("<div class='dcd-death-line' />").text((d.Death.Kind === "missing" ? "Missing — Day " : "Fallen — Day ") + d.Death.Day).appendTo(fallen);
        }
        var identity = $("<div class='dcd-introduction' />").appendTo(summary);
        // Provenance stays in the structured API; the character page tells his story.
        $("<div class='dcd-background dcd-identity dcd-heading title-font-normal font-color-title' />").text(d.Background.replace(/^Background:\s*/, "")).appendTo(identity);
        if (d.Summary) $("<div class='dcd-biography text-font-normal' />").text(d.Summary).appendTo(summary);
        var career = $("<div class='dcd-career text-font-normal' />").appendTo(summary);
        var block = $("<div class='dcd-career-block' />").appendTo(career);
        var table = $("<table class='dcd-counters' />").appendTo(block);
        var c = d.Counters;
        [[
            ["battles", "Battles", c.battles, "ui/icons/icon_contract_swords.png"],
            ["victories", "Victories", c.victories, "ui/icons/ambition.png"],
            ["retreats", "Retreats", c.retreats, "ui/skin/icon_retreat.png"]
        ], [
            ["kills", "Kills", c.kills, "ui/icons/kills.png"],
            ["injuries", "Injuries", c.injuries, "ui/icons/days_wounded.png"],
            ["days", "Days", d.DaysWithCompany, null]
        ]].forEach(function (values) {
            var row = $("<tr />").appendTo(table);
            values.forEach(function (value) {
                counter(owner, $("<td />").appendTo(row), d, brother, value[0], value[1], value[2], value[3], false);
            });
        });
        // Upkeep is current native actor data, never a frozen memorial expense.
        if (!frozen(d) && d.CurrentUpkeep) {
            block.addClass("has-upkeep");
            var upkeep = $("<div class='dcd-upkeep' />").appendTo(block);
            counter(owner, upkeep, d, brother, "daily_wage", "Crowns", d.CurrentUpkeep.DailyWage, "ui/icons/asset_daily_money.png", true);
            counter(owner, upkeep, d, brother, "daily_provisions", "Provisions", d.CurrentUpkeep.DailyProvisions, "ui/icons/asset_daily_food.png", true);
        }
        renderActiveDistinction(owner, parent, d);
        var bonus = $("<div class='dcd-bonus-card' />").appendTo(parent);
        renderBonuses(bonus, d, true);
        keyboardButton($("<div class='dcd-distinction-action-slot' />").appendTo(bonus).createTextButton("Inspect bonuses", function () {
            changeMode(owner, "details", "bonuses");
        }, "dcd-note-button", 2));
        var milestones = $("<div class='dcd-milestones' />").appendTo(parent);
        $("<div class='dcd-heading title-font-normal font-color-title' />").text("MILESTONES").appendTo(milestones);
        var badges = $("<div class='dcd-badges text-font-small' />").appendTo(milestones);
        (d.DisplayMilestones || d.MilestoneList || []).forEach(function (m) {
            var medal = $("<div class='dcd-medal' tabindex='0' role='button' />").attr("aria-label", m.Name + ", inspect distinction").attr("data-milestone", m.ID).appendTo(badges);
            $("<img class='dcd-medal-hover' alt='' />").attr("src", Path.GFX + "ui/perks/selection_frame.png").appendTo(medal);
            $("<img class='dcd-medal-image' />").attr("src", Path.GFX + m.Icon).attr("alt", m.Name).appendTo(medal);
            var tooltip = tooltipIdentity(d, brother, "Milestone");
            tooltip.milestoneId = m.ID;
            bindDossierTooltip(owner, medal, tooltip);
            medal.on("click.dcd", function () { changeMode(owner, "details", "distinctions", m.ID); });
            medal.on("keydown.dcd", function (event) {
                if (event.which === 13 || event.which === 32) {
                    event.preventDefault();
                    changeMode(owner, "details", "distinctions", m.ID);
                }
            });
        });
        if (!badges.children().length) badges.text(frozen(d) ? "No distinctions were recorded during his service." : "His story is still beginning.");
        var details = $("<div class='dcd-details' />").appendTo(parent);
        if (d.NotableKill && (!d.Summary || d.Summary.indexOf(d.NotableKill.enemy) === -1))
            $("<div class='dcd-detail' />").text("Strongest opponent: " + d.NotableKill.enemy).appendTo(details);
        var injuries = d.CurrentPermanentInjuries;
        if (injuries.length) $("<div class='dcd-detail' />").text("Lasting injuries: " + injuries.join(", ")).appendTo(details);
        renderTurningPoints(owner, parent, d);
        var records = $("<div class='dcd-overview-records' />").appendTo(parent);
        renderPersonalDetails(owner, records, d, {section: "records"});
    }

    function render(owner) {
        closeNoteDialog(owner);
        layoutDossierEntry(owner);
        owner.mDCDDistinctionGeneration = (owner.mDCDDistinctionGeneration || 0) + 1;
        owner.mDCDDistinctionOperation = null;
        owner.mDCDEpithetGeneration = (owner.mDCDEpithetGeneration || 0) + 1;
        owner.mDCDEpithetOperation = null;
        var brother = owner.mDataSource.getSelectedBrother();
        var d = brother && brother.dossier;
        if (owner.mDCDButton) enableDossierButton(owner.mDCDButton, !!d).attr("aria-pressed", String(!!owner.mDCDActive));
        if (!owner.mDCDActive) return;
        clearChronicle(owner);
        hideDossierTooltips(owner, true);
        owner.mDCDPanel.empty();
        if (!d) { clearVisibleHonours(owner); $("<div class='dcd-empty' />").text("Dossier unavailable").appendTo(owner.mDCDPanel); return; }
        var state = personalState(owner, d);
        if (owner.mDCDHonoursNoticeState && owner.mDCDHonoursNoticeState !== state) clearVisibleHonours(owner);
        var page = owner.mDCDPage || (state.mode === "chronicle" ? "chronicle" : "overview");
        if (owner.mDCDCareerTarget && (!careerTargetCurrent(owner, owner.mDCDCareerTarget) ||
            page !== "chronicle" || (owner.mDCDFilters[d.UID] || "all") !== "all")) owner.mDCDCareerTarget = null;
        owner.mDCDPage = page;
        if (page === "chronicle") state.mode = "chronicle";
        else if (state.mode === "chronicle") state.mode = "overview";
        if (page !== "overview" || state.mode === "details") clearVisibleHonours(owner);
        var body = $("<div class='dcd-body' />").appendTo(owner.mDCDPanel);
        // Independent native text buttons: never join the header's tab-button group.
        var nav = $("<div class='dcd-page-nav' role='tablist' aria-label='Dossier pages' />").appendTo(body);
        [["overview", "Overview"], ["chronicle", "Chronicle"]].forEach(function (option) {
            var button = keyboardButton($("<div class='dcd-page-slot' />").appendTo(nav).createTextButton(option[1], function () {
                changeMode(owner, option[0]);
                owner.mDCDPanel.find('[data-page="' + option[0] + '"]').focus();
            }, "dcd-page-button", 2));
            button.attr("data-page", option[0]).attr("role", "tab").attr("aria-selected", String(page === option[0])).toggleClass("is-active", page === option[0]);
        });
        nav.on("keydown.dcd", function (event) {
            if (event.which === 37 || event.which === 39) {
                event.preventDefault();
                var next = page === "overview" ? "chronicle" : "overview";
                changeMode(owner, next);
                owner.mDCDPanel.find('[data-page="' + next + '"]').focus();
            }
        });
        var shell = $("<div class='dcd-chronicle-shell' />").toggleClass("is-overview", page === "overview").appendTo(body);
        var heading = $("<div class='dcd-chronicle-heading title-font-normal font-color-title' />").text(state.mode === "details" ? "DISTINCTION RECORD" : page === "overview" ? "COMPANY RECORD" : "CHRONICLE").appendTo(shell);
        $("<span class='dcd-scroll-hint text-font-small' />").appendTo(heading);
        var filter = owner.mDCDFilters[d.UID] || "all", shown = 0;
        var options = state.mode === "details" ? [["back", "Back"], ["distinctions", "Distinctions"], ["bonuses", "Bonuses"], ["records", "Records"]] :
            page === "chronicle" ? [["all", "All"], ["battles", "Battles"], ["injuries", "Injuries"], ["events", "Events"], ["milestones", "Milestones"], ["notes", "Notes"]] : [];
        var filters = $("<div class='dcd-filters' />").appendTo(shell);
        options.forEach(function (option) {
            var button = keyboardButton($("<div class='dcd-filter-slot' />").appendTo(filters).createTextButton(option[1], function () {
                if (option[0] === "back") { changeMode(owner, "overview"); return; }
                if (state.mode === "details") { if (state.section !== option[0]) changeMode(owner, "details", option[0]); return; }
                if (filter === option[0]) return;
                owner.mDCDFilters[d.UID] = option[0]; render(owner);
                owner.mDCDPanel.find('[data-filter="' + option[0] + '"]').focus();
            }, "dcd-filter", 2));
            var active = state.mode === "details" ? state.section === option[0] : filter === option[0];
            button.attr("data-filter", option[0]).attr("aria-pressed", String(active)).toggleClass("is-active", active);
        });
        if (!options.length) filters.remove();
        var layout = $("<div class='dcd-chronicle text-font-normal' />").toggleClass("dcd-overview", page === "overview").appendTo(shell);
        owner.mDCDList = layout.createList(14, null, true);
        var content = owner.mDCDList.findListScrollContainer();
        if (state.notice) $("<div class='dcd-personal-notice dcd-personal-muted' role='status' aria-live='polite' />").text(state.notice).appendTo(content);
        if (state.mode === "details") renderPersonalDetails(owner, content, d, state);
        else if (page === "overview") renderOverview(owner, content, d, brother);
        else if (filter === "notes") renderPersonalDetails(owner, content, d, {section: "notes"});
        else {
            var entries = (d.History || []).map(function (entry, index) { return {entry: entry, index: index}; });
            if (filter === "all") {
                var personal = d.PersonalDetails;
                if (personal && !frozen(d)) {
                    var add = keyboardButton($("<div class='dcd-note-add-slot' />").appendTo(content).createTextButton("Add note", function () { openNoteDialog(owner, "add", null); }, "dcd-note-button", 2));
                    enableDossierButton(add, personal.Notes.length < personal.NoteLimit);
                }
                (personal && personal.Notes || []).forEach(function (note, index) {
                    entries.push({entry: {Type: "captains_note", Day: note.Day, Category: "notes", Data: {}, Note: note}, index: entries.length + index});
                });
            }
            entries.sort(function (a, b) {
                var dayA = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(a.entry.Type) ? -1 : a.entry.Day;
                var dayB = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(b.entry.Type) ? -1 : b.entry.Day;
                return dayB - dayA || b.index - a.index;
            });
            var day, group = null;
            entries.forEach(function (item) {
                var entry = item.entry;
                if (entry.Type === "tracking_started") return;
                var category = entry.Category || (entry.Type === "milestone" ? "milestones" : /injury/.test(entry.Type) ? "injuries" : /kill|battle|victory|retreat/.test(entry.Type) ? "battles" : "events");
                if (filter !== "all" && category !== filter && (!entry.Categories || entry.Categories.indexOf(filter) === -1)) return;
                shown++;
                var viewDay = /^(existing_permanent_injury|unrecorded_permanent_injury)$/.test(entry.Type) ? null : entry.Day;
                if (!group || viewDay !== day) {
                    day = viewDay;
                    group = $("<div class='dcd-day-group' />").appendTo(content);
                    $("<div class='dcd-day font-color-title' />").text(day === null ? "Earlier days" : "Day " + day).appendTo(group);
                }
                if (entry.Note) renderCaptainNote(owner, group, d, entry.Note);
                else {
                    if (entry.Data && entry.Data.title) $("<div class='dcd-entry-title font-color-title' />").text(entry.Data.title).appendTo(group);
                    var memory = $("<div class='dcd-entry' />").attr("data-history-index", item.index).text(describe(entry)).appendTo(group);
                    if (owner.mDCDCareerTarget && owner.mDCDCareerTarget.Index === item.index)
                        memory.addClass("is-career-target").attr("tabindex", "-1");
                }
            });
            if (!shown) $("<div class='dcd-empty' />").text("No entries in this part of his story yet.").appendTo(content);
        }
        heading.find(".dcd-scroll-hint").text(page === "chronicle" && filter !== "notes" && shown ? shown + (shown === 1 ? " memory" : " memories") + " · newest first" : "");
        owner.mDCDUID = d.UID;
        owner.mDCDScrollKey = (d.Former ? "former:" : d.Memorial ? "memorial:" : "living:") + d.UID + ":" +
            (state.mode === "details" ? "overview:details:" + state.section + (state.section === "distinctions" ? ":" + state.milestone : "") : page === "overview" ? "overview" : "chronicle:" + filter);
        owner.mDCDPendingScroll = owner.mDCDPositions[owner.mDCDScrollKey] || 0;
        owner.mDCDList.on("scroll.dcd", function () { rememberScroll(owner); });
        owner.mDCDList.on("update.dcd", function () {
            if (owner.mDCDPendingScroll !== null && owner.mDCDList.aciScrollBar("container")[0].clientHeight > 0) {
                var top = owner.mDCDPendingScroll;
                owner.mDCDPendingScroll = null;
                owner.mDCDList.trigger("scroll", {top: top});
            }
            focusCareerTarget(owner);
        });
        bindWheel(owner.mDCDList, layout);
        owner.mDCDList.trigger("update", true);
    }

    // The native Dismiss popup still owns compensation, Cancel and teardown.
    // Only a popup with a captured dossier target routes to the owned endpoint.
    if (typeof CharacterScreenLeftPanelHeaderModule !== "undefined" && typeof CharacterScreenDatasource !== "undefined") {
        var dismissHeader = CharacterScreenLeftPanelHeaderModule.prototype;
        var dismissContent = dismissHeader.createDismissDialogContent;
        var dismissDS = CharacterScreenDatasource.prototype;
        var nativeDismiss = dismissDS.notifyBackendDismissCharacter, popupVisible = dismissDS.notifyBackendPopupDialogIsVisible;
        var resetDismissDS = dismissDS.reset, destroyDismissHeader = dismissHeader.destroyDIV;
        releaseDismissal = function (ds, header) {
            if (!ds) return;
            var draft = ds.mDCDDismissDraft;
            if (header && draft && draft.header !== header) return;
            ds.mDCDDismissOperation = null;
            if (!draft) return;
            ds.mDCDDismissDraft = null;
            if (draft.header.mCurrentPopupDialog === draft.popup) {
                draft.header.mCurrentPopupDialog = null;
                draft.popup.off("keydown.dcd-dismiss").destroyPopupDialog();
                if (ds.mSQHandle !== null && ds.mSQHandle === draft.handle) ds.notifyBackendPopupDialogIsVisible(false);
                else ds.mIsPopupOpen = false;
            }
        };
        dismissDS.reset = function () { releaseDismissal(this); return resetDismissDS.apply(this, arguments); };
        dismissHeader.destroyDIV = function () { releaseDismissal(this.mDataSource, this); return destroyDismissHeader.apply(this, arguments); };
        function dismissalText(text) {
            return typeof text === "string" && !text.replace(/^\s+|\s+$/g, "").length && !/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(text) ?
                {Text: "", Bytes: 0} : noteText(text, 120);
        }
        function dismissalCurrent(ds, draft) {
            var brother = ds.getSelectedBrother(), d = brother && brother.dossier;
            return ds.mDCDDismissDraft === draft && ds.mSQHandle === draft.handle && draft.header.mCurrentPopupDialog === draft.popup &&
                draft.header.mContainer === draft.container && draft.popup.is(":visible") && brother === draft.brother && d === draft.dossier &&
                d && !frozen(d) && brother.id === draft.entityId && d.UID === draft.uid && d.PersonalDetails && d.PersonalDetails.Epoch === draft.epoch;
        }
        function validateDismissal(ds, draft) {
            if (!dismissalCurrent(ds, draft)) return null;
            var value = dismissalText(draft.input.getInputText()), valid = !draft.sent && !draft.composing && !value.Error;
            enableDossierButton(draft.popup.findPopupDialogOkButton(), valid);
            draft.message.text(value.Error || (dismissalCurrent(ds, draft) ? "Optional · up to 120 UTF-8 bytes" : "The selected brother changed. Close and reopen Dismiss."));
            return valid ? value : null;
        }
        dismissHeader.createDismissDialogContent = function (popup) {
            var ds = this.mDataSource; ds.mDCDDismissDraft = null; ds.mDCDDismissOperation = null;
            var result = dismissContent.apply(this, arguments), brother = ds.getSelectedBrother(), d = brother && brother.dossier;
            if (!result || !d || frozen(d) || !d.PersonalDetails || typeof d.PersonalDetails.Epoch !== "number") return result;
            if (this.mDCDDismissNotice) {this.mDCDDismissNotice.remove();this.mDCDDismissNotice = null;}
            var draft = ds.mDCDDismissDraft = {header: this, popup: popup, container: this.mContainer, handle: ds.mSQHandle,
                brother: brother, dossier: d, entityId: brother.id, uid: d.UID, epoch: d.PersonalDetails.Epoch, composing: false, sent: false};
            ds.mDCDDismissOperation = null;
            popup.findPopupDialog().addClass("dcd-dismiss-popup").attr("role", "dialog").attr("aria-modal", "true").attr("aria-label", "Dismiss brother");
            var nativeCharacter = brother[CharacterScreenIdentifier.Entity.Character.Key];
            var displayName = nativeCharacter[CharacterScreenIdentifier.Entity.Character.Name];
            if (typeof displayName !== "string") displayName = d.Name;
            // Native content embeds the name as HTML and duplicates it inside
            // the explanation. Keep the owned caption plain and its warning
            // bounded so a long/modded name cannot crowd the new reason field.
            result.find(".title-label").text((nativeCharacter.dailyMoneyCost === 0 ? "Really free " : "Really dismiss ") + displayName + "?")
                .attr("title", displayName);
            result.children(".label").text("This brother will permanently leave the company and place his current equipment in the stash.");
            var reason = $("<div class='dcd-dismiss-reason' />").appendTo(result);
            $("<div class='text-font-medium font-color-title' />").text("Reason for dismissal (optional)").appendTo(reason);
            draft.input = $("<div class='dcd-note-input-slot' />").appendTo(reason).createInput("", 0, 120, 1, function () {}, "dcd-note-input");
            draft.input.attr("aria-label", "Reason for dismissal").off("keydown.input").off("keyup.input");
            draft.message = $("<div class='dcd-dismiss-message text-font-small' role='status' aria-live='polite' />").appendTo(reason);
            draft.input.on("input.dcd-dismiss change.dcd-dismiss", function () {validateDismissal(ds, draft);});
            draft.input.on("compositionstart.dcd-dismiss", function () {draft.composing = true;validateDismissal(ds, draft);});
            draft.input.on("compositionend.dcd-dismiss", function () {draft.composing = false;validateDismissal(ds, draft);});
            draft.input.on("keydown.dcd-dismiss", function (event) {
                var nativeEvent = event.originalEvent || event, code = event.which || event.keyCode;
                draft.compositionKey = draft.composing || nativeEvent.isComposing || code === 229 ? code : null;
            });
            draft.input.on("keyup.dcd-dismiss", function (event) {
                var nativeEvent = event.originalEvent || event, code = event.which || event.keyCode;
                var composing = draft.composing || nativeEvent.isComposing || code === 229 || draft.compositionKey === code || draft.compositionKey === 229;
                draft.compositionKey = null;
                if (code === 13 || code === 27) {
                    if (composing) {event.preventDefault();event.stopPropagation();return;}
                    if (code === 13) {event.preventDefault();event.stopPropagation();if (validateDismissal(ds, draft)) popup.findPopupDialogOkButton().trigger("click");}
                }
            });
            draft.input.on("paste.dcd-dismiss", function (event) {
                var clipboard = (event.originalEvent || event).clipboardData;
                if (clipboard && dismissalText(clipboard.getData("text/plain")).Error) {event.preventDefault();draft.message.text("Use one brief paragraph, up to 120 UTF-8 bytes.");}
            });
            keyboardButton(popup.findPopupDialogOkButton()); keyboardButton(popup.findPopupDialogCancelButton());
            var checkbox = result.find(".compensation-checkbox").attr("tabindex", "0").attr("aria-label", "Pay compensation");
            // Installed iCheck owns Space keydown and its native ifChecked/
            // ifUnchecked callbacks. A second toggle would undo compensation.
            popup.on("keydown.dcd-dismiss", function (event) {
                if (event.which !== 9) return;
                var controls = [draft.input, checkbox, popup.findPopupDialogOkButton(), popup.findPopupDialogCancelButton()].filter(function (control) {return control.length && control.attr("tabindex") !== "-1";});
                var index = -1; controls.forEach(function (control, i) {if (control[0] === document.activeElement) index = i;});
                if (controls.length) {event.preventDefault();controls[index < 0 ? event.shiftKey ? controls.length - 1 : 0 : (index + (event.shiftKey ? controls.length - 1 : 1)) % controls.length].focus();}
            });
            validateDismissal(ds, draft);
            // Native caller appends this content after the helper returns.
            if (typeof setTimeout === "function") setTimeout(function () {if (dismissalCurrent(ds, draft)) draft.input.focus();}, 0);
            return result;
        };
        dismissDS.notifyBackendDismissCharacter = function (compensation) {
            var draft = this.mDCDDismissDraft;
            if (!draft) return nativeDismiss.apply(this, arguments);
            var value = validateDismissal(this, draft);
            if (!value) return;
            var ds = this; draft.sent = true; ds.mDCDDismissOperation = draft;
            SQ.call(draft.handle, "onDCDDismissCharacter", {entityId: draft.entityId, dossierUID: draft.uid, epoch: draft.epoch,
                reason: value.Text, compensationSelected: compensation === true}, function (response) {
                if (ds.mDCDDismissOperation !== draft) return;
                ds.mDCDDismissOperation = null;
                var brother = ds.getSelectedBrother(), d = brother && brother.dossier;
                if (ds.mSQHandle !== draft.handle || draft.header.mContainer !== draft.container ||
                    !draft.container || !draft.container.is(":visible") || !d || brother.id !== draft.entityId || d.UID !== draft.uid ||
                    !d.PersonalDetails || d.PersonalDetails.Epoch !== draft.epoch) return;
                if (response && response.Success === false) {
                    draft.header.mDCDDismissNotice = $("<div class='dcd-dismiss-notice text-font-small' role='alert' />").text(response.Message || "Dismissal could not be confirmed. Reopen Dismiss to review.").appendTo(draft.container);
                }
            });
        };
        dismissDS.notifyBackendPopupDialogIsVisible = function (visible) {
            if (!visible && this.mDCDDismissDraft) {
                var draft = this.mDCDDismissDraft; this.mDCDDismissDraft = null;
                draft.popup.off("keydown.dcd-dismiss");
                if (draft.header.mDismissButton && draft.header.mDismissButton.is(":visible")) draft.header.mDismissButton.focus();
            }
            return popupVisible.apply(this, arguments);
        };
    }

    // A second host can mount the same renderer without a live actor or native
    // inventory/perk modules. This is internal UI plumbing, not a public mod API.
    window.DCDView = {
        mount: function (panel, snapshot, state) {
            var owner = {mDCDPanel: panel, mDCDButton: null, mDCDActive: true,
                mDCDPositions: state.positions, mDCDFilters: state.filters, mDCDModes: state.modes || (state.modes = {}),
                mDCDList: null, mDCDPendingScroll: null,
                mDCDPage: state.page || "overview", mDCDSharedState: state,
                mDataSource: {getSelectedBrother: function () {return {dossier: snapshot};}}};
            render(owner); return owner;
        },
        destroy: function (owner) {owner.mDCDCareerTarget = null; closeNoteDialog(owner); clearChronicle(owner); hideDossierTooltips(owner, true); owner.mDCDPanel.empty();}
    };

    function closeDossier(owner) {
        owner.mDCDCareerTarget = null;
        clearVisibleHonours(owner);
        closeNoteDialog(owner);
        owner.mDCDEpithetGeneration = (owner.mDCDEpithetGeneration || 0) + 1;
        owner.mDCDEpithetOperation = null;
        owner.mDCDDistinctionGeneration = (owner.mDCDDistinctionGeneration || 0) + 1;
        owner.mDCDDistinctionOperation = null;
        if (owner.mDCDPanel) { hideDossierTooltips(owner, false); owner.mDCDActive = false; owner.mDCDPanel.hide(); }
        if (owner.mDCDButton) owner.mDCDButton.attr("aria-pressed", "false").removeClass("is-selected");
    }

    function openDossier(owner) {
        var brother = owner.mDataSource.getSelectedBrother();
        if (!brother || !brother.dossier || !owner.mDCDPanel || owner.mDataSource.mIsPopupOpen || $(".popup-dialog").length) return;
        owner.mDCDActive = true;
        // Known character-screen panels only. Unknown mod-owned DOM is never
        // hidden by guessing class names; its own tab click closes Dossier.
        ["mInventoryModule", "mPerksModule", "mProfessionsModule", "mProfessionModule", "mProfessionListModule"].forEach(function (key) {
            var module = owner[key];
            if (module && typeof module.hide === "function") module.hide();
        });
        owner.mHeaderModule.mContainer.find(".buttons-container .l-button").each(function () {
            $(this).children().removeClass("is-selected");
        });
        if (owner.mDCDButton) owner.mDCDButton.addClass("is-selected");
        owner.mDCDPanel.show(); render(owner);
    }

    function entryGap(width, intervals, required, margin) {
        var cursor = margin, gaps = [];
        intervals.sort(function (a, b) { return a[0] - b[0]; });
        intervals.forEach(function (interval) {
            if (interval[0] - margin - cursor >= required) gaps.push([cursor, interval[0] - margin]);
            cursor = Math.max(cursor, interval[1] + margin);
        });
        if (width - margin - cursor >= required) gaps.push([cursor, width - margin]);
        // Prefer a trailing slot, preserving the familiar Stash | Perks order.
        return gaps.length ? gaps[gaps.length - 1][0] : null;
    }

    function layoutDossierEntry(owner) {
        if (!owner.mDCDLayout || !owner.mHeaderModule || !owner.mHeaderModule.mContainer) return;
        var header = owner.mHeaderModule.mContainer, element = header[0];
        if (!header.is(":visible") || !element || typeof element.getBoundingClientRect !== "function") return;
        var rect = element.getBoundingClientRect(), width = rect.right - rect.left;
        if (!(width > 0)) return;
        var rem = parseFloat($(document.documentElement).css("font-size")) || 10;
        var intervals = [], middle = header.find(".buttons-container.is-middle");
        header.find(".buttons-container .l-button").each(function () {
            if (!$(this).is(":visible") || typeof this.getBoundingClientRect !== "function") return;
            var button = this.getBoundingClientRect();
            if (button.right > rect.left && button.left < rect.right)
                intervals.push([Math.max(0, button.left - rect.left), Math.min(width, button.right - rect.left)]);
        });
        // UI mods may inject buttons without a native l-button wrapper.
        header.find(".ui-control, button, [role='button']").each(function () {
            if (owner.mDCDButton && this === owner.mDCDButton[0] || !$(this).is(":visible") ||
                typeof this.getBoundingClientRect !== "function") return;
            var button = this.getBoundingClientRect();
            if (button.right > button.left && button.right > rect.left && button.left < rect.right)
                intervals.push([Math.max(0, button.left - rect.left), Math.min(width, button.right - rect.left)]);
        });
        // Also account for controls injected directly into custom headers.
        header.children().each(function () {
            if (this === owner.mDCDLayout[0] || $(this).hasClass("buttons-container") || !$(this).is(":visible") ||
                typeof this.getBoundingClientRect !== "function") return;
            var child = this.getBoundingClientRect();
            if (child.right > child.left) intervals.push([Math.max(0, child.left - rect.left), Math.min(width, child.right - rect.left)]);
        });
        var size = 12.8 * rem, left = entryGap(width, intervals.slice(), size, .4 * rem), compact = false;
        if (left === null) { size = 4.3 * rem; left = entryGap(width, intervals.slice(), size, .4 * rem); compact = true; }
        owner.mDCDHeaderFallback = left === null;
        if (left === null) { owner.mDCDLayout.hide(); return; }
        // Read a native row's top rather than forcing another mod's header height.
        var row = middle[0] && typeof middle[0].getBoundingClientRect === "function" ? middle[0].getBoundingClientRect() : null;
        owner.mDCDLayout.css({left: left + "px", width: size + "px", top: row ? row.top - rect.top + "px" : ".8rem"})
            .toggleClass("is-compact", compact).show();
    }

    function queueEntryLayout(owner) {
        layoutDossierEntry(owner);
        if (typeof setTimeout !== "function") return;
        var container = owner.mContainer;
        [0, 100, 300].forEach(function (delay) { setTimeout(function () {
            if (owner.mContainer === container && owner.mDCDLayout) layoutDossierEntry(owner);
        }, delay); });
    }

    function shortcutEditable(target) {
        if (!target) return false;
        var element = $(target);
        return element.is("input") || element.is("textarea") || element.is("select") ||
            element.attr("contenteditable") === "true" || element.closest("[contenteditable]").length > 0;
    }

    proto.registerModules = function () {
        register.apply(this, arguments);
        var owner = this, header = this.mHeaderModule.mContainer;
        header.addClass("dcd-header");
        this.mDCDActive = false;
        this.mDCDPositions = {};
        this.mDCDFilters = {};
        this.mDCDModes = {};
        this.mDCDPage = "overview";
        this.mDCDList = null;
        this.mDCDPendingScroll = null;
        this.mDCDLayout = $("<div class='dcd-entry-slot' />").hide().appendTo(header);
        this.mDCDButton = keyboardButton(this.mDCDLayout.createTabTextButton("Dossier", function () { openDossier(owner); }, "dcd-entry-button", "dcd-dossier-only", 7));
        this.mDCDButton.attr("aria-label", "Dossier · Alt+D").attr("title", "Dossier · Alt+D");
        bindDossierTooltip(this, this.mDCDButton, {contentType: "msu-generic", modId: "mod_dynamic_character_dossier", elementId: "DossierEntry"});
        $("<img class='dcd-entry-icon' alt='' />").attr("src", Path.GFX + "ui/icons/contract_scroll.png").appendTo(this.mDCDButton);
        this.mDCDPanel = $("<div class='dcd-panel' />").hide().appendTo(this.mContainer);
        this.mDCDListener = function () { render(owner); };
        this.mDCDUpdateListener = function (dataSource, brother) {
            if (!brother || dataSource.isSelectedBrother(brother)) render(owner);
        };
        this.mDataSource.addListener(CharacterScreenDatasourceIdentifier.Brother.Selected, this.mDCDListener);
        this.mDataSource.addListener(CharacterScreenDatasourceIdentifier.Brother.Updated, this.mDCDUpdateListener);
        this.mDCDShortcut = function (event) {
            var input = event.originalEvent || event;
            if (!event.altKey || event.ctrlKey || event.metaKey || event.shiftKey || (event.which || event.keyCode) !== 68 ||
                input.isComposing || input.repeat || !owner.mContainer || !owner.mContainer.is(":visible") ||
                owner.mDataSource.mIsPopupOpen || $(".popup-dialog").length || shortcutEditable(event.target)) return;
            event.preventDefault(); event.stopPropagation(); openDossier(owner);
            if (owner.mDCDActive) owner.mDCDPanel.find('[data-page="' + owner.mDCDPage + '"]').focus();
        };
        $(document).on("keydown.dcd-entry", this.mDCDShortcut);
        this.mDCDResize = function () { queueEntryLayout(owner); };
        $(window).on("resize.dcd-entry", this.mDCDResize);
        // Additional mod tabs keep their callbacks. Closing our pane on a
        // foreign tab click prevents it from covering their newly shown panel.
        this.mDCDHeaderClick = function (event) {
            // Measure and observe the same controls, including a custom tab
            // without the native l-button wrapper. Our own entry stays open.
            if (owner.mDCDLayout && jQuery.contains(owner.mDCDLayout[0], event.target)) return;
            if ($(event.target).closest(".l-button, .ui-control, button, [role='button']").length) closeDossier(owner);
        };
        header.on("click.dcd-entry", this.mDCDHeaderClick);
        queueEntryLayout(this);
        render(this);
    };
    proto.switchToInventory = function () {
        closeDossier(this);
        return inventory.apply(this, arguments);
    };
    proto.switchToPerks = function () {
        closeDossier(this);
        return perks.apply(this, arguments);
    };
    ["switchToProfessions", "switchToProfession"].forEach(function (name) {
        var original = proto[name];
        if (typeof original === "function") proto[name] = function () {
            closeDossier(this);
            return original.apply(this, arguments);
        };
    });
    proto.unregisterModules = function () {
        closeDossier(this);
        detach(this.mDataSource, CharacterScreenDatasourceIdentifier.Brother.Selected, this.mDCDListener);
        detach(this.mDataSource, CharacterScreenDatasourceIdentifier.Brother.Updated, this.mDCDUpdateListener);
        clearChronicle(this);
        hideDossierTooltips(this, true);
        if (this.mDCDShortcut) $(document).off("keydown.dcd-entry", this.mDCDShortcut);
        if (this.mDCDResize) $(window).off("resize.dcd-entry", this.mDCDResize);
        this.mHeaderModule.mContainer.off("click.dcd-entry", this.mDCDHeaderClick);
        if (this.mDCDButton) {
            delete tooltipBindings[this.mDCDButton.data("dcd-tooltip-token")];
            this.mDCDButton.removeData("dcd-tooltip-token").trigger("hide-tooltip").unbindTooltip();
        }
        this.mDCDPanel.remove(); this.mDCDLayout.remove();
        this.mHeaderModule.mContainer.removeClass("dcd-header");
        this.mDCDPanel = null; this.mDCDButton = null; this.mDCDListener = null; this.mDCDUpdateListener = null;
        this.mDCDShortcut = null; this.mDCDResize = null; this.mDCDHeaderClick = null;
        return unregister.apply(this, arguments);
    };
    // The native screen is retained while hidden; cancel our hover on its close.
    if (typeof CharacterScreen !== "undefined") {
        var showScreen = CharacterScreen.prototype.show;
        if (typeof showScreen === "function") CharacterScreen.prototype.show = function () {
            var result = showScreen.apply(this, arguments);
            if (this.mRightPanelModule) queueEntryLayout(this.mRightPanelModule);
            return result;
        };
        var hideScreen = CharacterScreen.prototype.hide;
        CharacterScreen.prototype.hide = function () {
            if (releaseDismissal) releaseDismissal(this.mDataSource);
            if (this.mRightPanelModule) {
                clearVisibleHonours(this.mRightPanelModule);
                closeNoteDialog(this.mRightPanelModule); this.mRightPanelModule.mDCDDistinctionOperation = null;
                this.mRightPanelModule.mDCDEpithetOperation = null;
                hideDossierTooltips(this.mRightPanelModule, false);
                if (this.mRightPanelModule.mDCDButton) this.mRightPanelModule.mDCDButton.trigger("hide-tooltip");
            }
            return hideScreen.apply(this, arguments);
        };
    }
    console.log("[DCD] UI_READY pseudo_tab=true");
}());
