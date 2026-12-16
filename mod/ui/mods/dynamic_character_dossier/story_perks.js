/* Story opportunities reuse native perk buttons, confirmation and point payment. */
(function () {
    'use strict';
    var load = CharacterScreenPerksModule.prototype.loadPerkTreesWithBrotherData;
    CharacterScreenPerksModule.prototype.loadPerkTreesWithBrotherData = function (brother) {
        var offers = brother.dcdStoryRewards || {};
        this.mDCDStoryOffers = offers;
        load.call(this, brother);
        if (!this.mPerkTree || !this.mContainer) return;
        for (var row = 0; row < this.mPerkTree.length; row++) {
            var visible = 0, story = false, offeredStory = false;
            for (var i = 0; i < this.mPerkTree[row].length; i++) {
                var perk = this.mPerkTree[row][i];
                if (!perk.StoryReward) { visible++; continue; }
                story = true;
                var offered = Object.prototype.hasOwnProperty.call(offers, perk.ID);
                perk.Container.toggle(offered).addClass('dcd-story-perk');
                if (offered) { visible++; offeredStory = true; }
                perk.Container.attr({'tabindex': offered ? '0' : '-1', 'role': 'button', 'aria-label': perk.Name,
                    'aria-disabled': !this.isPerkUnlockable(perk) || perk.Unlocked ? 'true' : 'false'});
                perk.Container.off('keydown.dcd-story-perk').on('keydown.dcd-story-perk', function (event) {
                    if (event.which === 13 || event.which === 32) {
                        event.preventDefault();
                        if ($(this).closest('.character-screen').find('.unlock-perk-popup').length === 0) $(this).trigger('click');
                    }
                });
            }
            if (story) {
                this.mPerkRows[row].toggle(visible > 0).toggleClass('dcd-story-perk-row', offeredStory);
            } else if (row >= 7 && this.mPerkTree[row].length === 0) {
                this.mPerkRows[row].hide();
            }
            this.mPerkRows[row].find('.center').css({width: (visible * 5) + 'rem', left: '50%', '-webkit-transform': 'translateX(-50%)', transform: 'translateX(-50%)'});
        }
    };
    var unlockable = CharacterScreenPerksModule.prototype.isPerkUnlockable;
    CharacterScreenPerksModule.prototype.isPerkUnlockable = function (perk) {
        if (perk.StoryReward) {
            var offer = (this.mDCDStoryOffers || {})[perk.ID];
            if (!offer || !offer.Enabled || offer.Learned) return false;
        }
        return unlockable.call(this, perk);
    };
    var unlockContent = CharacterScreenPerksModule.prototype.createPerkUnlockDialogContent;
    CharacterScreenPerksModule.prototype.createPerkUnlockDialogContent = function (perk) {
        var content = unlockContent.call(this, perk);
        if (perk.StoryReward) $('<div class="dcd-story-perk-cost text-font-normal font-color-description"/>')
            .text('Costs 1 perk point.').appendTo(content.find('.right-column'));
        return content;
    };
}());
