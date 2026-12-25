"""Adventure, elemental labyrinth checks with explicitly isolated save files."""
from pathlib import Path
import argparse, json, re, subprocess, tempfile, time
ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("--godot", required=True)
args = parser.parse_args()
engine = str(Path(args.godot).resolve())
output = ROOT / ".codex-local" / "aether" / "integrated"
output.mkdir(parents=True, exist_ok=True)
# Do not let a previous campaign, backup or recovery slot seed the next test run.
profiles = Path(tempfile.mkdtemp(prefix="profiles-", dir=output))
scripts = ["test_suite", "test_adventure_state", "test_adventure_world", "test_adventure_combat", "test_adventure_campaign", "test_adventure_progression", "test_earth_width", "test_bellcourt", "test_water_lake", "test_fire_lake", "test_wind_chasm", "test_aether", "test_adventure_art", "test_pilgrim_roads", "test_guardian_courts", "test_quest_trail", "test_journey_books", "test_fireside", "test_camera_options"]
records = []
for name in scripts:
    start = time.monotonic()
    script = ROOT / "godot" / "tests" / (name + ".gd")
    if not script.is_file():
        records.append({"check": name, "passed": False, "reason": "missing script"})
        continue
    command = [engine, "--headless", "--path", str(ROOT / "godot"), "--script", str(script), "--log-file", str(output / (name + "_engine.log")), "--", "--adventure-save=" + str(profiles / (name + "_autoload.json")), "--test-save=" + str(profiles / (name + "_fixture.json"))]
    if name in {"test_aether", "test_adventure_art", "test_pilgrim_roads", "test_guardian_courts", "test_quest_trail", "test_journey_books", "test_fireside", "test_camera_options"}:
        command[1:1] = ["--fixed-fps", "60"]
    if name == "test_journey_books":
        command.extend(["--choose-journey", "--adventure-low-power"])
    print("RUNNING " + name, flush=True)
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=120)
        text = result.stdout + result.stderr
        (output / (name + ".log")).write_text(text, encoding="utf-8")
        errors = re.findall(r"(?m)^(?:SCRIPT ERROR|ERROR):.*$", text)
        warnings = re.findall(r"(?m)^WARNING:.*$", text)
        failures = re.findall(r"(?m)^FAIL(?:ED)?\b.*$", text)
        summaries = re.findall(r"(?m)^(?:TEST RESULTS|ADVENTURE(?: CONTRACT RESULTS| CAMPAIGN RESULTS| PROGRESSION|_WORLD_TESTS|_COMBAT_RESULT)|EARTH_WIDTH_TESTS|BELLCOURT_RESULT|WATER_LAKE_RESULT|FIRE_LAKE_RESULT|WIND_CHASM_RESULT|AETHER_RESULT|ATLAS_RESULT|ROADS_RESULT|COURT_RESULT|TRAIL_RESULT|BOOK_RESULT|FIRESIDE_RESULT|COMFORT_RESULT).*[^\r\n]", text)
        record = {"check": name, "passed": result.returncode == 0 and not errors and not failures and bool(summaries), "exit_code": result.returncode, "seconds": round(time.monotonic()-start,3), "errors": errors, "warnings": warnings, "failures": failures, "summaries": summaries[-3:]}
    except subprocess.TimeoutExpired:
        record = {"check": name, "passed": False, "reason": "timeout"}
    records.append(record)
    print(json.dumps(record), flush=True)
report = {"engine": engine, "checks": records, "passed": all(x["passed"] for x in records), "isolated": True, "profiles": profiles.name, "scope": "headless contracts and physics; rendered performance and physical input are separate evidence"}
(output / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print("REPORT " + str(output / "report.json"))
raise SystemExit(0 if report["passed"] else 1)
