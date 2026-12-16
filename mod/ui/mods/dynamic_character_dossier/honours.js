/* Optional results recognition. Native Statistics, Loot and Continue stay owned by the game. */
(function () {
    "use strict";
    if (typeof TacticalCombatResultScreen === "undefined") return;
    var proto = TacticalCombatResultScreen.prototype;
    var show = proto.show, hide = proto.hide, destroy = proto.destroyDIV;
    var statistics = proto.switchToStatisticsPanel, loot = proto.switchToLootPanel;

    function integral(value, minimum) {
        return typeof value === "number" && isFinite(value) && value >= minimum && value <= 2147483647 && Math.floor(value) === value;
    }
    function valid(data) {
        return data && integral(data.Epoch, 0) && integral(data.BattleID, 1) &&
            integral(data.Day, 1) && typeof data.Encounter === "string" && integral(data.AwardCount, 1) &&
            jQuery.isArray(data.Entries) && data.Entries.length > 0 && data.Entries.length <= 128 && data.Entries.every(function (row) {
                return row && (row.Kind === "milestone" || row.Kind === "personal_best") && integral(row.UID, 1) &&
                    typeof row.Name === "string" && typeof row.Title === "string" && typeof row.Text === "string" && typeof row.Icon === "string" &&
                    (row.Kind !== "milestone" || typeof row.MilestoneID === "string" && row.MilestoneID.length > 0) &&
                    (row.Fatal === undefined || typeof row.Fatal === "boolean") &&
                    ["unknown", "victory", "withdrawal", "non_victory"].indexOf(row.Outcome) !== -1;
            });
    }
    function text(value) { return typeof value === "string" ? value : ""; }
    function close(owner) {
        if (owner.mDCDHonoursSheet) owner.mDCDHonoursSheet.hide();
        owner.mDCDHonoursOpen = false;
        if (owner.mDCDHonoursButton) owner.mDCDHonoursButton.changeButtonText("Honours");
    }
    function clear(owner) {
        if (owner.mDCDHonoursResize) $(window).off('resize.dcd-honours', owner.mDCDHonoursResize);
        owner.mDCDHonoursResize = null;
        owner.mDCDHonoursGeneration = (owner.mDCDHonoursGeneration || 0) + 1;
        if (owner.mDCDHonoursTimer !== null && owner.mDCDHonoursTimer !== undefined) clearTimeout(owner.mDCDHonoursTimer);
        owner.mDCDHonoursTimer = null;
        if (owner.mDCDHonoursList) owner.mDCDHonoursList.destroyList();
        if (owner.mDCDHonoursSheet) owner.mDCDHonoursSheet.remove();
        if (owner.mDCDHonoursLayout) owner.mDCDHonoursLayout.remove();
        owner.mDCDHonoursSheet = null; owner.mDCDHonoursList = null;
        owner.mDCDHonoursLayout = null; owner.mDCDHonoursButton = null;
        owner.mDCDHonoursOpen = false; owner.mDCDHonoursData = null;
    }
    function acknowledge(owner, available) {
        var data = owner.mDCDHonoursData;
        if (valid(data) && owner.mSQHandle !== null && typeof SQ !== "undefined")
            SQ.call(owner.mSQHandle, "onDCDHonoursPresentation", {Epoch: data.Epoch, BattleID: data.BattleID, Available: available});
    }
    function overlaps(a, b) { return a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top; }
    function slotAvailable(footer, layout) {
        if (!footer || footer.length !== 1 || !layout || !layout.length || !layout[0].getBoundingClientRect) return false;
        var bounds = footer[0].getBoundingClientRect(), candidate = layout[0].getBoundingClientRect(), occupied = false;
        if (!(candidate.right > candidate.left) || !(candidate.bottom > candidate.top) || candidate.left < bounds.left || candidate.right > bounds.right ||
            candidate.top < bounds.top || candidate.bottom > bounds.bottom) return false;
        footer.children().add(footer.find(".ui-control, button")).each(function () {
            if (this === layout[0] || jQuery.contains(layout[0], this) || !$(this).is(":visible") || !this.getBoundingClientRect) return;
            var box = this.getBoundingClientRect();
            if (box.right > box.left && box.bottom > box.top && overlaps(candidate, box)) occupied = true;
        });
        return !occupied;
    }
    function rowElement(row) {
        var element = $('<div class="dcd-honour-row"/>');
        if (row.Kind === "personal_best") element.addClass("dcd-honour-supplement");
        if (row.Fatal === true) element.addClass("dcd-honour-fatal");
        if (row.Class === "Mythical Distinction") element.addClass("dcd-honour-mythic");
        var icon = text(row.Icon);
        if (row.Kind === "milestone" && /^ui\/[a-z0-9_./-]+\.png$/i.test(icon) && icon.indexOf('..') === -1 &&
            /^ui\/milestones\/dcd_tier\/(common|notable|renowned|legendary|mythical)\.png$/.test(row.IconFrame) &&
            integral(row.IconInset, 0) && row.IconInset <= 25) {
            var art = $('<span class="dcd-honour-icon dcd-medal-symbol-art" aria-hidden="true"/>').appendTo(element);
            var aperture = $('<span class="dcd-medal-symbol-window"/>').appendTo(art);
            $('<img class="dcd-medal-symbol" alt=""/>').attr('src', Path.GFX + icon)
                .css('width', (row.IconInset === 0 ? 72 : 10000 / (100 - 2 * row.IconInset)) + '%').appendTo(aperture);
            $('<img class="dcd-medal-frame" alt=""/>').attr('src', Path.GFX + row.IconFrame).appendTo(art);
        } else if (/^ui\/(?:milestones\/(?:dcd\/(?:(?:deeds|stories)\/)?|dcd_0614\/)[a-z0-9_]+\.png|icons\/kills\.png)$/.test(icon))
            $('<img class="dcd-honour-icon"/>').attr("src", Path.GFX + icon).appendTo(element);
        var content = $('<div class="dcd-honour-description"/>').appendTo(element);
        $('<div class="dcd-honour-name title-font-normal font-color-subtitle"/>').text(text(row.Name)).appendTo(content);
        var title = text(row.Title);
        if (row.Kind === 'personal_best' && integral(row.Kills, 0)) title += ' · ' + row.Kills + (row.Kills === 1 ? ' kill' : ' kills');
        $('<div class="dcd-honour-title text-font-normal font-bold font-color-title"/>').text(title).appendTo(content);
        var outcome = row.Outcome === "withdrawal" ? "Withdrawal" : row.Outcome === "non_victory" ? "No victory" : "";
        var status = row.Fatal === true ? "Final battle" + (outcome ? " · " + outcome : "") : outcome;
        if (status) $('<div class="dcd-honour-context text-font-small font-color-description"/>').text(status).appendTo(content);
        return element;
    }
    function fitRows(owner) {
        if (!owner.mDCDHonoursOpen || !owner.mDCDHonoursList) return;
        var list = owner.mDCDHonoursList, body = list.parent();
        body.css({height: '', flex: ''}); list.trigger('update', true);
        var viewport = list.aciScrollBar('container'), start = viewport[0].getBoundingClientRect().top;
        var room = body.height(), scroll = viewport.scrollTop(), end = 0;
        list.find('.dcd-honour-row').each(function () {
            var bottom = this.getBoundingClientRect().bottom - start + scroll + (parseFloat($(this).css('margin-bottom')) || 0);
            if (bottom <= room + .5) end = bottom;
        });
        if (end > 0 && end < room) body.css({height: end, flex: '0 0 auto'});
        list.trigger('update', true);
    }
    function open(owner) {
        var data = owner.mDCDHonoursData;
        if (!valid(data) || !owner.mDCDHonoursButton || owner.mLootPanel.isVisible()) return;
        if (!owner.mDCDHonoursSheet) {
            var sheet = $('<div class="dcd-honours-sheet"/>');
            owner.mContainer.findDialogContentContainer().append(sheet); owner.mDCDHonoursSheet = sheet;
            var heading = $('<div class="dcd-honours-heading"/>').appendTo(sheet);
            $('<div class="title-font-big font-color-title"/>').text("Honours").appendTo(heading);
            $('<div class="text-font-normal font-color-subtitle"/>').text("Day " + data.Day + (text(data.Encounter) ? " — " + data.Encounter : "") +
                "").appendTo(heading);
            var body = $('<div class="dcd-honours-body"/>').appendTo(sheet);
            owner.mDCDHonoursList = body.createList(2.41, "dcd-honours-list", true);
            var rows = owner.mDCDHonoursList.findListScrollContainer();
            for (var i = 0; i < data.Entries.length; i++) rows.append(rowElement(data.Entries[i]));
            if (data.Truncated === true) $('<div class="text-font-normal font-color-description"/>').text("Further distinctions were recorded in the brothers' dossiers.").appendTo(rows);
        }
        if (owner.mStatisticsPanel.mContainer) owner.mStatisticsPanel.mContainer.find(".ui-control, img").trigger("hide-tooltip");
        owner.mDCDHonoursSheet.show(); owner.mDCDHonoursOpen = true;
        // Native scrollbar sizing can run while Loot has hidden this sheet.
        // Refresh after showing it so cached hidden dimensions cannot clip rows.
        owner.mDCDHonoursList.trigger("update", true);
        fitRows(owner);
        if (!owner.mDCDHonoursResize) {
            owner.mDCDHonoursResize = function () { fitRows(owner); };
            $(window).on('resize.dcd-honours', owner.mDCDHonoursResize);
        }
        owner.mDCDHonoursButton.changeButtonText("Back");
    }
    function createButton(owner) {
        var data = owner.mDCDHonoursData;
        if (!valid(data) || !owner.mDialogContainer || !owner.mContainer || owner.mSQHandle === null) return;
        var footer = owner.mDialogContainer.findDialogFooterContainer();
        var layout = $('<div class="dcd-honours-button-slot"/>').css("visibility", "hidden").appendTo(footer);
        var generation = owner.mDCDHonoursGeneration, handle = owner.mSQHandle;
        var button = layout.createTextButton("Honours", function () {
            if (owner.mDCDHonoursGeneration !== generation || owner.mSQHandle !== handle || owner.mDCDHonoursData !== data ||
                owner.mDCDHonoursLayout !== layout || owner.mDCDHonoursButton !== button || !layout.is(":visible")) return;
            if (owner.mDCDHonoursOpen) close(owner); else open(owner);
        }, "", 1).attr("role", "button").attr("tabindex", "0").on("keydown.dcd-honours", function (event) {
            if (event.which === 13 || event.which === 32) { event.preventDefault(); event.stopPropagation(); button.trigger("click"); }
        });
        if (!slotAvailable(footer, layout)) { layout.remove(); acknowledge(owner, false); return; }
        owner.mDCDHonoursLayout = layout; owner.mDCDHonoursButton = button;
        layout.css("visibility", "visible");
        if (owner.mLootPanel.isVisible()) layout.hide();
        // AutoLoot/other result UI can open directly on Loot. A hidden Statistics
        // control must leave recognition available in the brother's next dossier.
        acknowledge(owner, !owner.mLootPanel.isVisible());
    }
    proto.show = function (data) {
        clear(this); this.mDCDHonoursData = data && valid(data.DCDHonours) ? data.DCDHonours : null;
        var result = show.apply(this, arguments), owner = this, generation = this.mDCDHonoursGeneration, handle = this.mSQHandle;
        if (!valid(this.mDCDHonoursData)) return result;
        // Native velocity exposes the modal at animation start. Measure only
        // after that turn; a hidden or occupied footer uses the dossier notice.
        this.mDCDHonoursTimer = setTimeout(function () {
            owner.mDCDHonoursTimer = null;
            if (owner.mDCDHonoursGeneration === generation && owner.mSQHandle === handle) createButton(owner);
        }, 0);
        return result;
    };
    proto.hide = function () { clear(this); return hide.apply(this, arguments); };
    proto.destroyDIV = function () { clear(this); return destroy.apply(this, arguments); };
    proto.switchToStatisticsPanel = function () {
        close(this); var result = statistics.apply(this, arguments);
        if (this.mDCDHonoursLayout) { this.mDCDHonoursLayout.show(); acknowledge(this, true); } return result;
    };
    proto.switchToLootPanel = function () {
        close(this); if (this.mDCDHonoursLayout) this.mDCDHonoursLayout.hide(); return loot.apply(this, arguments);
    };
    proto.dcdResetHonours = function (request) {
        var data = this.mDCDHonoursData;
        if (valid(data) && request && integral(request.Epoch, 0) && integral(request.BattleID, 1)
            && (request.Epoch > data.Epoch || request.Epoch === data.Epoch && request.BattleID > data.BattleID)) clear(this);
    };
}());
