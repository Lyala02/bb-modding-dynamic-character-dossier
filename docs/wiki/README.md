# Dynamic Character Dossier player wiki

Version **0.16.1** · Updated **16 December 2026**

Dynamic Character Dossier gives each brother a career that survives beyond a line in the obituary. It records his fighting, wounds, service and important moments; rewards earned deeds with distinctions; and preserves the records of fallen and former brothers. It adds **37 distinctions**, an optional selected distinction effect, earned title suggestions, personal notes, post-battle honours and retirement memories. It adds no equipment or recruitment backgrounds.

This page contains the full reward catalogue. Read the opening sections to use the mod without learning the exceptional story reward. The final catalogue and observation appendix contain spoilers.

## Contents

- [Installation and saves](#installation-and-saves)
- [Opening and reading a dossier](#opening-and-reading-a-dossier)
- [Career facts and the Chronicle](#career-facts-and-the-chronicle)
- [Notes and earned titles](#notes-and-earned-titles)
- [How distinctions work](#how-distinctions-work)
- [Complete distinction catalogue](#complete-distinction-catalogue)
- [The Unwritten Blow](#the-unwritten-blow)
- [Story perks and other recorded rewards](#story-perks-and-other-recorded-rewards)
- [Honours after battle](#honours-after-battle)
- [Fallen former brothers and retirement](#fallen-former-brothers-and-retirement)
- [Settings and optional mods](#settings-and-optional-mods)
- [Native life event catalogue](#native-life-event-catalogue)
- [Questions and limits](#questions-and-limits)
- [Images](#images)

## Installation and saves

Place the intact `mod_dynamic_character_dossier.zip` in Battle Brothers' `data` folder. Install **Modern Hooks 0.6.0 or newer** and **MSU 1.9.0 or newer**. Keep only one version of each mod ZIP. Agent Bridge and developer review packages are not gameplay dependencies.

The supported preview setup is Battle Brothers **1.5.2.3 with all official DLC**. Start a **fresh campaign**. Keep the exact mod packages with that campaign's saves; preview upgrades, mid-campaign removal, migrations and overhaul combinations are not supported. Back up saves and packages together. Roll back both together.

DCD works by itself. Narrative Expansion, Dynamic Company Profile and Tallies are optional additions, with separate installation requirements.

## Opening and reading a dossier

Open a brother's character screen and choose **Dossier**. Its three pages serve different purposes:

| Page | What it shows | What you can do |
| --- | --- | --- |
| Milestones | The highest earned distinction in each sequence, award dates and full effect descriptions on hover | Select one additional effect, clear the active effect, or apply an earned title |
| Record | The brother's career totals, current upkeep, best battle and strongest recorded opponent | Hover for the facts behind each figure |
| Chronicle | Recruitment, battles, injuries, awards, life events, training and personal notes | Filter the history and manage the living brother's notes |

The **Record** is a fixed grid. It shows Battles, Victories, Retreats and defeats, Kills, Injuries, Days served, Arena wins, Champions, Company retreats, Undead battles, Rescues and Lasting wounds. Living brothers also show Daily wage and Provisions. Best battle and Strongest foe complete the record. Chronicle is the scrolling history; filters select All, Battles, Injuries, Events, Awards or Notes.

The selected distinction has a visible selection border and appears as a matching trait on the ordinary character screen. A title is separate from that active effect.

## Career facts and the Chronicle

Names are labels, not identities: renaming a brother does not give him a new career, and two brothers with the same name keep separate records. The record distinguishes joining the starting company, an observed settlement hire and a completed event recruitment. Unknown earlier dates remain unknown. Native career battle and kill totals can be retained without inventing a detailed event history for those totals.

Battle participation belongs to brothers who actually deployed. Reserve brothers do not receive battle or arena participation credit. **Retreats and defeats** includes personal withdrawals and battles without a victory. **Company retreats** counts battles the company withdrew from. The record also distinguishes lifetime permanent injuries from wounds a brother still has, and a fatal defeat from being struck down and rescued.

Healing does not erase the fact that an injury once happened. A restored brother can retain a wound-earned distinction while his current lasting-wound count returns to zero. Best battle and strongest opponent refer to recorded evidence, not an estimate of every battle before tracking began.

The Chronicle records noteworthy facts rather than every hit or every daily change. It keeps up to **256 visible history rows**, with important anchors and separate lifetime totals. Filters change what you read; they do not remove or undo career facts.

## Notes and earned titles

Living brothers can have up to **12 personal notes**, each up to **240 UTF-8 bytes**. Non-English characters may use more than one byte. Add, edit or delete a note through its confirmed note action. Editing retains the original day and also records the edited day. Archived notes are read-only.

Choose an earned medal to inspect it. **Use title** applies its suggested epithet through the native naming flow. **Select effect** equips its additional benefit, and **Clear active** removes the current selection. The title and effect can come from different medals. Names and title changes are recorded in the Chronicle.

## How distinctions work

Every earned distinction has a **passive benefit**. You may also choose **one** earned distinction for its **additional selected benefit**. The table below lists those two benefits separately: add the selected column to the passive column when that distinction is active.

Ranks in the same sequence replace their predecessors for live benefits. Earning Reaper replaces Killer's Mark's passive; it does not add both. Passives from different sequences and individual distinctions combine when their conditions are met. An active choice advances to the highest earned rank in that same sequence. Only the highest earned rank is displayed, with earlier achievements retained in its history.

For example, Death's Companion contributes +3 melee and ranged skill passively. Selecting it adds another +5 to each, for **+8 melee skill and +8 ranged skill from that family**, plus its kill-triggered Fatigue recovery. Other earned families can still contribute their own conditional passives.

Selection changes are unavailable in combat. The deployed distinction effects are held for that battle; earning an upgrade during it does not rewrite the deployed snapshot halfway through the fight. Archived brothers have no live effects.

The first **Mythical** distinction a brother earns grants **one permanent ordinary perk point**, settled on the world map with distinction effects enabled. Disabling effects defers an ungranted point rather than repeatedly awarding it. This happens once in his lifetime. Earning another Mythical distinction, changing selection or reloading does not grant another. **Apocryphal** is a separate tier and does not grant another Mythical perk point. Ordinary Common through Legendary distinctions grant their listed benefits, not free perk points.

Conditions are checked during play:

- **No adjacent allied brother** means isolation from allied brothers, not merely an empty offhand.
- **Formation** benefits need at least **two adjacent allied brothers**.
- **Low Hitpoints** means at or below **half maximum Hitpoints**.
- **High Fatigue** means accumulated current Fatigue is at least **half maximum Fatigue**.
- Enemy-specific bonuses apply only against the named hostile family or champions. They are not general character-sheet bonuses.

## Complete distinction catalogue

All 37 distinctions are listed below. The art shown is the mod's in-game distinction artwork. Selected effects are **additional** to the passive in the same row. Numbers in parentheses in an effect describe that family's combined total.

### Battle service

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Veteran distinction](assets/veteran.png) **Veteran** | Notable · Survived 25 battles | +2 Maximum Fatigue. | +4 Melee Defence. |
| ![Seasoned distinction](assets/seasoned.png) **Seasoned** | Renowned · Survived 50 battles with the company | +3 Maximum Fatigue. | +5 Melee Defence. |
| ![Battle-Hardened distinction](assets/battle_hardened_100.png) **Battle-Hardened** | Legendary · Survived 100 battles with the company | +3 Maximum Fatigue. | +5 Melee Defence. Shieldwall and Riposte cost 4 less Fatigue, before other cost multipliers. |

### Company service

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Company Hand distinction](assets/company_hand.png) **Company Hand** | Common · Served 50 days with the company | +1 Resolve. | +3 Resolve with at least two adjacent allied brothers. |
| ![Old Guard distinction](assets/old_guard.png) **Old Guard** | Notable · Served 100 days with the company | +2 Resolve. | +6 Resolve with at least two adjacent allied brothers. |
| ![Company Pillar distinction](assets/company_pillar.png) **Company Pillar** | Renowned · Served 150 days with the company | +3 Resolve. | +6 Resolve and recover 2 additional Fatigue per turn with at least two adjacent allied brothers. |
| ![Company Relic distinction](assets/company_relic.png) **Company Relic** | Legendary · Served 250 days with the company | +3 Resolve. | +6 Resolve and recover 4 additional Fatigue per turn with at least two adjacent allied brothers. |

### Kills

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![First Blood distinction](assets/first_blood.png) **First Blood** | Common · Claimed a first kill | +1 Melee Skill. | +3 Melee Skill. |
| ![Killer's Mark distinction](assets/killer.png) **Killer's Mark** | Notable · Claimed 50 kills | +2 Melee Skill and +1 Ranged Skill. | +4 Melee Skill and +4 Ranged Skill. |
| ![Reaper distinction](assets/seasoned_killer.png) **Reaper** | Renowned · Claimed 100 kills | +3 Melee Skill and +2 Ranged Skill. | +5 Melee Skill and +5 Ranged Skill. |
| ![Death's Companion distinction](assets/deaths_companion.png) **Death's Companion** | Legendary · Claimed 200 credited kills | +3 Melee Skill and +3 Ranged Skill. | +5 Melee Skill and +5 Ranged Skill. Recover 8 Fatigue after the first credited hostile kill during his own turn; once per turn. |

### Arena

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![First Bout distinction](assets/first_bout.png) **First Bout** | Common · Won a first arena fight | +1 Melee Defence with no adjacent allied brother. | +2 Melee Skill with no adjacent allied brother. |
| ![Arena Blooded distinction](assets/arena_blooded.png) **Arena Blooded** | Notable · Won 5 arena fights | +1 Melee Defence with no adjacent allied brother. | +4 Melee Skill with no adjacent allied brother. |
| ![Arena Contender distinction](assets/arena_contender.png) **Arena Contender** | Renowned · Won 15 arena fights | +2 Melee Defence and +1 Initiative with no adjacent allied brother. | An additional +2 Melee Defence and +5 Initiative with no adjacent allied brother. |
| ![Arena Champion distinction](assets/arena_champion.png) **Arena Champion** | Legendary · Won 25 arena fights | +2 Melee Defence and +3 Initiative with no adjacent allied brother. | An additional +4 Melee Defence and +8 Initiative with no adjacent allied brother. |
| ![Legend of the Arena distinction](assets/arena_legend.png) **Legend of the Arena** | Mythical · Won 50 arena fights | +3 Melee Defence and +5 Initiative with no adjacent allied brother. | An additional +7 Melee Defence and +15 Initiative with no adjacent allied brother (+10 Melee Defence and +20 Initiative total). |

### Champion slayer

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Champion's Bane distinction](assets/champions_bane.png) **Champion's Bane** | Renowned · Killed an enemy champion | +2 Melee Skill and +2 Ranged Skill when attacking an enemy champion. | An additional +6 Melee Skill and +6 Ranged Skill when attacking an enemy champion (+8 total). |
| ![Champion Hunter distinction](assets/champion_hunter.png) **Champion Hunter** | Legendary · Personally killed 5 enemy champions | +3 Melee Skill and +3 Ranged Skill when attacking an enemy champion. | An additional +9 Melee Skill and +9 Ranged Skill when attacking an enemy champion (+12 total). |

### Lasting wounds

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Scarred distinction](assets/scarred_once.png) **Scarred** | Common · Suffered a permanent injury | +2 Maximum Fatigue. | +5 Maximum Fatigue. |
| ![War-Worn distinction](assets/war_worn.png) **War-Worn** | Notable · Suffered two distinct permanent injuries | +3 Maximum Fatigue. | +6 Maximum Fatigue and +2 Resolve. |
| ![Iron Remains distinction](assets/iron_remains.png) **Iron Remains** | Renowned · Suffered three distinct permanent injuries | +3 Maximum Fatigue. | +8 Maximum Fatigue and +4 Resolve. |

### Survival

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Death-Dodger distinction](assets/survivor.png) **Death-Dodger** | Notable · Was struck down and lived to return | +3 Resolve while at or below half Hitpoints. | +8 Resolve while at or below half Hitpoints. |
| ![Twice-Born distinction](assets/twice_born.png) **Twice-Born** | Renowned · Returned from being struck down in three battles | +4 Resolve while at or below half Hitpoints. | +12 Resolve and +4 Melee Defence while at or below half Hitpoints. |

### Teaching

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Teacher distinction](assets/teacher.png) **Teacher** | Notable · Taught another brother a lesson he took to heart | +2 Resolve with at least two adjacent allied brothers. | An additional +5 Resolve with at least two adjacent allied brothers. |
| ![Camp Mentor distinction](assets/camp_mentor.png) **Camp Mentor** | Renowned · Taught three different brothers a lasting lesson | +4 Resolve with at least two adjacent allied brothers. | An additional +8 Resolve, +2 Melee Defence and +2 Ranged Defence with at least two adjacent allied brothers. |

### Other deeds and exceptional rewards

| Distinction | Tier and qualification | Passive benefit | Additional selected benefit |
| --- | --- | --- | --- |
| ![Blooded distinction](assets/blooded.png) **Blooded** | Common · Survived a first battle with the company | +1 Resolve. | +5 Resolve. |
| ![Orcslayer distinction](assets/orcslayer.png) **Orcslayer** | Renowned · Killed an Orc Warrior, Berserker or Warlord | +7% armour damage against hostile orcs. | An additional +18% armour damage against hostile orcs (+25% total). |
| ![Grave-Walker distinction](assets/grave_walker.png) **Grave-Walker** | Renowned · Fought in ten battles against predominantly undead foes | +3 Melee Defence when attacked by hostile undead. | An additional +6 Melee Defence and +6 Ranged Defence when attacked by hostile undead. |
| ![Beast Hunter distinction](assets/beast_hunter.png) **Beast Hunter** | Renowned · Killed an Unhold, adult Schrat or Lindwurm | +7% Hitpoint damage against hostile beasts. | An additional +18% Hitpoint damage against hostile beasts (+25% total). |
| ![Mark of Flight distinction](assets/mark_of_flight.png) **Mark of Flight** | Common · Retreated with the company from three battles | +5 Initiative. | +20 Initiative and movement costs 1 less Fatigue before cost multipliers. |
| ![A Trade Remembered distinction](assets/trade_remembered.png) **A Trade Remembered** | Notable · Put an old trade to use for the company | +5 Initiative while current Fatigue is at least half Maximum Fatigue. | +5 Maximum Fatigue. |
| ![Learned on the Road distinction](assets/learned_on_road.png) **Learned on the Road** | Notable · Took another brother's lesson to heart | +5 Initiative with no adjacent allied brother. | +3 Melee Skill and +3 Ranged Skill. |
| ![Leviathan's Bane distinction](assets/leviathans_bane.png) **Leviathan's Bane** | Mythical · Survived the victorious battle against the Kraken | Receive 7% less Hitpoint and armour damage from hostile beasts. | Receive an additional 13% less Hitpoint and armour damage from hostile beasts (20% total). |
| ![The Unbroken Line distinction](assets/the_unbroken_line.png) **The Unbroken Line** | Mythical · Survived the victorious Black Monolith battle | +5 Resolve with at least two adjacent allied brothers. | +7 Melee Defence and +7 Ranged Defence with at least two adjacent allied brothers. |
| ![Lorebreaker distinction](assets/lorebreaker.png) **Lorebreaker** | Mythical · Survived the victorious Sunken Library battle | +8 percentage points to the chance of rerolling a failed morale check. | An additional +17 percentage points to failed morale rerolls (+25 total), and receive 40% less miasma damage. |
| ![Winter's Bane distinction](assets/winters_bane.png) **Winter's Bane** | Mythical · Survived the victorious Ijirok battle | +4 Maximum Fatigue, and +8 Initiative while current Fatigue is at least half Maximum Fatigue. | Recover 4 additional Fatigue per turn. |
| ![Beyond the Last Tale distinction](assets/beyond_the_last_tale.png) **Beyond the Last Tale** | Apocryphal · Rejected the ending written by the nameless chronicler. | +5 Melee Skill, +5 Ranged Skill and +10 Resolve. | The Unwritten Blow: once per battle, arm a single-target weapon strike to hit with certainty and bypass armour. Normal attack costs +15 Fatigue. |

## The Unwritten Blow

![The Unwritten Blow skill icon](assets/unwritten_blow.png)

**Beyond the Last Tale** is the Apocryphal distinction. Its story is supplied by Narrative Expansion. The same brother must first have survived victories at the Kraken, Black Monolith, Sunken Library and Ijirok encounters and then reject the nameless chronicler's ending in NE's finale. The campaign can award this finale to only one recipient.

When this distinction is selected, **The Unwritten Blow** arms one eligible single-target weapon strike once per battle. That strike hits with certainty and bypasses armor, while paying its ordinary attack costs **plus 15 Fatigue**. Normal damage rolls, innate damage reduction and scripted protections remain. It is not an instant-kill effect. Area attacks are not eligible, and multi-strike attacks do not receive armor bypass on every separate strike. Ordinary targeting and attack restrictions still apply.

## Story perks and other recorded rewards

Optional story mods can offer a learnable perk, a passive story effect or a provider-owned skill through the dossier. An **offered** lesson is not automatically a learned perk: choosing to learn an ordinary offered perk consumes **one available normal perk point**. The earned and learned dates are distinct. The normal seven horizontal perk rows remain intact.

Narrative Expansion supplies the four story techniques **Red Anatomy**, **Close Measure**, **Last Lantern** and **Banked Breath**. Their requirements and numbers belong in NE's equipment and story wiki. DCD records and presents them; it does not duplicate their effects. Descriptive story honours do not silently add combat stats.

## Honours after battle

When a deployed brother earns a distinction, the battle result can show an **Honours** sheet. It may also show a personal-best kill notice when a brother records at least **three kills**. A brother who dies during his final stand can still have the final battle recorded. Ordinary battles with no new awards do not create another honours prompt. Mythical perk-point settlement happens after returning to the world.

## Fallen former brothers and retirement

**Fallen** records preserve a confirmed death and its last career facts. **Former Brothers** preserve a living departure or dismissal and its known reason. A missing or unexplained departure is not invented as a death. Equal names remain separate records. Use archive search and pagination to find a brother, then read his frozen character details, distinctions, injuries and Chronicle.

Archived dossiers cannot select effects, learn perks, change titles or edit notes. Living Daily wage and Provisions are not presented as current costs for an archived brother. Dismissing a living brother keeps the native compensation and equipment flow; the dossier does not bypass it.

At actual campaign retirement, DCD can append **one** career memory to the brother selected by the native ending. Exceptional deeds take priority, followed by accepted personal recoveries and ordinary service memories. It does not append a living retirement to a death or dismissal.

The supported personal recoveries are Mournmail, Last Man's Falchion and Pilgrim's Coat. NE's sapper, bailiff and veteran personal finales can also provide branch-specific memories. A memory needs a completed, accepted personal outcome for that brother; seeing an offer, witnessing another man's recovery or simply equipping the item is not enough. It remembers the deed without assuming he still owns the item.

## Settings and optional mods

| MSU option | Default | Effect |
| --- | --- | --- |
| Distinctions → Enable distinction effects | On | Enables the live distinction benefits. Turning it off preserves the career and earned awards. |
| Life events → Life events | On | Records supported native event outcomes in the Chronicle. It does not replace the original events. |

These are the normal gameplay options. Developer testing pages are absent from the normal package. Distinction-effect changes use settled game boundaries; an already deployed battle keeps its captured effects.

**Narrative Expansion** can add stories, accepted personal outcomes, learnable techniques and the Last Tale finale. **Dynamic Company Profile** can link company history to personal careers. **Tallies** can coexist without being required. Recorded provider history remains descriptive when that provider is absent, but removing a mod mid-campaign is not a supported way to manage compatibility.

## Native life event catalogue

Life events observes **145 curated native events**. It records an attributable choice or completed outcome, including success, failure, refusal, recruitment, departure and recovery where supported. A lesson only counts as successful teaching when the lesson actually succeeds. Camp Mentor requires **three different successful students**; repeating a lesson for one student is not three students.

These are existing Battle Brothers events, not 145 newly added events. Their original background, origin, terrain and DLC requirements still apply. An entry in this list does not guarantee that it will appear in every campaign.

| Recorded moment | Required game content |
| --- | --- |
| A lesson at camp | Base game |
| The brawler's lesson | Base game |
| Learning from an anatomist | Of Flesh and Faith |
| An oathtaker's lesson | Of Flesh and Faith |
| A net made at camp | Base game |
| Blessed water | Beasts and Exploration |
| Something found on the road | Base game |
| Taken on as an apprentice | Base game |
| Every Oath Fulfilled | Of Flesh and Faith |
| The Company's Fortune | Base game |
| A Smaller Company, A Larger Wage | Base game |
| A Bow With His Name On It | Base game |
| The Wolf That Stayed | Base game |
| At the Jousting Lists | Base game |
| An Old Swordsman | Base game |
| The Price of Experience | Base game |
| The Weight of Years | Base game |
| An Archer and a Fool | Base game |
| A Curse on the Road | Base game |
| A Claim in Blood | Base game |
| A Butcher's Advice | Base game |
| A Cat Above the Road | Base game |
| The Children's Crusade | Base game |
| Drill at Camp | Base game |
| A Cow in the Dark | Base game |
| An Uneasy Companion | Base game |
| A Word for a Wounded Man | Base game |
| A Soldier Between Banners | Base game |
| A Hunter of Greenskins | Base game |
| The Orcslayer's Road | Base game |
| A War Against the Dead | Base game |
| The Crusader's Road | Base game |
| The Last Rite | Base game |
| The Old Gods and the New | Base game |
| Words Beside the Fire | Base game |
| A Test of Courage | Base game |
| A Man in the Trees | Base game |
| A House Left Behind | Base game |
| A Missing Draught | Beasts and Exploration |
| A Return to Health | Beasts and Exploration |
| A Fear of Beasts | Beasts and Exploration |
| A Fear of Greenskins | Beasts and Exploration |
| A Fear of the Dead | Beasts and Exploration |
| The Next Draught | Beasts and Exploration |
| A Grudge Against Greenskins | Beasts and Exploration |
| A Grudge Against the Dead | Beasts and Exploration |
| A Knight and a Refugee | Beasts and Exploration |
| Without the Bottle | Beasts and Exploration |
| Facing the Beasts | Beasts and Exploration |
| Facing the Greenskins | Beasts and Exploration |
| Facing the Dead | Beasts and Exploration |
| The Air Above Ground | Beasts and Exploration |
| A Place in the Line | Beasts and Exploration |
| Something in the Night | Beasts and Exploration |
| A Man from the North | Warriors of the North |
| The Final Rite | Warriors of the North |
| Among the Faithful | Warriors of the North |
| The Price of Devotion | Warriors of the North |
| A Lesson in Devotion | Warriors of the North |
| Another Man on the Run | Warriors of the North |
| A Nobleman in His Cups | Warriors of the North |
| A Race on Horseback | Warriors of the North |
| A Man of the King's Guard | Warriors of the North |
| The Guard He Once Kept | Warriors of the North |
| A Place for a Squire | Warriors of the North |
| A Race Across the Snow | Warriors of the North |
| Dogs Beyond the Firelight | Warriors of the North |
| A Dancer on the Road | Blazing Deserts |
| Before the Cannon | Blazing Deserts |
| A Man on a Cross | Blazing Deserts |
| A Well in the Sands | Blazing Deserts |
| A Juggler's Fire | Blazing Deserts |
| A New Prisoner | Blazing Deserts |
| Men from the Sea | Blazing Deserts |
| The Black Book | Blazing Deserts |
| A Man from the Arena | Blazing Deserts |
| Doubts at the Dissection Table | Of Flesh and Faith |
| Two Men of Medicine | Of Flesh and Faith |
| An Unfamiliar Ailment | Of Flesh and Faith |
| The Patient's Return | Of Flesh and Faith |
| A Man of Anatomy | Of Flesh and Faith |
| The Price of Alteration | Of Flesh and Faith |
| The Blood of Noblemen | Of Flesh and Faith |
| A Spider's Work | Of Flesh and Faith |
| An Ailing Companion | Of Flesh and Faith |
| A Shortness of Breath | Of Flesh and Faith |
| The Shape of a Foot | Of Flesh and Faith |
| A Sound Pair of Lungs | Of Flesh and Faith |
| A Splinter and a Scholar | Of Flesh and Faith |
| A Skull for Study | Of Flesh and Faith |
| A Fight for a Purse | Of Flesh and Faith |
| Two Men Without a Banner | Of Flesh and Faith |
| An Offer from Home | Of Flesh and Faith |
| An Unwelcome Question | Of Flesh and Faith |
| Flesh and the Fighting Man | Of Flesh and Faith |
| An Old Crime | Of Flesh and Faith |
| A Hunter of Lindwurms | Of Flesh and Faith |
| The Missing Children | Of Flesh and Faith |
| A Changed Companion | Of Flesh and Faith |
| The Broken Oath | Of Flesh and Faith |
| Good Company for an Oath | Of Flesh and Faith |
| A Man with an Oath | Of Flesh and Faith |
| An Oath and a Cracked Skull | Of Flesh and Faith |
| A Shadow on the Table | Of Flesh and Faith |
| A Scribe on the Road | Of Flesh and Faith |
| Men for the Banner | Of Flesh and Faith |
| A Poor Morning's Account | Base game |
| A Lesson Beside the Fire | Base game |
| An Old Hand at Farm Work | Base game |
| A Belt Drawn Tighter | Base game |
| Two Kinds of Penance | Base game |
| The Closing of Old Wounds | Base game |
| A Belt Let Out | Base game |
| A Larger Share | Base game |
| Two Knights at One Fire | Base game |
| The Historian's Text | Base game |
| A Man Behind Bars | Base game |
| One Trick Too Many | Base game |
| An Unsettling Bedfellow | Base game |
| The Law Comes Calling | Base game |
| A Missing Melon | Base game |
| Two Men of the Cloth | Base game |
| A Run in the Mountains | Base game |
| The Price of a Noble Name | Base game |
| An Old Hand and a Bottle | Base game |
| A Man Tired of Fighting | Base game |
| A Peddler's Bargain | Base game |
| An Old Acquaintance | Base game |
| A New Man's Mistake | Base game |
| Men Fleeing Their Work | Base game |
| A Run Around Camp | Base game |
| A Man Marked for Sacrifice | Base game |
| A Better Offer | Base game |
| A Contest of Aim | Base game |
| A Little More Supper | Base game |
| A Place Left Empty | Base game |
| A Squire and a Knight | Base game |
| A Trial of Strength | Base game |
| A Woman Accused | Base game |
| A Swordsman's Lesson | Base game |
| The Tailor's New Material | without_unhold |
| The Horseman | Base game |
| A Hand in the Wrong Purse | Base game |
| A Wild Man at Camp | Base game |
| The Weight of a Crown | Base game |

## Questions and limits

**Why did a reserve brother not earn a battle award?** He must actually participate. Service-day awards still follow his time with the company.

**Why did a healed brother keep Scarred or Iron Remains?** Qualification remembers his lifetime injuries. The current wound count describes his present condition.

**Why is a bonus absent from the ordinary character sheet?** Enemy-specific, formation, isolation and injury/Fatigue conditions are evaluated in their relevant context. Read the complete tooltip and the selected border.

**Does this give every brother every passive rank?** Only earned ranks apply, and only the highest rank of each sequence contributes. There is one additional selected effect.

**Can I edit a dead brother's notes or title?** Archived records are deliberately read-only.

**Does installing DCD reconstruct an old campaign's events?** No. Native totals and unknown dates remain distinct from witnessed history. Use a fresh campaign for this preview.

## Images

The 37 distinction illustrations and Unwritten Blow icon above are unchanged copies of artwork distributed with DCD. The companion `sources.json` identifies their original mod files and hashes. No extracted Battle Brothers UI, character portraits, saves or private playtest screenshots are included in this documentation bundle.
