# Testing Dynamic Character Dossier

Use the [development commands](DEVELOPMENT.md) with a new output directory for each run.

| Check | What the receipt covers |
| --- | --- |
| Build | Compiles every Squirrel script, checks the normal test flags, and verifies the ZIP matches the payload. |
| Focused offline | `tools/validate.py --suite NAME` runs one registered regression or the `syntax` group. It records the selected coverage. |
| Browser | `current-critic` renders current Dossier and native UI assets against controlled game-service fixtures. It covers the character screen, title and effect controls, Milestones, archives, Honours and native perk controls. |
| Aggregate offline | Runs every offline suite, including the actual Narrative Expansion API consumer, and checks that the current browser report binds the same source and generated fixtures. |
| Native | The [current smoke plan](current_test_plan.md) covers the exact installed builds and the observed game session. Record fixture setup, native results and a cold reload where the check requires one. |

Several current regressions retain release numbers in their filenames. The validator checks expected markers because Squirrel can report errors while exiting with status zero. Treat changed inputs or missing proof as a failed gate.

Use a disposable, non-Ironman campaign for native checks and keep original saves and mod ZIPs backed up. Run DCD alone and with the affected companion when changing their boundary. When preparing a developer package, `tools/native-test-workflow.py` records the [smoke plan](current_test_plan.md) and exact source/package fingerprints. It leaves installation, operation and restoration to the tester. Confirm each procedure with actual observed game evidence. Seeded progress can reproduce a rare interaction while leaving natural pacing unmeasured.
