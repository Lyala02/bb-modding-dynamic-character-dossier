# Beyond the Last Tale — approved design

Approval date: 14 October 2026.
Scope: approved visual masters, narrative direction, uniqueness rules, passive bonus, active ability and obituary wording. Research handoff only; not implemented or mechanically tested.

## Identity and presentation

- Award name: **Beyond the Last Tale**.
- Rarity: **Apocryphal**, a hidden sixth tier beyond Mythical.
- This tier represents a deed that escaped or contradicted recorded history.
- Keep it hidden until earned: no locked silhouette, missing catalogue slot or completion count exposing the secret.
- The recipient remains mortal. The achievement commemorates his rejection of one recorded ending.

## Approved artwork

The shared Apocryphal frame is a broken eclipse halo: ink-black obsidian and aged ivory, restrained tarnished electrum bindings, four major fractures and suspended shard ends. Its silhouette distinguishes it from the ordinary tier progression. Preserve the approved v2 design; the earlier crown-and-laurel concept was rejected.

Beyond the Last Tale's centre shows a battered mercenary walking off the torn final page of an open chronicle. A pale rip in history separates him from the dark background.

Approved masters:
- beyond-the-last-tale-concept-v2.png: full medal.
- apocryphal-frame-concept-v2.png: isolated shared frame.
- Exact approved SHA-256 hashes are in approval-manifest.json.

The separate frame and full medal are not guaranteed to be pixel-aligned layers. Preserve the original files and perform production normalization non-destructively. Do not regenerate the approved design merely to make another rank ornament. Use the same frame style for all future Apocryphal awards.

## Eligibility and one-per-campaign flow

One brother must have earned all four boss-related Mythical distinctions:

| Boss/deed | Existing distinction ID |
| --- | --- |
| Kraken — Leviathan's Bane | leviathans_bane |
| Black Monolith — The Unbroken Line | the_unbroken_line |
| Sunken Library — Lorebreaker | lorebreaker |
| Ijirok — Winter's Bane | winters_bane |

Arena Legend is not included in this gate.

1. Eligibility unlocks one campaign story opportunity; it does not automatically grant the medal.
2. The player chooses one eligible brother when committing to the story.
3. Bind the unique story to that brother.
4. Resolve one finale, with at most one award per campaign.
5. Later qualifying brothers cannot start another copy of the story. Losing the award holder does not reissue the opportunity or reward.

Track this at campaign level as well as on the recipient. Preserve the selected identity and consumed/completed state in the normal same-build save data. Ordinary reload of a completed campaign must not grant the reward again. This is not a cross-campaign or external anti-reload system.

## Approved narrative direction

After the four impossible victories, a nameless chronicler offers a final account of the brother's life. The last entry describes a death that has not yet happened. The company follows that recorded ending to its source. At the unique finale, the chosen brother rejects it and crosses into the unwritten page.

The detailed event script, encounter, dialogue and failure handling still need authoring. Do not treat this outline as a finished encounter specification.

## Approved permanent passive

While earned distinction effects are enabled, the award contributes:
- **+5 Melee Skill**
- **+5 Ranged Skill**
- **+10 Resolve**

These remain available regardless of which distinction is selected, following the existing earned-passive model. "Permanent" means earned ownership; do not repeatedly mutate base stats on update, load or deployment.

## Approved selected active: The Unwritten Blow

**Once per battle**, empower the next **single-target weapon attack** to:
- hit with certainty;
- bypass armour entirely.

Costs and timing:
- Activation costs **0 AP**.
- The empowered attack costs its usual AP and Fatigue, **plus 15 additional Fatigue**.
- It must be used during the current turn.

Damage and scope:
- Keep the attack's normal damage roll.
- Innate damage reduction and scripted boss protections still apply.
- For a multi-strike attack, only the first strike is empowered.
- Area attacks are not eligible: the approved scope is single-target weapon attacks.
- It is intended to support both melee and ranged weapons.

This uses the existing one-active-distinction slot. Selecting it replaces the selected bonus of another distinction; earned passives remain. Freeze eligibility/selection for deployment in line with the current system, and prevent refreshes or selection changes from rearming the once-per-battle use.

No additional perk point was approved. Keep the existing first-Mythical perk entitlement separate.

## Approved obituary wording

When the recipient dies, reserve this exact sentence as the **final sentence** of his obituary:

> His story ended. He did not.

Use it for an owner of the award regardless of which distinction was selected at death. Preserve the normal obituary and death record before this final sentence.

## Implementation decisions still to resolve

These details were not settled by the research discussion:
- Exact native skill/button presentation and armed-state cancellation behavior.
- Whether an unused activation consumes the battle charge, and what happens on invalid/protected targets.
- Modifier ordering for the additional 15 Fatigue.
- The precise eligible weapon-skill list, including special attacks, multi-strike and projectile resolution.
- The finale's failure/death handling. It must not create a second eligible recipient or repeatable story.
- Any earned-title wording beyond the award name and obituary line.

Keep these distinct from the already approved numbers, art and core flow.

## Required verification during implementation

Use fresh source-bound offline/browser/native sessions appropriate to changed runtime code; this research bundle is not acceptance evidence.

Cover:
- eligibility with three versus all four boss deeds, and exclusion of Arena Legend;
- several eligible brothers, one chosen recipient and a single campaign story/award;
- save/reload and recipient loss without duplicate/reissued rewards;
- passive enabled/disabled, selected/unselected and refresh/reload without stacking;
- one selected distinction, correct ability availability and deployment behavior;
- actual melee and ranged attacks, guaranteed hit, armour bypass and retained damage reduction/boss protections;
- AP/Fatigue costs, current-turn expiry, multi-strike first-strike-only behavior and excluded area attacks;
- exactly one use per battle with no rearm through refresh; reset for a new battle;
- obituary persistence with the exact final sentence even if another distinction was selected.

Framework dependencies must remain **MSU and Modern Hooks only**. No legacy Script Hooks/mod_hooks APIs. Run native tests on a disposable campaign and preserve existing campaigns and evidence.

## Approval provenance

Project review approved the medal and border artwork, the active skill, the passive effects, and the story outline. The artwork manifest identifies the approved assets. The balance values are design targets for implementation and verification.
