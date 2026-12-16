# Artwork

The game uses the approved PNG exports under `mod/gfx`. Editable masters, design references and provenance are under `assets-source/`. Keep these inputs and the matching export hashes with any change to the art.

Medal PNGs are under `mod/gfx/ui/milestones`. Apocryphal masters are in `assets-source/milestones/apocryphal-0.7.0`; masters for The Unwritten Blow are in `assets-source/skills/0.7.2`. Run `python -B tools/apocryphal-assets.py check` and `python -B tools/unwritten-assets.py check` with Pillow to validate the existing exports.

The standard Milestones grid applies display sizing in `dossier.css`. Keep the source PNG dimensions and transparent borders when adjusting layout. Battle Honours, native trait icons and tooltip rows use their own slots. The [player wiki](wiki/README.md) includes copies of the displayed artwork and records its source in [sources.json](wiki/sources.json).

Optional provider-symbol frames in `mod/gfx/ui/milestones/dcd_tier/` are byte-for-byte copies of the approved 56px exports in [tiers-0.6.14/native-frames](../assets-source/milestones/tiers-0.6.14/native-frames). They share the original tier geometry. DCD adds the dark backing behind the inset provider symbol. [Frame provenance](../assets-source/milestones/tiers-0.6.14/frame-approval.json).

The optional Road-Tested add-on keeps its [illustration master and provenance](../modder/art-source/PROVENANCE.md) with its runnable source.
