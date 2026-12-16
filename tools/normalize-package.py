"""Make BBBuilder ZIP bytes reproducible without changing any game payload."""
import argparse
import os
import uuid
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
ARTIFACTS = ROOT / "artifacts"


def normalize(path):
    path = path.resolve(strict=True)
    if not path.is_relative_to(ARTIFACTS.resolve()) or path.suffix != ".zip":
        raise ValueError("Only generated project artifact ZIPs may be normalized")
    members = {}
    with zipfile.ZipFile(path) as source:
        for info in source.infolist():
            if info.is_dir():
                continue
            name = info.filename.replace("\\", "/")
            if not name or PurePosixPath(name).is_absolute() or ".." in PurePosixPath(name).parts:
                raise ValueError("Unsafe package member")
            if name in members:
                raise ValueError("Duplicate package member")
            members[name] = source.read(info)
    staged = path.with_name(".dcd-package-" + uuid.uuid4().hex + ".zip")
    try:
        # Sibling creation inherits ordinary workspace permissions. No private
        # temporary-directory ACL is moved into a published build directory.
        with staged.open("xb") as stream, zipfile.ZipFile(stream, "w") as target:
            for name in sorted(members):
                info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
                info.create_system = 0
                info.external_attr = 0x20
                target.writestr(info, members[name], compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
        with zipfile.ZipFile(staged) as check:
            if check.namelist() != sorted(members) or any(check.read(name) != data for name, data in members.items()):
                raise ValueError("Canonical packaging changed a payload")
        os.replace(staged, path)
    finally:
        staged.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    normalize(parser.parse_args().zip)
    print("ZIP normalized: stable order/timestamps, exact payloads retained")
