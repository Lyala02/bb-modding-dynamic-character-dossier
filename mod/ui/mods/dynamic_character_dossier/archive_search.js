/* Owned search content over the existing obituary window. The native Fallen
   list stays mounted and in its original order; no saved search or MenuStack. */
(function () {
    "use strict";
    var p = WorldObituaryScreen.prototype, create = p.createDIV, load = p.loadFromData, close = p.notifyBackendCloseButtonPressed;
    var hide = p.hide, destroy = p.destroyDIV, shown = p.notifyBackendOnShown, closeMemorial = p.closeDCDMemorial, selectTab = p.selectDCDArchiveTab;
    var sorts = [["recent", "Recent"], ["name", "Name"], ["kills", "Kills"], ["battles", "Battles"], ["service", "Service"], ["level", "Level"]];
    function integer(value, minimum) { return typeof value === "number" && value >= minimum && value <= 2147483647 && value === Math.floor(value); }
    function number(value) { return value === null || integer(value, 0); }
    function available(owner) { return owner.mSQHandle !== null && owner.mContainer && owner.mContainer.is(":visible") && owner.isVisible() && !owner.mDCDArchiveClosing; }
    function indexVisible(owner) { return owner.mDCDSearchActive && !owner.mDCDMemorialView && available(owner); }
    function keys(button) {
        return button.attr("role", "button").attr("tabindex", "0").off("keydown.dcd-search").on("keydown.dcd-search", function (event) {
            if (event.which === 13 || event.which === 32) { event.preventDefault(); event.stopPropagation(); button.trigger("click"); }
        });
    }
    function enable(button, on) { if (button) button.enableButton(on).attr("aria-disabled", String(!on)).attr("tabindex", on ? "0" : "-1"); }
    function text(value) {
        value = String(value || "").replace(/^\s+|\s+$/g, "");
        var bytes = 0;
        for (var i = 0; i < value.length; i++) {
            var code = value.charCodeAt(i);
            if (code < 32 || code >= 127 && code <= 159 || code === 8232 || code === 8233) return null;
            if (code >= 55296 && code <= 56319) {
                var next = value.charCodeAt(++i); if (!(next >= 56320 && next <= 57343)) return null; bytes += 4;
            } else if (code >= 56320 && code <= 57343) return null;
            else bytes += code < 128 ? 1 : code < 2048 ? 2 : 3;
        }
        return bytes <= 120 ? value : null;
    }
    function cancel(owner) {
        owner.mDCDSearchRequest = (owner.mDCDSearchRequest || 0) + 1;
        owner.mDCDRequest = (owner.mDCDRequest || 0) + 1;
        owner.mDCDSearchPending = false;
    }
    function menu(owner, open, restoreFocus) {
        if (!owner.mDCDSearchMenu) return;
        var changed = owner.mDCDSearchMenu.is(":visible") !== open;
        if (changed && (!integer(owner.mDCDSearchMenuRevision, 0) || owner.mDCDSearchMenuRevision >= 2147483647)) {
            if (!open && owner.mDCDSearchActive) owner.closeDCDArchiveSearch(false);
            return;
        }
        if (changed) owner.mDCDSearchMenuRevision++;
        if (open) owner.mDCDSearchMenu.show(); else owner.mDCDSearchMenu.hide();
        if (changed && owner.mDCDSearchActive && owner.mSQHandle !== null)
            SQ.call(owner.mSQHandle, "onDCDArchiveSearchMenu", {epoch: owner.mDCDArchiveEpoch, memorialEpoch: owner.mDCDSearchMemorialEpoch,
                openID: owner.mDCDSearchOpenID, menuRevision: owner.mDCDSearchMenuRevision, open: open});
        if (restoreFocus && indexVisible(owner)) owner.mDCDSearchSortButton.focus();
    }
    function back(owner) {
        if (owner.mDCDSearchMenu.is(":visible")) menu(owner, false, true); else owner.closeDCDArchiveSearch();
    }
    function controls(owner) {
        if (!owner.mDCDSearchInput || !owner.mDCDSearchPanel) return;
        var ready = integer(owner.mDCDArchiveEpoch, 0) && integer(owner.mDCDSearchMemorialEpoch, 0), pending = owner.mDCDSearchPending;
        enable(owner.mDCDSearchEntry, ready);
        enable(owner.mDCDSearchSubmit, ready && !owner.mDCDSearchComposing && text(owner.mDCDSearchInput.getInputText()) !== null);
        enable(owner.mDCDSearchPrevious, ready && !!owner.mDCDSearchLoaded && !pending && owner.mDCDSearchOffset > 0);
        enable(owner.mDCDSearchNext, ready && !!owner.mDCDSearchLoaded && !pending && owner.mDCDSearchOffset + 50 < owner.mDCDSearchTotal);
        if (owner.mDCDSearchList) owner.mDCDSearchList.find(".dcd-obituary-button").each(function () { enable($(this), !!owner.mDCDSearchLoaded && !pending && !!indexVisible(owner)); });
    }
    function invalidate(owner, message) {
        owner.mDCDSearchLoaded = false; owner.mDCDSearchTotal = 0; owner.mDCDSearchOffset = 0; owner.mDCDSearchRowKeys = {};
        owner.clearDCDArchiveTips(owner.mDCDSearchList);
        owner.mDCDSearchList.findListScrollContainer().empty(); owner.mDCDSearchPageLabel.text(message); controls(owner);
    }
    function validRow(row) {
        return row && (row.Kind === "former" || row.Kind === "fallen") && typeof row.HasDossier === "boolean" &&
            (row.HasDossier ? integer(row.UID, 1) : row.UID === null && row.Kind === "fallen" && integer(row.NativeIndex, 0)) &&
            (row.NativeIndex === null || integer(row.NativeIndex, 0)) && typeof row.Name === "string" && typeof row.Title === "string" && typeof row.Reason === "string" &&
            number(row.Day) && number(row.Kills) && number(row.Battles) && number(row.Level) && number(row.ServiceDays) &&
            (row.ServiceSource === "dossier" || row.ServiceSource === "native_obituary");
    }
    function render(owner, rows) {
        owner.clearDCDArchiveTips(owner.mDCDSearchList);
        var content = owner.mDCDSearchList.findListScrollContainer().empty();
        owner.mDCDSearchRowKeys = {};
        if (!rows.length) $("<div class='dcd-search-empty text-font-normal' />").text("No matching records.").appendTo(content);
        rows.forEach(function (row) {
            var entry = $("<div class='dcd-search-row' />").appendTo(content), words = $("<div class='dcd-search-words' />").appendTo(entry);
            var detail = row.Reason;
            if (row.ServiceDays !== null) detail += (detail ? "\n" : "") + row.ServiceDays + " days with the company.";
            if (row.Level !== null) detail += (detail ? "\n" : "") + "Level " + row.Level + ".";
            owner.bindDCDArchiveTip($("<div class='dcd-archive-name title-font-normal font-color-title' />")
                .text(row.Name + (row.Title ? " " + row.Title : "")).appendTo(words), row.Name + (row.Title ? " " + row.Title : ""), detail);
            owner.renderDCDArchiveFacts(words, row);
            var slot = $("<div class='dcd-search-open' />").appendTo(entry);
            var identity = row.Kind + ":uid:" + row.UID;
            if (row.HasDossier) owner.mDCDSearchRowKeys[identity] = row;
            if (row.HasDossier) keys(slot.createImageButton(Path.GFX + "ui/icons/contract_scroll.png", function (opener) {
                if (!indexVisible(owner) || !owner.mDCDSearchLoaded || owner.mDCDSearchPending || owner.mDCDSearchRowKeys[identity] !== row) return;
                menu(owner, false);
                if (row.Kind === "former") owner.openDCDFormer(row.UID, owner.mDCDArchiveEpoch, opener[0]);
                else owner.openDCDMemorial(row.UID, owner.mDCDSearchMemorialEpoch, opener[0]);
            }, "dcd-obituary-button dcd-archive-open-icon", 2)).attr("aria-label", "Dossier for " + row.Name);
        });
        var total = owner.mDCDSearchTotal, offset = owner.mDCDSearchOffset;
        owner.mDCDSearchPageLabel.text(total ? (offset + 1) + "–" + Math.min(offset + rows.length, total) + " / " + total : "");
        owner.mDCDSearchList.trigger("update", true).trigger("scroll", {top: owner.mDCDSearchScroll[offset] || 0});
        controls(owner);
    }
    p.rememberDCDArchiveSearch = function () {
        if (this.mDCDSearchList) this.mDCDSearchScroll[this.mDCDSearchOffset || 0] = this.mDCDSearchList.aciScrollBar("container").scrollTop();
    };
    p.restoreDCDArchiveSearch = function () {
        if (!this.mDCDSearchActive || this.mDCDMemorialView) return;
        this.mDCDNativeChildren.hide(); this.mDCDFormerPanel.hide(); this.mDCDTabs.hide(); this.mDCDSearchPanel.show();
        this.clearDCDArchiveTips(this.mDialogContainer.findDialogTitle());
        this.mDialogContainer.findDialogTitle().removeClass("dcd-archive-title").text("Archive");
        this.mDialogContainer.findDialogSubTitle().text("");
        this.mLeaveButton.find(".label").text("Back"); keys(this.mLeaveButton.addClass("dcd-search-back"));
        this.mDCDSearchList.trigger("update", true).trigger("scroll", {top: this.mDCDSearchScroll[this.mDCDSearchOffset] || 0});
        controls(this);
    };
    p.requestDCDArchiveSearch = function (offset) {
        if (!this.mDCDSearchActive || this.mDCDMemorialView || !available(this) || !integer(offset, 0) || (offset > 0 && !this.mDCDSearchLoaded) ||
            !integer(this.mDCDArchiveEpoch, 0) || !integer(this.mDCDSearchMemorialEpoch, 0)) return;
        this.rememberDCDArchiveSearch();
        var owner = this, handle = this.mSQHandle, container = this.mContainer, epoch = this.mDCDArchiveEpoch;
        var memorialEpoch = this.mDCDSearchMemorialEpoch, openID = this.mDCDSearchOpenID, revision = this.mDCDSearchRevision;
        var request = this.mDCDSearchRequest = (this.mDCDSearchRequest || 0) + 1, query = this.mDCDSearchQuery, scope = this.mDCDSearchScope, sort = this.mDCDSearchSort;
        this.mDCDSearchPending = true; this.mDCDSearchPageLabel.text("Searching…"); controls(this);
        SQ.call(handle, "onDCDQueryArchiveSearch", {epoch: epoch, memorialEpoch: memorialEpoch, requestId: request, revision: revision,
            query: query, scope: scope, sort: sort, offset: offset, limit: 50}, function (result) {
            if (!owner.mDCDSearchActive || owner.mDCDMemorialView || owner.mDCDSearchOpenID !== openID || owner.mDCDSearchRevision !== revision ||
                owner.mDCDSearchRequest !== request || owner.mDCDArchiveEpoch !== epoch || owner.mDCDSearchMemorialEpoch !== memorialEpoch ||
                owner.mSQHandle !== handle || owner.mContainer !== container || !available(owner)) return;
            owner.mDCDSearchPending = false;
            var valid = result && result.Success === true && result.Epoch === epoch && result.MemorialEpoch === memorialEpoch &&
                result.RequestId === request && result.Revision === revision && result.Query === query && result.Scope === scope && result.Sort === sort &&
                result.Offset === offset && result.Limit === 50 && integer(result.Total, 0) && Array.isArray(result.Rows) &&
                result.Rows.length === Math.min(50, Math.max(0, result.Total - offset)), seen = {};
            if (valid) result.Rows.forEach(function (row) {
                var key = row && row.Kind + ":" + (row.HasDossier ? "uid:" + row.UID : "native:" + row.NativeIndex);
                if (!validRow(row) || seen[key] || scope !== "all" && row.Kind !== scope) valid = false;
                else seen[key] = true;
            });
            if (!valid) { owner.mDCDSearchLoaded = false; owner.mDCDSearchTotal = 0; owner.mDCDSearchRowKeys = {};
                owner.clearDCDArchiveTips(owner.mDCDSearchList); owner.mDCDSearchList.findListScrollContainer().empty(); owner.mDCDSearchPageLabel.text("Records unavailable. Search to retry."); controls(owner); return; }
            owner.mDCDSearchTotal = result.Total;
            if (result.Total && offset >= result.Total) { owner.requestDCDArchiveSearch(Math.floor((result.Total - 1) / 50) * 50); return; }
            owner.mDCDSearchOffset = result.Total ? offset : 0; owner.mDCDSearchLoaded = true; render(owner, result.Rows);
        });
    };
    p.applyDCDArchiveSearch = function () {
        if (this.mDCDSearchComposing || !this.mDCDSearchActive || this.mDCDMemorialView || !available(this)) return;
        menu(this, false);
        var query = text(this.mDCDSearchInput.getInputText());
        if (query === null) { cancel(this); this.mDCDSearchDirty = true; invalidate(this, "Use one short line."); return; }
        cancel(this); this.mDCDSearchRevision++; this.mDCDSearchQuery = query; this.mDCDSearchScroll = {}; this.mDCDSearchOffset = 0;
        this.mDCDSearchLoaded = false; this.mDCDSearchDirty = false; this.mDCDSearchTotal = 0; this.mDCDSearchRowKeys = {};
        this.requestDCDArchiveSearch(0);
    };
    p.openDCDArchiveSearch = function () {
        if (this.mDCDSearchActive || this.mDCDMemorialView || !available(this) || !integer(this.mDCDArchiveEpoch, 0) || !integer(this.mDCDSearchMemorialEpoch, 0)) return;
        this.mContainer.find("[data-dcd-archive-tip]").trigger("hide-tooltip");
        this.closeDCDMemorial(false); this.mDCDPageRequest = (this.mDCDPageRequest || 0) + 1; this.mDCDPagePending = false;
        if (this.mDCDTab === "former") this.mDCDFormerScroll[this.mDCDFormerOffset] = this.mDCDFormerList.aciScrollBar("container").scrollTop();
        else this.mDCDObituaryScroll = this.mListContainer.aciScrollBar("container").scrollTop();
        this.mDCDSearchActive = true; this.mDCDSearchOpenID = (this.mDCDSearchOpenID || 0) + 1; this.mDCDSearchMenuRevision = 0;
        this.mDCDSearchLeaveState = {tabindex: this.mLeaveButton.attr("tabindex"), role: this.mLeaveButton.attr("role")};
        SQ.call(this.mSQHandle, "onDCDArchiveSearchOpened", {epoch: this.mDCDArchiveEpoch, memorialEpoch: this.mDCDSearchMemorialEpoch, openID: this.mDCDSearchOpenID});
        this.restoreDCDArchiveSearch(); this.mDCDSearchInput.focus();
        if (!this.mDCDSearchLoaded && !this.mDCDSearchDirty) this.requestDCDArchiveSearch(this.mDCDSearchOffset || 0);
    };
    p.closeDCDArchiveSearch = function (restoreFocus) {
        if (!this.mDCDSearchActive) return;
        this.mDCDSearchPanel.find("[data-dcd-archive-tip]").trigger("hide-tooltip");
        this.closeDCDMemorial(false); this.rememberDCDArchiveSearch(); cancel(this);
        if (this.mSQHandle !== null) SQ.call(this.mSQHandle, "onDCDArchiveSearchClosed", {epoch: this.mDCDArchiveEpoch, memorialEpoch: this.mDCDSearchMemorialEpoch, openID: this.mDCDSearchOpenID});
        this.mDCDSearchActive = false; this.mDCDSearchPanel.hide(); menu(this, false); this.mDCDSearchComposing = false; this.mDCDSearchSuppressKey = false;
        this.mLeaveButton.find(".label").text("Close"); this.mLeaveButton.off("keydown.dcd-search").removeClass("dcd-search-back");
        var state = this.mDCDSearchLeaveState, owner = this;
        if (state) ["tabindex", "role"].forEach(function (name) { if (state[name] === undefined) owner.mLeaveButton.removeAttr(name); else owner.mLeaveButton.attr(name, state[name]); });
        this.mDCDSearchLeaveState = null; selectTab.call(this, this.mDCDTab);
        if (restoreFocus !== false && this.mDCDSearchEntry.is(":visible")) this.mDCDSearchEntry.focus();
    };
    p.closeDCDArchiveSearchMenu = function (request) {
        if (!indexVisible(this) || !this.mDCDSearchMenu.is(":visible") || !request || request.epoch !== this.mDCDArchiveEpoch || request.memorialEpoch !== this.mDCDSearchMemorialEpoch ||
            request.openID !== this.mDCDSearchOpenID || !integer(request.menuRevision, 1) || request.menuRevision !== this.mDCDSearchMenuRevision) return;
        menu(this, false, true);
    };
    p.createDIV = function () {
        create.apply(this, arguments);
        var owner = this, content = this.mDialogContainer.findDialogContentContainer();
        this.mDCDSearchEntry = keys($("<div class='dcd-search-entry-slot' />").appendTo(this.mDCDTabs).createTextButton("Search", function () { owner.openDCDArchiveSearch(); }, "dcd-archive-tab", 2));
        this.mDCDSearchPanel = $("<div class='dcd-search-panel' />").appendTo(content).hide();
        var toolbar = $("<div class='dcd-search-query-row' />").appendTo(this.mDCDSearchPanel);
        this.mDCDSearchInput = $("<div class='dcd-search-input-slot' />").appendTo(toolbar).createInput("", 0, 120, 1, function () {}, "dcd-search-input");
        this.mDCDSearchInput.attr("aria-label", "Search final names, titles and recorded reasons").attr("placeholder", "Name, title or reason").off("keydown.input keyup.input");
        this.mDCDSearchInput.on("input.dcd-search", function () { if (!indexVisible(owner)) return; cancel(owner); owner.mDCDSearchDirty = true; invalidate(owner, "Press Enter to search."); });
        this.mDCDSearchInput.on("compositionstart.dcd-search", function () { if (!indexVisible(owner)) return; owner.mDCDSearchComposing = true; controls(owner); });
        this.mDCDSearchInput.on("compositionend.dcd-search", function () { if (!indexVisible(owner)) return; owner.mDCDSearchComposing = false; controls(owner); });
        this.mDCDSearchInput.on("keydown.dcd-search", function (event) {
            var nativeEvent = event.originalEvent || event;
            if (event.which === 13 || event.which === 27) {
                event.preventDefault(); event.stopPropagation();
                if (owner.mDCDSearchComposing || owner.mDCDSearchSuppressKey || event.isComposing || nativeEvent.isComposing) { owner.mDCDSearchSuppressKey = true; return; }
                if (event.which === 13) owner.applyDCDArchiveSearch(); else back(owner);
            }
        }).on("keyup.dcd-search", function (event) { if (event.which === 13 || event.which === 27) { event.preventDefault(); event.stopPropagation(); owner.mDCDSearchSuppressKey = false; } });
        this.mDCDSearchSubmit = keys($("<div class='dcd-search-submit-slot' />").appendTo(toolbar).createTextButton("Search", function () { owner.applyDCDArchiveSearch(); }, "dcd-archive-tab", 2));
        var options = $("<div class='dcd-search-options' />").appendTo(this.mDCDSearchPanel); this.mDCDSearchScopeButtons = {};
        [["all", "All"], ["fallen", "Fallen"], ["former", "Former"]].forEach(function (scope) {
            var button = keys($("<div class='dcd-search-scope-slot' />").appendTo(options).createTextButton(scope[1], function () {
                if (!indexVisible(owner)) return;
                owner.mDCDSearchScope = scope[0]; Object.keys(owner.mDCDSearchScopeButtons).forEach(function (key) { owner.mDCDSearchScopeButtons[key].toggleClass("is-active", key === scope[0]).attr("aria-pressed", String(key === scope[0])); }); owner.applyDCDArchiveSearch();
            }, "dcd-archive-tab", 2)).attr("aria-pressed", String(scope[0] === "all")).toggleClass("is-active", scope[0] === "all");
            owner.mDCDSearchScopeButtons[scope[0]] = button;
        });
        this.mDCDSearchSortButton = keys($("<div class='dcd-search-sort-slot' />").appendTo(options).createTextButton("Sort: Recent", function () {
            if (!indexVisible(owner)) return;
            menu(owner, !owner.mDCDSearchMenu.is(":visible"));
        }, "dcd-archive-tab dcd-wide-button", 2)).attr("aria-haspopup", "true");
        this.mDCDSearchMenu = $("<div class='dcd-search-sort-menu' />").appendTo(this.mDCDSearchPanel).hide();
        sorts.forEach(function (sort) { keys($("<div class='dcd-search-sort-choice' />").appendTo(owner.mDCDSearchMenu).createTextButton(sort[1], function () {
            if (!indexVisible(owner)) return;
            owner.mDCDSearchSort = sort[0]; owner.mDCDSearchSortButton.find(".label").text("Sort: " + sort[1]); owner.applyDCDArchiveSearch(); owner.mDCDSearchSortButton.focus();
        }, "dcd-archive-tab dcd-wide-button", 2)); });
        this.mDCDSearchList = $("<div class='dcd-search-list-layout' />").appendTo(this.mDCDSearchPanel).createList(14, null, true);
        var pager = $("<div class='dcd-search-pager' />").appendTo(this.mDCDSearchPanel);
        this.mDCDSearchPrevious = keys($("<div class='dcd-archive-page-slot' />").appendTo(pager).createTextButton("Previous", function () { owner.requestDCDArchiveSearch(Math.max(0, owner.mDCDSearchOffset - 50)); }, "dcd-archive-tab", 2));
        this.mDCDSearchPageLabel = $("<div class='dcd-search-page-label text-font-normal' role='status' />").appendTo(pager);
        this.mDCDSearchNext = keys($("<div class='dcd-archive-page-slot' />").appendTo(pager).createTextButton("Next", function () { owner.requestDCDArchiveSearch(owner.mDCDSearchOffset + 50); }, "dcd-archive-tab", 2));
        this.mDCDSearchPanel.on("keydown.dcd-search", function (event) {
            if (event.which === 27) {
                event.preventDefault(); event.stopPropagation();
                if (!owner.mDCDSearchComposing && !event.isComposing && !(event.originalEvent || event).isComposing) back(owner);
            }
        });
        this.mDCDSearchPanel.on("click.dcd-search", function (event) { if (!indexVisible(owner)) return; if (!jQuery.contains(owner.mDCDSearchMenu[0], event.target) && event.target !== owner.mDCDSearchMenu[0] &&
            event.target !== owner.mDCDSearchSortButton[0] && !jQuery.contains(owner.mDCDSearchSortButton[0], event.target)) menu(owner, false); });
        this.mDCDSearchQuery = ""; this.mDCDSearchScope = "all"; this.mDCDSearchSort = "recent"; this.mDCDSearchRevision = 0; this.mDCDSearchOffset = 0; this.mDCDSearchTotal = 0; this.mDCDSearchScroll = {}; controls(this);
    };
    p.closeDCDMemorial = function () { var mounted = !!this.mDCDMemorialView, result = closeMemorial.apply(this, arguments); if (mounted && this.mDCDSearchActive) this.restoreDCDArchiveSearch(); return result; };
    p.selectDCDArchiveTab = function (kind) { if (this.mDCDSearchActive) this.closeDCDArchiveSearch(false); return selectTab.apply(this, arguments); };
    p.notifyBackendCloseButtonPressed = function () { if (!this.mDCDMemorialView && this.mDCDSearchActive) return this.closeDCDArchiveSearch(); return close.apply(this, arguments); };
    p.loadFromData = function (data) {
        if (data) {
            this.closeDCDArchiveSearch(false); cancel(this); this.mDCDSearchMemorialEpoch = data.dcdMemorialEpoch;
            this.mDCDSearchLoaded = false; this.mDCDSearchDirty = false; this.mDCDSearchSuppressKey = false; this.mDCDSearchScroll = {}; this.mDCDSearchOffset = 0; this.mDCDSearchTotal = 0;
            this.clearDCDArchiveTips(this.mDCDSearchList); this.mDCDSearchList.findListScrollContainer().empty();
        }
        if (data) {
            this.mDCDSearchRevision++; this.mDCDSearchQuery = ""; this.mDCDSearchScope = "all"; this.mDCDSearchSort = "recent";
            this.mDCDSearchInput.setInputText(""); this.mDCDSearchSortButton.find(".label").text("Sort: Recent");
            var owner = this; Object.keys(this.mDCDSearchScopeButtons).forEach(function (key) { owner.mDCDSearchScopeButtons[key].toggleClass("is-active", key === "all").attr("aria-pressed", String(key === "all")); });
        }
        var result = load.apply(this, arguments); controls(this); return result;
    };
    p.hide = function () { this.mDCDArchiveClosing = true; this.closeDCDArchiveSearch(false); cancel(this); return hide.apply(this, arguments); };
    p.notifyBackendOnShown = function () { var result = shown.apply(this, arguments); controls(this); return result; };
    p.destroyDIV = function () {
        this.closeDCDArchiveSearch(false); cancel(this);
        if (this.mDCDSearchList) this.clearDCDArchiveTips(this.mDCDSearchList);
        if (this.mDCDSearchList) this.mDCDSearchList.destroyList();
        if (this.mDCDSearchInput) this.mDCDSearchInput.off(".dcd-search");
        if (this.mDCDSearchPanel) this.mDCDSearchPanel.off(".dcd-search");
        this.mDCDSearchPanel = null; this.mDCDSearchList = null; this.mDCDSearchMemorialEpoch = null; this.mDCDSearchActive = false;
        this.mDCDSearchInput = null; this.mDCDSearchEntry = null; this.mDCDSearchSubmit = null; this.mDCDSearchPrevious = null; this.mDCDSearchNext = null;
        this.mDCDSearchMenu = null; this.mDCDSearchSortButton = null; this.mDCDSearchScopeButtons = {}; this.mDCDSearchRowKeys = {}; this.mDCDSearchScroll = {};
        this.mDCDSearchLoaded = false; this.mDCDSearchComposing = false;
        return destroy.apply(this, arguments);
    };
}());
