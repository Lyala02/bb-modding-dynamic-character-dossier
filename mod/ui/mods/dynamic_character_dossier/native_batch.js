/* Explicit generated Test sessions only. Real UI handlers and SQ bridge;
   no production prototype replacement, console eval or fake game results. */
(function () {
    "use strict";
    CharacterScreen.prototype.dcdNativeBatchCancel = function (p) {
        var job = this.mDCDNativeBatchJob, owner = this.mRightPanelModule;
        if (!job || !p || job.Session !== p.Session || job.Token !== p.Token || job.UID !== p.UID || job.Epoch !== p.Epoch || job.Nonce !== p.Nonce) return;
        job.Stopped = true;
        var b = this.mDataSource && this.mDataSource.getSelectedBrother(), d = b && b.dossier;
        var modal = owner && owner.mDCDNoteDialog;
        if (d && d.UID === p.UID && d.PersonalDetails && d.PersonalDetails.Epoch === p.Epoch && modal && !modal.pending)
            modal.element.findPopupDialogCancelButton().trigger("click");
    };
    CharacterScreen.prototype.dcdNativeBatchStep = function (p) {
        if (!p || typeof p !== "object") return;
        var root = this, owner = root.mRightPanelModule, ds = root.mDataSource;
        var ended = false, start = Date.now(), phase = 0;
        if (root.mDCDNativeBatchJob && !root.mDCDNativeBatchJob.Ended && !root.mDCDNativeBatchJob.Stopped) return;
        var job = root.mDCDNativeBatchJob = {Stopped: false,Session:p.Session,Token:p.Token,UID:p.UID,Epoch:p.Epoch,Nonce:p.Nonce};
        function dossier() { var b = ds.getSelectedBrother(); return b && b.dossier; }
        function valid() {
            var d = dossier();
            return !ended && !job.Stopped && root.mDCDNativeBatchJob === job && root.mSQHandle !== null && root.mSQHandle !== undefined && d &&
                d.UID === p.UID && d.PersonalDetails && d.PersonalDetails.Epoch === p.Epoch;
        }
        function finish(success, detail) {
            if (ended) return;
            ended = true;
            job.Ended = true;
            var selected = ds && ds.getSelectedBrother();
            // The native JS-to-Squirrel bridge truncates numeric arguments.
            // Preserve fractional stats without changing the live datasource.
            var stats = selected && selected.stats, reportedStats = null;
            if (stats) {
                reportedStats = {};
                Object.keys(stats).forEach(function (key) {
                    reportedStats[key] = typeof stats[key] === "number" ? String(stats[key]) : stats[key];
                });
            }
            if (root.mSQHandle !== null && root.mSQHandle !== undefined) SQ.call(root.mSQHandle, "onDCDNativeBatchReport", {
                Session: p.Session, Token: p.Token, Epoch: p.Epoch, UID: p.UID, Nonce: p.Nonce,
                Command: p.Command, Success: success, Detail: detail,
                NativeStats: reportedStats, NativeCharacter: selected && selected.character
            });
        }
        function require(condition, message) { if (!condition) throw new Error(message); }
        function click(button) {
            require(button && button.length === 1 && button.is(":visible"), "Expected one visible control");
            require(!button.isEnabled || button.isEnabled(), "Control is disabled");
            // Use the game's actual list scrollbar, as the production career
            // jump does, rather than scrolling the whole native screen/document.
            var viewport = owner.mDCDList && owner.mDCDList.aciScrollBar("container");
            if (viewport && viewport.length && $.contains(viewport[0], button[0])) {
                var area = viewport[0].getBoundingClientRect(), position = button[0].getBoundingClientRect();
                var movement = position.bottom > area.bottom ? position.bottom - area.bottom + 4 :
                    position.top < area.top ? position.top - area.top - 4 : 0;
                if (movement) owner.mDCDList.trigger("scroll", {top: Math.max(0, viewport.scrollTop() + movement)});
            }
            var r = button[0].getBoundingClientRect(), x = (r.left + r.right) / 2, y = (r.top + r.bottom) / 2;
            require(r.width > 0 && r.height > 0, "Empty hit rectangle");
            var target = document.elementFromPoint(x, y);
            require(target && (target === button[0] || $.contains(button[0], target)), "Control hit rectangle is obscured");
            button.trigger("click");
        }
        function panel() { return owner.mDCDPanel; }
        function selector(value) { return panel().find(value); }
        function named(text) { return selector(".ui-control").filter(function () { return $(this).text().trim() === text; }); }
        function notes() {
            click(selector('[data-page="chronicle"]'));
            click(selector('[data-filter="notes"]'));
        }
        function doneMessage(text) { finish(true, text); }
        function poll(fn) {
            if (!valid()) { finish(false, "Selection, epoch or UI handle changed"); return; }
            if (Date.now() - start > 15000) { finish(false, "Timed out waiting for the actual native UI response"); return; }
            try { if (fn()) return; } catch (e) { finish(false, String(e.message || e)); return; }
            setTimeout(function () { poll(fn); }, 75);
        }
        try {
            require(owner && ds && p && typeof p.Nonce === "number", "Missing native host/payload");
            // The first command may arrive before native data finishes loading.
            var brothers = ds.mBrothersList || [], index = -1;
            for (var i = 0; i < brothers.length; ++i) {
                var brother = brothers[i];
                // Native formation/reserve slots are null when unoccupied.
                if (brother && brother.id === p.Entity && brother.dossier && brother.dossier.UID === p.UID) {
                    require(index < 0, "Ambiguous fixture UID/entity in native data source");
                    index = i;
                }
            }
            require(index >= 0, "Exact fixture UID/entity absent from native data source");
            if (!dossier() || dossier().UID !== p.UID) ds.setSelectedBrotherIndex(index);
            require(valid(), "Fixture selection/epoch mismatch");
            if (!owner.mDCDActive) click(owner.mDCDButton);
            poll(function () {
                if (p.Command === "overview") {
                    if (!phase) { click(selector('[data-page="overview"]')); phase = 1; return false; }
                    var r = panel()[0].getBoundingClientRect(), bounds = owner.mContainer[0].getBoundingClientRect();
                    require(r.width > 0 && r.height > 0 && r.left >= bounds.left - 2 && r.right <= bounds.right + 2 && r.bottom <= bounds.bottom + 2, "Dossier escapes native panel bounds");
                    require(selector(".dcd-counter").length >= 6, "Career/upkeep counters missing");
                    require(selector('[data-page]').length === 3 && selector('[data-page="milestones"]').length === 1, "Direct Milestones tab missing");
                    require(selector('[data-milestone]').length === 0, "Overview repeats the milestone catalogue");
                    var a = selector('[data-page="overview"]')[0].getBoundingClientRect(), b = selector('[data-page="chronicle"]')[0].getBoundingClientRect();
                    require(a.right <= b.left + 1 || b.right <= a.left + 1, "Page buttons overlap");
                    doneMessage("Native panel bounds, counters and separate page-button hit rectangles measured."); return true;
                }
                if (p.Command === "chronicle") {
                    var filters = ["all", "battles", "injuries", "events", "milestones", "notes"];
                    if (!phase) { click(selector('[data-page="chronicle"]')); phase = 1; return false; }
                    if (phase <= filters.length) { click(selector('[data-filter="' + filters[phase - 1] + '"]')); phase++; return false; }
                    require(owner.mDCDPage === "chronicle" && owner.mDCDFilters[p.UID] === "notes", "Filter state did not update");
                    doneMessage("All six Chronicle filter controls admitted; Notes reached without losing native selection."); return true;
                }
                if (p.Command === "native-tabs") {
                    var header = owner.mHeaderModule;
                    if (!phase) { click(header.mSwitchToInventoryButton); phase = 1; return false; }
                    if (phase === 1) { require(!owner.mDCDActive, "Inventory did not close Dossier"); click(header.mSwitchToPerksButton); phase = 2; return false; }
                    if (phase === 2) { require(!owner.mDCDActive, "Perks did not close Dossier"); click(owner.mDCDButton); phase = 3; return false; }
                    require(owner.mDCDActive && panel().is(":visible"), "Dossier cannot reopen after native tabs");
                    doneMessage("Real Stash/Perks callbacks close Dossier and Dossier reopens."); return true;
                }
                if (["distinction-select", "distinction-clear", "title-adopt"].indexOf(p.Command) >= 0) {
                    if (!phase) {
                        click(selector('[data-page="milestones"]'));
                        if (p.Command === "distinction-clear") click(named("Clear active"));
                        else {
                            var id = p.Command === "title-adopt" ? p.TitleMilestone : p.ActiveTarget;
                            require(typeof id === "string" && /^[a-z0-9_]+$/.test(id), "Invalid earned milestone identity");
                            click(selector('[data-distinction-choice="' + id + '"]'));
                            if (p.Command === "title-adopt") click(selector(".dcd-epithet-action"));
                            else click(selector(".dcd-select-effect"));
                        }
                        phase = 1; return false;
                    }
                    if (owner.mDCDDistinctionOperation || owner.mDCDEpithetOperation) return false;
                    if (p.Command === "title-adopt") require(dossier().Title === p.TitleTarget, "Native title adoption was refused");
                    else require(dossier().Distinctions.ActiveID === (p.Command === "distinction-select" ? p.ActiveTarget : null), "Native active selection/clear was refused");
                    require(ds.getSelectedBrother().character && ds.getSelectedBrother().stats, "Authoritative native character/attributes were not refreshed");
                    doneMessage("Real controls completed; backend compares native datasource attributes/name/title and verifies revision and unchanged perk points."); return true;
                }
                require(["note-add", "note-edit", "note-cancel", "note-delete", "save-checkpoint"].indexOf(p.Command) >= 0, "Unknown command");
                if (!phase) {
                    notes();
                    if (p.Command === "note-edit") click(selector(".dcd-captain-note .dcd-note-action-slot").eq(0).find(".ui-control"));
                    else if (p.Command === "note-delete") click(selector(".dcd-captain-note .dcd-note-action-slot").eq(1).find(".ui-control"));
                    else click(selector(".dcd-note-add-slot .ui-control"));
                    phase = 1; return false;
                }
                if (phase === 1) {
                    var modal = owner.mDCDNoteDialog;
                    require(modal && !modal.pending, "Note modal absent or already pending");
                    if (p.Command === "note-cancel") click(modal.element.findPopupDialogCancelButton());
                    else {
                        if (modal.input) { modal.input.setInputText(p.Text); modal.input.trigger("input"); }
                        click(modal.element.findPopupDialogOkButton());
                    }
                    phase = 2; return false;
                }
                if (owner.mDCDNoteDialog) return false;
                doneMessage("Actual note modal callback completed; backend independently verifies text, ID, revision and unchanged actor totals."); return true;
            });
        } catch (e) { finish(false, String(e.message || e)); }
    };
}());
