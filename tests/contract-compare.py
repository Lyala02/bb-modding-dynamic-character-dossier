"""Small accepted-output characterization; no game simulation or network."""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GOLDEN = ROOT / "tests" / "fixtures" / "accepted-current-contracts.json"
TEXT_DELTA = ROOT / "tests" / "fixtures" / "accepted-0.10.0-text-delta.json"
CAREER_DELTA = ROOT / "tests" / "fixtures" / "accepted-0.12.0-career-delta.json"
BRIEF_DELTA = ROOT / "tests/fixtures/accepted-0.14.12-brief-delta.json"
AUDIT_DELTA = ROOT / "tests/fixtures/accepted-0.14.13-audit-delta.json"
CAREER_CASES = {"fresh", "composedBattle", "memorial", "missing"}
SQ = Path(r"C:/path/to/BBBuilder/tools/sq.exe")


def accepted_contracts(with_careers=True):
    """Keep the frozen contract, applying only individually reviewed prose leaves."""
    raw = GOLDEN.read_bytes()
    expected = json.loads(raw)
    delta = json.loads(TEXT_DELTA.read_text(encoding="utf-8"))
    if (delta["version"] != "0.10.0" or delta["baseline"] != GOLDEN.name
            or delta["baseline_sha256"] != hashlib.sha256(raw).hexdigest()):
        raise AssertionError("Reviewed text delta does not match the immutable accepted baseline")
    seen = set()
    for change in delta["changes"]:
        path = change["path"]
        identity = tuple(path)
        if (identity in seen or not path or path[-1] not in {"Description", "FlavorText", "Text", "Summary"}
                or not isinstance(change["before"], str) or not isinstance(change["after"], str)
                or not change["reason"]):
            raise AssertionError("Reviewed contract delta must contain unique, explained prose leaves")
        seen.add(identity)
        parent = expected
        for key in path[:-1]:
            parent = parent[key]
        if parent[path[-1]] != change["before"]:
            raise AssertionError("Reviewed contract delta has a stale original: " + repr(path))
        parent[path[-1]] = change["after"]
    brief_delta = json.loads(BRIEF_DELTA.read_text(encoding="utf-8"))
    if (brief_delta["version"] != "0.14.12" or brief_delta["baseline"] != GOLDEN.name
            or brief_delta["baseline_sha256"] != hashlib.sha256(raw).hexdigest()
            or brief_delta["previous_career_delta_sha256"] != hashlib.sha256(CAREER_DELTA.read_bytes()).hexdigest()):
        raise AssertionError("Brief prose delta does not match the immutable accepted inputs")
    seen = set()
    for change in brief_delta["changes"]:
        path = change["path"]
        if (len(path) != 4 or path[0] not in CAREER_CASES
                or path[1] != "History" or type(path[2]) is not int or path[2] < 0
                or path[3] != "BriefText" or tuple(path) in seen
                or change["before"] is not None or not isinstance(change["after"], str)
                or not change["after"] or not change["reason"]):
            raise AssertionError("Brief delta may only add unique reviewed history presentation leaves")
        seen.add(tuple(path))
        parent = expected[path[0]]["History"][path[2]]
        if "BriefText" in parent:
            raise AssertionError("Brief delta must not replace an existing field")
        parent["BriefText"] = change["after"]
    if len(seen) != 33:
        raise AssertionError("Brief delta must contain exactly the 33 reviewed additions")
    audit_delta = json.loads(AUDIT_DELTA.read_text(encoding="utf-8"))
    if (audit_delta["version"] != "0.14.13"
            or audit_delta["previous_brief_delta_sha256"] != hashlib.sha256(BRIEF_DELTA.read_bytes()).hexdigest()):
        raise AssertionError("Independent-audit delta must reference the immutable brief delta")
    seen = set()
    for change in audit_delta["changes"]:
        path = change["path"]
        if (len(path) != 4 or path[0] != "catalogue" or path[1] not in {"all", "display"}
                or type(path[2]) is not int or path[2] < 0 or path[3] not in {"Description", "FlavorText"}
                or tuple(path) in seen or not isinstance(change["after"], str) or not change["after"]):
            raise AssertionError("Independent-audit delta only updates approved medal prose")
        seen.add(tuple(path))
        medal = expected[path[0]][path[1]][path[2]]
        if medal[path[3]] != change["before"]:
            raise AssertionError("Independent-audit delta has a stale original: " + repr(path))
        medal[path[3]] = change["after"]
    if len(seen) != 13:
        raise AssertionError("Independent-audit delta must contain the thirteen reviewed medal prose leaves")
    if not with_careers:
        return expected
    career_delta = json.loads(CAREER_DELTA.read_text(encoding="utf-8"))
    if (career_delta["version"] != "0.12.0" or career_delta["baseline"] != GOLDEN.name
            or career_delta["baseline_sha256"] != hashlib.sha256(raw).hexdigest()
            or career_delta["previous_text_delta_sha256"] != hashlib.sha256(TEXT_DELTA.read_bytes()).hexdigest()):
        raise AssertionError("Career prose delta does not match both immutable accepted inputs")
    seen = set()
    for change in career_delta["changes"]:
        path = change["path"]
        if (len(path) != 2 or path[0] not in CAREER_CASES or path[1] != "Summary"
                or path[0] in seen or not isinstance(change["before"], str)
                or not isinstance(change["after"], str) or not change["reason"]):
            raise AssertionError("Career delta may change each reviewed summary once only")
        seen.add(path[0])
        if expected[path[0]]["Summary"] != change["before"]:
            raise AssertionError("Career prose delta has a stale original: " + repr(path))
        expected[path[0]]["Summary"] = change["after"]
    if seen != CAREER_CASES:
        raise AssertionError("Career prose delta must review all four changed summaries")
    return expected


def assert_canonical_unchanged(before, actual):
    """Check the complete old contracts before accepting any new projection copy."""
    if actual.keys() != before.keys():
        raise AssertionError("Career prose changed accepted contract case membership")
    for name, contract in before.items():
        observed = actual[name]
        if name in CAREER_CASES:
            contract = {key: value for key, value in contract.items() if key != "Summary"}
            observed = {key: value for key, value in observed.items() if key != "Summary"}
        if observed != contract:
            raise AssertionError("Career prose changed a canonical, catalogue or codec contract: " + name)


def outputs(source):
    run = subprocess.run([str(SQ), str(ROOT / "tests/contracts-harness.nut"),
                          str(source), str(ROOT)], capture_output=True, encoding="utf-8")
    if run.returncode or "AN ERROR HAS" in run.stdout + run.stderr:
        raise RuntimeError(run.stdout + run.stderr)
    data = json.loads(run.stdout)
    # The stream remains covered exactly, without checking in a large token dump.
    packed = data["archive"].pop("packed")
    stream = "".join(packed["Chunks"]).encode("utf-8")
    data["archive"]["codecContract"] = {
        "bytes": len(stream), "tokens": packed["Tokens"], "chunks": len(packed["Chunks"]),
        "sha256": hashlib.sha256(stream).hexdigest(), "codec": packed["Codec"]}
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, help="Frozen baseline source tree only")
    args = parser.parse_args()
    if args.capture:
        frozen = args.capture.resolve()
        if frozen == ROOT:
            raise ValueError("Capture must use a separately extracted accepted baseline")
        GOLDEN.parent.mkdir(exist_ok=True)
        GOLDEN.write_text(json.dumps(outputs(frozen), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    expected = accepted_contracts()
    actual = outputs(ROOT)
    # Independent of the new prose fixture: all original facts, career totals,
    # catalogue membership and the exact saved archive/codec stream must survive.
    assert_canonical_unchanged(accepted_contracts(with_careers=False), actual)
    for name, contract in expected.items():
        if actual.get(name) != contract:
            report = ROOT / "artifacts" / f"contract-mismatch-{name}.json"
            report.parent.mkdir(exist_ok=True)
            report.write_text(json.dumps({"expected": contract, "actual": actual.get(name)},
                                         indent=2, ensure_ascii=False), encoding="utf-8")
            raise AssertionError(f"FAIL accepted {name} contract; inspect {report}")
    if actual.keys() != expected.keys():
        raise AssertionError("FAIL accepted contract case membership")
    print(f"PASS {len(expected)} accepted-output contracts (including exact archive stream)")
    print("PASS four reviewed career summaries and 33 additive brief leaves; all original canonical contracts unchanged")


if __name__ == "__main__":
    main()
