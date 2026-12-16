'use strict';
const assert = require('node:assert/strict');

exports.run = async function (page, report) {
    const panel = page.locator('.character-screen-container .dcd-panel');
    await page.setViewportSize({width:1400,height:1050});
    await page.evaluate(() => {
        const p = dcdPreview, screen = Object.create(CharacterScreen.prototype), call = SQ.call;
        screen.mContainer = $('.character-screen-container').addClass('display-block');
        screen.mCharacterScreenStatuetes = $('<div/>');
        screen.mRightPanelModule = p.owner;
        screen.mDataSource = p.ds;
        screen.mSQHandle = null;
        screen.showBackgroundImage = function () {};
        window.reopenCharacterFixture = {screen, call, closes: 0};
        SQ.call = function (handle, method) {
            if (handle === p.ds.mSQHandle && method === 'onCloseButtonClicked') {
                reopenCharacterFixture.closes++;
                screen.hide();
                return;
            }
            return call.apply(this, arguments);
        };
    });
    const character = page.locator('.character-screen-container');
    const close = page.locator('.is-close .ui-control');
    await page.locator('[data-page="chronicle"]').click();
    await close.click();
    await character.waitFor({state:'hidden'});
    await page.evaluate(() => reopenCharacterFixture.screen.show({}));
    await character.waitFor({state:'visible'});
    assert(await panel.isVisible(), 'Dossier remains open after the native close button and reopen');
    assert.equal(await page.locator('.dcd-entry-button.is-selected').getAttribute('aria-pressed'), 'true');
    assert.equal(await page.locator('[data-page="chronicle"]').getAttribute('aria-selected'), 'true');
    for (const [tab, module] of [['inventory', 'mInventoryModule'], ['perks', 'mPerksModule']]) {
        const button = page.locator('.is-' + tab + ' .ui-control');
        await button.click();
        await close.click();
        await character.waitFor({state:'hidden'});
        await page.evaluate(() => reopenCharacterFixture.screen.show({}));
        await character.waitFor({state:'visible'});
        assert(await page.evaluate(key => dcdPreview.owner[key].container.is(':visible'), module));
        assert(await button.evaluate(e => e.classList.contains('is-selected')));
        assert(!(await panel.isVisible()));
    }
    assert.equal(await page.evaluate(() => reopenCharacterFixture.closes), 3);
    await page.evaluate(() => { SQ.call = reopenCharacterFixture.call; delete window.reopenCharacterFixture; });
    await page.locator('.dcd-entry-button').click();
    await page.evaluate(() => {
        document.documentElement.style.fontSize = '10px';
        var owner = dcdPreview.owner, header = owner.mHeaderModule.mContainer;
        window.foreignHeaderCalls = 0;
        window.foreignHeader = $('<div class="l-button is-professions"/>').css({left:'34rem',width:'17.4rem',height:'4.3rem'})
            .appendTo(header.find('.buttons-container.is-middle'));
        foreignHeader.createTabTextButton('Professions', function () { foreignHeaderCalls++; }, null, 'tab-button', 7);
        $(window).trigger('resize');
    });
    await page.waitForTimeout(350);
    assert(await page.evaluate(() => {
        var owner = dcdPreview.owner, header = owner.mHeaderModule.mContainer;
        var entry = owner.mDCDLayout[0].getBoundingClientRect(), native = header[0].getBoundingClientRect();
        var overlaps = header.find('.buttons-container .l-button').toArray().some(function (element) {
            var box = element.getBoundingClientRect();
            return entry.left < box.right && entry.right > box.left && entry.top < box.bottom && entry.bottom > box.top;
        });
        var inventory = owner.mHeaderModule.mSwitchToInventoryButton.parent()[0].getBoundingClientRect();
        return !header.hasClass('dcd-native-tab-row') && Math.abs(inventory.left - native.left - 160) < .5 &&
            (owner.mDCDHeaderFallback || !overlaps);
    }), 'foreign tab keeps native geometry and Dossier leaves room');
    await page.locator('.is-professions .ui-control').click();
    assert.equal(await page.evaluate(() => foreignHeaderCalls), 1);
    assert(!(await panel.isVisible()));
    await page.evaluate(() => {
        foreignHeader.remove();
        window.crowdedHeader = $('<button type="button"/>').text('Foreign controls')
            .css({position:'absolute',left:0,top:0,width:'100%',height:'5rem'}).appendTo(dcdPreview.owner.mHeaderModule.mContainer);
        $(window).trigger('resize');
    });
    await page.waitForTimeout(350);
    assert(await page.evaluate(() => dcdPreview.owner.mDCDHeaderFallback && !dcdPreview.owner.mDCDLayout.is(':visible')));
    await page.keyboard.press('Alt+d');
    assert(await panel.isVisible());
    await page.evaluate(() => { crowdedHeader.remove(); $(window).trigger('resize'); });
    await page.waitForTimeout(350);
    assert(await page.locator('.dcd-entry-button').isVisible());
    await page.locator('.is-perks .ui-control').click();
    assert(!(await panel.isVisible()));
    await page.locator('.dcd-entry-button').click();
    assert(await panel.isVisible());

    await page.locator('[data-page="milestones"]').click();
    const target = await page.evaluate(() => {
        var model = dcdPreview.ds.getSelectedBrother().dossier;
        return model.Distinctions.Medals.find(function (medal) {
            return medal.ID !== model.Distinctions.ActiveID && medal.Selectable !== false &&
                dcdPreview.owner.mDCDPanel.find('[data-milestone="' + medal.ID + '"]').length > 0;
        }).ID;
    });
    await page.locator('[data-milestone="' + target + '"]').click();
    await page.evaluate(() => {
        window.savedHeaderSQ = SQ.call;
        SQ.call = function (handle, method, request, callback) {
            if (method === 'onDCDDistinctionAction') { window.oldPanelReply = {request:request,callback:callback}; return; }
            return savedHeaderSQ.apply(this, arguments);
        };
    });
    await page.locator('.dcd-select-effect').click();
    const lifecycle = await page.evaluate(() => {
        var p = dcdPreview, owner = p.owner, data = p.ds.getSelectedBrother().dossier;
        var before = data.Distinctions.ActiveID, observers = p.ds.mEventListener, id = CharacterScreenDatasourceIdentifier.Brother;
        var expected = [observers[id.Selected].length, observers[id.Updated].length], clean = true;
        for (var i = 0; i < 5; i++) {
            owner.unregister();
            clean = clean && $('.dcd-entry-slot').length === 0 && $('.dcd-panel').length === 0 &&
                observers[id.Selected].length === expected[0]-1 && observers[id.Updated].length === expected[1]-1;
            owner.register($('.character-screen-container'));
            owner.mDCDButton.trigger('click');
            clean = clean && $('.dcd-entry-slot').length === 1 && $('.dcd-panel').length === 1 &&
                observers[id.Selected].length === expected[0] && observers[id.Updated].length === expected[1];
        }
        var next = JSON.parse(JSON.stringify(data));
        next.Distinctions.ActiveID = oldPanelReply.request.activeId;
        next.Distinctions.Revision++;
        oldPanelReply.callback({Success:true,Dossier:next});
        SQ.call = savedHeaderSQ;
        return {clean:clean, ignored:p.ds.getSelectedBrother().dossier.Distinctions.ActiveID === before};
    });
    assert.deepEqual(lifecycle, {clean:true,ignored:true});
    report.cases.push({name:'foreign-header-pointer-shortcut-and-reregistration',status:'passed',checks:19});
};
