# Dossier architecture

| Area | Entry points and ownership |
| --- | --- |
| Bootstrap | `mod/scripts/!mods_preload/mod_dynamic_character_dossier.nut` registers Modern Hooks and MSU, loads modules and publishes `::Dossier`. |
| Career state | `mod/dynamic_character_dossier/core/store.nut` owns bounded actor records. `personal_records.nut`, `milestones.nut`, `distinctions.nut` and `presentation.nut` calculate facts, awards and detached views. |
| Native observations | `mod/dynamic_character_dossier/integration/observers.nut` and `combat_context.nut` record native facts. `honours.nut` compares the same battle's before/after records for the results sheet. |
| Persistence and archives | `integration/persistence.nut`, `compact_codec.nut` and `archive_storage.nut` handle actor and archive data. `memorials.nut` and `former_brothers.nut` supply the frozen records. Actor and archive schema are 1, compact codec is 2. |
| Player interface | `mod/ui/mods/dynamic_character_dossier/character_screen.js` mounts the Dossier. `dossier.js` and `dossier_actions.js` render its pages, `memorial.js` and `archive_search.js` use frozen views, and `honours.js` attaches to native battle results. `integration/ui.nut` supplies authoritative tooltips. |
| Companion interface | `mod/dynamic_character_dossier/api.nut` publishes API 1. `integration/extensions.nut`, `narrative.nut` and `story_rewards.nut` enforce provider ownership and lifecycle. |

Record facts at native observation boundaries. Keep saves to bounded plain values. Before applying a write from a callback, check that its campaign epoch, actor identity and owner still match. Frozen views retain their facts and remain read-only. Keep optional integrations on the public [`Dossier` API](API.md), including readiness, capabilities and owner-bound registration. Example providers live under `examples/`.

The build takes its entire gameplay payload from `mod/`. Test fixtures, developer tools, guides and editable artwork stay in the source tree. Read [Development](DEVELOPMENT.md) for the build and validation commands.
