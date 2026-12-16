/* Common dossier/archive renderer and its guarded personal actions. */
(function () {
    "use strict";
    var tooltipBindings = {}, nextTooltipToken = 0;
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
        var buildTooltip = tooltipProto.buildFromData;
        tooltipProto.buildFromData = function () {
            var current = this.mCurrentData;
            this.mContainer.toggleClass("dcd-stat-tooltip", !!(current && (current.modId === "mod_dynamic_character_dossier" || current.statusEffectId === "effects.dcd_distinction")));
            return buildTooltip.apply(this, arguments);
        };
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
        element.attr('data-dcd-tooltip', token).data("dcd-tooltip-token", token).bindTooltip(data);
    }

    function detach(dataSource, channel, callback) {
        // Vanilla removeListener uses Array.remove, absent in the installed Coherent VM.
        // Remove only our own callback; do not patch the global array or native method.
        var listeners = dataSource.mEventListener[channel];
        if (!listeners) return;
        var index = jQuery.inArray(callback, listeners);
        if (index !== -1) listeners.splice(index, 1);
    }


    function clearChronicle(owner) {
        if (!owner.mDCDList) return;
        rememberScroll(owner);
        owner.mDCDList.destroyList();
        owner.mDCDList = null;
        owner.mDCDPendingScroll = null;
    }

    function hideDossierTooltips(owner, unbind, scope) {
        var container = scope || owner.mDCDPanel;
        if (!container) return;
        if (!scope) owner.mDCDTooltipEpoch = (owner.mDCDTooltipEpoch || 0) + 1;
        container.find('[data-dcd-tooltip]').each(function () {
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
                owner.mDCDPage = "milestones";
                if (owner.mDCDSharedState) owner.mDCDSharedState.page = "milestones";
                Object.keys(owner.mDCDPositions).forEach(function (position) {
                    if (position.indexOf(key + ":") === 0) delete owner.mDCDPositions[position];
                });
                delete owner.mDCDFilters[d.UID];
            }
            state = owner.mDCDModes[key] = {epoch: epoch, mode: "milestones", section: "distinctions", milestone: null};
        }
        return state;
    }

    function changeMode(owner, mode, milestone) {
        var brother = owner.mDataSource.getSelectedBrother(), d = brother && brother.dossier;
        if (!d) return;
        var state = personalState(owner, d);
        owner.mDCDPage = mode;
        if (owner.mDCDSharedState) owner.mDCDSharedState.page = owner.mDCDPage;
        state.mode = mode;
        state.notice = null;
        if (mode !== "milestones") actions.clearVisibleHonours(owner);
        if (milestone !== undefined) state.milestone = milestone;
        render(owner);
        var focus = owner.mDCDPanel.find('[data-page="' + mode + '"]');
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

    function renderPersonalDetails(owner, parent, d) {
        var details = d.PersonalDetails, notes = details && details.Notes || [];
        if (details && !frozen(d)) {
            var add = keyboardButton($("<div class='dcd-note-add-slot' />").appendTo(parent).createTextButton("Add note", function () { actions.openNoteDialog(owner, "add", null); }, "dcd-note-button", 2));
            enableDossierButton(add, notes.length < details.NoteLimit);
        }
        if (!notes.length) $("<div class='dcd-personal-muted' />").text("No notes yet.").appendTo(parent);
        for (var i = notes.length - 1; i >= 0; --i) actions.renderCaptainNote(owner, parent, d, notes[i]);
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
        var cell = $("<div class='dcd-counter' />").attr("data-counter", id).attr("aria-label", name + ": " + formatNumber(value) + (daily ? " per day" : "")).appendTo(parent);
        if (icon) {
            var slot = $("<span class='dcd-counter-icon' />").toggleClass("is-battles", id === "battles").appendTo(cell);
            $("<img alt='' />").attr("src", Path.GFX + icon).appendTo(slot);
        } else $("<span class='dcd-counter-label' />").text(name + ":\u00a0").appendTo(cell);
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

    function renderOverview(owner, parent, d, brother) {
        var summary = $("<div class='dcd-summary' />").appendTo(parent);
        if (frozen(d)) {
            var fallen = $("<div class='dcd-fallen' />").appendTo(summary);
            $("<div class='dcd-heading' />").text(d.Name + (d.Title ? " " + d.Title : "")).appendTo(fallen);
            if (d.Former) {
                $("<div class='dcd-death-line' />").text((d.Departure.Kind === "dismissed" ? "Dismissed — Day " : "Left the company — Day ") + d.Departure.Day).appendTo(fallen);
                if (d.Departure.Reason) $("<div class='dcd-departure-reason' />").text("“" + d.Departure.Reason + "”").appendTo(fallen);
            } else $("<div class='dcd-death-line' />").text((d.Death.Kind === "missing" ? "Missing — Day " : "Fallen — Day ") + d.Death.Day).appendTo(fallen);
        }
        var identity = $("<div class='dcd-introduction' />").appendTo(summary);
        // Provenance stays in the structured API; the character page tells his story.
        $("<div class='dcd-background dcd-identity dcd-heading title-font-normal font-color-title' />").text(d.Background.replace(/^Background:\s*/, "")).appendTo(identity);
        var recordTip = tooltipIdentity(d, brother, 'Record');
        bindDossierTooltip(owner, identity, recordTip);
        var grid = $("<div class='dcd-record-grid' />").appendTo(summary);
        var c = d.Counters;
        function cell(label) {
            var item = $("<div class='dcd-record-stat' />").appendTo(grid);
            $("<span class='dcd-record-stat-label' />").text(label).appendTo(item);
            return item;
        }
        [
            ["battles", "Battles", c.battles, "ui/icons/melee_skill.png"],
            ["victories", "Victories", c.victories, "ui/icons/ambition.png"],
            ["retreats", "Retreats and defeats", c.retreats, "ui/skin/icon_retreat.png"],
            ["kills", "Kills", c.kills, "ui/icons/kills.png"],
            ["injuries", "Injuries", c.injuries, "ui/icons/days_wounded.png"],
            ["days", "Days served", d.DaysWithCompany, "ui/icons/action_points.png"]
        ].forEach(function (value) {
            counter(owner, cell(value[1]), d, brother, value[0], value[1], value[2], value[3], false);
        });
        var details = d.PersonalDetails || {};
        var stats = details.Stats || [];
        stats.filter(function (stat) { return !stat.Provider; }).forEach(function (stat) {
            var spec = {
                arena_victories: ["Arena wins", "ui/icons/ambition.png"],
                champion_kills: ["Champions", "ui/icons/miniboss.png"],
                company_retreats: ["Company retreats", "ui/skin/icon_retreat.png"],
                undead_battles: ["Undead battles", "ui/icons/obituary.png"],
                survivals: ["Rescues", "ui/icons/health.png"],
                current_permanent_injuries: ["Lasting wounds", "ui/icons/days_wounded.png"]
            }[stat.ID] || [stat.Name, "ui/icons/special.png"];
            var item = cell(spec[0]).attr("data-personal-stat", stat.ID);
            var value = stat.Value === null || stat.Value === undefined ? "—" : formatNumber(stat.Value);
            recordValue(item, value, spec[1], stat.Name);
            bindRecordDetail(owner, item, d, brother, "stat:" + stat.ID);
        });
        // Current requirements share the same cells; frozen records have none.
        if (!frozen(d) && d.CurrentUpkeep) {
            counter(owner, cell("Daily wage").addClass("dcd-current-requirement"), d, brother, "daily_wage", "Crowns", d.CurrentUpkeep.DailyWage, "ui/icons/asset_daily_money.png", true);
            counter(owner, cell("Provisions").addClass("dcd-current-requirement"), d, brother, "daily_provisions", "Provisions", d.CurrentUpkeep.DailyProvisions, "ui/icons/asset_daily_food.png", true);
        }
        var best = details.BestBattle;
        var battle = cell("Best battle").attr("data-record", "best_battle");
        recordValue(battle, best ? formatNumber(best.Kills) + (best.Kills === 1 ? " kill" : " kills") : "—", "ui/icons/kills.png", "Best battle");
        bindRecordDetail(owner, battle, d, brother, "best_battle");
        var strongest = cell("Strongest foe").attr("data-record", "strongest_opponent");
        recordValue(strongest, d.NotableKill ? d.NotableKill.enemy : "—", "ui/icons/miniboss.png", "Strongest opponent");
        bindRecordDetail(owner, strongest, d, brother, "strongest_opponent");
        var extra = stats.filter(function (stat) { return !!stat.Provider; });
        if (extra.length) {
            var section = $("<div class='dcd-provider-records' />").appendTo(summary);
            $("<div class='dcd-personal-heading' />").text("Other records").appendTo(section);
            grid = $("<div class='dcd-record-grid' />").appendTo(section);
            extra.forEach(function (stat) {
                var item = cell(stat.Name).attr("data-personal-stat", stat.ID);
                recordValue(item, formatNumber(stat.Value), "ui/icons/special.png", stat.Name);
                bindRecordDetail(owner, item, d, brother, "stat:" + stat.ID);
            });
        }
    }

    function recordValue(parent, value, icon, label) {
        var line = $("<div class='dcd-counter' />").attr("aria-label", label + ": " + value).appendTo(parent);
        $("<img alt='' />").attr("src", Path.GFX + icon).appendTo($("<span class='dcd-counter-icon' />").appendTo(line));
        $("<span class='dcd-counter-value' />").text(value).appendTo(line);
    }

    function bindRecordDetail(owner, element, d, brother, id) {
        var tooltip = tooltipIdentity(d, brother, "RecordDetail");
        tooltip.detailId = id;
        bindDossierTooltip(owner, element, tooltip);
    }

    function fitDossierRows(owner) {
        if (!owner.mDCDList) return;
        var list = owner.mDCDList, layout = list.parent(), viewport = list.aciScrollBar("container"), before = layout.height();
        layout.css({height: "", flex: ""});
        var room = layout.height(), start = viewport[0].getBoundingClientRect().top, end = 0, top = viewport.scrollTop();
        var rows = ".dcd-entry,.dcd-captain-note";
        list.find(rows).each(function () {
            var edge = this;
            var bottom = edge.getBoundingClientRect().bottom - start + top + (parseFloat($(edge).css("margin-bottom")) || 0);
            // A final memory also owns the trailing day-group/content spacing.
            // Cutting at its border box invents native ACI overflow even when
            // every word fits. Include closing ancestors, never following rows.
            while (edge.parentNode && edge.parentNode !== viewport[0] && !edge.nextElementSibling) {
                edge = edge.parentNode;
                bottom = Math.max(bottom, edge.getBoundingClientRect().bottom - start + top + (parseFloat($(edge).css("margin-bottom")) || 0));
            }
            if (edge.parentNode === viewport[0] && !edge.nextElementSibling) bottom += parseFloat(viewport.css("padding-bottom")) || 0;
            if (bottom <= room + .5) end = Math.ceil(bottom);
        });
        if (end > 0 && end < room) layout.css({height: end, flex: "0 0 auto"});
        return Math.abs(layout.height() - before) > .5;
    }

    function renderPageChrome(owner, page) {
        var body = $("<div class='dcd-body' />").appendTo(owner.mDCDPanel);
        // Independent native text buttons: never join the header's tab-button group.
        var nav = $("<div class='dcd-page-nav' role='tablist' aria-label='Dossier pages' />").appendTo(body);
        var pages = [["milestones", "Milestones"], ["overview", "Record"], ["chronicle", "Chronicle"]];
        pages.forEach(function (option) {
            var button = keyboardButton($("<div class='dcd-page-slot' />").appendTo(nav).createTextButton(option[1], function () {
                changeMode(owner, option[0]);
                owner.mDCDPanel.find('[data-page="' + option[0] + '"]').focus();
            }, "dcd-page-button", 2));
            button.attr("data-page", option[0]).attr("role", "tab").attr("aria-selected", String(page === option[0])).toggleClass("is-active", page === option[0]);
        });
        nav.on("keydown.dcd", function (event) {
            if (event.which === 37 || event.which === 39) {
                event.preventDefault();
                var focused = $(event.target).closest("[data-page]").attr("data-page") || page;
                var index = pages.map(function (p) { return p[0]; }).indexOf(focused);
                var next = pages[(index + (event.which === 37 ? pages.length - 1 : 1)) % pages.length][0];
                changeMode(owner, next);
                owner.mDCDPanel.find('[data-page="' + next + '"]').focus();
            }
        });
        var shell = $("<div class='dcd-chronicle-shell' />").toggleClass("is-overview", page === "overview").toggleClass("is-milestones", page === "milestones").appendTo(body);
        var heading = $("<div class='dcd-chronicle-heading title-font-normal font-color-title' />").text("").appendTo(shell);
        if (page !== 'chronicle') heading.hide();
        $("<span class='dcd-scroll-hint text-font-small' />").appendTo(heading);
        return shell;
    }

    function renderFilterMenu(owner, d, page, shell) {
        var filter = owner.mDCDFilters[d.UID] || "all";
        var options = page === "chronicle" ? [["all", "All"], ["battles", "Battles"], ["injuries", "Injuries"], ["events", "Events"], ["milestones", "Awards"], ["notes", "Notes"]] : [];
        var filters = $("<div class='dcd-filters' />").appendTo(shell);
        var filterMenu = $("<div class='dcd-filter-menu' />").hide();
        if (options.length) {
            var filterLabel = options.filter(function (option) { return option[0] === filter; })[0][1];
            var filterToggle = keyboardButton($("<div class='dcd-filter-slot' />").appendTo(filters).createTextButton(filterLabel, function () {
                filterMenu.toggle(); filterToggle.attr('aria-expanded', String(filterMenu.is(':visible')));
            }, "dcd-filter-toggle", 2)).attr('aria-label', 'Filter memories').attr('data-filter-menu', 'toggle').attr('aria-haspopup', 'menu').attr('aria-expanded', 'false');
            $("<img class='dcd-filter-arrow' alt='' />").attr('src', Path.GFX + 'ui/skin/icon_expand.png').appendTo(filterToggle);
            filters.on('keydown.dcd-filter', function (event) {
                if (event.which === 27 && filterMenu.is(':visible')) {
                    event.preventDefault(); event.stopPropagation(); filterMenu.hide(); filterToggle.attr('aria-expanded', 'false').focus();
                }
            });
        }
        filterMenu.appendTo(filters);
        options.forEach(function (option) {
            var button = keyboardButton($("<div class='dcd-filter-slot' />").appendTo(filterMenu).createTextButton(option[1], function () {
                if (filter === option[0]) { filterMenu.hide(); filterToggle.attr('aria-expanded', 'false').focus(); return; }
                owner.mDCDFilters[d.UID] = option[0]; render(owner);
                owner.mDCDPanel.find('[data-filter-menu="toggle"]').focus();
            }, "dcd-filter", 2));
            var active = filter === option[0];
            button.attr("data-filter", option[0]).attr("aria-pressed", String(active)).toggleClass("is-active", active);
        });
        if (!options.length) filters.remove();
        return filter;
    }


    var actions = window.DCDActions({
        frozen: frozen, bindDossierTooltip: bindDossierTooltip, hideDossierTooltips: hideDossierTooltips,
        keyboardButton: keyboardButton, enableDossierButton: enableDossierButton, personalState: personalState,
        tooltipIdentity: tooltipIdentity, render: function (owner) { render(owner); }
    });

    var chronicle = window.DCDChronicle({
        renderCaptainNote: actions.renderCaptainNote,
        bindRecordDetail: bindRecordDetail,
        tooltipIdentity: tooltipIdentity,
        bindDossierTooltip: bindDossierTooltip
    });

    function render(owner) {
        actions.closeNoteDialog(owner);
        layoutDossierEntry(owner);
        var brother = owner.mDataSource.getSelectedBrother();
        var d = brother && brother.dossier;
        ["mDCDDistinctionOperation", "mDCDEpithetOperation"].forEach(function (key) {
            if (owner[key] && !actions.actionTargetCurrent(owner, owner[key], brother)) owner[key] = null;
        });
        if (owner.mDCDButton) enableDossierButton(owner.mDCDButton, !!d).attr("aria-pressed", String(!!owner.mDCDActive));
        if (!owner.mDCDActive) return;
        var focused = $(document.activeElement), insidePanel = focused.closest(".dcd-panel")[0] === owner.mDCDPanel[0];
        var focusedPage = insidePanel && focused.attr("data-page");
        var focusedFilter = insidePanel && (focused.attr("data-filter-menu") || focused.attr("data-filter"));
        clearChronicle(owner);
        hideDossierTooltips(owner, true);
        owner.mDCDPanel.empty();
        if (!d) { actions.clearVisibleHonours(owner); $("<div class='dcd-empty' />").text("Dossier unavailable").appendTo(owner.mDCDPanel); return; }
        var state = personalState(owner, d);
        if (owner.mDCDHonoursNoticeState && owner.mDCDHonoursNoticeState !== state) actions.clearVisibleHonours(owner);
        var page = owner.mDCDPage || "milestones";
        if (owner.mDCDCareerTarget && (!careerTargetCurrent(owner, owner.mDCDCareerTarget) ||
            page !== "chronicle" || (owner.mDCDFilters[d.UID] || "all") !== "all")) owner.mDCDCareerTarget = null;
        owner.mDCDPage = page;
        state.mode = page;
        if (page !== "milestones") actions.clearVisibleHonours(owner);
        var shell = renderPageChrome(owner, page);
        var filter = renderFilterMenu(owner, d, page, shell);
        var layout = $("<div class='dcd-chronicle text-font-normal' />").toggleClass("dcd-overview", page === "overview").appendTo(shell);
        var content, customRecord = page === 'overview' && d.PersonalDetails && (d.PersonalDetails.Stats || []).some(function (stat) { return !!stat.Provider; });
        if (page === 'milestones' || (page === 'overview' && !customRecord)) content = $("<div />").addClass(page === 'overview' ? 'dcd-record-content' : 'dcd-milestone-content').appendTo(layout);
        else { owner.mDCDList = layout.createList(14, null, true); content = owner.mDCDList.findListScrollContainer(); }
        if (state.notice && page !== "milestones") $("<div class='dcd-personal-notice dcd-personal-muted' role='status' aria-live='polite' />").text(state.notice).appendTo(content);
        if (page === "milestones") actions.renderMilestones(owner, content, d, state, $("<div class='dcd-milestone-actions' aria-label='Selected milestone' />").appendTo(shell));
        else if (page === "overview") renderOverview(owner, content, d, brother);
        else if (filter === "notes") renderPersonalDetails(owner, content, d, {section: "notes"});
        else chronicle.renderRows(owner, content, d, brother, filter);

        owner.mDCDUID = d.UID;
        owner.mDCDScrollKey = (d.Former ? "former:" : d.Memorial ? "memorial:" : "living:") + d.UID + ":" +
            (page === "chronicle" ? "chronicle:" + filter : page);
        owner.mDCDPendingScroll = owner.mDCDPositions[owner.mDCDScrollKey] || 0;
        if (focusedPage) owner.mDCDPanel.find('[data-page="' + focusedPage + '"]').focus();
        else if (focusedFilter) owner.mDCDPanel.find('[data-filter-menu="toggle"]').focus();
        if (!owner.mDCDList) return;
        owner.mDCDList.on("scroll.dcd", function () { rememberScroll(owner); });
        owner.mDCDList.on("update.dcd", function () {
            if (fitDossierRows(owner)) { owner.mDCDList.trigger("update", true); return; }
            if (owner.mDCDPendingScroll !== null && owner.mDCDList.aciScrollBar("container")[0].clientHeight > 0) {
                var top = owner.mDCDPendingScroll;
                owner.mDCDPendingScroll = null;
                owner.mDCDList.trigger("scroll", {top: top});
            }
            focusCareerTarget(owner);
        });
        bindWheel(owner.mDCDList, layout);
        fitDossierRows(owner);
        owner.mDCDList.trigger("update", true);
    }

    // The native Dismiss popup still owns compensation, Cancel and teardown.
    var releaseDismissal = window.DCDDismissal({
        frozen: frozen, noteText: actions.noteText,
        keyboardButton: keyboardButton, enableButton: enableDossierButton
    });

    // A second host can mount the same renderer without a live actor or native
    // inventory/perk modules. This is internal UI plumbing, not a public mod API.
    window.DCDView = {
        mount: function (panel, snapshot, state) {
            var owner = {mDCDPanel: panel, mDCDButton: null, mDCDActive: true,
                mDCDPositions: state.positions, mDCDFilters: state.filters, mDCDModes: state.modes || (state.modes = {}),
                mDCDList: null, mDCDPendingScroll: null,
                mDCDPage: state.page || "milestones", mDCDSharedState: state,
                mDataSource: {getSelectedBrother: function () {return {dossier: snapshot};}}};
            render(owner); return owner;
        },
        destroy: function (owner) {owner.mDCDCareerTarget = null; actions.closeNoteDialog(owner); clearChronicle(owner); hideDossierTooltips(owner, true); owner.mDCDPanel.empty();}
    };

    var characterScreen = window.DCDCharacterScreen({
        render: render,
        clearVisibleHonours: actions.clearVisibleHonours,
        closeNoteDialog: actions.closeNoteDialog,
        hideDossierTooltips: hideDossierTooltips,
        clearChronicle: clearChronicle,
        keyboardButton: keyboardButton,
        bindDossierTooltip: bindDossierTooltip,
        detach: detach,
        tooltipBindings: tooltipBindings, releaseDismissal: releaseDismissal
    });

    // The renderer is also used by archives; only living hosts have an entry.
    function layoutDossierEntry(owner) { return characterScreen.layout(owner); }
    function openDossier(owner) { return characterScreen.open(owner); }
    function closeDossier(owner) { return characterScreen.close(owner); }
    function entryGap(width, intervals, required, margin) { return characterScreen.gap(width, intervals, required, margin); }
    function shortcutEditable(target) { return characterScreen.editable(target); }
}());
