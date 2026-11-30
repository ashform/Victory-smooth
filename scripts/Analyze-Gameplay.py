"""Summarize a closed diagnostic session without changing game data or settings."""
import argparse
import collections
import csv
import json
import math
import pathlib
import re
import statistics


def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def lines(path):
    return [json.loads(row) for row in path.read_text(encoding="utf-8-sig").splitlines() if row.strip()]


def stats(values):
    values = sorted(v for v in values if v is not None and math.isfinite(v))
    if not values:
        return None

    def percentile(p):
        index = (len(values) - 1) * p
        lo, hi = math.floor(index), math.ceil(index)
        return values[lo] + (values[hi] - values[lo]) * (index - lo)

    return dict(n=len(values), mean=statistics.fmean(values), min=values[0],
                median=percentile(.5), p95=percentile(.95), p99=percentile(.99), max=values[-1])


def number(row, key):
    try:
        value = float(row[key])
        return value if math.isfinite(value) else None
    except (KeyError, ValueError, TypeError):
        return None


def analyze(folder):
    config, launch = load(folder / "session.json"), load(folder / "launch.json")
    events, resources = lines(folder / "events.jsonl"), lines(folder / "samples.jsonl")
    starts = [e for e in events if e["kind"] == "marker" and e["detail"]["kind"] == "Start"]
    if len(starts) != 1:
        raise ValueError("Expected exactly one route-start marker")
    start = int(starts[0]["detail"]["qpc"])
    frequency = int(starts[0]["detail"]["qpc_frequency"])
    end = start + int(config["route_seconds"] * frequency)
    padding = 5 * frequency
    segments = []
    for event in events:
        if event["kind"] != "marker" or event["detail"]["kind"] not in ("Start", "Scene"):
            continue
        marker = event["detail"]
        qpc = int(marker["qpc"])
        if qpc < start or qpc >= end:
            continue
        if segments:
            segments[-1]["end_qpc"] = qpc
        segments.append(dict(scene=marker["scene"], start_qpc=qpc, end_qpc=end,
                             source=marker["source"], note=marker["note"]))
    traces, opened = [], {}
    for event in events:
        if event["kind"] == "trace_start" and event["detail"].get("exit_code") == 0:
            opened[event["detail"]["file"]] = event
        elif event["kind"] == "trace_end":
            first = opened.pop(event["detail"]["file"], None)
            if first:
                traces.append(dict(start_qpc=first["qpc"], end_qpc=event["qpc"],
                                   file=event["detail"]["file"], exit_code=event["detail"]["exit_code"]))
    if opened:
        raise ValueError("An ETW trace has no recorded end; do not treat the remaining route as light-only")

    with (folder / "frames.csv").open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))
    if not rows or {r["ProcessID"] for r in rows} != {str(launch["pid"])}:
        raise ValueError("Empty CSV or game PID filter mismatch")
    chains = collections.Counter(r["SwapChainAddress"] for r in rows)
    if len(chains) != 1:
        raise ValueError("Multiple swapchains require explicit selection")
    previous = None
    intervals = []
    mismatches = 0
    for row in rows:
        qpc = int(row["TimeInQPC"])
        if previous is not None:
            if qpc <= previous:
                raise ValueError("Presentation timestamps are not strictly increasing")
            duration = 1000 * (qpc - previous) / frequency
            recorded = number(row, "MsBetweenPresents")
            if recorded is not None and abs(recorded - duration) > .02:
                mismatches += 1
            if previous >= start and qpc <= end:
                intervals.append((previous, qpc, duration, row))
        previous = qpc
    if mismatches:
        raise ValueError(f"{mismatches} QPC/CSV interval mismatches")

    def light(a, b):
        return not any(a < t["end_qpc"] + padding and b > t["start_qpc"] - padding for t in traces)

    counter_fields = {
        "available_ram_mib": lambda k: k.endswith("\\available mbytes"),
        "system_commit_bytes": lambda k: k.endswith("\\committed bytes"),
        "system_commit_limit_bytes": lambda k: k.endswith("\\commit limit"),
        "system_pages_input_per_second": lambda k: k.endswith("\\pages input/sec"),
        "system_disk_read_bytes_per_second": lambda k: k.endswith("\\disk read bytes/sec"),
        "system_disk_read_latency_seconds": lambda k: k.endswith("\\avg. disk sec/read"),
        "gpu_3d_percent": lambda k: "engtype_3d)" in k,
        "gpu_compute_percent": lambda k: "engtype_compute" in k,
        "gpu_copy_percent": lambda k: "engtype_copy)" in k,
        "gpu_dedicated_bytes": lambda k: "gpu process memory" in k and k.endswith("\\dedicated usage"),
        "gpu_shared_bytes": lambda k: "gpu process memory" in k and k.endswith("\\shared usage"),
    }

    def resource_stats(selected):
        result = {key: stats([r.get(key) for r in selected]) for key in
                  ("cpu_cores_busy", "cpu_percent_machine", "private_bytes", "working_set_bytes")}
        for field, predicate in counter_fields.items():
            values = []
            for row in selected:
                matches = [v for k, v in row["counters"].items() if predicate(k.lower())]
                # Separate GPU engines overlap. Report the busiest matching engine, not a sum.
                # Dedicated/shared bytes, in contrast, are disjoint adapter instances here.
                values.append((sum(matches) if field.endswith("_bytes") else max(matches)) if matches else None)
            result[field] = stats(values)
        result["invalid_counter_samples"] = sum(r.get("invalid_counter_count", 0) for r in selected)
        result["counter_errors"] = sum(len(r.get("counter_errors", [])) for r in selected)
        return result

    reports = []
    for segment in segments:
        a, b = segment["start_qpc"], segment["end_qpc"]
        selected = [i for i in intervals if i[0] >= a + padding and i[1] <= b - padding and light(i[0], i[1])]
        sampled = [r for r in resources if r["qpc"] >= a + padding and r["qpc_end"] <= b - padding
                   and light(r["qpc"], r["qpc_end"]) and not r["wpr_active"]]
        durations = [i[2] for i in selected]
        observed = sum(durations) / 1000
        reports.append({**segment, "start_route_seconds": (a - start) / frequency,
                        "label_window_seconds": (b - a) / frequency,
                        "selected_interval_seconds": observed, "presentation_intervals": stats(durations),
                        "effective_present_fps": len(selected) / observed if observed else None,
                        "present_intervals_over_150ms": sum(v > 150 for v in durations),
                        "present_intervals_over_250ms": sum(v > 250 for v in durations),
                        "present_modes": dict(collections.Counter(i[3]["PresentMode"] for i in selected)),
                        "present_api_ms": stats([number(i[3], "MsInPresentAPI") for i in selected]),
                        "present_to_render_complete_ms": stats([number(i[3], "MsRenderPresentLatency") for i in selected]),
                        "resource_sample_count": len(sampled), "resources": resource_stats(sampled)})
    route_resources = [r for r in resources if start <= r["qpc"] <= end]
    low_draw_observations = []
    for row in route_resources:
        match = re.search(r"(\d+) draws/frame", row.get("title", ""))
        if match and int(match[1]) < 1000:
            low_draw_observations.append(dict(route_seconds=(row["qpc"]-start)/frequency,
                                              title=row["title"], scene=row["scene"]))
    trace_checks = []
    for index in (1, 2, 3):
        summary = folder / f"burst-{index}-summary.txt"
        gpu_csv = folder / f"burst-{index}-gpu.csv"
        if not summary.exists():
            continue
        text = summary.read_text(encoding="utf-8-sig")
        check = {"trace": f"burst-{index}.etl", "summary": str(summary)}
        for field, pattern in (("reported_events", r"Total Events\s+Processed\s+(\d+)"),
                               ("reported_lost_events", r"Total Events\s+Lost\s+(\d+)")):
            match = re.search(pattern, text)
            check[field] = int(match[1]) if match else None
        if gpu_csv.exists():
            with gpu_csv.open(encoding="utf-8-sig", newline="") as handle:
                gpu_rows = list(csv.DictReader(handle))
            reconstructed = bool(gpu_rows) and all(r.get("SwapChainAddress") != "0x0" for r in gpu_rows)
            check.update(offline_csv=str(gpu_csv), rows=len(gpu_rows),
                         nonzero_gpu_busy_rows=sum((number(r, "GPUBusy") or 0) > 0 for r in gpu_rows),
                         swapchains_reconstructed=reconstructed,
                         gpu_duration_validated=False,
                         interpretation="Per-frame GPU execution not validated. Unknown app/zero swapchain and all-zero GPU timings cannot establish GPU idle or eliminate a GPU bottleneck.")
        trace_checks.append(check)
    result = dict(session=config["id"], game_pid=launch["pid"], executable=launch["executable"],
                  executable_sha256=launch["executable_sha256"], runtime_commit=launch["source_revision"],
                  settings=launch["settings"], route_seconds=config["route_seconds"],
                  csv_rows=len(rows), route_interval_count=len(intervals), swapchains=dict(chains),
                  first_csv_route_seconds=(int(rows[0]["TimeInQPC"]) - start) / frequency,
                  last_csv_route_seconds=(int(rows[-1]["TimeInQPC"]) - start) / frequency,
                  qpc_interval_mismatches=mismatches, raw_resource_samples=len(resources),
                  route_resource_samples=len(route_resources),
                  first_route_resource=route_resources[0], last_route_resource=route_resources[-1],
                  resource_sample_gaps_seconds=stats([(b["qpc"]-a["qpc"])/frequency for a,b in zip(route_resources,route_resources[1:])]),
                  trace_windows=traces, trace_checks=trace_checks, scenes=reports,
                  low_draw_observations=low_draw_observations,
                  limitations=["Single discovery run, not an optimization A/B or overhead calibration.",
                               "Presentation cadence is not simulation FPS; FG is disabled.",
                               "Markers timestamp assistant processing of user reports; actual transitions may precede them.",
                               "Requested driving/travel phases are unconfirmed, not verified scene samples.",
                               "Five-second resource rates are short counter queries, not continuous traffic totals.",
                               "Actual sample spacing is reported separately; this first recorder waited five seconds after each query, yielding about six-second spacing.",
                               "Low-draw phases occur in user-labelled windows; menus/loading/focus were not independently labelled. Do not treat whole windows as verified still-camera gameplay benchmarks.",
                               "Excluded trace start/stop windows plus 5s padding and scene-boundary padding.",
                               "PresentMon CPU busy includes work and waits outside Present; it is not scheduler CPU time.",
                               "GPU engines overlap; copy utilization does not measure PCIe saturation.",
                               "Private bytes, working set, dedicated usage and shared usage are different accounting categories; do not add them.",
                               "System page-ins include mapped files and other processes; they do not identify game pagefile reads.",
                               "ETL critical-path/queue and event-loss analysis is separate; successful capture is not complete attribution."])
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("session", type=pathlib.Path)
    args = parser.parse_args()
    report = analyze(args.session)
    (args.session / "analysis.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"rows": report["csv_rows"], "last_csv_route_seconds": report["last_csv_route_seconds"],
                      "scenes": [{k: s[k] for k in ("scene", "label_window_seconds", "selected_interval_seconds",
                                                     "effective_present_fps", "presentation_intervals", "resource_sample_count")}
                                 for s in report["scenes"]]}, indent=2))
