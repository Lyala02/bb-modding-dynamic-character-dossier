"""Portable native test sessions. Never installs, launches or drives an OS process.

Prepare explicit test-only ZIPs, collect native receipts, and retain human
confirmation separately. The original pending plan is never edited by this tool.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import html
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid
from contextlib import contextmanager
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SESSIONS = ROOT / "artifacts/native-tests"
PREFIX = "[DCD_NATIVE_BATCH] "
CHECKS = ["fixture", "overview", "chronicle", "note-add", "note-edit",
          "note-cancel", "note-delete", "distinction-select", "distinction-clear", "title-adopt", "native-tabs", "save-checkpoint", "reload"]

def digest(data):
    return hashlib.sha256(data).hexdigest()

def stamp():
    return dt.datetime.now(dt.timezone.utc).isoformat()

def contained(path):
    path = Path(path).resolve()
    if path == SESSIONS.resolve() or not path.is_relative_to(SESSIONS.resolve()):
        raise ValueError("Session output must stay below this repository's artifacts/native-tests")
    return path

def write(path, value):
    disk(path).write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

def disk(path):
    path = contained(path)
    return Path("\\\\?\\" + str(path)) if os.name == "nt" else path

def entries(raw):
    text = raw.decode("utf-8-sig")
    pattern = re.compile(r"^- \[ \] \*\*([A-Z][A-Z0-9-]+)\s*[—–-]", re.M)
    matches = list(pattern.finditer(text))
    result = []
    for i, match in enumerate(matches):
        end = matches[i+1].start() if i+1 < len(matches) else len(text)
        # Include every original paragraph; headings between procedures are
        # intentionally retained as context rather than silently discarded.
        procedure = text[match.start():end].rstrip()
        name = match.group(1)
        group = "narrative" if name.startswith("NE-") or name == "NR1-08" else (
            "compatibility" if "COMPAT" in name or name == "NR1-09" else (
            "save-archive" if any(x in name for x in ("SAVE", "STORE", "FORM", "DISMISS", "SEARCH")) else "dossier"))
        supporting = ["fixture", "overview", "chronicle", "native-tabs"] if group == "dossier" else []
        if name.startswith("NOTE") or name in ("NR1-02", "R1-058-01"):
            supporting += ["note-add", "note-edit", "note-cancel", "note-delete", "reload"]
        if name.startswith(("TITLE", "NAME", "REWARD")) or name in ("NR1-03", "R1-058-03"):
            supporting += ["distinction-select", "distinction-clear", "title-adopt"]
        fresh_support = {
            "FRESH-01": [],
            "NAT-AUTO-01": CHECKS[:-2],
            "NAT-AUTO-02": ["save-checkpoint", "reload"],
            "FRESH-BATTLE": ["fixture"],
            "FORM-01": [],
            "NE-FRESH-01": [],
            "NE-060": [],
            "ART-060": [],
            "VANILLA-059": [],
        }
        if name in fresh_support:
            supporting = fresh_support[name]
        result.append({"id": name, "group": group, "procedure": procedure,
                       "supportingChecks": list(supporting), "humanConfirmationRequired": True})
    if not result or len({x["id"] for x in result}) != len(result):
        raise ValueError("Pending plan has no procedures or duplicate IDs")
    if len(re.findall(r"^- \[ \]", text, re.M)) != len(result):
        raise ValueError("An unchecked item has no supported stable ID")
    return result

def sources(root):
    root = Path(root).resolve()
    result = {}
    for directory in ("mod", "tests", "tools"):
        for path in sorted((root / directory).rglob("*")):
            if not path.is_file() or "__pycache__" in path.parts or "node_modules" in path.parts:
                continue
            if not path.resolve().is_relative_to(root):
                raise ValueError("Source symlink leaves repository")
            result[path.relative_to(root).as_posix()] = digest(path.read_bytes())
    return result

def compile_sources(root, sq, output):
    output.mkdir(parents=True)
    log = []
    for index, path in enumerate(sorted((root / "mod").rglob("*.nut"))):
        target = output / (str(index) + ".cnut")
        result = subprocess.run([str(sq), "-c", "-o", str(target), str(path)],
                                cwd=root, capture_output=True, text=True, timeout=30)
        log.append({"source": path.relative_to(root).as_posix(), "exit": result.returncode,
                    "output": result.stdout + result.stderr})
        if (result.returncode or re.search(r"(error|exception)", result.stdout + result.stderr, re.I)
                or not target.is_file() or target.stat().st_size == 0):
            write(output / "compiler.json", log)
            raise ValueError("Squirrel syntax failure: " + str(path))
    write(output / "compiler.json", log)
    return len(log)

def package(root, dest, overrides):
    payload = {}
    allowed = {"scripts", "dynamic_character_dossier", "narrative_expansion_stage1", "ui", "gfx"}
    for path in sorted((root / "mod").rglob("*")):
        if not path.is_file():
            continue
        name = path.relative_to(root / "mod").as_posix()
        own_brush=name in {"brushes/ne_070.brush","brushes/ne_076.brush","brushes/ne_080.brush"} and path.read_bytes().startswith(b"\xad\xfa\xad\xba")
        if not own_brush and (name.split("/")[0] not in allowed or path.suffix not in (".nut", ".js", ".css", ".png")):
            raise ValueError("Unexpected runtime payload: " + name)
        if not path.resolve().is_relative_to(root):
            raise ValueError("Package source escapes repository")
        payload[name] = path.read_bytes()
    for name, data in overrides.items():
        if name not in payload:
            raise ValueError("Unknown override: " + name)
        payload[name] = data.encode("utf-8")
    with zipfile.ZipFile(contained(dest), "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, data in sorted(payload.items()):
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 0
            info.external_attr = 0x20
            z.writestr(info, data)
    with zipfile.ZipFile(dest) as z:
        if set(z.namelist()) != set(payload) or any(z.read(n) != v for n, v in payload.items()):
            raise ValueError("Package round-trip mismatch")
    return {"name": dest.name, "sha256": digest(dest.read_bytes()), "members": len(payload),
            "payload": {n: digest(v) for n, v in sorted(payload.items())}}

def prepare(args):
    session = args.session or (dt.datetime.now(dt.timezone.utc).strftime("%Y%m%d-%H%M%S-") + uuid.uuid4().hex[:8])
    if not re.fullmatch(r"[a-zA-Z0-9_-]{1,64}", session):
        raise ValueError("Invalid session name")
    out = contained(SESSIONS / session)
    if out.exists():
        raise ValueError("Session already exists; resume it without preparing again")
    sq = Path(args.sq).resolve()
    if not sq.is_file():
        raise ValueError("Supply the testing device's sq.exe")
    ne = Path(args.narrative_project).resolve() if args.narrative_project else None
    if ne and (ne == ROOT or not (ne / "mod/narrative_expansion_stage1/load.nut").is_file()):
        raise ValueError("Not the separate NE checkout")
    before = {"dcd": sources(ROOT), "ne": sources(ne) if ne else None}
    raw = (ROOT / "current_test_plan.md").read_bytes()
    plan = entries(raw)
    identity = digest(json.dumps(before, sort_keys=True).encode())
    manifest = {"schema": 1, "session": session, "token": uuid.uuid4().hex,
                "identity": identity, "createdUTC": stamp(), "planSHA256": digest(raw),
                "sources": before, "checks": CHECKS, "procedures": plan,
                "nativeAccepted": False, "packages": []}
    out.mkdir(parents=True)
    # Persist intent first: interruption must leave a diagnosable incomplete session.
    write(out / "manifest.json", manifest)
    (out / "pending-plan-original.md").write_bytes(raw)
    try:
        count = compile_sources(ROOT, sq, out / "compile-dcd")
        config = "::DynamicCharacterDossier.NativeBatchConfig <- " + squirrel({
            "Enabled": True, "Session": session, "Token": manifest["token"], "Identity": identity}) + ";\n"
        manifest["packages"].append(package(ROOT, out / "mod_dynamic_character_dossier.zip", {
            "dynamic_character_dossier/test_config.nut": "::DynamicCharacterDossier.TestMode = true;\n",
            "dynamic_character_dossier/native_batch_config.nut": config}))
        if ne:
            count += compile_sources(ne, sq, out / "compile-ne")
            manifest["packages"].append(package(ne, out / "mod_narrative_expansion_stage1.zip", {
                "narrative_expansion_stage1/test_config.nut": "::NarrativeExpansion.TestMode = true;\n::NarrativeExpansion.DossierTest = false;\n"}))
        if before != {"dcd": sources(ROOT), "ne": sources(ne) if ne else None}:
            raise ValueError("Source changed while preparing")
        manifest["prepared"] = True
        manifest["compiledSources"] = count
    except Exception as error:
        manifest["prepared"] = False
        manifest["error"] = str(error)
        raise
    finally:
        write(out / "manifest.json", manifest)
    report(out)
    print(out)

def squirrel(value):
    if isinstance(value, dict):
        return "{" + ",".join(k + "=" + squirrel(v) for k, v in value.items()) + "}"
    if isinstance(value, bool):
        return "true" if value else "false"
    return json.dumps(value, ensure_ascii=True)

def open_session(name):
    out = contained(SESSIONS / name)
    manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
    if manifest.get("schema") != 1 or not manifest.get("prepared") or manifest["session"] != name:
        raise ValueError("Session was not prepared successfully")
    if digest((out / "pending-plan-original.md").read_bytes()) != manifest["planSHA256"]:
        raise ValueError("Original procedure snapshot changed")
    for p in manifest["packages"]:
        if digest((out / p["name"]).read_bytes()) != p["sha256"]:
            raise ValueError("Prepared package changed")
    return out, manifest

def ledger(out):
    path = out / "evidence.jsonl"
    rows = [json.loads(x) for x in path.read_text(encoding="utf-8").splitlines()] if path.exists() else []
    previous = ""
    for row in rows:
        plain = {k:v for k,v in row.items() if k != "entrySHA256"}
        if row.get("previousSHA256") != previous or row.get("entrySHA256") != digest(json.dumps(plain, sort_keys=True, ensure_ascii=False).encode()):
            raise ValueError("Evidence ledger was edited or truncated in the middle")
        previous = row["entrySHA256"]
    return rows

@contextmanager
def session_lock(out):
    path = contained(out / ".collector-lock")
    try:
        fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        raise ValueError("Another session writer is active. If interrupted, preserve the ledger and remove only .collector-lock before resuming.")
    try:
        os.write(fd, str(os.getpid()).encode())
        yield
    finally:
        os.close(fd)
        path.unlink()

def append(out, row):
    prior = ledger(out)
    row = {"collectedUTC": stamp(), **row, "previousSHA256": prior[-1]["entrySHA256"] if prior else ""}
    row["entrySHA256"] = digest(json.dumps(row, sort_keys=True, ensure_ascii=False).encode())
    with contained(out / "evidence.jsonl").open("a", encoding="utf-8") as f:
        f.write(json.dumps(row, ensure_ascii=False) + "\n")

def receipts(raw):
    # Decode the log's HTML entities, then parse only the JSON after our prefix.
    # Never strip tags from JSON: literal angle brackets can be diagnostic text.
    text = html.unescape(raw.decode("utf-8-sig", errors="replace"))
    rows = []
    decoder = json.JSONDecoder()
    for line in text.splitlines():
        if PREFIX in line:
            value, _ = decoder.raw_decode(line.split(PREFIX, 1)[1].lstrip())
            if not isinstance(value, dict):
                raise ValueError("Malformed native receipt")
            rows.append(value)
    return rows

def validate(row, manifest, previous):
    for field in ("session", "token", "identity"):
        if row.get(field) != manifest[field]:
            raise ValueError("Foreign/stale native receipt: " + field)
    if not isinstance(row.get("attempt"), str) or not re.fullmatch(r"[a-zA-Z0-9_.-]{1,80}", row["attempt"]):
        raise ValueError("Invalid attempt identity")
    if type(row.get("sequence")) is not int or row["sequence"] <= 0:
        raise ValueError("Invalid receipt sequence")
    if row.get("status") not in ("INFO", "PASS", "FAIL", "WAIT", "CANCELLED"):
        raise ValueError("Invalid native status")
    if row.get("check") not in CHECKS + ["boot", "start", "complete", "cancel", "ne-prompt", "ne-choice", "native-story"]:
        raise ValueError("Unknown native check")
    if type(row.get("epoch")) is not int or row["epoch"] < 0:
        raise ValueError("Invalid campaign epoch")
    if not isinstance(row.get("detail"), str) or len(row["detail"]) > 8192:
        raise ValueError("Invalid native diagnostic text")
    existing = [x["receipt"] for x in previous if x.get("kind") == "native" and x["receipt"]["attempt"] == row["attempt"]]
    for old in existing:
        if old["sequence"] == row["sequence"]:
            if old == row:
                return False
            raise ValueError("Conflicting duplicate native receipt")
    expected = max((x["sequence"] for x in existing), default=0) + 1
    if row["sequence"] != expected or (not existing and (row["check"] != "boot" or row["status"] != "INFO")):
        raise ValueError("Missing/out-of-order native receipts; collect the full startup log")
    return True

def collect(out, manifest, path):
    raw = Path(path).read_bytes()
    if len(raw) > 128 * 1024 * 1024:
        raise ValueError("Log too large; supply a bounded native log snapshot")
    parsed = receipts(raw)
    if not parsed:
        raise ValueError("No native batch receipts found")
    prior = ledger(out)
    accepted = []
    foreign = 0
    for row in parsed:
        if row.get("session") != manifest["session"]:
            foreign += 1
            continue
        if validate(row, manifest, prior + accepted):
            accepted.append({"kind": "native", "receipt": row, "logSHA256": digest(raw)})
    if not accepted:
        if not any(r.get("session") == manifest["session"] for r in parsed):
            raise ValueError("Only foreign session receipts found")
        return 0
    snapshots = contained(out / "private-evidence")
    snapshots.mkdir(exist_ok=True)
    name = digest(raw) + ".log.html"
    disk(snapshots / name).write_bytes(raw)
    for row in accepted:
        append(out, row)
    report(out)
    print(json.dumps({"added": len(accepted), "foreignSkipped": foreign, "logSHA256": digest(raw)}))
    return len(accepted)

def manual(out, manifest, args):
    if args.id not in {p["id"] for p in manifest["procedures"]}:
        raise ValueError("Unknown procedure ID")
    if not args.note.strip() or not args.tester.strip() or not args.environment.strip():
        raise ValueError("Record rationale, tester/device and exact native environment")
    if args.result == "PASS" and not args.confirm_native:
        raise ValueError("PASS requires --confirm-native after the entire procedure was performed")
    refs = []
    for source in args.evidence or []:
        path = Path(source).resolve()
        raw = path.read_bytes()
        target = contained(out / "private-evidence" / (digest(raw) + path.suffix))
        target.parent.mkdir(exist_ok=True)
        disk(target).write_bytes(raw)
        refs.append({"file": target.relative_to(out).as_posix(), "sha256": digest(raw), "bytes": len(raw)})
    if not refs:
        raise ValueError("Attach at least one log/screenshot/save evidence file")
    append(out, {"kind": "manual", "id": args.id, "result": args.result, "note": args.note,
                 "tester": args.tester, "environment": args.environment, "evidence": refs,
                 "nativeConfirmed": bool(args.confirm_native), "packageHashes": [p["sha256"] for p in manifest["packages"]]})
    report(out)

def report(out):
    manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
    history = ledger(out)
    latest = {x["id"]: x for x in history if x.get("kind") == "manual"}
    native = [x["receipt"] for x in history if x.get("kind") == "native"]
    rows = []
    for p in manifest["procedures"]:
        result = latest.get(p["id"], {}).get("result", "PENDING")
        rows.append({**p, "result": result})
    summary = {"session": manifest["session"], "nativeAccepted": bool(rows) and all(p["result"] == "PASS" for p in rows),
               "counts": {s: sum(p["result"] == s for p in rows) for s in ("PENDING", "PASS", "FAIL", "BLOCKED")},
               "nativeReceipts": len(native), "nativeFailures": sum(r["status"] == "FAIL" for r in native),
               "procedures": rows, "history": history}
    write(out / "report.json", summary)
    lines = ["# Native test batch " + manifest["session"], "", "Human acceptance: " + str(summary["counts"]), "",
             "The canonical pending plan is unchanged. Native receipts are supporting evidence; a human PASS requires the entire procedure.", "",
             "## Native execution receipts", ""]
    lines += [f'- {r["attempt"]} #{r["sequence"]}: {r["check"]} {r["status"]} — {r.get("detail", "")}' for r in native]
    for p in rows:
        lines += ["", "## " + p["id"] + " · " + p["result"], "", p["procedure"]]
        if p["id"] in latest:
            lines += ["", "Latest observation: " + latest[p["id"]]["note"]]
    # Procedures retain original CRLF in the manifest. Normalize the rendered
    # text before Windows text I/O translates LF, avoiding doubled CR bytes.
    body = "\n".join(lines).replace("\r\n", "\n")
    contained(out / "report.md").write_text(body + "\n", encoding="utf-8")
    contained(out / "report.html").write_text("<!doctype html><meta charset='utf-8'><title>Native batch</title><style>body{max-width:1000px;margin:2em auto;font:16px sans-serif}pre{white-space:pre-wrap}</style><pre>" + html.escape(body) + "</pre>", encoding="utf-8")
    return summary

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("prepare")
    p.add_argument("--session")
    p.add_argument("--sq", required=True)
    p.add_argument("--narrative-project")
    for command in ("collect", "watch", "status", "next", "record", "export"):
        p = sub.add_parser(command)
        p.add_argument("session")
        if command in ("collect", "watch"):
            p.add_argument("--log", required=True)
        if command == "watch":
            p.add_argument("--seconds", type=int, default=45, choices=range(1, 61))
        if command == "record":
            p.add_argument("id")
            p.add_argument("result", choices=("PASS", "FAIL", "BLOCKED"))
            p.add_argument("--note", required=True)
            p.add_argument("--tester", required=True)
            p.add_argument("--environment", required=True)
            p.add_argument("--confirm-native", action="store_true")
            p.add_argument("--evidence", action="append")
    args = parser.parse_args()
    if args.command == "prepare":
        return prepare(args)
    out, manifest = open_session(args.session)
    if args.command == "collect":
        with session_lock(out): collect(out, manifest, args.log)
    elif args.command == "watch":
        end = time.monotonic() + args.seconds
        seen = None
        while time.monotonic() < end:
            try:
                raw = Path(args.log).read_bytes()
                current = digest(raw)
                if current != seen:
                    with session_lock(out): collect(out, manifest, args.log)
                    seen = current
            except (ValueError, FileNotFoundError, PermissionError) as error:
                print("Waiting for complete native log: " + str(error), flush=True)
            time.sleep(1)
    elif args.command == "record":
        with session_lock(out): manual(out, manifest, args)
    else:
        with session_lock(out): summary = report(out)
        if args.command == "next":
            pending = next((p for p in summary["procedures"] if p["result"] != "PASS"), None)
            print(pending["procedure"] if pending else "All native procedures confirmed; preserve and review the evidence.")
        elif args.command == "export":
            # Authored report only. Private saves, logs, names and screenshots
            # are deliberately outside this transfer ZIP.
            dest = contained(out / "authored-results.zip")
            if dest.exists():
                raise ValueError("Prior export exists; preserve or move it before exporting a new snapshot")
            with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED) as z:
                for name in ("manifest.json", "pending-plan-original.md", "report.json", "report.md", "evidence.jsonl", *[p["name"] for p in manifest["packages"]]):
                    if (out / name).exists():
                        z.write(out / name, name)
            print(dest)
        else:
            print(json.dumps({k:v for k,v in summary.items() if k not in ("procedures", "history")}, indent=2))

if __name__ == "__main__":
    # Codex/other pipe consumers decode UTF8 even on a CP1252 Windows host.
    sys.stdout.reconfigure(encoding="utf-8", errors="backslashreplace")
    sys.stderr.reconfigure(encoding="utf-8", errors="backslashreplace")
    try:
        main()
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print("Native workflow refused: " + str(error), file=sys.stderr)
        sys.exit(1)
