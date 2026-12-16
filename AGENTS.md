# Contributing to Dynamic Character Dossier

Start with [Development](DEVELOPMENT.md) and the [module map](ARCHITECTURE.md). Use [Testing](TESTING.md) to choose the checks for your change.

- Keep gameplay payload in `mod/`. Preserve the documented save formats and public API unless a change explicitly updates their contracts. Keep test and native-batch settings off in normal packages.
- Preserve native inventory, perk, dismissal and result screen behavior. Keep the distinction between editable living records and frozen archives. Use public API 1 for companion integrations.
- Match campaign epoch, actor identity and owner before applying effects from a callback. Retain the verified outcome of a partial effect so it cannot replay.
- Build with explicit local tool and reference paths. Game and dependency extracts, saves, captures and test output belong under ignored `artifacts/`. Keep editable art and provenance with the shipped artwork.
- Use disposable saves if you run native tests. Document the versions, exact build and observed result.
