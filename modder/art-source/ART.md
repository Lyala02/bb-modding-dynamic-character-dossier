# Road-Tested example art

The optional companion brings its own illustrated centre. Dossier supplies its existing Notable tier frame and the selection treatment. The illustration draws a riveted gold star on worn red-brown leather and wood.

- [Original master](road-tested-master.png) created with built-in OpenAI ImageGen.
- [56px game export](../addon/mod/gfx/ui/mods/dcd_example_career/road_tested.png) resized with the Lanczos3 kernel and saved as RGBA without metadata.

The prompt asked for one original painted medieval merit-icon centre, centred gold metal star on red-brown leather and weathered wood, readable at 40 and 56 pixels, and an edge-to-edge square without a rim, lettering or interface. The full prompt and checksums are recorded in [PROVENANCE.md](PROVENANCE.md).

For a reproducible resize, provide the path to a local Sharp module of the version recorded in provenance and run the export below from this directory. The checked-in export already builds the example.

```powershell
node export.cjs '<path to node_modules/sharp>' ./road-tested-master.png ./road_tested_review.png
```

For your own design, use a transparent symbol with zero inset, or a full illustrated square whose centre fills the circular aperture. Road-Tested uses an inset of 1% with its opaque illustration. Keep portrait and skill artwork in their own original roles.
