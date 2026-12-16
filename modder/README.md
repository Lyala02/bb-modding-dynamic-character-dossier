# Modding Dynamic Character Dossier

Use the public API when your milestone belongs in a separate add-on. Use a core pull request when the milestone should ship with Dossier. These recipes target Dossier 0.16.1 with Modern Hooks 0.6.0 or newer and MSU 1.9.0 or newer.

## Build and try Road-Tested

From this directory, run `python -B build_example.py mod_dcd_example_career.zip` with Python 3. The included [preload](addon/mod/scripts/!mods_preload/mod_dcd_example_career.nut) and [illustrated medal](addon/mod/gfx/ui/mods/dcd_example_career/road_tested.png) go into a separate ZIP alongside the host mod in `Battle Brothers/data`.

In a new disposable campaign, win a battle in which a brother lands a credited kill. After the battle settles, **Road marks** should show 1 in his Record and **Road-Tested** should appear under Milestones with a Notable frame. The award grants +1 Resolve. Select its effect to add +2 Melee Skill, then clear the effect and check that Melee Skill drops by 2. Compare the same brother before and after each change because other distinctions may also contribute. Save and cold-load to verify the counter, award and bonuses.

The preload uses `Dossier.getExtension(owner, 1)` and checks `milestone_bonuses_v1`, `record_metric_stats_v1` and `ready_campaign_v1`. Set up the provider before the first settled campaign tick. Use owner-prefixed IDs and the actor handle returned by `capture`. The `battleSettled` subscriber compares the current credited-kill total with the saved custom count. Repeated settlement or reloading cannot earn another mark from the same kill.

Use one verified metric with increasing thresholds for each rank family. Each provider can register up to two displayed Record metrics and two bonus groups. Each bonus part can affect up to three supported stats. Passive bonuses accept integers from 1 to 3, and active bonuses accept 1 to 5. The supported stats are Resolve (`Bravery`), Initiative, Melee Skill, Ranged Skill, Melee Defence and Ranged Defence. A passive-only bonus uses no active slot. The MSU effects switch and battle lock apply. See `API.md` in the host source for the full contract.

The example checks `milestone_symbol_icons_v1` before asking Dossier to draw the tier frame. It uses `{Tier="Notable", Inset=1}` with a full illustrated square. Use `Inset=0` for a bare, centered symbol. To frame an existing illustrated disc, test an inset from 1 to 25 and make sure the older rim is gone and the motif remains legible. Story awards use their declared tier. Leave fully composed legacy icons as they are when they already have the intended frame. Small tooltip cues and native skill icons keep their original art.

The [art note](art-source/ART.md) covers the editable master, the generated illustration, the exact 56px export and the steps to reproduce it. The checked-in export is ready to package.

Removing the provider suspends its bonuses and removes the extra Record row. Saved trophies keep their recorded history. Registering a bonus after a descriptive trophy has already been earned leaves that award descriptive. Back up the exact test packages and saves together.

## Add a built-in milestone in one row

Put this row inside `additions` in `mod/dynamic_character_dossier/milestone_config.nut`. It earns **Steady Hand** at two native-credited battles. It grants +1 Resolve, and selecting it grants +2 Melee Skill.

```squirrel
steady_hand={Name="Steady Hand",Description="Served in two battles",Flavor="He held his ground.",
    Icon="ui/milestones/dcd_0614/veteran.png",Tier="Notable",Metric="battles",Threshold=2,
    Bonus={Passive={Bravery=1},Active={MeleeSkill=2}}}
```

The prototype borrows the shipped Notable **Veteran** medal. The older star comment in the config is a mechanics-only example. Core medals display the complete PNG. For a PR, supply original or appropriately licensed precomposed artwork with the matching rim, on a transparent 56 × 56 canvas with a 48 px visible rim. Keep the editable master and provenance and set `Icon` to the approved export under `mod/gfx/ui/milestones/dcd_0614/`.

Choose a stable ID. A new counter medal may be Common, Notable, Renowned or Legendary. `Bonus` is optional. `Family` and `Rank` can add a rank to an existing family using that family's tracked metric and an increasing threshold. The distributed `additions` table is empty.

Use the neighboring `overrides` table to tune a shipped medal. Its `Name`, `Description`, `Flavor` and `Icon` can be edited. Change `Threshold` and its description together for automatic counter awards. A `Metric` change needs an existing tracked counter and must preserve family and public query contracts. `Rank` can tune the order in a built-in family while thresholds still increase with rank. If you replace `Passive` or `Active`, use supported `Stat`, `Value`, `Condition` and `Phase` rows and include the matching `PassiveText` or `ActiveText`. Native event, teaching, Mythical perk and Apocryphal rules have their own qualification paths. Changing a threshold keeps previously earned medals under their established ID.

Run the milestone, save and browser checks in the host's `DEVELOPMENT.md` and `TESTING.md`. Verify the stock catalogue first, then test your exact row in a disposable build.
