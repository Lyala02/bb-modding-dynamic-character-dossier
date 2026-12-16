# Dynamic Character Dossier 0.16.1

A brother's service becomes a career: battles, wounds, deeds, lessons and a farewell. Open **Dossier** from his character screen to read his Record, Chronicle and Milestones.

[Illustrated player guide](docs/wiki/README.md) · [Offline HTML guide](docs/wiki/index.html) · [Patch notes](release/0.16.1-notes.md)

## What it adds

Record brings together twelve career counters, current wage/provisions, best battle and strongest foe. Chronicle keeps recruitment, training and life memories, with context on hover. Milestones show the highest earned distinction in each sequence; hover for its bonuses and earlier ranks.

Choose an earned medal to inspect it. **Select effect** equips the extra benefit and marks its medal border and native character trait. **Use title** applies an earned title independently. Fallen and Former records retain their last known facts and are read-only. Dismissal keeps the native compensation and equipment flow.

0.16.1 raises the obituary above the world time bar. Closing and reopening the character screen restores the selected Dossier page. Stash and Perks keep their own selection, and Select effect and Use title have more space above the Milestones frame. Moving between Dossier tabs keeps confirmed changes, keyboard navigation stays, and archived-name search does not require matching letter case.

## Install and start

1. Download the intact normal `mod_dynamic_character_dossier.zip` from the release assets.
2. Install [Modern Hooks](https://www.nexusmods.com/battlebrothers/mods/685) **0.6.0 or newer** and [MSU](https://www.nexusmods.com/battlebrothers/mods/479) **1.9.0 or newer** separately. Place each intact ZIP in `Battle Brothers/data`, keeping one version of each mod.
3. Start a fresh campaign. Keep the exact package set with its saves and back up both before changing it. Older-preview upgrades and mid-campaign removal are unsupported; restore matching saves and packages together when rolling back.

The playtest configuration for this alpha is Battle Brothers **1.5.2.3 with all official DLC**, Modern Hooks **0.7.0** and MSU **1.9.0**. Other framework, DLC and overhaul combinations need their own testing.

DCD works on its own. Narrative Expansion can add recorded stories through public API 1; Dynamic Company Profile and Tallies and Measures are optional companions.

## Settings and support

MSU's **Distinctions** settings can disable distinction effects without deleting the career record. The illustrated guide explains active effects and titles separately.

Report an issue with the installed mod/framework versions, DLC, reproduction steps, expected and actual behavior, and a relevant log excerpt with personal paths removed.

## Build and maintain

Start with [Development and packaging](DEVELOPMENT.md) to build from a source download or checkout. Use the [module map](ARCHITECTURE.md), [public API](API.md), [test coverage](TESTING.md) and [artwork provenance](docs/ART.md) for changes.

[Modder guide](modder/README.md) contains the runnable illustrated Road-Tested add-on and the recipe for a built-in milestone.
