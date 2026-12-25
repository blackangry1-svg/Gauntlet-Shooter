"""Opt-in Godot playback and timing. Keep the runner in a separate save tree."""
import argparse
import ctypes
import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
RUNS = ROOT / ".codex-local" / "aether" / "measure"


def cpu_seconds(process):
    """CPU consumed by the Windows game process over its complete lifetime."""
    if os.name != "nt" or not hasattr(process, "_handle"):
        return None
    from ctypes import wintypes
    fields = [wintypes.FILETIME() for _ in range(4)]
    success = ctypes.windll.kernel32.GetProcessTimes(
        wintypes.HANDLE(int(process._handle)), *(ctypes.byref(f) for f in fields)
    )
    if not success:
        return None
    return sum((f.dwHighDateTime << 32) + f.dwLowDateTime for f in fields[2:]) / 10_000_000


def measure(engine, output, area, low):
    name = area + ("_eco" if low else "")
    folder = output / name
    folder.mkdir()
    path = folder / ("aether_trial_v1.json" if area == "hall" else "journey.json")
    log = folder / "engine.log"
    stress = area in {"five", "archive"}
    script = "render_adventure" if stress else "test_pilgrimage"
    settings = ["--rendering-method", "gl_compatibility", "--windowed", "--resolution", "1280x720"]
    if area == "journey":
        settings = ["--headless", "--fixed-fps", "60", "--disable-render-loop"]
    runs = {
        "opening": ["--measure-opening"],
        "hall": ["--measure-hall", "--aether-trial"],
        "archive": ["--aether-capture", "--projectile-stress"],
        "five": ["--five", "--projectile-stress"],
        "journey": [],
    }
    arguments = [str(engine), *settings, "--path", str(ROOT / "godot"),
                 "--script", "res:" + "//tests/" + script + ".gd", "--log-file", str(log),
                 "--", "--adventure-save=" + str(path), "--capture-dir=" + str(folder), *runs[area]]
    if low:
        arguments.append("--adventure-low-power")
    print(f"Running {name}", flush=True)
    start = time.perf_counter()
    result = {"area": name, "passed": False}
    with (folder / "console.log").open("wb") as stream:
        with subprocess.Popen(arguments, stdout=stream, stderr=subprocess.STDOUT) as client:
            try:
                exit_code = client.wait(timeout=1200 if area == "journey" else 240)
            except subprocess.TimeoutExpired:
                client.kill()
                client.wait()
                return {**result, "reason": "Timed out"}
            elapsed = time.perf_counter() - start
            cpu = cpu_seconds(client)
    result.update(exit_code=exit_code, seconds=round(elapsed, 2))
    if cpu is not None:
        result.update(cpu_seconds=round(cpu, 3), cpu_logical_cores_avg=round(cpu / elapsed, 3),
                      logical_cores=os.cpu_count())
    if not log.is_file():
        return {**result, "reason": "No engine log"}
    lines = log.read_text(encoding="utf-8", errors="replace")
    result["errors"] = re.findall(r"(?m)^(?:SCRIPT ERROR|ERROR|FAIL).*", lines)
    result["warnings"] = re.findall(r"(?m)^WARNING:.*", lines)
    verified = False
    if stress and (folder / "render_performance.json").is_file():
        data = json.loads((folder / "render_performance.json").read_text(encoding="utf-8"))
        result["capture"] = data
        result["checks"] = len(re.findall(r"(?m)^PASS ", lines))
        verified = (not data["failures"] and data["low_power"] == low
                    and len(data["floors"]) == (5 if area == "five" else 2)
                    and all(f["sample_frames"] == 240 and f["max_hostile_projectiles"] == 12
                            for f in data["floors"]))
    elif area == "journey":
        headline = re.search(r"(?m)^PILGRIMAGE .*", lines)
        result["playthrough"] = headline.group() if headline else ""
        verified = "complete=true arches=2" in result["playthrough"]
    elif record := re.search(r"(?m)^PLAY_SAMPLE (.+)", lines):
        data = json.loads(record.group(1))
        result["play"] = data
        verified = (data["area"] == area and data["ready"] and data["frames"] > 120
                    and data["cap"] == (45 if low else 60) and not data["stalled"])
    result["passed"] = verified and not result["errors"] and exit_code == 0
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--suite", choices=["motion", "stress", "journey", "all"], default="motion")
    parser.add_argument("--preset", choices=["both", "balanced", "eco"], default="both")
    parser.add_argument("--compare-local", action="store_true",
                        help="Pair each motion test with a fresh Local AppData test on Windows.")
    args = parser.parse_args()
    local = None
    if args.compare_local:
        appdata = Path(os.environ.get("LOCALAPPDATA", ""))
        if args.suite != "motion" or not appdata.is_absolute() or not appdata.is_dir():
            parser.error("--compare-local needs --suite motion and an existing Local AppData folder")
        local = appdata / "GauntletQA" / ".codex-local" / "aether" / "measure"
    engine = args.godot.resolve(strict=True)
    # Measure the game itself, excluding the console forwarding process.
    if engine.name.endswith("_console.exe"):
        engine = engine.with_name(engine.name.removesuffix("_console.exe") + ".exe").resolve(strict=True)
    output = RUNS / datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    output.mkdir(parents=True)
    destinations = [("workspace", output)]
    if local is not None:
        local_output = local / output.name
        local_output.mkdir(parents=True)
        destinations.append(("local_app_data", local_output))
    print("Output", output, flush=True)
    jobs = []
    for suite, areas in (("motion", ["opening", "hall"]), ("stress", ["archive", "five"])):
        if args.suite in (suite, "all"):
            for area in areas:
                for low in (False, True):
                    if args.preset in ("both", "eco" if low else "balanced"):
                        jobs.append((area, low))
    if args.suite in ("all", "journey"):
        jobs.append(("journey", False))
    results = []
    for i, (area, low) in enumerate(jobs):
        # Alternate which location starts first. Change no engine or player settings.
        for location, destination in (reversed(destinations) if i % 2 else destinations):
            row = measure(engine, destination, area, low)
            if local is not None:
                row["test_location"] = location
            results.append(row)
            (output / "report.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
            print(json.dumps({k: v for k, v in row.items() if k != "capture"}), flush=True)
    return int(not all(row["passed"] for row in results))


if __name__ == "__main__":
    raise SystemExit(main())
