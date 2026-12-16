"""Run all DCD offline regression suites; game files remain read-only."""
from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile
import time
import uuid
import zipfile

sys.stdout.reconfigure(encoding="utf-8", errors="backslashreplace")
sys.stderr.reconfigure(encoding="utf-8", errors="backslashreplace")

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIRECTORIES = ("assets-source", "coverage", "docs", "examples", "mod", "release", "tests", "tools")
SOURCE_ROOT_FILES = (".gitattributes", ".gitignore", "AGENTS.md", "API.md", "ARCHITECTURE.md", "DEVELOPMENT.md",
                     "LICENSE", "NOTICE", "README.md", "TESTING.md", "current_test_plan.md")
LOCAL_DIRECTORIES = {".git", ".test-temp", ".venv", "__pycache__", "artifacts", "node_modules"}
LOCAL_SUFFIXES = {".log", ".pyc", ".pyo", ".tmp"}
PRIVATE = None
SQ = NODE = GAME = REFERENCE = HONOURS_REFERENCE = NARRATIVE = None
PYTHON = Path(sys.executable)
MEMORIES_REFERENCE = ROOT / "artifacts/reference/vanilla059"
TEMP = RESULTS = BOOTSTRAP = None
PYTHON_SUITES = {
    "tests/saved-archive-reader.py", "tests/contract-compare.py",
    "tests/package-harness.py", "tests/package-safety-harness.py",
    "tests/validation-result-harness.py", "tests/native-workflow-harness.py", "tests/validation-gate-harness.py", "tests/reference-extraction-harness.py",
    "tools/apocryphal-assets.py", "tools/unwritten-assets.py",
    "tests/070-native-ledger-harness.py",
    "tests/075-coverage-harness.py",
}


def contained(path: Path) -> bool:
    return path.resolve().is_relative_to(ROOT.resolve())


def configure() -> dict[str, str]:
    for folder in (PRIVATE, TEMP, RESULTS, ROOT / "artifacts"):
        folder.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env.update({"TEMP": str(TEMP), "TMP": str(TEMP), "TMPDIR": str(TEMP),
                "PYTHONDONTWRITEBYTECODE": "1", "PYTHONPYCACHEPREFIX": str(PRIVATE / "pycache"),
                "DCD_UI_REFERENCE": str(REFERENCE / "vanilla/ui"),
                "DCD_HONOURS_REFERENCE": str(HONOURS_REFERENCE),
                "PLAYWRIGHT_BROWSERS_PATH": str(PRIVATE / "browser-cache"),
                "XDG_CACHE_HOME": str(PRIVATE / "cache"),
                "LOCALAPPDATA": str(PRIVATE / "appdata/local"),
                "APPDATA": str(PRIVATE / "appdata/roaming")})
    env["PATH"] = str(NODE.parent) + os.pathsep + env.get("PATH", "")
    os.environ.update(env)
    tempfile.tempdir = str(TEMP)
    return env


def write_bootstrap() -> None:
    reference = json.dumps(REFERENCE.as_posix())
    BOOTSTRAP.write_text(
        "// Legacy fixture path adapter; native reference contents are unchanged.\n"
        "local nativeDofile=::dofile;\n"
        "::dofile=function(path,retval=false) {\n"
        '    local old="C:/path/to/reference/dossier", mapped=path;\n'
        f"    if(path.slice(0,old.len())==old) mapped={reference}+path.slice(old.len());\n"
        "    return nativeDofile(mapped,retval);\n"
        "};\n"
        "local target=vargv.remove(0),arguments=[getroottable()];\n"
        "foreach(argument in vargv) arguments.push(argument);\n"
        "::loadfile(target).acall(arguments);\n", encoding="utf-8")


def squirrel(script: Path, *arguments: str) -> list[str]:
    if not contained(script):
        raise ValueError("Squirrel test source must remain inside the checkout")
    return [str(SQ), str(BOOTSTRAP), str(script), *map(str, arguments)]


def python_worker(script: str, arguments: list[str]) -> None:
    relative = Path(script).resolve().relative_to(ROOT).as_posix()
    if relative not in PYTHON_SUITES:
        raise ValueError("Unreviewed Python entry point")
    if relative.startswith("tools/") and arguments != ["check"]:
        raise ValueError("Only read-only asset/handoff checks are authorized")
    configure()
    # Python 3.13's Windows mode 0700 temp directories exclude the sandbox SID.
    # Use ordinary inherited workspace ACLs for these disposable local fixtures.
    def inherited_mkdtemp(suffix=None, prefix=None, dir=None):
        base = Path(dir) if dir is not None else TEMP
        if not contained(base):
            raise ValueError("Temporary fixtures must remain within the checkout")
        for _ in range(100):
            candidate = base / ((prefix or "tmp") + uuid.uuid4().hex[:12] + (suffix or ""))
            try:
                candidate.mkdir(mode=0o777)
                return str(candidate)
            except FileExistsError:
                continue
        raise FileExistsError("Cannot allocate a unique local fixture directory")
    tempfile.mkdtemp = inherited_mkdtemp
    native_check_output = subprocess.check_output

    def local_check_output(args, **kwargs):
        values = [str(x) for x in args]
        if Path(values[0]).name.lower() not in ("pwsh", "pwsh.exe"):
            return native_check_output(args, **kwargs)
        match = re.fullmatch(r"\(Get-Acl -LiteralPath '([^']+)'\)\.AreAccessRulesProtected", values[-1])
        if not match or not contained(Path(match[1])) or not Path(match[1]).is_relative_to(TEMP):
            raise ValueError("Unreviewed ACL probe")
        # Same Windows SE_DACL_PROTECTED bit used by AreAccessRulesProtected.
        # This avoids the absent pwsh/module runtime; it reads the real fixture.
        security = ctypes.WinDLL("advapi32", use_last_error=True)
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        descriptor = ctypes.c_void_p()
        security.GetNamedSecurityInfoW.argtypes = [ctypes.c_wchar_p, ctypes.c_int, ctypes.c_ulong,
                                                 ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p,
                                                 ctypes.c_void_p, ctypes.POINTER(ctypes.c_void_p)]
        security.GetNamedSecurityInfoW.restype = ctypes.c_ulong
        code = security.GetNamedSecurityInfoW(match[1], 1, 4, None, None, None, None, ctypes.byref(descriptor))
        if code:
            raise ctypes.WinError(code)
        control, revision = ctypes.c_ushort(), ctypes.c_ulong()
        security.GetSecurityDescriptorControl.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ushort), ctypes.POINTER(ctypes.c_ulong)]
        kernel.LocalFree.argtypes = [ctypes.c_void_p]
        try:
            if not security.GetSecurityDescriptorControl(descriptor, ctypes.byref(control), ctypes.byref(revision)):
                raise ctypes.WinError(ctypes.get_last_error())
            result = ("True" if control.value & 0x1000 else "False") + "\n"
            return result if kwargs.get("text") or kwargs.get("encoding") else result.encode()
        finally:
            kernel.LocalFree(descriptor)

    subprocess.check_output = local_check_output
    native_popen = subprocess.Popen

    class LocalPopen(native_popen):
        def __init__(self, args, *positional, **kwargs):
            if kwargs.get("shell") or isinstance(args, (str, bytes)):
                raise ValueError("Shell/string process commands are prohibited")
            values = [str(x) for x in args]
            name = Path(values[0]).name.lower()
            if name == "sq.exe":
                values = squirrel(Path(values[1]), *values[2:])
            elif name in ("pwsh", "pwsh.exe"):
                # Asset tests only inspect ACL inheritance on their local fixtures.
                if "Get-Acl" not in " ".join(values) or str(TEMP) not in " ".join(values):
                    raise ValueError("Unexpected PowerShell child command")
                values[0] = str(Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe")
            else:
                raise ValueError(f"Unreviewed child executable: {values[0]}")
            super().__init__(values, *positional, **kwargs)

    subprocess.Popen = LocalPopen
    sys.argv = [script, *arguments]
    runpy.run_path(script, run_name="__main__")


def source_state(root: Path = ROOT) -> dict:
    """Fingerprint public inputs identically in a checkout and an unpacked source ZIP."""
    root = root.resolve(strict=True)
    paths = [root / name for name in SOURCE_ROOT_FILES if (root / name).is_file()]
    for folder in SOURCE_DIRECTORIES:
        for directory, subdirs, names in os.walk(root / folder):
            if folder != "mod":
                subdirs[:] = [name for name in subdirs if name not in LOCAL_DIRECTORIES]
                names = [name for name in names if Path(name).suffix not in LOCAL_SUFFIXES]
            paths.extend(Path(directory) / name for name in names)
    source_files, mod_files = {}, {}
    source_digest = hashlib.sha256()
    mod_digest = hashlib.sha256()
    for path in sorted(paths, key=lambda p: p.relative_to(root).as_posix()):
        if not path.resolve(strict=True).is_relative_to(root):
            raise ValueError(f"Validation input redirects outside the project: {path.relative_to(root)}")
        name = path.relative_to(root).as_posix()
        contents = path.read_bytes()
        sha = hashlib.sha256(contents).hexdigest()
        entry = name.encode("utf-8") + b"\0" + contents + b"\0"
        source_files[name] = sha
        source_digest.update(entry)
        if name.startswith("mod/"):
            mod_files[name] = sha
            mod_digest.update(entry)
    if not mod_files:
        raise ValueError("Missing mod/ runtime sources")
    return {"source_inventory": "public-project-files", "source_files": source_files, "source_sha256": source_digest.hexdigest(),
            "mod_source_sha256": mod_digest.hexdigest(), "mod_files_sha256": mod_files}


def resources() -> str:
    known = set()
    archives = sorted(GAME.glob("data_*.dat"))
    if not archives:
        raise FileNotFoundError("No native data_*.dat archives at the authorized game location")
    for path in archives:
        with zipfile.ZipFile(path) as archive:
            known.update(name.replace("\\", "/").lower() for name in archive.namelist())
    for path in (ROOT / "mod").rglob("*"):
        if path.is_file():
            known.add(path.relative_to(ROOT / "mod").as_posix().lower())
    count = 0
    for path in (ROOT / "mod").rglob("*"):
        if path.suffix not in (".nut", ".js", ".css"):
            continue
        code = path.read_text(encoding="utf-8-sig")
        for reference in re.findall(r'"((?:scripts/|dynamic_character_dossier/)[A-Za-z0-9_!./-]+)"', code):
            if reference.endswith("/"):
                continue  # A validated namespace prefix is not a script file.
            if not any((reference + ext).lower() in known for ext in (".nut", ".cnut")):
                raise ValueError("Missing script reference: " + reference)
            count += 1
        for reference in re.findall(r'(?:gfx/[^"\s)]+\.png|ui/mods/dynamic_character_dossier/[^"\s]+\.(?:js|css))', code):
            if reference.lower() not in known:
                raise ValueError("Missing frontend resource: " + reference)
            count += 1
        # Native icon literals are relative to Path.GFX, so their source strings
        # begin with ui/ rather than gfx/. Check them even when the browser suite
        # cannot execute, including the new career and daily-upkeep icons.
        for reference in re.findall(r'''["'](ui/[A-Za-z0-9_./-]+\.png)["']''', code):
            if ("gfx/" + reference).lower() not in known:
                raise ValueError("Missing native icon resource: " + reference)
            count += 1
    for path in (ROOT / "mod/dynamic_character_dossier/core").glob("*.nut"):
        if re.search(r"::(World|Tactical|MSU|Hooks)\b", path.read_text()):
            raise ValueError("Game API leaked into plain core: " + str(path))
    # Constructed bonus icon paths are not discoverable by literal matching.
    for icon in ("melee_skill", "ranged_skill", "melee_defense", "ranged_defense", "bravery", "fatigue", "initiative", "perks", "special"):
        if "gfx/ui/icons/" + icon + ".png" not in known:
            raise ValueError("Missing constructed native bonus icon: " + icon)
        count += 1
    return f"PASS {count} resource references; {len(archives)} native archives; plain-core boundary"


def suite_specs():
    """Single command/reference/marker specification for aggregate and --suite.

    Squirrel's legacy reference adapter and the UI environment are shared by
    both modes. Native source arguments live here, never in focused overrides.
    """
    specs = []

    def add(name, command, expected=None, artifact=None):
        references = []
        if command[0] == str(SQ):
            references.append(REFERENCE)
        if command[0] == str(NODE):
            references.extend((REFERENCE / "vanilla/ui", HONOURS_REFERENCE))
        for argument in command:
            path = Path(argument)
            if path.is_absolute() and (path.is_relative_to(REFERENCE) or path.is_relative_to(MEMORIES_REFERENCE) or path.is_relative_to(NARRATIVE)):
                references.append(path)
        specs.append({"name": name, "command": command, "expected": expected,
                      "artifact": artifact, "references": tuple(dict.fromkeys(references)), "kind": "process"})

    for path in sorted((ROOT / "mod").rglob("*.nut")):
        target = RESULTS / "compiled" / path.relative_to(ROOT / "mod").with_suffix(".cnut")
        add("syntax-" + path.relative_to(ROOT / "mod").as_posix().replace("/", "_"),
            [str(SQ), "-o", str(target), "-c", str(path)], artifact=target)
    for path in sorted((ROOT / "mod/ui/mods/dynamic_character_dossier").glob("*.js")):
        add("syntax-" + path.name, [str(NODE), "--check", str(path)])
    for filename, marker in (
        ("native-batch-harness", "native batch controller"), ("store-harness", "dossier checks"), ("fixture-harness", "fixture preview checks"),
        ("hooks-harness", "hook boundary checks"), ("memorial-harness", "memorial boundary checks"),
        ("memorial-fixture-harness", "memorial fixture boundary checks"),
        ("recruitment-harness", "native recruitment checks"),
        ("ui-projection-harness", "UI projection checks"),
        ("personal-records-harness", "personal record checks"),
        ("personalization-harness", "personalization bridge checks"),
        ("save-recovery-harness", "save recovery checks"),
        ("save-queue-harness", "save queue checks"),
        ("archive-pages-harness", "archive page checks"),
        ("archive-storage-harness", "archive storage checks"),
        ("memorial-validation-harness", "memorial validation checks"),
        ("persistence-storage-harness", "persistence storage checks"),
        ("distinction-integration-harness", "distinction integration checks"),
        ("distinction-storage-harness", "distinction storage checks"),
        ("distinction-native-timing-harness", "distinction native timing checks"),
        ("former-fixtures-harness", "former fixture checks"),
        ("audit-054-boundary-harness", "audit boundary checks"),
        ("audit-054-storage-harness", "audited storage checks"),
        ("audit-055-backend-harness", "full backend audit checks"),
        ("audit-055-public-consumer-harness", "public consumer audit checks"),
        ("056-epithets-harness", "earned title backend checks"),
        ("archive-search-harness", "archive search checks"),
        ("honours-harness", "battle honours checks"),
        ("honours-integration-harness", "honours integration checks"),
        ("056-native-archive-navigation-harness", "native archive navigation checks"),
        ("archive-ui-harness", "archive UI bridge checks")):
        arguments = [str(ROOT),str(NARRATIVE)] if filename=="audit-055-public-consumer-harness" else [str(ROOT)]
        add(filename, squirrel(ROOT / f"tests/{filename}.nut", *arguments), (r"PASS native batch controller \d+ checks" if filename=="native-batch-harness" else r"PASS \d+ " + marker))
    add("modder-milestones-harness", squirrel(ROOT / "tests/modder-milestones-harness.nut", str(ROOT)), r"PASS \d+ modder milestone checks")
    add("audit-058-backend-boundaries-harness", squirrel(ROOT / "tests/audit-058-backend-boundaries-harness.nut", str(ROOT)), r"PASS \d+ audit058 backend boundary checks")
    for filename, marker in (("058-vanilla-memories-harness", "vanilla memories"), ("058-builtin-queries-harness", "builtin queries")):
        add(filename, squirrel(ROOT / f"tests/{filename}.nut", str(ROOT), str(MEMORIES_REFERENCE)), r"PASS " + marker + r" \d+ checks")
    add("059-vanilla-stories-harness", squirrel(ROOT / "tests/059-vanilla-stories-harness.nut", str(ROOT), str(MEMORIES_REFERENCE)), r"PASS vanilla059 \d+ checks")
    add("075-vanilla-memories-harness", squirrel(ROOT / "tests/075-vanilla-memories-harness.nut", str(ROOT), str(MEMORIES_REFERENCE)), r"PASS vanilla075 \d+ checks")
    add("075-ninth-memorial-harness", squirrel(ROOT / "tests/075-ninth-memorial-harness.nut", str(ROOT)), r"PASS \d+ ninth075 native memorial checks")
    for filename, marker in (("extensions-harness", "extensions"), ("extension-runtime-harness", "extension runtime"),
            ("extension-storage-harness", "extension storage"), ("extension-examples-harness", "extension examples"),
            ("060-native-teaching-harness", "native teaching060"), ("060-teaching-queries-harness", "teaching queries060"),
            ("audit-060-native-owner-harness", "native owner060"),
            ("audit-060-extension-delivery-harness", "extension delivery audit")):
        arguments = [str(ROOT)]
        if filename in ("060-native-teaching-harness", "audit-060-native-owner-harness"):
            arguments.append(str(MEMORIES_REFERENCE))
        add(filename, squirrel(ROOT / f"tests/{filename}.nut", *arguments), r"PASS " + marker + r" \d+ checks")
    add("070-narrative-harness", squirrel(ROOT / "tests/070-narrative-harness.nut", str(ROOT)), r"PASS \d+ narrative070")
    add("070-narrative-runtime-harness", squirrel(ROOT / "tests/070-narrative-runtime-harness.nut", str(ROOT)), r"PASS \d+ narrative runtime070")
    add("090-recovery-harness", squirrel(ROOT / "tests/090-recovery-harness.nut",str(ROOT),str(REFERENCE / "vanilla")),r"PASS \d+ observed native recovery090 checks")
    add("010-retirement-harness", squirrel(ROOT / "tests/010-retirement-harness.nut",str(ROOT),str(REFERENCE / "vanilla")),r"PASS \d+ retirement010 native-source checks")
    for filename, marker in (("010-text-harness", "factual presentation checks"), ("010-long-career-harness", "long career010 checks"), ("010-unicode-harness", "unicode010 byte-contract checks")):
        add(filename, squirrel(ROOT / ("tests/" + filename + ".nut"),str(ROOT)),r"PASS \d+ " + marker)
    add("081-company-history-harness", squirrel(ROOT / "tests/081-company-history-harness.nut", str(ROOT)), r"PASS \d+ company history081 checks")
    add("080-narrative-preflight-harness", squirrel(ROOT / "tests/080-narrative-preflight-harness.nut", str(ROOT)), r"PASS \d+ narrative080 preflight checks")
    add("076-story-rewards-harness", squirrel(ROOT / "tests/076-story-rewards-harness.nut", str(ROOT)), r"PASS \d+ road076 story reward checks")
    add("076-reward-runtime-harness", squirrel(ROOT / "tests/076-reward-runtime-harness.nut", str(ROOT), str(REFERENCE / "vanilla/scripts/entity/tactical/player.nut")), r"PASS \d+ road076 public/native reward checks")
    add("070-unwritten-inheritance-harness", squirrel(ROOT / "tests/070-unwritten-inheritance-harness.nut", str(ROOT)), r"PASS \d+ unwritten inheritance070")
    add("070-native-busy-harness", squirrel(ROOT / "tests/070-native-busy-harness.nut", str(ROOT), str(REFERENCE / "msu")), r"PASS \d+ native busy070")
    add("070-storage-benchmark", squirrel(ROOT / "tests/070-storage-benchmark.nut", str(ROOT)), "PASS storage070")
    add("former-brothers-harness", squirrel(ROOT / "tests/former-brothers-harness.nut", str(ROOT)), r"PASS former brothers \d+ checks")
    add("distinctions-harness", squirrel(ROOT / "tests/distinctions-harness.nut", str(ROOT)), r"PASS distinctions \d+ checks")
    add("audit-054-dismissal-harness", squirrel(ROOT / "tests/audit-054-dismissal-harness.nut", str(ROOT)), r"PASS compiled dismissal metadata \d+ checks")
    add("native-feedback-contracts-harness", squirrel(ROOT / "tests/native-feedback-contracts-harness.nut",
        str(ROOT), str(REFERENCE / "msu/msu/systems/mod_settings")), r"PASS \d+ native feedback contract checks")
    add("native-settings-page-harness", squirrel(ROOT / "tests/native-settings-page-harness.nut",
        str(ROOT), str(REFERENCE / "msu/msu")), r"PASS \d+ native settings page checks")
    for filename, marker in (
        ('ui-registration-harness', 'UI registration checks'),
        ('ui-native-es5-syntax-harness', 'native ES5 syntax checks'),
        ('native-control-cascade-harness', 'native control cascade checks'),
        ('ui-tooltip-harness', 'tooltip lifecycle checks'),
        ('ui-personalization-harness', 'personalization UI checks'),
        ('ui-departures-harness', 'departure UI checks'),
        ('ui-former-tooltip-harness', 'former tooltip checks'),
        ('audit-054-ui-harness', 'adversarial UI checks'),
        ('055-ui-harness', '0.5.5 UI checks'),
        ('audit-055-layout-harness', 'layout source checks'),
        ('058-turning-points-ui-harness', 'turning-point UI behavior checks'),
        ('059-story-links-ui-harness', 'native story link UI checks'),
        ('060-extension-ui-harness', 'extension UI checks'),
        ('056-epithets-ui-harness', 'earned title UI checks'),
        ('056-archive-search-ui-harness', 'archive search UI checks'),
        ('ui-honours-harness', 'honours UI checks'),
    ):
        add(filename, [str(NODE), str(ROOT / f"tests/{filename}.cjs")], r"PASS \d+ " + marker)
    add("archive-stress", squirrel(ROOT / "tests/archive-stress.nut", str(ROOT), "3", "maximum"), "PASS archive stress")
    add("archive-pages-growth", squirrel(ROOT / "tests/archive-pages-growth.nut", str(ROOT), "short", "50"), r"PASS \d+ production growth checks")
    for name in ("saved-archive-reader", "contract-compare", "package-harness", "package-safety-harness", "validation-result-harness", "native-workflow-harness", "reference-extraction-harness", "070-native-ledger-harness", "075-coverage-harness", "validation-gate-harness"):
        add(name, [str(PYTHON), "-B", str(Path(__file__)), "--python-worker", str(ROOT / f"tests/{name}.py")],
            "PASS 7 accepted-output contracts" if name == "contract-compare" else r"\bOK\b")
    for name in ("apocryphal-assets", "unwritten-assets"):
        add(name, [str(PYTHON), "-B", str(Path(__file__)), "--python-worker", str(ROOT / f"tools/{name}.py"), "check"], "apocryphal070 assets" if name=="apocryphal-assets" else "validated")
    for name in ("distinction-contract", "resources", "ui-harness"):
        specs.append({"name": name, "kind": name, "references": (GAME,) if name == "resources" else ()})
    names = [spec["name"] for spec in specs]
    if len(names) != len(set(names)):
        raise ValueError("Duplicate validation suite identity")
    return specs


def select_suites(specs, only=None):
    selected = [spec for spec in specs if only is None or spec["name"] == only
                or only == "syntax" and spec["name"].startswith("syntax-")]
    if not selected:
        raise ValueError("Unknown validation suite: " + str(only))
    return selected


def validate(only: str | None = None, browser_report_dir: str | None = None) -> int:
    env = configure()
    write_bootstrap()
    state = source_state()
    results = []
    accepted_output = runpy.run_path(str(ROOT / "tools/validation-result.py"))["accepted_output"]

    def run(name, command, expected=None, artifact=None):
        started = time.time()
        try:
            completed = subprocess.run(command, cwd=ROOT, env=env, capture_output=True,
                                       text=True, encoding="utf-8", errors="replace", timeout=180)
            output = completed.stdout + completed.stderr
            passed = accepted_output(completed.returncode, output, expected)
            if artifact is not None:
                passed = passed and artifact.is_file() and artifact.stat().st_size > 0
            details = {"name": name, "passed": passed, "returncode": completed.returncode,
                       "elapsed_seconds": round(time.time() - started, 3)}
            # Sum actual executed lanes, including an embedded native baseline
            # followed by additional current-build assertions in the same run.
            counts = re.findall(r"^PASS (?:(\d+) (?:[^\r\n]*checks|accepted-output contracts)|[^\r\n]+? (\d+) checks)\b", output, re.M)
            if counts and passed:
                details["focused_checks"] = sum(int(first or second) for first, second in counts)
            elif passed:
                count = re.search(r"Ran (\d+) tests?", output)
                if count is not None:
                    details["focused_checks"] = int(count.group(1))
        except Exception as error:
            output = f"{type(error).__name__}: {error}\n"
            details = {"name": name, "passed": False, "elapsed_seconds": round(time.time() - started, 3)}
        log = RESULTS / (name + ".log")
        log.write_text(output, encoding="utf-8")
        details["log"] = log.relative_to(ROOT).as_posix()
        results.append(details)
        print(f"{'PASS' if details['passed'] else 'FAIL'} {name}", flush=True)
        if not details["passed"]:
            print(output[-5000:], flush=True)

    selected = select_suites(suite_specs(), only)
    for spec in selected:
        name = spec["name"]
        missing = [str(path) for path in spec["references"] if not path.exists()]
        if missing:
            results.append({"name": name, "passed": False, "error": "Missing required input: " + ", ".join(missing)})
            print("FAIL " + name + ": missing required input", flush=True)
            continue
        if spec["kind"] == "process":
            if spec["artifact"] is not None:
                spec["artifact"].parent.mkdir(parents=True, exist_ok=True)
                spec["artifact"].unlink(missing_ok=True)
            run(name, spec["command"], spec["expected"], spec["artifact"])
            results[-1].update({"command": spec["command"], "required_inputs": [str(path) for path in spec["references"]], "expected_output": spec["expected"]})
            continue
        if spec["kind"] == "distinction-contract":
            completed = subprocess.run(squirrel(ROOT / "tests/distinction-contract.nut", str(ROOT)),
                                       cwd=ROOT, env=env, capture_output=True, timeout=30)
            expected = (ROOT / "tests/fixtures/accepted-distinction-definitions.txt").read_bytes().replace(b"\r\n", b"\n")
            passed = completed.returncode == 0 and completed.stdout.replace(b"\r\n", b"\n") == expected
            results.append({"name": "distinction-contract", "passed": passed, "scope": "Four 0.11.0 selected progression corrections; historical 0.5.9/0.6.0/0.6.14 baselines preserved"})
            print(("PASS" if passed else "FAIL") + " distinction-contract", flush=True)
        if spec["kind"] == "resources":
            started = time.time()
            try:
                output = resources()
                passed = True
            except Exception as error:
                output, passed = f"{type(error).__name__}: {error}", False
            (RESULTS / "resources.log").write_text(output, encoding="utf-8")
            results.append({"name": "resources", "passed": passed, "log": (RESULTS / "resources.log").relative_to(ROOT).as_posix(),
                            "elapsed_seconds": round(time.time() - started, 3)})
            print(f"{'PASS' if passed else 'FAIL'} resources", flush=True)
        if spec["kind"] == "ui-harness":
            try:
                if browser_report_dir is None:
                    raise ValueError("Missing current browser evidence: run tools/browser-workflow.py --suite current-critic and pass --browser-report OUTPUT")
                evidence = Path(browser_report_dir).resolve()
                if not contained(evidence):
                    raise ValueError("Browser evidence must remain in this checkout")
                workflow = json.loads((evidence / "workflow-report.json").read_text())
                browser = json.loads((evidence / "browser-report.json").read_text())
                functions = runpy.run_path(str(ROOT / "tools/browser-workflow.py"))
                passed = workflow["status"] == "passed" and workflow["source_unchanged"] and workflow.get("browser_suite") == "current-critic" and functions["accepted_browser"](browser, "current-critic")
                passed = passed and workflow["source_before"] == functions["source_manifest"](ROOT)
                inputs = workflow.get("generated_inputs_sha256", {})
                passed = passed and set(inputs) == {"native-perks.json", "catalogue.json", "display.json", "tooltips.json"}
                passed = passed and all((evidence / name).is_file() and functions["sha"](evidence / name) == digest for name, digest in inputs.items())
                if workflow["config"]["narrativeRoot"]:
                    passed = passed and workflow["narrative_source_before"] == functions["source_manifest"](workflow["config"]["narrativeRoot"])
                results.append({"name":"ui-harness", "passed":bool(passed), "evidence":str(evidence),
                                "browser_report_sha256":hashlib.sha256((evidence/"browser-report.json").read_bytes()).hexdigest(),
                                "cases":len(browser["cases"]), "browser_checks":sum(c.get("checks",0) for c in browser["cases"]),
                                "scope":"Externally executed portable Chromium workflow; native gameplay pending"})
                print(("PASS" if passed else "FAIL") + " ui-harness portable browser evidence", flush=True)
            except Exception as error:
                results.append({"name":"ui-harness","passed":False,"error":str(error)})
                print("FAIL ui-harness: " + str(error), flush=True)
    observed_state = source_state()
    unchanged = state == observed_state
    accepted = only is None and bool(results) and all(x["passed"] for x in results) and unchanged
    skips = [] if only is None else ["Full aggregate run not requested"]
    report = {**state, "completed_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
              "passed": accepted, "all_passed": accepted, "status": "passed" if accepted else "failed",
              "selected_suite": only, "skips": skips,
              "focused_checks_passed": sum(x.get("focused_checks", 0) for x in results),
              "non_ui_passed": all(x["passed"] for x in results if x["name"] != "ui-harness"),
              "source_unchanged": unchanged, "results": results,
              "scope": "No deployment, BBBuilder execution, game launch or game writes; supplied feedback save copies inspected read-only inside the owning repo",
              "runtime": {"python": str(PYTHON), "node": str(NODE), "squirrel": str(SQ), "browser": "matched repo-contained Chromium via portable workflow", "reference": str(REFERENCE),
                          "narrative_project":str(NARRATIVE), "narrative_adapter_sha256":hashlib.sha256((NARRATIVE / "mod/narrative_expansion_stage1/integration/dossier.nut").read_bytes()).hexdigest() if (NARRATIVE / "mod/narrative_expansion_stage1/integration/dossier.nut").is_file() else None}}
    report_path = PRIVATE / ("validation-report.json" if only is None else f"validation-{only}-report.json")
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(str(report_path), flush=True)
    return 0 if all(x["passed"] for x in results) and results and unchanged else 1


def options():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("sq", "node", "game-data", "reference", "honours-reference"):
        parser.add_argument("--" + name, type=Path, default=os.environ.get("DCD_" + name.upper().replace("-", "_")),
                            help="Local read-only input; may also use DCD_" + name.upper().replace("-", "_"))
    parser.add_argument("--output", type=Path, default=os.environ.get("DCD_VALIDATION_OUTPUT", ROOT / "artifacts/validation/current"))
    parser.add_argument("--suite", help="One suite only; never marks full validation accepted")
    parser.add_argument("--browser-report", help="Fresh portable browser workflow directory")
    parser.add_argument("--narrative-project", type=Path, default=os.environ.get("DCD_NARRATIVE_PROJECT",ROOT.parent / "bb-modding-narrative-expansion"),help="Read-only NE checkout for the actual public-consumer adapter")
    parser.add_argument("--python-worker", help=argparse.SUPPRESS)
    args, trailing = parser.parse_known_args()
    for name in ("sq", "node", "game_data", "reference", "honours_reference"):
        value = getattr(args, name)
        if value is None or not value.exists():
            parser.error("--" + name.replace("_", "-") + " must name an existing local input")
        os.environ["DCD_" + name.upper()] = str(value.resolve())
    global PRIVATE, SQ, NODE, GAME, REFERENCE, HONOURS_REFERENCE, NARRATIVE, TEMP, RESULTS, BOOTSTRAP
    NARRATIVE=args.narrative_project.resolve()
    needs_narrative = (args.suite is None and not args.python_worker) or args.suite=="audit-055-public-consumer-harness"
    if needs_narrative and not (NARRATIVE / "mod/narrative_expansion_stage1/integration/dossier.nut").is_file():
        parser.error("--narrative-project must contain the current NE public-consumer adapter")
    os.environ["DCD_NARRATIVE_PROJECT"]=str(NARRATIVE)
    PRIVATE = args.output.resolve()
    if not contained(PRIVATE) or not PRIVATE.is_relative_to((ROOT / "artifacts/validation").resolve()):
        parser.error("Output must stay below this repo's artifacts/validation")
    os.environ["DCD_VALIDATION_OUTPUT"] = str(PRIVATE)
    SQ, NODE, GAME, REFERENCE, HONOURS_REFERENCE = (getattr(args, name).resolve() for name in
        ("sq", "node", "game_data", "reference", "honours_reference"))
    if not contained(REFERENCE) or not contained(HONOURS_REFERENCE):
        parser.error("Extracted references must stay inside this repository")
    TEMP, RESULTS, BOOTSTRAP = ROOT / ".test-temp", PRIVATE / "logs", PRIVATE / "bootstrap.nut"
    return parser, args, trailing


if __name__ == "__main__":
    parser, args, trailing = options()
    if args.python_worker:
        python_worker(args.python_worker, trailing)
    elif trailing:
        parser.error("Unexpected arguments")
    else:
        raise SystemExit(validate(args.suite, args.browser_report))
