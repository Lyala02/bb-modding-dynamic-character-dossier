"""Package the runnable companion from addon/mod into a separate install ZIP."""

import argparse
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

PAYLOAD = Path(__file__).resolve().parent / "addon" / "mod"


def build(output):
    files = sorted(path for path in PAYLOAD.rglob("*") if path.is_file())
    names = [path.relative_to(PAYLOAD).as_posix() for path in files]
    preloads = [name for name in names if name.startswith("scripts/!mods_preload/") and name.endswith(".nut")]
    if len(preloads) != 1 or any(not name.startswith(("scripts/", "gfx/")) for name in names):
        raise ValueError("Expected one Squirrel preload and optional gfx files under addon/mod.")
    if any(not path.resolve().is_relative_to(PAYLOAD) for path in files):
        raise ValueError("Example package files must stay under addon/mod.")
    with ZipFile(output, "x", compression=ZIP_DEFLATED, compresslevel=6) as archive:
        for name, path in zip(names, files):
            entry = ZipInfo(name, (2026, 12, 16, 0, 0, 0))
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New ZIP path. Existing files are kept.")
    args = parser.parse_args()
    try:
        build(args.output)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")
