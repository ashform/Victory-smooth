"""Validate timing meanings against the independent D3D12 probe, not game FPS."""

import argparse
import bisect
import csv
import json
import math
import statistics
from pathlib import Path


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def mean(values):
    values = list(values)
    return statistics.mean(values) if values else None


def phase_summary(folder):
    meta = read_json(folder / "metadata.json")
    end = read_json(folder / "end.json")
    rows = read_csv(folder / "truth.csv")
    frequency = meta["qpc_frequency"]
    assert end["completed"] and len(rows) == end["frames"], "Incomplete native workload"
    assert meta["vendor"] == 0x1002 and meta["device"] == 0x747E, "Wrong GPU"
    for row in rows:
        assert int(row["start_qpc"]) <= int(row["submit_qpc"]) <= int(row["present_end_qpc"]) <= int(row["wait_end_qpc"])
        assert int(row["gpu_end"]) >= int(row["gpu_start"]) and int(row["present_hr"]) >= 0

    pm_path = next((folder / name for name in ("frames.csv", "offline-frames.csv") if (folder / name).exists()), None)
    pm = read_csv(pm_path) if pm_path else []
    assert all(int(row["ProcessID"]) == meta["pid"] for row in pm), "Wrong PresentMon process"
    summary_path = next((folder / name / "summary.json" for name in ("decoded-v2", "decoded") if (folder / name / "summary.json").exists()), None)
    summary = read_json(summary_path) if summary_path else None
    cpu = []
    if summary_path:
        cpu = [row for row in read_csv(summary_path.parent / "cpu-activity.csv") if int(row["TID"]) == meta["tid"]]
        assert all(row["Clock"] == "PerformanceCounter" for row in cpu), "Unknown CPU clock"

    phases = {}
    for phase in ("sleep", "cpu_busy", "gpu_busy"):
        group = [row for row in rows if row["phase"] == phase]
        assert group, "Missing controlled phase"
        start = min(int(row["start_qpc"]) for row in group)
        stop = max(int(row["wait_end_qpc"]) for row in group)
        # Ignore phase transitions in frame-based present metrics. GPUTime and
        # CPUBusy are kept as spans, never relabelled as actual execution.
        frames = [row for row in pm if start + frequency / 10 <= int(row["CPUStartQPC"]) <= stop - frequency / 10]
        scheduled = sum(max(0, min(int(row["StopRaw"]), stop) - max(int(row["StartRaw"]), start)) * 1000 / frequency for row in cpu)
        result = {
            "native_frames": len(group),
            "window_qpc": [start, stop],
            "phase_wall_ms": (stop - start) * 1000 / frequency,
            "native_scoped_frame_ms": mean((int(row["wait_end_qpc"]) - int(row["start_qpc"])) * 1000 / frequency for row in group),
            "native_cpu_on_scoped_ms_per_frame": mean(float(row["cpu_on_ms"]) for row in group),
            "native_gpu_timestamp_ms_per_frame": mean(float(row["gpu_ms"]) for row in group),
            "etw_cpu_on_whole_phase_ms": scheduled if cpu else None,
            "etw_cpu_on_ms_per_frame": scheduled / len(group) if cpu else None,
            "presentmon_frames_inside_phase": len(frames),
        }
        for name in ("FrameTime", "CPUBusy", "CPUWait", "GPUBusy", "GPUTime", "GPUWait", "GPULatency"):
            values = [float(row[name]) for row in frames if row.get(name) not in (None, "", "NA")]
            assert all(math.isfinite(value) for value in values), "Non-finite present metric"
            result["presentmon_" + name + "_ms"] = mean(values)
        phases[phase] = result

    # PresentMon's CPUStartQPC is the previous present's stop, not our own
    # loop-start marker. Validate the delta to the NEXT native present stop.
    ends = [int(row["present_end_qpc"]) for row in rows]
    frame_errors = []
    matched_starts = 0
    for frame in pm:
        at = int(frame["CPUStartQPC"])
        index = bisect.bisect_left(ends, at)
        candidates = [i for i in (index - 1, index) if 0 <= i < len(ends)]
        if not candidates:
            continue
        index = min(candidates, key=lambda i: abs(ends[i] - at))
        if abs(ends[index] - at) > frequency / 2000:
            continue
        matched_starts += 1
        if index + 1 < len(ends) and rows[index]["phase"] == rows[index + 1]["phase"]:
            expected = (ends[index + 1] - ends[index]) * 1000 / frequency
            frame_errors.append(abs(float(frame["FrameTime"]) - expected))

    coverage = bool(cpu) and min(int(row["StartRaw"]) for row in cpu) <= int(rows[0]["start_qpc"]) and max(int(row["StopRaw"]) for row in cpu) >= int(rows[-1]["wait_end_qpc"])
    checks = {"workload_complete": True, "cpu_full_workload_coverage": coverage if summary else None}
    if summary:
        checks["saved_gpu_packet_attribution"] = summary.get("target_dma_packets", 0) > 0
    if cpu:
        checks["cpu_sleep_vs_busy_separated"] = phases["sleep"]["etw_cpu_on_ms_per_frame"] < 3 and phases["cpu_busy"]["etw_cpu_on_ms_per_frame"] > 20
    if pm:
        gpu = phases["gpu_busy"]
        error = abs(gpu["presentmon_GPUBusy_ms"] - gpu["native_gpu_timestamp_ms_per_frame"])
        checks["frame_clock_and_interval"] = matched_starts >= len(pm) * 0.98 and len(frame_errors) >= 10 and statistics.median(frame_errors) < 0.1
        checks["gpu_execution_contrast"] = gpu["presentmon_GPUBusy_ms"] > phases["sleep"]["presentmon_GPUBusy_ms"] + 2
        checks["gpu_busy_vs_timestamps"] = error <= max(0.75, gpu["native_gpu_timestamp_ms_per_frame"] * 0.1)

    return {
        "directory": str(folder), "metadata": meta, "completed_frames": len(rows),
        "qpc_span_seconds": (int(rows[-1]["wait_end_qpc"]) - int(rows[0]["start_qpc"])) / frequency,
        "phases": phases, "presentmon_csv": str(pm_path) if pm_path else None,
        "presentmon_rows": len(pm), "presentmon_starts_matched_to_native": matched_starts,
        "frame_interval_abs_error_median_ms": statistics.median(frame_errors) if frame_errors else None,
        "frame_interval_abs_error_max_ms": max(frame_errors) if frame_errors else None,
        "decoder_total_dma_packets": summary.get("total_dma_packets") if summary else None,
        "decoder_target_dma_packets": summary.get("target_dma_packets") if summary else None,
        "checks": checks,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    reports = {name: phase_summary(args.capture / name) for name in ("baseline", "presentmon", "trace") if (args.capture / name / "end.json").exists()}
    assert reports, "No completed native workload"
    result = {
        "capture": str(args.capture), "scope": "Synthetic timing validation; no game FPS claim", "runs": reports,
        "interpretation": [
            "CPUBusy is a frame-production wall span; it can include CPU sleep or GPU-fence waits. Use scheduler running intervals for actual CPU execution.",
            "GPUTime includes GPUWait. GPUBusy tracks active work but includes present/driver work outside the probe's bracketed shader timestamps.",
            "CPU GetThreadTimes measurements are quantized and omit message-pump/CSV work outside the scoped loop. ETW covers the whole phase.",
            "CPU/GPU/queue intervals overlap; do not add them as possible frame-time savings.",
            "Unmatched endpoints and phase boundaries are excluded, not filled with zero.",
            "Sequential observer runs have power/cache/background variation; throughput differences alone do not establish observer overhead.",
            "Passing simple-probe checks does not establish multi-queue game attribution or complete GPU packet replay.",
        ],
    }
    output = args.output or args.capture / "analysis.json"
    output.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({name: report["checks"] for name, report in reports.items()}, indent=2))
    print("Saved:", output)


if __name__ == "__main__":
    main()
