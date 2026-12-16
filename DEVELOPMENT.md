# Developing Dynamic Character Dossier

Start with the [module map](ARCHITECTURE.md), [public API](API.md) and [test coverage](TESTING.md). Use a source ZIP unpacked into its own folder or a checkout of the matching release. The commands below run from the project root and work with paths that contain spaces.

For milestone definitions or optional provider records and bonuses, start with [Authoring Dossier Milestones](docs/MILESTONES.md).

## Build the game ZIP

Use Python 3.12 or newer and the Battle Brothers Squirrel compiler `sq.exe` from BBBuilder. The build reads `mod/`, checks that test switches are off, compiles each Squirrel script and verifies the resulting archive against its inputs. It works without a game installation or Git metadata.

```powershell
$Python = 'C:/local/python.exe'
$Tools = 'C:/local/BBBuilder/tools'
$Run = 'dcd-build-01'
& $Python -B tools/package.py --sq "$Tools/sq.exe" --output "artifacts/packages/$Run"
```

Use a new output directory per build. The output contains `mod_dynamic_character_dossier.zip` and a manifest of its contents and SHA-256. Preserve the bytes under `mod/` when importing a prepared source snapshot. `.gitattributes` protects them on checkout.

## Run offline checks

Reference extraction uses `bbsq.exe` and `nutcracker.exe` from BBBuilder and a local licensed game copy with exactly one Modern Hooks ZIP and one MSU ZIP in `data`. The full offline gate uses Pillow for art checks, Node for JavaScript, and a matching Narrative Expansion source folder for the live API consumer script. Browser checks use Node, Playwright and local Chromium. The alpha was checked with Python 3.12, Node 24, Battle Brothers 1.5.2.3 with all official DLC, Modern Hooks 0.7.0 and MSU 1.9.0.

```powershell
$GameData = 'C:/local/Battle Brothers/data'
$Node = 'C:/local/node.exe'
$Playwright = 'C:/local/node_modules/playwright'
$Browser = 'C:/local/chrome-headless-shell.exe'
$NE = 'C:/local/Narrative Expansion source'
$Run = 'dcd-check-01'

& $Python -B tools/extract-reference.py --game-data $GameData --tools $Tools
& $Python -B tools/extract-vanilla-stories.py --game-data $GameData --tools $Tools
& $Python -B tools/browser-workflow.py --game-data $GameData --sq "$Tools/sq.exe" --node $Node --playwright-module $Playwright --browser $Browser --suite current-critic --output "artifacts/browser-tests/$Run"
& $Python -B tools/validate.py --sq "$Tools/sq.exe" --node $Node --game-data $GameData --reference artifacts/reference/dossier --honours-reference artifacts/reference/dossier/vanilla/ui/screens/tactical --narrative-project $NE --browser-report "artifacts/browser-tests/$Run" --output "artifacts/validation/$Run"
```

For a DCD-only browser pass, use the browser command as shown. To run one standalone offline regression, give the validator `--suite NAME` or `--suite syntax` and omit `--narrative-project` and `--browser-report`. The full validator fingerprints source files directly and checks that the browser report binds the same inputs. Its companion regression needs the actual NE source. Player installations work without companions. The minimum versions for play are Modern Hooks 0.6.0 and MSU 1.9.0.

For in-game review, follow the [native smoke plan](current_test_plan.md) on a disposable campaign. Keep local extracts, captures, saves and receipts in ignored `artifacts/`.

## Update the player guide

Edit [the Markdown guide](docs/wiki/README.md), with local images under `docs/wiki/assets/`. Use Node and an installed `marked` module to update the offline HTML and link receipt together.

```powershell
$Marked = 'C:/local/node_modules/marked'
& $Node docs/wiki/build.cjs --root . --source docs/wiki/README.md --output docs/wiki/index.html --marked $Marked
```

Use [the artwork guide](docs/ART.md) when changing an illustration or its provenance.
