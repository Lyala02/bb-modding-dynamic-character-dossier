"""Prepare and run browser acceptance tests without deploying or launching the game.

All generated files and caches stay under this checkout. Game archives are read
only; their copyrighted references are never included in transferable evidence.
"""
from __future__ import annotations
import argparse
import hashlib
import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT_ROOT = ROOT / "artifacts/browser-tests"

def destination(base, name):
    # Reject traversal before resolving; no archive may overwrite other repo files.
    normalized = name.replace("\\", "/")
    if normalized.startswith("/") or ":" in normalized or ".." in normalized.split("/"):
        raise ValueError("Archive path traversal: " + name)
    result = inside(Path(base) / normalized)
    if result == Path(base).resolve() or not result.is_relative_to(Path(base).resolve()):
        raise ValueError("Archive destination escapes its extraction directory")
    return result

def fresh_output(path):
    out = inside(path)
    if out == OUTPUT_ROOT.resolve() or not out.is_relative_to(OUTPUT_ROOT.resolve()):
        raise ValueError("Reports must stay below artifacts/browser-tests")
    if out.exists() and any(out.iterdir()):
        raise ValueError("Output contains prior evidence; choose a fresh directory")
    return out

def inside(path):
    path = Path(path).resolve()
    if not path.is_relative_to(ROOT.resolve()):
        raise ValueError("Write destination must stay inside the DCD repository: " + str(path))
    return path

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def write_json(path, value):
    inside(path).write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

def long_path(path):
    path = inside(path)
    return Path("\\\\?\\" + str(path)) if os.name == "nt" else path

def environment(out):
    env = os.environ.copy()
    for name, suffix in {"TEMP":"temp", "TMP":"temp", "TMPDIR":"temp", "APPDATA":"appdata/roaming", "LOCALAPPDATA":"appdata/local", "XDG_CACHE_HOME":"cache", "PLAYWRIGHT_BROWSERS_PATH":"browser-cache"}.items():
        dest = inside(out / suffix)
        dest.mkdir(parents=True, exist_ok=True)
        env[name] = str(dest)
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    return env

def source_manifest(root):
    root = Path(root).resolve()
    # Runtime files determine what is being tested; test tooling is recorded too.
    paths = [p for folder in (root/"mod", root/"tests", root/"tools") if folder.exists() for p in folder.rglob("*") if p.is_file() and "node_modules" not in p.parts and "__pycache__" not in p.parts]
    if any(not p.resolve().is_relative_to(root) for p in paths):
        raise ValueError("Source redirects outside its repository")
    return {p.relative_to(root).as_posix():sha(p) for p in sorted(paths)}

def extract_references(game_data, out):
    reference = inside(out / "reference")
    reference.mkdir(parents=True, exist_ok=True)
    selected = {}
    archives = sorted(Path(game_data).glob("data_*.dat"))
    if not archives:
        raise ValueError("No native data_*.dat archives found")
    # Native CSS can request dynamically selected skin states. Retain their real
    # assets rather than hiding missing requests behind placeholder images.
    prefixes = ("ui/", "gfx/fonts/", "gfx/ui/skin/", "gfx/ui/tooltips/", "gfx/ui/icons/", "gfx/ui/events/", "gfx/ui/perks/", "gfx/ui/traits/", "gfx/ui/backgrounds/")
    for archive in archives:
        with zipfile.ZipFile(archive) as z:
            for member in z.infolist():
                name = member.filename.replace("\\", "/")
                if name.startswith(prefixes) and not member.is_dir():
                    selected[name] = (archive, member.filename)
    records = []
    for archive in archives:
        names = [(name, member) for name, (owner, member) in selected.items() if owner == archive]
        with zipfile.ZipFile(archive) as z:
            for name, member in names:
                dest = long_path(destination(reference / "vanilla", name))
                dest.parent.mkdir(parents=True, exist_ok=True)
                data = z.read(member)
                dest.write_bytes(data)
                records.append({"path": name, "archive": archive.name, "sha256": hashlib.sha256(data).hexdigest()})
    msu_candidates = sorted(Path(game_data).glob("mod_msu*.zip"))
    if len(msu_candidates) != 1:
        raise ValueError("Expected exactly one installed MSU archive")
    with zipfile.ZipFile(msu_candidates[0]) as z:
        member = "ui/mods/msu/ui_hooks/tooltip_module.js"
        data = z.read(member)
        dest = long_path(destination(reference / "msu", member))
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
        records.append({"path": member, "archive": msu_candidates[0].name, "sha256": hashlib.sha256(data).hexdigest()})
    write_json(out / "reference-manifest.json", records)
    return reference

def browser_info(module):
    core = module.parent / "playwright-core"
    definition = json.loads((core / "browsers.json").read_text())
    browser = next(x for x in definition["browsers"] if x["name"] == "chromium-headless-shell")
    return browser

def install_browser(module, out):
    if sys.platform != "win32":
        raise ValueError("On other operating systems install matching Chromium with Playwright's CLI and pass --browser")
    browser = browser_info(module)
    folder = inside(ROOT / "artifacts/browser-dependencies" / ("chromium-headless-shell-" + browser["revision"]))
    executable = folder / "chrome-headless-shell-win64/chrome-headless-shell.exe"
    url = "https://cdn.playwright.dev/builds/cft/" + browser["browserVersion"] + "/win64/chrome-headless-shell-win64.zip"
    if executable.exists() and (folder / "download-manifest.json").exists():
        manifest = json.loads((folder / "download-manifest.json").read_text())
        if manifest.get("browser") != browser or manifest.get("url") != url or manifest.get("executable_sha256") != sha(executable):
            raise ValueError("Cached browser identity/hash mismatch; inspect the cache before reuse")
        return executable
    folder.mkdir(parents=True, exist_ok=True)
    archive = folder / "download.zip"
    # Deliberately bypass a stale host proxy only for this explicit public HTTPS
    # download. No credentials, global proxy settings or browser installs change.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    print("Downloading matching browser to repository cache: " + url, flush=True)
    if not archive.exists():
        with opener.open(url, timeout=60) as response, archive.open("wb") as target:
            shutil.copyfileobj(response, target)
    with zipfile.ZipFile(archive) as z:
        for member in z.infolist():
            dest = destination(folder, member.filename)
            dest = long_path(dest)
            if member.is_dir():
                dest.mkdir(parents=True, exist_ok=True)
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                with z.open(member) as source, dest.open("wb") as target:
                    shutil.copyfileobj(source, target)
    write_json(folder / "download-manifest.json", {"url": url, "archive_sha256": sha(archive), "browser": browser, "executable_sha256": sha(executable)})
    return executable

def valid_catalogue(rows, kind):
    key = "id" if kind == "events" else "ID"
    if not isinstance(rows, list) or not rows or any(not isinstance(row, dict) or not isinstance(row.get(key), str) or not row[key] for row in rows):
        raise ValueError("Empty or invalid " + kind + " catalogue")
    if len({row[key] for row in rows}) != len(rows):
        raise ValueError("Duplicate catalogue identities")
    if kind == "events" and any(not row.get("choices") for row in rows):
        raise ValueError("Event without exported choices")
    return rows

def accepted_browser(report, suite=None):
    planned = report.get("plannedCases", [])
    if suite == "current-critic":
        plan = json.loads((ROOT / "tests/browser/current-plan.json").read_text(encoding="utf-8"))
        if (report.get("suite") != plan["suite"] or planned != plan["cases"]
                or len(report.get("chronicleFit", [])) != plan["chronicleConfigurations"]):
            return False
    elif suite not in (None, "legacy"):
        return False
    cases = report.get("cases", [])
    names = [case.get("name") for case in cases]
    return (report.get("status") == "passed" and bool(planned) and len(set(planned)) == len(planned)
            and len(set(names)) == len(names) and set(planned) == set(names)
            and all(case.get("status") == "passed" and type(case.get("checks")) is int and case["checks"] > 0 for case in cases)
            and report.get("runtimeErrors") == [] and report.get("missingAssets") == []
            and report.get("nativeGameplayAccepted") is False)

def render_report(out, workflow):
    browser_path = out / "browser-report.json"
    browser = json.loads(browser_path.read_text()) if browser_path.exists() else {}
    rows = "".join("<tr><td>" + html.escape(case["name"]) + "</td><td>" + html.escape(case["status"]) + "</td><td>" + str(case.get("checks", 0)) + "</td></tr>" for case in browser.get("cases", []))
    images = "".join('<figure><a href="' + html.escape(p.name, quote=True) + '"><img loading="lazy" src="' + html.escape(p.name, quote=True) + '"></a><figcaption>' + html.escape(p.name) + '</figcaption></figure>' for p in sorted(out.glob("*.png")))
    details = html.escape(json.dumps({key:value for key,value in workflow.items() if key not in ("source_before", "narrative_source_before")}, indent=2))
    (out / "report.html").write_text('<!doctype html><meta charset="utf-8"><title>BB browser acceptance</title><style>body{font:16px system-ui;margin:2rem;background:#171513;color:#e5d7bb}table{border-collapse:collapse}td,th{padding:.4rem;border:1px solid #665a45}img{max-width:95vw;max-height:650px}pre{white-space:pre-wrap}a{color:#efd887}</style><h1>Browser acceptance: ' + html.escape(workflow["status"]) + '</h1><p>Real native UI assets and frontend code; game services are stand-ins. Native gameplay acceptance remains pending.</p><p><a href="browser-report.json">Browser JSON</a> · <a href="workflow-report.json">Source fingerprints</a> · <a href="trace.zip">Private Playwright trace</a></p><table><tr><th>Case</th><th>Status</th><th>Assertions</th></tr>' + rows + '</table>' + images + '<pre>' + details + '</pre>', encoding="utf-8")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-data", required=True, type=Path)
    parser.add_argument("--sq", required=True, type=Path)
    parser.add_argument("--node", required=True, type=Path)
    parser.add_argument("--playwright-module", required=True, type=Path)
    parser.add_argument("--narrative-project", type=Path)
    parser.add_argument("--perk-reference", type=Path, default=ROOT / "artifacts/reference/dossier/vanilla/scripts/config/perks.nut", help="Installed native tree from extract-reference.py")
    parser.add_argument("--browser", type=Path)
    parser.add_argument("--install-browser", action="store_true")
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--suite", choices=("current-critic", "legacy"), default="current-critic", help="Current Dossier critic, or the current critic plus the companion event cases (legacy selector)")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    out = fresh_output(args.output or OUTPUT_ROOT / time.strftime("%Y%m%d-%H%M%S", time.gmtime()))
    out.mkdir(parents=True, exist_ok=True)
    env = environment(out)
    report = {"browser_suite": args.suite, "status": "failed", "native_gameplay_accepted": False, "game_launched": False, "output": str(out), "started_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    try:
        for tool in (args.sq, args.node, args.playwright_module / "package.json"):
            if not tool.is_file():
                raise ValueError("Required tool does not exist: " + str(tool))
        for relative in ("tests/ui-catalogue.nut", "tests/ui-harness.cjs", "tests/browser/final-critic-run.cjs", "tests/browser/plan.cjs", "tests/browser/header-lifecycle.cjs", "tests/browser/archives.cjs", "tests/browser/honours.cjs"):
            if not (ROOT / relative).is_file():
                raise ValueError("Required browser suite is missing: " + relative)
        if args.narrative_project:
            for relative in ("tests/browser-event-catalogue.nut", "tests/browser/events.cjs"):
                if not (args.narrative_project / relative).is_file():
                    raise ValueError("Required Narrative browser suite is missing: " + relative)
        report["source_before"] = source_manifest(ROOT)
        if args.narrative_project:
            report["narrative_source_before"] = source_manifest(args.narrative_project)
        report["runner_contracts"] = []
        for name, command, marker in (
            ("workflow-contracts", [sys.executable, "-B", "-S", str(ROOT / "tests/browser-workflow-harness.py")], r"Ran \d+ tests[\s\S]*\bOK\b"),
            ("completeness-contracts", [str(args.node.resolve()), str(ROOT / "tests/browser/plan-harness.cjs")], r"PASS 10 browser completeness/counting contracts"),
        ):
            result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, timeout=60)
            diagnostic = result.stdout.decode("utf-8", errors="replace") + result.stderr.decode("utf-8", errors="replace")
            (out / (name + ".log")).write_text(diagnostic, encoding="utf-8")
            passed = result.returncode == 0 and bool(re.search(marker, diagnostic)) and "skipped=" not in diagnostic
            report["runner_contracts"].append({"name":name, "passed":passed})
            if not passed:
                raise RuntimeError("Browser runner contract failed: " + name + "\n" + diagnostic)
        reference = extract_references(args.game_data, out)
        perk_reference = args.perk_reference.resolve(strict=True)
        report["native_perk_reference"] = {"path":str(perk_reference),"sha256":sha(perk_reference)}
        export = subprocess.run([str(args.sq.resolve()),str(ROOT / "tests/native-perk-catalogue.nut"),str(perk_reference)],cwd=ROOT,env=env,capture_output=True,timeout=60)
        diagnostic = export.stdout.decode("utf-8",errors="replace") + export.stderr.decode("utf-8",errors="replace")
        (out / "native-perk-export.log").write_text(diagnostic,encoding="utf-8")
        if export.returncode or re.search(r"AN ERROR|COMPILE ERROR|\bFAIL\b", diagnostic):
            raise RuntimeError("Native perk export failed: " + diagnostic)
        native_perks = json.loads(export.stdout.decode("utf-8"))
        if len(native_perks)<7 or any(not isinstance(row,list) or (i<7 and not row) for i,row in enumerate(native_perks)):
            raise ValueError("Installed native seven-tier baseline is incomplete")
        write_json(out / "native-perks.json", native_perks)
        for kind in ("catalogue", "display"):
            command = [str(args.sq.resolve()), str(ROOT / "tests/ui-catalogue.nut"), str(ROOT)]
            if kind == "display":
                command.append("display")
            result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, timeout=60)
            text = result.stdout.decode("utf-8", errors="replace")
            diagnostic = text + result.stderr.decode("utf-8", errors="replace")
            (out / (kind + "-export.log")).write_text(diagnostic, encoding="utf-8")
            if result.returncode or re.search(r"AN ERROR|COMPILE ERROR|\bFAIL\b", diagnostic):
                raise RuntimeError("Squirrel catalogue failed: " + text + result.stderr.decode("utf-8", errors="replace"))
            write_json(out / (kind + ".json"), valid_catalogue(json.loads(text), kind))
        command = [str(args.sq.resolve()), str(ROOT / "tests/redesign-harness.nut"), str(ROOT), "export"]
        result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, timeout=60)
        text = result.stdout.decode("utf-8", errors="replace")
        diagnostic = text + result.stderr.decode("utf-8", errors="replace")
        (out / "tooltips-export.log").write_text(diagnostic, encoding="utf-8")
        if result.returncode or re.search(r"AN ERROR|COMPILE ERROR|\bFAIL\b", diagnostic):
            raise RuntimeError("Production tooltip export failed: " + diagnostic)
        tooltips = json.loads(text)
        catalogue = json.loads((out / "catalogue.json").read_text(encoding="utf-8"))
        if (set(tooltips) != {"Milestones", "Traits", "Chronicle"}
                or set(tooltips["Milestones"]) != {row["ID"] for row in catalogue}
                or not tooltips["Traits"] or not tooltips["Chronicle"]
                or any(not rows for rows in tooltips["Milestones"].values())):
            raise ValueError("Incomplete current production tooltip/Chronicle fixture")
        write_json(out / "tooltips.json", tooltips)
        report["generated_inputs_sha256"] = {name: sha(out / name) for name in
            ("native-perks.json", "catalogue.json", "display.json", "tooltips.json") if (out / name).is_file()}
        if args.narrative_project:
            narrative = args.narrative_project.resolve()
            definitions = sorted((narrative / "mod/narrative_expansion_stage1/content/events").glob("*.nut"))
            command = [str(args.sq.resolve()), str(narrative / "tests/browser-event-catalogue.nut"), str(narrative), *map(str,definitions)]
            result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, timeout=60)
            text = result.stdout.decode("utf-8", errors="replace")
            diagnostic = text + result.stderr.decode("utf-8", errors="replace")
            (out / "events-export.log").write_text(diagnostic, encoding="utf-8")
            if result.returncode or re.search(r"AN ERROR|COMPILE ERROR|\bFAIL\b", diagnostic):
                raise RuntimeError("Narrative catalogue failed: " + text + result.stderr.decode("utf-8", errors="replace"))
            catalogue = valid_catalogue(json.loads(text), "events")
            encounter_screens=json.loads((narrative / "content/encounters/third_witness.json").read_text(encoding="utf-8"))["screens"]
            craft_screens=json.loads((narrative / "content/encounters/old_craft.json").read_text(encoding="utf-8"))["screens"]
            if len(catalogue) != len(definitions)+len(encounter_screens)+len(craft_screens) or not catalogue:
                raise ValueError("Incomplete narrative catalogue")
            write_json(out / "events.json", catalogue)
        browser = args.browser.resolve() if args.browser else None
        if args.install_browser:
            browser = install_browser(args.playwright_module.resolve(), out)
        config = {"root": str(ROOT), "reference": str(reference), "output": str(out), "playwrightModule": str(args.playwright_module.resolve()), "browser": str(browser) if browser else None, "narrativeRoot": str(args.narrative_project.resolve()) if args.narrative_project else None, "suite": args.suite}
        write_json(out / "config.json", config)
        report["config"] = config
        report["playwright_version"] = json.loads((args.playwright_module / "package.json").read_text())["version"]
        if args.prepare_only:
            report["status"] = "prepared"
        else:
            command = [str(args.node.resolve()), str(ROOT / "tests/browser/final-critic-run.cjs"), str(out / "config.json")]
            with (out / "browser.log").open("wb") as log:
                result = subprocess.run(command, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=600)
            report["browser_exit_code"] = result.returncode
            browser_report = out / "browser-report.json"
            report["status"] = "passed" if result.returncode == 0 and browser_report.exists() and accepted_browser(json.loads(browser_report.read_text()), args.suite) else "failed"
        report["source_unchanged"] = report["source_before"] == source_manifest(ROOT)
        if args.narrative_project:
            report["narrative_source_unchanged"] = report["narrative_source_before"] == source_manifest(args.narrative_project)
            report["source_unchanged"] = report["source_unchanged"] and report["narrative_source_unchanged"]
        if not report["source_unchanged"]:
            report["status"] = "failed"
    except Exception as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        print(report["error"], flush=True)
    report["completed_at_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    write_json(out / "workflow-report.json", report)
    render_report(out, report)
    print(str(out / "workflow-report.json"), flush=True)
    return 0 if report["status"] in ("passed", "prepared") else 1

if __name__ == "__main__":
    raise SystemExit(main())
