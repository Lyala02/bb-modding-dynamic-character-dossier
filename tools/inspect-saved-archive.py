"""Read-only verification of DCD's native flag collection in a saved campaign.

This does not load or edit the rest of the campaign. It reads the native
tag_collection layout and uses the installed MSU/DCD codec to check the archive.
"""
import os
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import subprocess
from contextlib import contextmanager
import uuid

ROOT = Path(__file__).resolve().parents[1]
PREFIX = b"MSU.mod_dynamic_character_dossier.MemorialArchive"
SQ = Path(os.environ.get("DCD_SQ", "sq.exe"))
REFERENCE = None


@contextmanager
def inspection_directory(target):
    # Ordinary directory ACLs are necessary for the separate Windows Squirrel
    # process. tempfile's restrictive directory mode breaks the sandbox bridge.
    folder = target / ("inspect-" + uuid.uuid4().hex[:12])
    folder.mkdir()
    try:
        yield folder
    finally:
        (folder / "flags.nut").unlink(missing_ok=True)
        folder.rmdir()


def _collection(data, at):

    def read(fmt):
        nonlocal at
        value = struct.unpack_from(fmt, data, at)[0]
        at += struct.calcsize(fmt)
        return value

    def string():
        nonlocal at
        size = read("<H")
        end = at + size
        if end > len(data):
            raise ValueError("Truncated native string")
        value = data[at:end].decode("utf-8", errors="strict")
        at = end
        return value

    count = read("<H")
    if not count:
        raise ValueError("Invalid native flag count")
    result = {}
    seen = set()
    for index in range(count):
        key = string()
        if not key or key in seen:
            raise ValueError("Unexpected native flag layout/duplicate key")
        seen.add(key)
        kind = read("<B")
        if kind == 0:
            value = read("<i")
        elif kind == 1:
            value = read("<f")
            if not math.isfinite(value):
                raise ValueError("Non-finite native flag value")
        elif kind == 2:
            value = read("<B")
            if value not in (0, 1):
                raise ValueError("Invalid native bool")
            value = bool(value)
        elif kind == 3:
            value = string()
        else:
            raise ValueError("Unsupported native flag type")
        if key.startswith("MSU.mod_dynamic_character_dossier."):
            result[key] = value
    if PREFIX.decode() not in result:
        raise ValueError("Missing MSU archive stream header")
    return result, count


def archive_flags(data):
    # Squirrel's tag table iteration has no fixed key order. In the captured
    # native checkpoint the FIRST key belongs to FormerArchive, not Memorial.
    # Try framed owner-key starts and admit only a complete, unique collection
    # containing the exact MSU stream header. Never accept a partial key scan.
    owner = b"MSU.mod_dynamic_character_dossier."
    candidates = []
    cursor = 0
    while True:
        first = data.find(owner, cursor)
        if first < 0:
            break
        cursor = first + len(owner)
        if first < 4:
            continue
        try:
            result = _collection(data, first - 4)
        except (ValueError, UnicodeError, struct.error):
            continue
        candidates.append((first - 4, result))
    if len(candidates) != 1:
        raise ValueError("No unique complete native memorial flag collection found")
    return candidates[0][1]


def literal(value):
    if isinstance(value, str) and any(ord(c) < 32 and c not in "\b\f\n\r\t" for c in value):
        raise ValueError("Unsupported control character in native flag")
    result = json.dumps(value, ensure_ascii=False, allow_nan=False)
    return result


def inspect(path):
    before = path.read_bytes()
    flags, native_count = archive_flags(before)
    target = ROOT / "artifacts" / "saved-archive-inspection"
    target.mkdir(parents=True, exist_ok=True)
    with inspection_directory(target) as folder:
        source = Path(folder) / "flags.nut"
        source.write_text("return {\n" + ",\n".join(
            f"[{literal(key)}]={literal(value)}" for key, value in flags.items()
        ) + "\n};\n", encoding="utf-8")
        command = [
            str(SQ), str(ROOT / "tools" / "saved-archive-inspect.nut"),
            str(ROOT), str(source), str(native_count)
        ]
        if REFERENCE:
            command.append(REFERENCE.as_posix())
        run = subprocess.run(command, text=True, encoding="utf-8", capture_output=True, check=False)
    output = run.stdout + run.stderr
    if run.returncode or "FAIL" in output or "AN ERROR HAS" in output or "PASS saved archive inspection" not in output:
        raise RuntimeError(output)
    if path.read_bytes() != before:
        raise RuntimeError("Save changed during read-only inspection")
    print(json.dumps({"save": path.name, "fileBytes": len(before),
                      "sha256": hashlib.sha256(before).hexdigest(),
                      "readOnly": True}, ensure_ascii=False))
    print(output.rstrip())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sq", type=Path, help="Reviewed Squirrel executable; read-only save inspection")
    parser.add_argument("--reference", type=Path, help="Extracted native/MSU read-only reference directory")
    parser.add_argument("saves", nargs="+", type=Path)
    options = parser.parse_args()
    if options.sq:
        SQ = options.sq.resolve(strict=True)
    if options.reference:
        REFERENCE = options.reference.resolve(strict=True)
    for save in options.saves:
        inspect(save.resolve(strict=True))
