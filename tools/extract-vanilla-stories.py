"""Read installed native event scripts into a private repo reference directory."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "coverage/vanilla-stories-0.7.5.json"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-data", type=Path, required=True)
    parser.add_argument("--tools", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts/reference/vanilla059")
    args = parser.parse_args()
    out = args.output.resolve()
    if not out.is_relative_to((ROOT / "artifacts/reference").resolve()):
        parser.error("Reference output must stay below this repo's artifacts/reference")
    expected = json.loads(MANIFEST.read_text(encoding="utf-8"))
    rows = {row["path"] + ".cnut": row for row in expected["rows"]}
    found = {}
    for archive_path in sorted(args.game_data.glob("data_*.dat")):
        with zipfile.ZipFile(archive_path) as archive:
            for member in archive.namelist():
                if member in rows:
                    found[member] = (archive_path.name, archive.read(member))
    results = []
    for member, row in sorted(rows.items()):
        if member not in found:
            results.append({"path": member, "status": "not_installed"})
            continue
        archive, raw = found[member]
        if hashlib.sha256(raw).hexdigest() != row["sha256"]:
            raise ValueError("Installed source differs from audited native coverage: " + member)
        relative = Path(member)
        if relative.is_absolute() or ".." in relative.parts or ":" in member or "\\" in member:
            raise ValueError("Unsafe native source member")
        target = (out / relative).resolve()
        if not target.is_relative_to(out):
            raise ValueError("Native reference escaped output")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
        decrypted = subprocess.run([str(args.tools / "bbsq.exe"), "-d", str(target)], capture_output=True)
        if decrypted.returncode:
            raise RuntimeError("Native decryption failed: " + member)
        result = subprocess.run([str(args.tools / "nutcracker.exe"), str(target)], capture_output=True)
        source = result.stdout.decode("utf-8", errors="strict")
        if result.returncode or not source.strip() or source.startswith("Error"):
            if row["status"] != "unavailable":
                raise RuntimeError("Audited native reader failed: " + member)
            results.append({"path": member, "status": "reader_unavailable"})
            continue
        target.with_suffix(".nut").write_text(source, encoding="utf-8")
        results.append({"path": member, "status": "extracted", "archive": archive})
    out.mkdir(parents=True, exist_ok=True)
    (out / "extraction-report.json").write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    missing = [row for row in results if row["status"] == "not_installed"]
    print("Native story references: " + str(len(results) - len(missing)) + "; absent DLC scripts: " + str(len(missing)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
