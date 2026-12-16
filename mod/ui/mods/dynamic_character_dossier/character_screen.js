/* Additive character-screen entry and native lifecycle hooks. */
window.DCDCharacterScreen = function (view) {
    "use strict";
    var proto = CharacterScreenRightPanelModule.prototype;
    var register = proto.registerModules, unregister = proto.unregisterModules;
    var inventory = proto.switchToInventory, perks = proto.switchToPerks;
    var tooltipBindings = view.tooltipBindings, releaseDismissal = view.releaseDismissal;
    var render = view.render;
    var clearVisibleHonours = view.clearVisibleHonours;
    var closeNoteDialog = view.closeNoteDialog;
    var hideDossierTooltips = view.hideDossierTooltips;
    var clearChronicle = view.clearChronicle;
    var keyboardButton = view.keyboardButton;
    var bindDossierTooltip = view.bindDossierTooltip;
    var detach = view.detach;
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
        // Reflow only the known vanilla two-tab row, as the working 0.5.1 UI
        // did. Additional mod tabs/controls keep their host's positions.
        var nativeTabs = header.find(".buttons-container.is-middle .l-button"), foreign = false;
        nativeTabs.each(function () {
            if (!$(this).hasClass("is-inventory") && !$(this).hasClass("is-perks")) foreign = true;
        });
        header.find(".ui-control, button, [role='button']").each(function () {
            if (owner.mDCDButton && this === owner.mDCDButton[0]) return;
            var host = $(this).closest(".l-button");
            if (!host.length || !host.hasClass("is-inventory") && !host.hasClass("is-perks") && !host.hasClass("is-close")) foreign = true;
        });
        var vanillaGeometry = nativeTabs.length === 2, reflowed = header.hasClass("dcd-native-tab-row");
        nativeTabs.each(function () {
            if (typeof this.getBoundingClientRect !== "function") {vanillaGeometry = false;return;}
            var tab = this.getBoundingClientRect(), offset = $(this).hasClass("is-perks") ? 17 : 0;
            var expected = (reflowed ? 7.5 : 16) + offset;
            if (Math.abs(tab.left - rect.left - expected * rem) > .3 * rem ||
                Math.abs(tab.right - tab.left - 17.4 * rem) > .3 * rem) vanillaGeometry = false;
        });
        header.toggleClass("dcd-native-tab-row", vanillaGeometry && !foreign && width >= 65 * rem);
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
        var size = 17.4 * rem, left = entryGap(width, intervals.slice(), size, .4 * rem), compact = false;
        if (left === null) { size = 4.3 * rem; left = entryGap(width, intervals.slice(), size, .4 * rem); compact = true; }
        // Vanilla tabs share a .4rem transparent skin gutter. Repeat their
        // 17rem pitch instead of adding another gap after the Perks skin.
        if (!compact && header.hasClass("dcd-native-tab-row") && left !== null &&
            Math.abs(left - 42.3 * rem) < .3 * rem) left = 41.5 * rem;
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
        this.mDCDPage = "milestones";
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
            var target = $(event.target), closeButton = owner.mHeaderModule.mCloseButton;
            // Closing the character screen hides its current tab. The close
            // button does not switch tabs, so preserve the Dossier selection.
            if (closeButton && target.closest(closeButton).length) return;
            if (target.closest(".l-button, .ui-control, button, [role='button']").length) closeDossier(owner);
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
        this.mHeaderModule.mContainer.removeClass("dcd-header dcd-native-tab-row");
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
    return {open: openDossier, close: closeDossier, layout: layoutDossierEntry,
        gap: entryGap, editable: shortcutEditable};
};
