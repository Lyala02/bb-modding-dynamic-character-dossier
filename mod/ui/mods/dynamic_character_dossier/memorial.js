/* Native Fallen rows keep their exact indices. Former records use a separate
   paged list; both open the shared frozen renderer without changing MenuStack. */
(function () {
    "use strict";
    var p = WorldObituaryScreen.prototype, add = p.addListEntry, load = p.loadFromData, create = p.createDIV;
    var close = p.notifyBackendCloseButtonPressed, hide = p.hide, destroy = p.destroyDIV, shown = p.notifyBackendOnShown;
    function integer(value, minimum) { return typeof value === "number" && value >= minimum && value <= 2147483647 && value === Math.floor(value); }
    function buttonKeys(button) {
        button.attr("tabindex", "0").attr("role", "button").on("keydown.dcd-memorial", function (event) {
            if (event.which === 13 || event.which === 32) { event.preventDefault(); button.trigger("click"); }
        });
        return button;
    }
    function enable(button, value) { button.enableButton(value).attr("tabindex", value ? "0" : "-1").attr("aria-disabled", String(!value)); }
    function plain(value) {
        return String(value).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\[/g, "&#91;").replace(/\]/g, "&#93;");
    }
    // These are synchronous, detached row facts, not new archive queries. Clear
    // native bindings before replacing a page so removed rows cannot own hover.
    p.clearDCDArchiveTips = function (parent) {
        parent.find("[data-dcd-archive-tip]").add(parent).each(function () {
            $(this).trigger("hide-tooltip").removeAttr("data-dcd-archive-tip").unbindTooltip();
        });
    };
    p.bindDCDArchiveTip = function (element, title, detail) {
        var rows = [{id: 1, type: "title", text: plain(title)}];
        if (detail) rows.push({id: 2, type: "description", text: plain(detail)});
        element.attr("data-dcd-archive-tip", "true").bindTooltip({contentType: "verbatim", tooltip: rows});
        return element;
    };
    p.renderDCDArchiveFacts = function (parent, row) {
        var owner = this, facts = $("<div class='dcd-archive-facts text-font-small' />").appendTo(parent);
        if (row.Kind) owner.bindDCDArchiveTip($("<img class='dcd-archive-kind' alt='' />").attr("src", Path.GFX +
            (row.Kind === "fallen" ? "ui/icons/obituary.png" : "ui/skin/icon_retreat.png")).appendTo(facts), row.Kind === "fallen" ? "Fallen" : "Former");
        // Directory rows do not carry the departure subtype. "Left company"
        // stays truthful for dismissals and native-event departures alike.
        var event = row.Kind === "fallen" ? "Fallen" : "Left company";
        owner.bindDCDArchiveTip($("<span class='dcd-archive-day' />").text(event + "\u00a0·\u00a0" + (row.Day === null ? "Day —" : "Day " + row.Day)).appendTo(facts),
            row.Kind === "fallen" ? "Death recorded" : "Left the company", row.Day === null ? "Date unknown." : "Day " + row.Day);
        [[row.Battles, "Battles", "ui/icons/melee_skill.png"], [row.Kills, "Kills", "ui/icons/kills.png"]].forEach(function (fact) {
            var cell = $("<span class='dcd-archive-stat' />").appendTo(facts);
            $("<img alt='' />").attr("src", Path.GFX + fact[2]).appendTo(cell);
            $("<span />").text(fact[0] === null ? "—" : Helper.numberWithCommas(fact[0])).appendTo(cell);
            owner.bindDCDArchiveTip(cell, fact[1], fact[0] === null ? "Unknown." : Helper.numberWithCommas(fact[0]));
        });
    };
    function current(owner, handle, container) {
        return owner.mSQHandle === handle && owner.mContainer === container && container && container.is(":visible") &&
            owner.isVisible() && !owner.mDCDArchiveClosing;
    }
    function restoreIndex(owner) {
        if (!owner.mDCDNativeChildren) return;
        if (owner.mDCDSearchActive && owner.restoreDCDArchiveSearch) { owner.restoreDCDArchiveSearch(); return; }
        var former = owner.mDCDTab === "former";
        if (former) owner.mDCDNativeChildren.hide(); else owner.mDCDNativeChildren.show();
        if (owner.mDCDFormerPanel) { if (former) owner.mDCDFormerPanel.show(); else owner.mDCDFormerPanel.hide(); }
        if (owner.mDCDTabs) owner.mDCDTabs.show();
        owner.clearDCDArchiveTips(owner.mDialogContainer.findDialogTitle());
        owner.mDialogContainer.findDialogTitle().removeClass("dcd-archive-title").text("Obituary");
        var subtitle = owner.mDCDObituarySubtitle;
        if (former) subtitle = "";
        owner.mDialogContainer.findDialogSubTitle().text(subtitle);
    }
    function rememberFormer(owner) {
        if (owner.mDCDFormerList) owner.mDCDFormerScroll[owner.mDCDFormerOffset || 0] = owner.mDCDFormerList.aciScrollBar("container").scrollTop();
    }
    function pageControls(owner) {
        var pending = owner.mDCDPagePending || !owner.mDCDFormerLoaded || !integer(owner.mDCDArchiveEpoch, 0);
        enable(owner.mDCDFormerPrevious, !pending && owner.mDCDFormerOffset > 0);
        enable(owner.mDCDFormerNext, !pending && owner.mDCDFormerOffset + 50 < owner.mDCDFormerTotal);
        if (owner.mDCDFormerList) owner.mDCDFormerList.find(".dcd-obituary-button").each(function () {
            enable($(this), !pending && owner.mDCDTab === "former" && !owner.mDCDMemorialView && !owner.mDCDSearchActive);
        });
    }
    function renderPage(owner, rows) {
        var list = owner.mDCDFormerList.findListScrollContainer();
        owner.clearDCDArchiveTips(list); list.empty();
        owner.mDCDFormerRowKeys = {};
        if (!rows.length) $("<div class='dcd-empty' />").text("No former brothers.").appendTo(list);
        rows.forEach(function (row) {
            var entry = $("<div class='dcd-former-row' />").appendTo(list);
            var words = $("<div class='dcd-former-words' />").appendTo(entry);
            owner.bindDCDArchiveTip($("<div class='dcd-archive-name title-font-normal font-color-title' />")
                .text(row.Name + (row.Title ? " " + row.Title : "")).appendTo(words), row.Name + (row.Title ? " " + row.Title : ""), row.Reason);
            owner.renderDCDArchiveFacts(words, row);
            var slot = $("<div class='dcd-former-open' />").appendTo(entry);
            owner.mDCDFormerRowKeys[row.UID] = row;
            buttonKeys(slot.createImageButton(Path.GFX + "ui/icons/contract_scroll.png", function (opener) {
                if (!owner.mDCDFormerLoaded || owner.mDCDPagePending || owner.mDCDTab !== "former" || owner.mDCDSearchActive ||
                    owner.mDCDFormerRowKeys[row.UID] !== row) return;
                owner.openDCDFormer(row.UID, owner.mDCDArchiveEpoch, opener[0]);
            }, "dcd-obituary-button dcd-archive-open-icon", 2)).attr("aria-label", "Dossier for " + row.Name);
        });
        owner.mDCDFormerList.trigger("update", true).trigger("scroll", {top: owner.mDCDFormerScroll[owner.mDCDFormerOffset] || 0});
        var total = owner.mDCDFormerTotal, offset = owner.mDCDFormerOffset;
        owner.mDCDFormerPageLabel.text(total ? (offset + 1) + "–" + Math.min(offset + rows.length, total) + " / " + total : "");
        pageControls(owner);
        restoreIndex(owner);
    }
    p.requestDCDFormerPage = function (offset) {
        if (this.mSQHandle === null || !current(this, this.mSQHandle, this.mContainer) || this.mDCDTab !== "former" || this.mDCDMemorialView || !integer(this.mDCDArchiveEpoch, 0) || !integer(offset, 0)) return;
        this.closeDCDMemorial(false); // Cancel a selected-record reply from the old page.
        rememberFormer(this);
        var owner = this, handle = this.mSQHandle, container = this.mContainer, epoch = this.mDCDArchiveEpoch;
        var request = this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1;
        this.mDCDPagePending = true; this.mDCDFormerPageLabel.text("Loading…"); pageControls(this);
        SQ.call(handle, "onDCDQueryFormerPage", {epoch: epoch, offset: offset, limit: 50, requestId: request}, function (result) {
            if (owner.mDCDPageRequest !== request || owner.mDCDTab !== "former" || owner.mDCDArchiveEpoch !== epoch || !current(owner, handle, container)) return;
            owner.mDCDPagePending = false;
            var valid = result && result.Success === true && result.Epoch === epoch && result.RequestId === request &&
                result.Offset === offset && result.Limit === 50 && integer(result.Total, 0) &&
                Array.isArray(result.Rows) && result.Rows.length <= 50 && result.Rows.length === Math.min(50, Math.max(0, result.Total - offset));
            var seen = {};
            if (valid) result.Rows.forEach(function (row) {
                if (!row || !integer(row.UID, 1) || seen[row.UID] || !integer(row.Day, 1) || typeof row.Name !== "string" ||
                    typeof row.Title !== "string" || !integer(row.Battles, 0) || !integer(row.Kills, 0) ||
                    (row.Reason !== undefined && row.Reason !== null && typeof row.Reason !== "string")) valid = false;
                else seen[row.UID] = true;
            });
            if (!valid) {
                owner.mDCDFormerLoaded = false; owner.mDCDFormerTotal = 0; owner.mDCDFormerOffset = 0; owner.mDCDFormerRowKeys = {};
                owner.clearDCDArchiveTips(owner.mDCDFormerList); owner.mDCDFormerList.findListScrollContainer().empty();
                owner.mDCDFormerPageLabel.text("Records unavailable. Reopen to retry."); pageControls(owner); restoreIndex(owner); return;
            }
            owner.mDCDFormerTotal = result.Total;
            if (result.Total && offset >= result.Total) { owner.requestDCDFormerPage(Math.floor((result.Total - 1) / 50) * 50); return; }
            owner.mDCDFormerOffset = result.Total ? offset : 0; owner.mDCDFormerLoaded = true;
            renderPage(owner, result.Rows);
        });
    };
    p.selectDCDArchiveTab = function (kind) {
        if (kind !== "former" && kind !== "fallen") return;
        this.mContainer.find("[data-dcd-archive-tip]").trigger("hide-tooltip");
        this.closeDCDMemorial(false);
        if (this.mDCDTab === "former") rememberFormer(this);
        else if (this.mListContainer) this.mDCDObituaryScroll = this.mListContainer.aciScrollBar("container").scrollTop();
        this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1; this.mDCDPagePending = false;
        this.mDCDTab = kind;
        this.mDCDFallenTab.attr("aria-selected", String(kind === "fallen")).toggleClass("is-active", kind === "fallen");
        this.mDCDFormerTab.attr("aria-selected", String(kind === "former")).toggleClass("is-active", kind === "former");
        restoreIndex(this);
        if (kind === "former") {
            if (!this.mDCDFormerLoaded) this.requestDCDFormerPage(this.mDCDFormerOffset || 0);
            else { pageControls(this); this.mDCDFormerList.trigger("update", true).trigger("scroll", {top: this.mDCDFormerScroll[this.mDCDFormerOffset] || 0}); }
        } else this.mListContainer.trigger("update", true).trigger("scroll", {top: this.mDCDObituaryScroll || 0});
    };
    p.createDIV = function () {
        create.apply(this, arguments);
        this.mContainer.addClass("dcd-archive-host");
        this.mListContainer.addClass("dcd-native-fallen-list");
        var owner = this, content = this.mDialogContainer.findDialogContentContainer();
        this.mDCDNativeChildren = content.children(); this.mDCDTab = "fallen"; this.mDCDFormerScroll = {}; this.mDCDArchiveClosing = false;
        this.mDCDTabs = $("<div class='dcd-archive-tabs' role='tablist' aria-label='Company archive' />").appendTo(this.mDialogContainer.findDialogTabContainer());
        this.mDCDFallenTab = buttonKeys($("<div class='dcd-archive-tab-slot' />").appendTo(this.mDCDTabs).createTextButton("Fallen", function () { owner.selectDCDArchiveTab("fallen"); }, "dcd-archive-tab", 2)).attr("role", "tab").attr("aria-selected", "true");
        this.mDCDFormerTab = buttonKeys($("<div class='dcd-archive-tab-slot' />").appendTo(this.mDCDTabs).createTextButton("Former", function () { owner.selectDCDArchiveTab("former"); }, "dcd-archive-tab", 2)).attr("role", "tab").attr("aria-selected", "false");
        this.mDCDTabs.on("keydown.dcd-memorial", function (event) {
            if (event.which === 37 || event.which === 39) {
                var focused = $(event.target).closest('[role="tab"]')[0];
                if (focused !== owner.mDCDFallenTab[0] && focused !== owner.mDCDFormerTab[0]) return;
                event.preventDefault(); owner.selectDCDArchiveTab(focused === owner.mDCDFallenTab[0] ? "former" : "fallen");
                (owner.mDCDTab === "fallen" ? owner.mDCDFallenTab : owner.mDCDFormerTab).focus();
            }
        });
        this.mDCDFormerPanel = $("<div class='dcd-former-panel' />").appendTo(content).hide();
        this.mDCDFormerList = $("<div class='dcd-former-list-layout' />").appendTo(this.mDCDFormerPanel).createList(14, null, true);
        var pager = $("<div class='dcd-former-pager' />").appendTo(this.mDCDFormerPanel);
        this.mDCDFormerPrevious = buttonKeys($("<div class='dcd-archive-page-slot' />").appendTo(pager).createTextButton("Previous", function () {owner.requestDCDFormerPage(Math.max(0, owner.mDCDFormerOffset - 50));}, "dcd-archive-tab", 2));
        this.mDCDFormerPageLabel = $("<div class='dcd-former-page-label text-font-normal' role='status' />").appendTo(pager);
        this.mDCDFormerNext = buttonKeys($("<div class='dcd-archive-page-slot' />").appendTo(pager).createTextButton("Next", function () {owner.requestDCDFormerPage(owner.mDCDFormerOffset + 50);}, "dcd-archive-tab", 2));
        this.mDCDFormerOffset = 0; this.mDCDFormerTotal = 0; this.mDCDFormerRowKeys = {}; pageControls(this);
    };
    p.closeDCDMemorial = function (restoreFocus) {
        this.mDCDRequest = (this.mDCDRequest || 0) + 1;
        var identity = this.mDCDOpenIdentity; this.mDCDOpenIdentity = null;
        if (identity && this.mSQHandle !== null && this.mSQHandle === identity.handle)
            SQ.call(identity.handle, "onDCDMemorialClosed", identity.payload);
        if (!this.mDCDMemorialView) return;
        DCDView.destroy(this.mDCDMemorialView); this.mDCDMemorialView = null;
        this.mDCDMemorialPanel.remove(); this.mDCDMemorialPanel = null;
        restoreIndex(this);
        this.mLeaveButton.find(".label").text("Close");
        this.mLeaveButton.off("keydown.dcd-memorial").removeClass("dcd-memorial-back");
        var leaveState = this.mDCDMemorialLeaveState;
        if (leaveState) ["tabindex", "role"].forEach(function (name) {
            if (leaveState[name] === undefined) this.mLeaveButton.removeAttr(name);
            else this.mLeaveButton.attr(name, leaveState[name]);
        }, this);
        this.mDCDMemorialLeaveState = null;
        var list = this.mDCDTab === "former" ? this.mDCDFormerList : this.mListContainer;
        list.trigger("update", true).trigger("scroll", {top: this.mDCDTab === "former" ? this.mDCDFormerScroll[this.mDCDFormerOffset] || 0 : this.mDCDObituaryScroll || 0});
        var focus = this.mDCDMemorialFocus; this.mDCDMemorialFocus = null;
        if (restoreFocus !== false && focus && jQuery.contains(document.documentElement, focus) && $(focus).is(":visible")) $(focus).focus();
    };
    function open(owner, kind, uid, epoch, focus) {
        if (owner.mSQHandle === null || !current(owner, owner.mSQHandle, owner.mContainer) || owner.mDCDMemorialView || !integer(uid, 1) || !integer(epoch, 0) || !integer(owner.mDCDArchiveEpoch, 0)) return;
        if (owner.mDCDTab !== kind && !owner.mDCDSearchActive) return;
        if (owner.mDCDSearchActive && (owner.mDCDSearchPending || !owner.mDCDSearchLoaded)) return;
        if (kind === "former" && (owner.mDCDPagePending || !owner.mDCDSearchActive && !owner.mDCDFormerLoaded || owner.mDCDArchiveEpoch !== epoch)) return;
        var handle = owner.mSQHandle, container = owner.mContainer, tab = owner.mDCDTab, campaignEpoch = owner.mDCDArchiveEpoch;
        var searchID = owner.mDCDSearchActive ? owner.mDCDSearchOpenID : null, searchRevision = owner.mDCDSearchRevision;
        var request = owner.mDCDRequest = (owner.mDCDRequest || 0) + 1;
        SQ.call(handle, kind === "former" ? "onDCDQueryFormer" : "onDCDMemorialRequest", {uid: uid, epoch: epoch, requestId: request}, function (snapshot) {
            if (owner.mDCDRequest !== request || owner.mDCDTab !== tab || owner.mDCDArchiveEpoch !== campaignEpoch || !current(owner, handle, container)) return;
            if (searchID !== null && (!owner.mDCDSearchActive || owner.mDCDSearchOpenID !== searchID || owner.mDCDSearchRevision !== searchRevision)) return;
            if (!snapshot || snapshot.UID !== uid || snapshot.RequestId !== request || !integer(snapshot.OpenToken, 1) || !snapshot.PersonalDetails || snapshot.PersonalDetails.Epoch !== campaignEpoch || (kind === "former" ?
                snapshot.Former !== true || snapshot.Memorial === true || snapshot.FormerUID !== uid || snapshot.FormerEpoch !== epoch ||
                snapshot.Kind !== "former" || !snapshot.Departure || ["dismissed", "native_event"].indexOf(snapshot.Departure.Kind) === -1 ||
                !integer(snapshot.Departure.Day, 1) || (snapshot.Departure.Reason !== undefined && typeof snapshot.Departure.Reason !== "string") ||
                !snapshot.PersonalDetails || snapshot.PersonalDetails.Epoch !== epoch :
                snapshot.Memorial !== true || snapshot.Former === true || snapshot.MemorialUID !== uid || snapshot.MemorialEpoch !== epoch)) return;
            var content = owner.mDialogContainer.findDialogContentContainer();
            owner.mContainer.find("[data-dcd-archive-tip]").trigger("hide-tooltip");
            if (owner.mDCDSearchActive) owner.rememberDCDArchiveSearch();
            if (kind === "former") rememberFormer(owner);
            else owner.mDCDObituaryScroll = owner.mListContainer.aciScrollBar("container").scrollTop();
            content.children().hide(); owner.mDCDTabs.hide();
            owner.mDCDMemorialPanel = $("<div class='dcd-panel dcd-memorial-panel' />").appendTo(content);
            var name = snapshot.Name + (snapshot.Title ? " " + snapshot.Title : "");
            owner.bindDCDArchiveTip(owner.mDialogContainer.findDialogTitle().addClass("dcd-archive-title").text(name), name,
                kind === "former" ? snapshot.Departure.Reason : "");
            owner.mDialogContainer.findDialogSubTitle().text(kind === "former" ?
                (snapshot.Departure.Kind === "dismissed" ? "Dismissed · Day " : "Left · Day ") + snapshot.Departure.Day :
                (snapshot.Death.Kind === "missing" ? "Missing · Day " : "Fallen · Day ") + snapshot.Death.Day);
            owner.mLeaveButton.find(".label").text("Back"); owner.mDCDMemorialFocus = focus;
            owner.mDCDMemorialLeaveState = {tabindex: owner.mLeaveButton.attr("tabindex"), role: owner.mLeaveButton.attr("role")};
            owner.mLeaveButton.off("keydown.dcd-search");
            buttonKeys(owner.mLeaveButton.addClass("dcd-memorial-back"));
            if (!owner.mDCDMemorialState) owner.mDCDMemorialState = {positions: {}, filters: {}};
            owner.mDCDMemorialView = DCDView.mount(owner.mDCDMemorialPanel, snapshot, owner.mDCDMemorialState);
            owner.mDCDOpenIdentity = {handle: handle, campaignEpoch: campaignEpoch,
                payload: {kind: kind, uid: uid, epoch: epoch, requestId: request, openToken: snapshot.OpenToken}};
            SQ.call(handle, "onDCDMemorialOpened", owner.mDCDOpenIdentity.payload);
            owner.mDCDMemorialPanel.find('[data-page="' + owner.mDCDMemorialView.mDCDPage + '"]').focus();
        });
    }
    p.openDCDMemorial = function (uid, epoch, focus) {open(this, "fallen", uid, epoch, focus);};
    p.openDCDFormer = function (uid, epoch, focus) {open(this, "former", uid, epoch, focus);};
    p.addListEntry = function (data) {
        var result = add.apply(this, arguments);
        if (!integer(data.DCDMemorialUID, 1) || !integer(data.DCDMemorialEpoch, 0)) return result;
        var owner = this, row = this.mListScrollContainer.children().last();
        row.addClass("dcd-has-memorial");
        this.bindDCDArchiveTip(row.find(".name"), data.Name);
        this.bindDCDArchiveTip(row.find(".killed-by"), "Killed by", data.KilledBy);
        var slot = $("<div class='dcd-obituary-slot' />").appendTo(row);
        buttonKeys(slot.createImageButton(Path.GFX + "ui/icons/contract_scroll.png", function (opener) {owner.openDCDMemorial(data.DCDMemorialUID, data.DCDMemorialEpoch, opener[0]);}, "dcd-obituary-button dcd-archive-open-icon", 2)).attr("aria-label", "Dossier for " + data.Name);
        return result;
    };
    p.loadFromData = function (data) {
        if (data === null || data === undefined) return load.apply(this, arguments);
        this.closeDCDMemorial(false); this.mDCDMemorialState = null;
        this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1; this.mDCDPagePending = false;
        this.mDCDFormerLoaded = false; this.mDCDFormerOffset = 0; this.mDCDFormerTotal = 0; this.mDCDFormerScroll = {};
        this.mDCDFormerRowKeys = {};
        this.mDCDArchiveEpoch = data && data.dcdArchiveEpoch;
        this.mDCDObituaryScroll = 0;
        this.clearDCDArchiveTips(this.mContainer);
        var result = load.apply(this, arguments);
        this.mDCDObituarySubtitle = this.mDialogContainer.findDialogSubTitle().text();
        this.clearDCDArchiveTips(this.mDCDFormerList);
        var formerList = this.mDCDFormerList.findListScrollContainer().empty();
        if (!integer(this.mDCDArchiveEpoch, 0)) {
            $("<div class='dcd-empty' />").text("Records unavailable.").appendTo(formerList);
            this.mDCDFormerPageLabel.text("Records unavailable");
        } else this.mDCDFormerPageLabel.text("");
        pageControls(this); this.selectDCDArchiveTab("fallen");
        return result;
    };
    p.notifyBackendCloseButtonPressed = function () {
        if (this.mDCDMemorialView) this.closeDCDMemorial();
        else { this.closeDCDMemorial(); this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1; return close.apply(this, arguments); }
    };
    p.hide = function () {
        this.mDCDArchiveClosing = true;
        this.clearDCDArchiveTips(this.mContainer);
        this.closeDCDMemorial(false); this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1;
        this.mDCDPagePending = false;
        return hide.apply(this, arguments);
    };
    p.notifyBackendOnShown = function () {
        var result = shown.apply(this, arguments);
        this.mDCDArchiveClosing = false;
        pageControls(this);
        if (this.mDCDTab === "former" && !this.mDCDFormerLoaded && !this.mDCDPagePending)
            this.requestDCDFormerPage(this.mDCDFormerOffset || 0);
        return result;
    };
    p.destroyDIV = function () {
        this.closeDCDMemorial(false); this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1;
        this.clearDCDArchiveTips(this.mContainer);
        if (this.mDCDFormerList) { this.mDCDFormerList.destroyList(); this.mDCDFormerList = null; }
        this.mDCDNativeChildren = null; this.mDCDFormerPanel = null; this.mDCDTabs = null;
        this.mDCDFormerPrevious = null; this.mDCDFormerNext = null; this.mDCDFormerTab = null; this.mDCDFallenTab = null;
        this.mDCDArchiveEpoch = null; this.mDCDMemorialState = null; this.mDCDFormerScroll = {};
        this.mDCDFormerLoaded = false; this.mDCDFormerRowKeys = {};
        return destroy.apply(this, arguments);
    };
    console.log("[DCD] UI_READY obituary_archive=true");
}());
