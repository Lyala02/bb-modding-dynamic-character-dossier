/* Native dismissal popup extension. Installed once by the dossier renderer. */
window.DCDDismissal = function (view) {
    "use strict";
    var frozen = view.frozen, noteText = view.noteText;
    var keyboardButton = view.keyboardButton, enableDossierButton = view.enableButton;
    var releaseDismissal = null;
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
        var dismissalText = function (text) {
            return typeof text === "string" && !text.replace(/^\s+|\s+$/g, "").length && !/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(text) ?
                {Text: "", Bytes: 0} : noteText(text, 120);
        };
        var dismissalCurrent = function (ds, draft) {
            var brother = ds.getSelectedBrother(), d = brother && brother.dossier;
            return ds.mDCDDismissDraft === draft && ds.mSQHandle === draft.handle && draft.header.mCurrentPopupDialog === draft.popup &&
                draft.header.mContainer === draft.container && draft.popup.is(":visible") && brother === draft.brother && d === draft.dossier &&
                d && !frozen(d) && brother.id === draft.entityId && d.UID === draft.uid && d.PersonalDetails && d.PersonalDetails.Epoch === draft.epoch;
        };
        var validateDismissal = function (ds, draft) {
            if (!dismissalCurrent(ds, draft)) return null;
            var value = dismissalText(draft.input.getInputText()), valid = !draft.sent && !draft.composing && !value.Error;
            enableDossierButton(draft.popup.findPopupDialogOkButton(), valid);
            draft.message.text(value.Error || "");
            return valid ? value : null;
        };
        var boundDismissal = function (ds, draft) {
            if (draft.composing || draft.sent) return;
            var text = draft.input.getInputText(), value = dismissalText(text);
            if (value.Error === "Please shorten this note.") {
                draft.input.val(draft.lastText);
                validateDismissal(ds, draft); draft.message.text("The reason is too long.");
            } else {
                if (!value.Error) draft.lastText = text;
                validateDismissal(ds, draft);
            }
        };
        dismissHeader.createDismissDialogContent = function (popup) {
            var ds = this.mDataSource; ds.mDCDDismissDraft = null; ds.mDCDDismissOperation = null;
            var result = dismissContent.apply(this, arguments), brother = ds.getSelectedBrother(), d = brother && brother.dossier;
            if (!result || !d || frozen(d) || !d.PersonalDetails || typeof d.PersonalDetails.Epoch !== "number") return result;
            if (this.mDCDDismissNotice) {this.mDCDDismissNotice.remove();this.mDCDDismissNotice = null;}
            var draft = ds.mDCDDismissDraft = {header: this, popup: popup, container: this.mContainer, handle: ds.mSQHandle,
                brother: brother, dossier: d, entityId: brother.id, uid: d.UID, epoch: d.PersonalDetails.Epoch, composing: false, sent: false, lastText: ""};
            ds.mDCDDismissOperation = null;
            popup.findPopupDialog().addClass("dcd-dismiss-popup").attr("role", "dialog").attr("aria-modal", "true").attr("aria-label", "Dismiss brother");
            var nativeCharacter = brother[CharacterScreenIdentifier.Entity.Character.Key];
            var displayName = nativeCharacter[CharacterScreenIdentifier.Entity.Character.Name];
            if (typeof displayName !== "string") displayName = d.Name;
            var displayTitle = nativeCharacter[CharacterScreenIdentifier.Entity.Character.Title];
            if (typeof displayTitle === "string" && displayTitle.length) displayName += " " + displayTitle;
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
            draft.input.on("input.dcd-dismiss change.dcd-dismiss", function () {boundDismissal(ds, draft);});
            draft.input.on("compositionstart.dcd-dismiss", function () {draft.composing = true;validateDismissal(ds, draft);});
            draft.input.on("compositionend.dcd-dismiss", function () {draft.composing = false;boundDismissal(ds, draft);});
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
                var clipboard = (event.originalEvent || event).clipboardData, element = draft.input[0];
                if (!clipboard || !element || draft.composing) return;
                var incoming = clipboard.getData("text/plain"), current = draft.input.val();
                var start = typeof element.selectionStart === "number" ? element.selectionStart : current.length;
                var end = typeof element.selectionEnd === "number" ? element.selectionEnd : start;
                if (/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(incoming)) {
                    event.preventDefault(); draft.message.text("Use one brief paragraph without line breaks."); return;
                }
                var prefix = "";
                for (var i = 0; i < incoming.length; i++) {
                    var piece = incoming.charAt(i), code = incoming.charCodeAt(i);
                    if (code >= 55296 && code <= 56319) piece += incoming.charAt(++i);
                    var candidate = current.slice(0, start) + prefix + piece + current.slice(end);
                    if (candidate.length > 120 || dismissalText(candidate).Error) break;
                    prefix += piece;
                }
                event.preventDefault();
                draft.input.val(current.slice(0, start) + prefix + current.slice(end)); boundDismissal(ds, draft);
                if (typeof element.setSelectionRange === "function") element.setSelectionRange(start + prefix.length, start + prefix.length);
                if (prefix !== incoming) draft.message.text("The reason is too long.");
            });
            // Native OK tears down before the asynchronous action reply. Keep
            // this owned draft mounted so refusals remain readable.
            popup.findPopupDialogOkButton().off("click").on("click.dcd-dismiss", function () {
                if ($(this).isEnabled() && !draft.sent) ds.notifyBackendDismissCharacter(draft.header.mPayDismissalWage);
            });
            keyboardButton(popup.findPopupDialogOkButton()); keyboardButton(popup.findPopupDialogCancelButton());
            var checkbox = result.find(".compensation-checkbox").attr("tabindex", "0").attr("aria-label", "Pay compensation");
            draft.compensation = checkbox;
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
            enableDossierButton(draft.popup.findPopupDialogOkButton(), false);
            enableDossierButton(draft.popup.findPopupDialogCancelButton(), false);
            draft.input.prop("disabled", true); draft.message.text("Dismissing…");
            if (draft.compensation && draft.compensation.length) draft.compensation.iCheck("disable");
            SQ.call(draft.handle, "onDCDDismissCharacter", {entityId: draft.entityId, dossierUID: draft.uid, epoch: draft.epoch,
                reason: value.Text, compensationSelected: compensation === true}, function (response) {
                if (ds.mDCDDismissOperation !== draft) return;
                ds.mDCDDismissOperation = null;
                if (ds.mSQHandle !== draft.handle || draft.header.mContainer !== draft.container ||
                    !draft.container || !draft.container.is(":visible") || draft.header.mCurrentPopupDialog !== draft.popup) return;
                if (response && response.Success === true && response.Committed === true) {
                    draft.header.mCurrentPopupDialog = null; draft.popup.destroyPopupDialog(); ds.notifyBackendPopupDialogIsVisible(false);
                } else {
                    // A refusal can follow an uncertain native mutation. Cancel
                    // closes the evidence; another OK is never automatic.
                    draft.message.text(response && response.Message || "Dismissal unconfirmed. Close and check the roster.");
                    enableDossierButton(draft.popup.findPopupDialogCancelButton(), true);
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

    return releaseDismissal;
};
