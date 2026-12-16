> **0.9.1 audit:** story awards with known dates cannot precede their qualifying outcome. API/extension versions and saved schemas remain unchanged.

> **DCD 0.9.0:** API/extension versions remain **1**. Neutral native Water Skin observation changes no public method or saved schema. Recovery changes current conditions without subtracting lifetime career evidence; typed Chronicle records persist in Former/Fallen views, whose live-only eligibility counters are intentionally projected away. NE Old Craft continues to use existing owner-bound outcomes, awards and recruitment-source completion. See validation.

## 0.8.1: observed recruitment and event departures

API version 1 adds capabilities `recruitment_origin_v1` and `observed_departure_v1`.

`api.completeRecruitmentSource(handle, {Event, Title, Text})` completes an observed native hire in the current world update. `Event` must start with the provider ID and a colon; Event/owner are at most 64 UTF-8 bytes, Title 80 and Text 256. A settlement source is immutable. An exact repeated event completion is idempotent; a conflicting completion throws. An expired receipt or stale handle returns false. Call immediately after `bro.onHired()`, while the actual new actor is in the player roster. Never infer a town from proximity or invent an earlier hire.

`Dossier.get(bro).Recruitment` is a detached scalar context: Kind, SettlementID, Settlement, Region, Terrain, X, Y, Event, Title, Text and Owner. Kind is unknown, settlement, event or starting_company. Null means the circumstances were not observed. Locations reflect native observed region/tile data; unknown names remain unknown. The same data survives the existing memorial/former snapshots. The Records section and joining Chronicle row present it as prose.

`api.canObserveDeparture(handle, outcome)` validates the complete ordinary narrative outcome and Former archive admission without writing history or removing an actor. `api.observeDeparture(handle, outcome, immediateOperation)` revalidates, executes the immediate native removal callback and then verifies removal from the same roster/world, unchanged native Fallen rows and available archive admission. It captures the full career, origin and outcome as a Former Brother. The callback must preserve equipment as appropriate and remove the exact living ordinary actor; guests/player-critical actors are refused. False means no admissible plan; an interrupted or invalid operation throws. This narrow synchronous operation is not a generic archive writer, transaction rollback or death API. No callbacks are saved.

# DCD public API — version 1

An extension facade and a registered writing provider are separate. Before the first settled campaign tick, register the provider's actual metric, presentation or story definition through that facade. Merely calling `getExtension(owner)` does not create a runtime writing provider. Current narrative/departure writes require that registered provider; a provider with no definitions receives `Dossier extension: provider is unavailable`. Register production definitions at startup, and keep any diagnostic fixture definitions in external test plugins. A stale actor handle is still refused independently of provider registration.

## Story reward components

API and extension versions remain 1. Negotiate `story_rewards_v1` through
`Dossier.getExtension(owner, 1)` and register definitions before the first
settled tick. DCD works without any external story provider installed.

| Facade call | Contract |
| --- | --- |
| `registerStoryReward(id, definition)` | Owner-prefixed ID; Name, Description, Icon, IconDisabled, Mode, SkillID, Script, Effects; optional PerkTier for perk mode |
| `grantStoryReward(handle, id, proof)` | Once-only earned component; proof is an already accepted outcome on that same brother and provider |
| `getStoryRewards(handle)` | Detached copy of this provider's rows, including earned/learned dates and enabled status |
| `setStoryRewardEnabled(handle, id, bool)` | Enable or disable this provider's component without rewriting its earned history |

Modes are `perk` (an offered native learnable perk), `passive` (the shared DCD
effect carrier), and `skill` (a provider-owned native skill class). Definitions
are bounded to 16 per provider and saved components to 16 per brother. Native
perk registration has 16 global slots within the existing seven native rows.
IDs cannot collide with other registered definitions or native perks.

For `perk` mode, optional integer `PerkTier` is a zero-based native row (0–6).
The default is 4, the fifth row. This is placement metadata only: an earned
offer still uses the existing ordinary point/payment rules, without adding a
spent-point prerequisite. Providers should choose a suitable existing row;
the native mastery row (3) already contains 12 perks. A row admits at most
12 registered native/story buttons at their original size. A full row is
refused before either registry changes. Only this brother's offers appear,
alongside vanilla neighbours, without blank slots or additional vertical rows.
API 1, reward effects, point costs and saved envelope versions are unchanged.

Effects are small data objects: `Stat`, `Value`, `Condition`, `Multiply`.
Flat values range from -25 to +25 for the eight normal attributes or
`FatigueRecoveryRate`. Allowed multipliers are `DamageTotalMult` and
`ThresholdToInflictInjuryMult`, bounded to 0.5–1.5. Conditions are `always`,
`formation` (an adjacent living company brother in combat), and
`one_hand_empty_offhand` (a native one-handed melee weapon and empty off hand).
At most four effects belong to a definition. Bespoke gameplay stays in a
provider's skill implementation instead of adding an expression evaluator.

For an offered perk, DCD retains the native button, confirmation, point payment,
skill creation, property refresh and origin callback. Only the owning brother
can learn it, once, with an available ordinary perk point and room for the
learning memory. The earned date and learned date are separate. Providers'
perk `onUpdate` methods call public `Dossier.applyStoryReward(actor,id,properties)`
to apply the registered conditional effects; unlearned/disabled/unregistered
rewards apply nothing. Unregistered providers retain bounded descriptive data;
this does not promise that removing a mod's native skill scripts mid-campaign
is supported. New campaigns and same-build reloads remain the save policy.

An outcome proof is `outcome.Instance + "|" + outcome.Event + "|" + outcome.Choice`.
Capture the actor, call `recordOutcome`, then grant the component with that proof.
Descriptive titles still use `registerStoryDistinction` and
`awardStoryDistinction`; they are separate from gameplay effects and require no
new UI or copied DCD internals. A removed/dead actor or pre-load handle cannot
grant, toggle or learn a component.

## Existing API reference

`::Dossier.APIVersion == 1`. DCD requires Modern Hooks >=0.6.0 and MSU >=1.9.0. Consumers negotiate the capabilities below and declare concrete version requirements in their manifests. They use this boundary, never `DynamicCharacterDossier` internals.

Actor targets are living company brothers or their native weak references. Removed/dead actors and frozen archive records are not writable targets. Read results are detached plain copies; UID is campaign-scoped identity, never a display name. Native reads can initialize current tracking but do not manufacture historical dates. Loading rejects public actor access.

## Built-in calls

| Method | Contract |
|---|---|
| `hasCapability(id)` | Supported methods/catalogue semantics; does not promise an installed DLC or enabled setting. |
| `get(bro)` | Detached public career snapshot; private gameplay/author-key ledgers are omitted. |
| `record(bro,type,data,options=null)` | Bounded plain observation; true only for an accepted new record. Options supply stable event/choice keys and retention/display fields; see the checked NE consumer for current examples. |
| `increment(bro,metric,amount=1)` | Valid declared counter only. Native kills, battles and arena totals cannot be incremented through this API. |
| `has(bro,event,choice=null)`, `count(bro,type)` | Retained keyed outcome / lifetime accepted count, not visible trimmed row count. |
| `getCounter(bro,metric)` | Integer value; unknown counter throws. |
| `hasMilestone(bro,id)`, `getMilestones(bro)` | Earned catalogue proof / copied medals, including earlier family ranks. Unknown or unearned milestone is false. |
| `getHighestMilestoneInFamily(bro,family)` | Highest earned rank or null. Families: kills, battle_service, company_service, arena, teaching. |
| `addMilestone(bro,id,data=null)` | Explicit attestation of a built-in catalogue qualification, true only for a new award. Current observed day; rewards reconcile safely later. Foreign trophies require their own qualified extension progress. |
| `getEligibility(bro,id)` | Exactly first_lifetime_kill, company_retreats, champions_bane, veteran, leviathans_bane, teacher, trade_remembered, learned_on_road, camp_mentor. Other IDs throw. Use `hasMilestone` for earned Grave Walker and other catalogue medals. |
| `getProgress(bro,id)` | Current medal or supported progression family; copied qualification/progress fields. |

Capabilities: `builtin_eligibility_v1`, `builtin_progress_v1`, `vanilla_memories_v1`, `extension_interface_v1`. Eligibility/progress fields include ID, Eligible, Value, Required, Day, Observed, Source, TrackingDay and copied Data; progress adds medal/rank details. `Day=null` is unknown and must stay unknown. Explicit awards remain explicit; an imported kill total is not a witnessed first kill. A recent observed reaction must check Eligible, Observed, a known Day and its needed Data.

Counters include battles, kills, victories, retreats, injuries, permanent_injuries, observed_battles, company_retreats, undead_battles and arena_victories. Native participant retreats and observed company withdrawals have distinct meanings. Fact types are bounded at 256 per brother; counts/native integer fields are bounded to the signed native range. Reuse a small fixed type set.

## Owner-bound extensions

`registerMilestoneBonus(id, {Passive, Active})` and `registerRecordStat(metricID)` are optional startup methods. Negotiate `milestone_bonuses_v1` and `record_metric_stats_v1` on the owner façade. Both methods bind an already registered ID owned by that façade. Bonus registration does not award a milestone. The earned bonus uses an award-time marker and the currently registered matching definition. A provider with earlier cosmetic awards does not acquire retroactive bonuses. See [Authoring Dossier Milestones](docs/MILESTONES.md) for supported stats, limits and a runnable provider.

`Dossier.getExtension(owner,1)` returns an `ExtensionVersion == 1` facade with a privately bound namespace. All definition IDs start with `owner + ':'`. Register definitions and subscribe during startup, before the first settled world tick; registration then freezes. Limits: 8 providers, each with 16 metrics, 16 milestones, 8 families and 4 presentations. Saved extension schema is 1.

| Facade call | Meaning |
|---|---|
| `hasCapability(id)`, `isReady()` | Negotiate a supported facility / current settled campaign admission. |
| `registerMetric(id,{Name,Description,Maximum})` | Positive bounded integer counter with immutable startup definition. |
| `registerFamily(id,definition)`, `registerMilestone(id,definition)` | Qualified trophy progression. Registration alone adds a descriptive trophy. See the [Road-Tested add-on](modder/README.md#build-and-try-road-tested) for an opt-in bounded bonus. |
| `registerMilestoneSymbol(id,{Tier,Inset})` | Optional artwork for an owned, already registered milestone or story distinction. Check `milestone_symbol_icons_v1`. DCD supplies the frame for the registered tier. |
| `registerPresentation(id,kind)` | Declared typed presentation such as `training`; no arbitrary UI renderer. |
| `capture(actor)`, `resolve(handle)` | Transient exact actor/flags/data/world/epoch handle or null; maximum 256 retained handles. |
| `getCounter(handle,id)`, `getProgress(handle,id)`, `getFacts(handle)` | Detached owner-specific values or null for invalid handles. |
| `increment(handle,id,amount=1)` | Valid ready-handle metric write; rejects saturation/unknown registration. |
| `setPresentation(handle,id,{Title,Text,Icon,Day,Enabled})` | Known typed row. Icon uses `ui/...`. New content uses the current observed day; status-only changes preserve the original day. True only if accepted. |
| `recordTeaching(teacher,student,{source})` | Distinct living exact ready actors and nonempty source. One canonical student qualification; three distinct students qualify Camp Mentor. The returned bool means newly changed, not sufficient standalone proof of success. |
| `getArchive(kind,page=0,pageSize=25)` | Read-only summaries for memorial/former, maximum 50 per page; no actor recovery or archive writer. |
| `subscribe(event,callback)` | Deferred copied lifecycle notification; not a saveable callback or native commit authority. |

Extension capabilities: namespaced_extensions_v1, safe_actor_handles_v1, lifecycle_notifications_v1, read_archive_summaries_v1, presentation_rows_v1, teaching_v1, ready_campaign_v1. NE requires safe handles, presentation, teaching, lifecycle and ready-campaign capabilities.

Handles cannot be forged, rebound by editing public fields, or serialized. Load/epoch/world/data replacement and departure invalidate them. Reads can capture before readiness; writes also require the exact current ready epoch and settled provider admission. Recheck after native/provider calls rather than trusting cached actor/UID alone. No writes during combat/loading.

Notifications include campaignReady, campaignReset, battleSettled and typed dossier changes. Delivery is deferred, bounded to 256 in-flight plus pending envelopes, preserves listener progress when interrupted, and isolates callback failures. Payloads grant no privileged mutation. `campaignReady` opens that exact epoch; reset revokes it. Subscribe names and packet fields are executable in `integration/extensions.nut` and the tested provider example.

Missing providers retain earned bounded fallback text and disable gameplay benefits. Frozen Training rows keep accepted history/dates but show inactive benefits. Saved payloads allow bounded plain scalars/arrays/tables only: no actor references, callbacks, classes or handles. Native effects and a consumer's payments are sequential, not a cross-provider rollback transaction.

## Optional native test observer

`hasCapability('native_batch_observer_v1')` is true only in an enabled session Test package. `reportTestObservation(check,status,detail)` appends diagnostics with string arguments; it grants no reward and cannot manufacture human PASS. Normal preview/stable packages keep it disabled.

Only the current catalogue, actor/archive schema 1 and compact codec 2 are supported during development. New versions use new campaigns; no legacy aliases, save adapters or date reconstruction are provided.

## Narrative facilities, 0.7

The existing owner-bound extension facade additionally negotiates `narrative_outcomes_v1`, `qualified_story_distinctions_v1`, `archived_narrative_v1` and `last_tale_opportunity_v1`. API/extension versions remain 1; the original metric/teaching consumer contracts are preserved. New campaigns require the current `StoryData` envelope. All narrative writes use the same settled, current actor-handle admission and observed date. Native flag reads/writes recheck that admission; stale handles return false/null and malformed inputs throw.

The portable `070-fix-13` storage benchmark recorded 64 outcomes with eight participants each in 0.119 seconds and produced 15,314 encoded bytes (3,724 codec tokens). These are measured fixture values from the local Squirrel interpreter, not a bound for maximum-length text or a game frame-time claim. The outcome/participant limits below remain the admission limits; the test retains the complete envelope through serialization and reload.

| Facade method | Contract |
| --- | --- |
| `registerStoryDistinction(id,definition)` | Startup-only descriptive one-off definition. Exact fields: Name, Description, Flavor, Icon, Tier, Hidden, Title, Benefit. Tier is Common/Notable/Renowned/Legendary/Mythical. Title is an optional earned suggestion, adopted through the existing confirmed rename action; it never replaces a background. No stat/perk/effect fields are accepted. |
| `recordOutcome(handle,outcome)` | Exact fields: Event, Choice, Instance, Title, Text, Participants, Item. Event/Choice/Instance belong to the facade namespace. Participants contain exact UID/Role/Name fields; allowed roles are recipient, participant, witness, sacrifice, beneficiary, master. Immutable accepted dates and source text survive departure/death/provider removal. |
| `getOutcomes(handle)` | Detached owner-specific accepted outcome envelopes, or null for invalid handles. |
| `awardStoryDistinction(handle,id,proof)` | One award qualified by an already accepted outcome belonging to this owner and this actor. Proof is `Instance + "|" + Event + "|" + Choice`. Repeated awards return false. This is descriptive authority; providers keep their own gameplay ledger. |
| `getArchivedNarrative(kind,uid)` | Settled read-only lookup for memorial/former UID. Returns UID/Kind/Name/Day/Outcomes; no actor handle or archive writer. Historical participant UIDs remain links even when a peer has left or died. |
| `getLastTaleOpportunity(handle)` | Current campaign claim state plus this living actor's four-deed eligibility. Qualification alone grants nothing. |
| `claimLastTale(handle,instance)` | Only the NE provider namespace may commit. One bounded native scalar binds the campaign's sole opportunity to this living UID/instance/date. |
| `finishLastTale(handle,instance,result,proof)` | Success/failure/abandoned finale for the exact claimed recipient, with accepted recipient outcome proof. Success independently rechecks all four boss medals and grants the built-in reward. Duplicate/stale/wrong-recipient callbacks cannot reissue it. Departure/death closes an uncompleted claim. |

Bounds: eight registered providers; sixteen story definitions per provider; sixty-four outcomes and sixteen descriptive story awards per brother; eight participants per outcome. IDs are at most 64 bytes, titles/names 80, outcome text 256, item provenance 64. Full outcome text remains in the bounded envelope when ordinary Chronicle retention trims an older row. All returns and saved fields are plain copies, with no saved actors/handles/callbacks. Provider disappearance retains fallback descriptions/dates/titles and removes its gameplay implementation. It does not make saves with missing foreign native item scripts universally loadable.

Beyond the Last Tale uses the hidden Apocryphal tier and DCD-owned +5 Melee Skill/+5 Ranged Skill/+10 Resolve passive. It adds no perk point. The selected Unwritten Blow arms one current-turn direct single-target weapon strike, costing normal AP/Fatigue plus 15 Fatigue after ordinary reductions. Native weapon-skill classification, equipped item, non-AoE targeting and attack origin admit the strike; shield-only attacks, reactions and echoes are excluded. Only its first strike disables the capped hit roll and sets complete armour bypass; native damage/target protections and projectile diversion remain. Activation itself reserves rather than spends the charge. The earned narrative preserves the chronicler deed alongside an actual death or departure, without claiming posthumous survival. Standalone DCD retains the built-in mechanics; natural acquisition is authored in NE.

## Concrete artifact retirement memories, 0.11.1

No public method or version changes. DCD's read-only retirement projection recognizes exactly three accepted NE personal acquisition outcomes. For `key` equal to `mournmail`, `last_man_falchion` or `pilgrims_coat`, the owner is `mod_narrative_expansion_stage1`, Event is `owner + ":artifact_" + key`, Choice is `owner + ":keep"`, Instance is `owner + ":artifact." + key`, and Item is `"ne_" + key`. The existing validated outcome envelope must retain a known positive accepted Day and a `recipient` participant whose UID equals this career's durable UID. NE owns the actual won site battle, living deployed participant, Keep choice, successful item delivery and public preflight/write; DCD does not infer any of these from equipment.

At most one paragraph is selected: the existing Apocryphal/four boss deeds take priority, then the three recoveries in the key order above, then ordinary milestone memories. Provider absence retains previously accepted history. Death/departure, corrupt proof, stale or ambiguous live identity and nonmatching namespaces/choices/instances/items cannot grant a new farewell. These memories grant no medal, stat, perk, item or new provider registration facility. Existing 64-outcome/16-award bounds and immutable accepted dates remain unchanged.

## Chronicle presentation, 0.7.1

The ordinary Chronicle displays authored outcome prose and other participants' names without technical role labels or the current brother's redundant self-entry. Participant UID/Role/Name, owner, item and event/choice/instance provenance remain intact in structured records and detached public API reads. This is a presentation change; API and extension versions remain 1.

## Aggregate narrative preflight, 0.8.0

The owner-bound extension advertises `narrative_preflight_v1` and exposes
`canRecordOutcomes(handle, outcomes)`. Supply one to four complete outcome
envelopes. It validates every envelope and runs the actual record-admission path
on a detached copy, accounting for existing proofs and duplicates within the
proposal. It returns false for a stale/not-ready handle or insufficient outcome
capacity; malformed or foreign envelopes throw. No Chronicle, proof, date or
actor state changes. The check is not a reservation or cross-mod transaction:
recheck actor/campaign identity and use receipts around subsequent native work.
Mutually exclusive branches must be checked separately. API/extension versions
remain 1; outcome bounds and immutable accepted records are unchanged.
