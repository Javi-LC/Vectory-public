"""Validate native benchmark JSON and aggregate process-level percentiles.

Usage: python tool/summarize-shadow-benchmark.py CAMPAIGN_DIRECTORY
Use --allow-partial for a clearly labelled snapshot while runs are still active.
This does not infer displayed FPS from Flutter engine work durations.
"""

from __future__ import annotations

import argparse
import itertools
import json
import math
import re
import statistics
import sys
from collections import defaultdict
from pathlib import Path


class InvalidReport(ValueError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise InvalidReport(message)


def number(value: object, name: str, *, minimum: float = 0) -> float:
    require(isinstance(value, (int, float)) and not isinstance(value, bool), f"{name}: expected number")
    require(math.isfinite(value) and value >= minimum, f"{name}: invalid numeric value")
    return float(value)


def integer(value: object, name: str, *, minimum: int = 0) -> int:
    require(isinstance(value, int) and not isinstance(value, bool) and value >= minimum, f"{name}: expected integer >= {minimum}")
    return value


def percentiles(values: list[float]) -> dict[str, float | int]:
    ordered = sorted(values)
    # Positive Dart .round() uses floor(x + .5), unlike Python banker's rounding.
    def at(p: float) -> float:
        return ordered[math.floor((len(ordered) - 1) * p + .5)] if ordered else 0.0
    return {"samples": len(ordered), "p50": at(.5), "p95": at(.95), "p99": at(.99), "max": max(ordered, default=0.0)}


def validate_summary(actual: dict, values: list[float], name: str) -> None:
    require(isinstance(actual, dict), f"{name}: missing summary")
    expected = percentiles(values)
    for key, value in expected.items():
        reported = number(actual.get(key), f"{name}.{key}")
        require(math.isclose(reported, value, abs_tol=1e-6), f"{name}.{key}: raw samples disagree ({reported} != {value})")


def configuration(phase: dict) -> tuple[str, str, bool, str]:
    scene, kind, retained, interaction = (phase.get(k) for k in ("scene", "kind", "retained", "interaction"))
    require(scene in ("rectangle", "combined", "stress"), "unknown scene")
    require(kind in ("traditional", "studio"), "unknown shadow kind")
    require(isinstance(retained, bool), "retained must be a boolean")
    require(interaction in ("pan", "edit", "edit-one"), "unknown interaction")
    return scene, kind, retained, interaction


def retention_modes(report: dict, name: str) -> list[bool]:
    modes = report.get("retention_modes", [True, False])
    require(isinstance(modes, list) and all(isinstance(mode, bool) for mode in modes), f"{name}.retention_modes: expected boolean list")
    require(modes == [True] or (len(modes) == 2 and set(modes) == {True, False}), f"{name}.retention_modes: expected [true] or both modes without duplicates")
    return modes


def validate_phase(phase: dict, name: str) -> tuple[str, str, bool, str]:
    require(isinstance(phase, dict), f"{name}: phase must be an object")
    key = configuration(phase)
    nodes = integer(phase.get("objects"), f"{name}.objects", minimum=1)
    require(nodes == {"rectangle": 1, "combined": 3, "stress": 64}[key[0]], f"{name}: fixture count mismatch")
    zoom = number(phase.get("zoom", 1), f"{name}.zoom", minimum=.000001)
    require(zoom <= 8, f"{name}: unsupported zoom")
    require(isinstance(phase.get("distinct_effects", False), bool), f"{name}.distinct_effects: expected boolean")
    if "edited_objects_per_frame" in phase:
        edited = integer(phase["edited_objects_per_frame"], f"{name}.edited_objects_per_frame")
        require(edited == (nodes if key[3] == "edit" else 1 if key[3] == "edit-one" else 0), f"{name}: edited object count disagrees with interaction")
    warm = number(phase.get("warmup_ms"), f"{name}.warmup_ms", minimum=1)
    measured = number(phase.get("measurement_ms"), f"{name}.measurement_ms", minimum=1)
    start = integer(phase.get("start_wall_us"), f"{name}.start_wall_us", minimum=1)
    end = integer(phase.get("end_wall_us"), f"{name}.end_wall_us", minimum=start + 1)
    actual_duration = (end - start) / 1000
    require(abs(actual_duration - warm - measured) <= (warm + measured) * .05, f"{name}: phase duration outside +/-5% ({actual_duration:.3f}ms)")
    frames = phase.get("raw_frames")
    require(isinstance(frames, list), f"{name}: missing raw_frames")
    count = integer(phase.get("frames"), f"{name}.frames", minimum=2)
    require(count == len(frames), f"{name}: frame count mismatch")
    build, raster, pipeline, total, intervals = [], [], [], [], []
    previous_vsync = previous_finish = None
    for i, frame in enumerate(frames):
        require(isinstance(frame, dict), f"{name}.frame{i}: expected object")
        vsync = integer(frame.get("vsync_start_us"), f"{name}.frame{i}.vsync", minimum=1)
        finish = integer(frame.get("raster_finish_wall_us"), f"{name}.frame{i}.finish", minimum=1)
        require(start + warm * 1000 <= finish <= end, f"{name}.frame{i}: cold/out-of-window frame included")
        if previous_vsync is not None:
            require(vsync > previous_vsync and finish > previous_finish, f"{name}.frame{i}: timestamps are not strictly monotonic")
            intervals.append((vsync - previous_vsync) / 1000)
        previous_vsync, previous_finish = vsync, finish
        b = number(frame.get("build_us"), f"{name}.frame{i}.build") / 1000
        r = number(frame.get("raster_us"), f"{name}.frame{i}.raster") / 1000
        t = number(frame.get("total_us"), f"{name}.frame{i}.total") / 1000
        require(t >= max(b, r), f"{name}.frame{i}: total span shorter than component work")
        build.append(b)
        raster.append(r)
        pipeline.append(max(b, r))
        total.append(t)
    for metric, values in (("build_ms", build), ("raster_ms", raster), ("pipeline_ms", pipeline), ("total_span_ms", total), ("vsync_interval_ms", intervals)):
        validate_summary(phase.get(metric), values, f"{name}.{metric}")
    for hz, reported_key in ((60, "pipeline_over_16_667_ms"), (120, "pipeline_over_8_333_ms")):
        require(integer(phase.get(reported_key), f"{name}.{reported_key}") == sum(v > 1000 / hz for v in pipeline), f"{name}: incorrect work-budget exceedance count")
    paints = phase.get("raw_cpu_paints")
    require(isinstance(paints, list) and paints, f"{name}: missing CPU paint samples")
    cpu, previous_wall = [], None
    for i, paint in enumerate(paints):
        require(isinstance(paint, dict), f"{name}.paint{i}: expected object")
        wall = integer(paint.get("wall_us"), f"{name}.paint{i}.wall", minimum=1)
        require(start + warm * 1000 <= wall <= end, f"{name}.paint{i}: cold/out-of-window paint included")
        # Wall-clock samples may coincide on Windows; Stopwatch durations and
        # engine vsync timestamps retain their independent, precise clocks.
        require(previous_wall is None or wall >= previous_wall, f"{name}.paint{i}: timestamps decrease")
        previous_wall = wall
        cpu.append(number(paint.get("cpu_us"), f"{name}.paint{i}.cpu") / 1000)
    validate_summary(phase.get("cpu_paint_ms"), cpu, f"{name}.cpu_paint_ms")
    number(phase.get("cold_paint_cpu_ms"), f"{name}.cold_paint_cpu_ms")
    first = phase.get("first_native_frame")
    require(isinstance(first, dict), f"{name}: missing first native frame")
    require(start <= integer(first.get("raster_finish_wall_us"), f"{name}.first.finish") <= end, f"{name}: first frame outside phase")
    for metric in ("build_us", "raster_us", "total_us"):
        number(first.get(metric), f"{name}.first.{metric}")
    for metric in ("rss_start_bytes", "rss_end_bytes", "cache_entries", "cache_approximate_bytes", "cache_hits", "cache_misses"):
        integer(phase.get(metric), f"{name}.{metric}")
    require(phase["cache_entries"] <= 128, f"{name}: cache entry limit exceeded")
    require(key[2] or (phase["cache_entries"] == 0 and phase["cache_hits"] == 0 and phase["cache_approximate_bytes"] == 0), f"{name}: reference retained effect cache")
    if "raw_controller_updates" in phase:
        updates = phase["raw_controller_updates"]
        require(isinstance(updates, list) and updates, f"{name}: missing controller update samples")
        cpu, previous_wall = [], None
        for i, update in enumerate(updates):
            require(isinstance(update, dict), f"{name}.update{i}: expected object")
            wall = integer(update.get("wall_us"), f"{name}.update{i}.wall", minimum=1)
            require(start + warm * 1000 <= wall <= end, f"{name}.update{i}: cold/out-of-window update included")
            require(previous_wall is None or wall >= previous_wall, f"{name}.update{i}: timestamps decrease")
            previous_wall = wall
            duration = number(update.get("cpu_us"), f"{name}.update{i}.cpu") / 1000
            require(key[3] != "pan" or duration == 0, f"{name}.update{i}: pan unexpectedly updates controller")
            cpu.append(duration)
        validate_summary(phase.get("controller_update_cpu_ms"), cpu, f"{name}.controller_update_cpu_ms")
    if "raw_resource_samples" in phase:
        samples = phase["raw_resource_samples"]
        require(isinstance(samples, list) and samples, f"{name}: missing resource samples")
        entries, cache_bytes, rss, raster_entries, raster_bytes, previous_wall = [], [], [], [], [], None
        for i, sample in enumerate(samples):
            require(isinstance(sample, dict), f"{name}.resource{i}: expected object")
            wall = integer(sample.get("wall_us"), f"{name}.resource{i}.wall", minimum=1)
            require(start <= wall <= end, f"{name}.resource{i}: sample outside phase")
            require(previous_wall is None or wall > previous_wall, f"{name}.resource{i}: timestamps are not strictly monotonic")
            previous_wall = wall
            entries.append(integer(sample.get("cache_entries"), f"{name}.resource{i}.entries"))
            cache_bytes.append(integer(sample.get("cache_approximate_bytes"), f"{name}.resource{i}.cache_bytes"))
            rss.append(integer(sample.get("rss_bytes"), f"{name}.resource{i}.rss", minimum=1))
            if "raster_cache_bytes" in phase:
                raster_entries.append(integer(sample.get("raster_cache_entries"), f"{name}.resource{i}.raster_entries"))
                raster_bytes.append(integer(sample.get("raster_cache_bytes"), f"{name}.resource{i}.raster_bytes"))
                require(raster_entries[-1] <= entries[-1] and raster_bytes[-1] <= cache_bytes[-1], f"{name}.resource{i}: image cache exceeds total retained cache")
        peak_entries = integer(phase.get("cache_sampled_peak_entries"), f"{name}.peak_entries")
        peak_bytes = integer(phase.get("cache_sampled_peak_approximate_bytes"), f"{name}.peak_bytes")
        peak_rss = integer(phase.get("rss_sampled_peak_bytes"), f"{name}.peak_rss", minimum=1)
        require(peak_entries == max(entries) and peak_entries <= 128, f"{name}: incorrect/excessive peak cache entries")
        require(peak_bytes == max(cache_bytes), f"{name}: peak cache bytes disagree with samples")
        require(peak_rss == max(*rss, phase["rss_start_bytes"]), f"{name}: peak RSS disagrees with samples")
        require(phase["cache_entries"] <= peak_entries and phase["cache_approximate_bytes"] <= peak_bytes, f"{name}: cache endpoint exceeds sampled peak")
        require(key[2] or (peak_entries == 0 and peak_bytes == 0), f"{name}: reference sampled retained cache")
        if "raster_cache_bytes" in phase:
            limit = integer(phase.get("raster_cache_byte_limit"), f"{name}.raster_cache_byte_limit", minimum=1)
            for metric in ("raster_cache_entries", "raster_cache_bytes", "raster_cache_hits", "raster_cache_misses", "raster_cache_bypasses", "raster_cache_sampled_peak_entries", "raster_cache_sampled_peak_bytes"):
                integer(phase.get(metric), f"{name}.{metric}")
            require(phase["raster_cache_sampled_peak_bytes"] == max(raster_bytes) and max(raster_bytes) <= limit, f"{name}: image cache exceeded budget or peak disagrees with samples")
            require(phase["raster_cache_sampled_peak_entries"] == max(raster_entries) and max(raster_entries) <= 128, f"{name}: image entry peak disagrees with samples or exceeds limit")
            require(phase["raster_cache_bytes"] <= phase["raster_cache_sampled_peak_bytes"] and phase["raster_cache_entries"] <= phase["raster_cache_sampled_peak_entries"], f"{name}: image endpoint exceeds sampled peak")
            require(phase["raster_cache_entries"] <= phase["cache_entries"] and phase["raster_cache_bytes"] <= phase["cache_approximate_bytes"], f"{name}: image endpoint exceeds total cache")
            require(key[2] or all(phase[metric] == 0 for metric in ("raster_cache_entries", "raster_cache_bytes", "raster_cache_hits", "raster_cache_misses", "raster_cache_bypasses", "raster_cache_sampled_peak_entries", "raster_cache_sampled_peak_bytes")), f"{name}: reference used image cache")
    return key


def validate_report(report: dict, path: Path, expected_mode: str) -> set[tuple]:
    require(isinstance(report, dict) and report.get("metric_version") == 1, f"{path.name}: unsupported metric version")
    harness_version = integer(report.get("harness_version", 1), f"{path.name}.harness_version", minimum=1)
    require(harness_version <= 2, f"{path.name}: unsupported harness version")
    require(report.get("mode") == expected_mode, f"{path.name}: expected {expected_mode}, got {report.get('mode')}")
    modes = retention_modes(report, path.name)
    require(isinstance(report.get("physical_size"), dict), f"{path.name}: missing surface size")
    for axis in ("width", "height"):
        number(report["physical_size"].get(axis), f"{path.name}.physical_size.{axis}", minimum=1)
    number(report.get("device_pixel_ratio"), f"{path.name}.dpr", minimum=.1)
    number(report.get("display_refresh_hz"), f"{path.name}.refresh", minimum=1)
    peak = integer(report.get("rss_peak_bytes"), f"{path.name}.rss_peak_bytes", minimum=1)
    phases = report.get("phases")
    require(isinstance(phases, list) and phases, f"{path.name}: no phases")
    keys = set()
    previous_end = 0
    for i, phase in enumerate(phases):
        if harness_version >= 2:
            require(isinstance(phase, dict) and all(k in phase for k in ("zoom", "edited_objects_per_frame", "controller_update_cpu_ms", "raw_controller_updates", "raw_resource_samples", "cache_sampled_peak_entries", "cache_sampled_peak_approximate_bytes", "rss_sampled_peak_bytes", "requested_raster_scale", "raster_cache_entries", "raster_cache_bytes", "raster_cache_byte_limit", "raster_cache_hits", "raster_cache_misses", "raster_cache_bypasses", "raster_cache_sampled_peak_entries", "raster_cache_sampled_peak_bytes")), f"{path.name}.phase{i}: missing harness-v2 metrics")
        key = validate_phase(phase, f"{path.name}.phase{i}")
        require(key not in keys, f"{path.name}: duplicate configuration {key}")
        keys.add(key)
        require(phase["start_wall_us"] >= previous_end, f"{path.name}: overlapping phases")
        previous_end = phase["end_wall_us"]
        require(peak >= max(phase["rss_start_bytes"], phase["rss_end_bytes"]), f"{path.name}: process peak smaller than RSS endpoint")
        require(peak >= phase.get("rss_sampled_peak_bytes", 0), f"{path.name}: process peak smaller than sampled phase RSS")
        if "requested_raster_scale" in phase:
            scale = phase["requested_raster_scale"]
            if key[2]:
                number(scale, f"{path.name}.phase{i}.requested_raster_scale", minimum=.000001)
                expected_scale = min(report["physical_size"]["width"] / 960, report["physical_size"]["height"] / 640) * phase.get("zoom", 1)
                require(math.isclose(scale, expected_scale, abs_tol=1e-6), f"{path.name}.phase{i}: requested cache scale disagrees with viewport/zoom")
            else:
                require(scale is None, f"{path.name}.phase{i}: reference requested image cache")
    scenes = {k[0] for k in keys}
    interactions = {k[3] for k in keys}
    require(len({p.get("distinct_effects", False) for p in phases}) == 1, f"{path.name}: distinct-effect mode differs between phases")
    expected = set(itertools.product(scenes, ("traditional", "studio"), modes, interactions))
    require(keys == expected, f"{path.name}: incomplete comparison matrix")
    return keys


def aggregate(items: list[tuple[dict, dict]]) -> dict:
    phases = [p for _, p in items]
    key = configuration(phases[0])
    frames = sum(p["frames"] for p in phases)
    result = {
        "scene": key[0], "kind": key[1], "retained": key[2], "interaction": key[3],
        "runs": len(phases), "frames": frames,
        "warmup_ms": phases[0]["warmup_ms"], "measurement_ms": phases[0]["measurement_ms"],
        "zoom": phases[0].get("zoom", 1),
        "distinct_effects": phases[0].get("distinct_effects", False),
        "requested_raster_scale": phases[0].get("requested_raster_scale"),
        "edited_objects_per_frame": phases[0].get("edited_objects_per_frame", phases[0]["objects"] if key[3] == "edit" else 1 if key[3] == "edit-one" else 0),
        "aggregation": "Median of each process percentile; raw frames are not pooled for percentiles.",
    }
    metrics = ["build_ms", "raster_ms", "pipeline_ms", "total_span_ms", "vsync_interval_ms", "cpu_paint_ms"]
    if "controller_update_cpu_ms" in phases[0]:
        metrics.append("controller_update_cpu_ms")
    for metric in metrics:
        result[metric] = {
            f"median_{p}": statistics.median(phase[metric][p] for phase in phases)
            for p in ("p50", "p95", "p99")
        }
        result[metric]["worst_process_p95"] = max(p[metric]["p95"] for p in phases)
        result[metric]["maximum"] = max(p[metric]["max"] for p in phases)
    for hz, field in ((60, "pipeline_over_16_667_ms"), (120, "pipeline_over_8_333_ms")):
        missed = sum(p[field] for p in phases)
        result[field] = missed
        result[f"work_within_{hz}hz_budget_fraction"] = (frames - missed) / frames
        # This is a work-duration check, explicitly separate from visible FPS.
        result[f"engine_work_{hz}hz_99percent_threshold_met"] = missed / frames <= .01
    cold = [p["cold_paint_cpu_ms"] for p in phases]
    result["cold_paint_cpu_ms"] = {"median": statistics.median(cold), "maximum": max(cold)}
    result["first_native_frame_ms"] = {
        metric.removesuffix("_us"): {
            "median": statistics.median(p["first_native_frame"][metric] / 1000 for p in phases),
            "maximum": max(p["first_native_frame"][metric] / 1000 for p in phases),
        } for metric in ("build_us", "raster_us", "total_us")
    }
    for metric in ("cache_entries", "cache_approximate_bytes", "cache_hits", "cache_misses", "rss_start_bytes", "rss_end_bytes"):
        result[metric] = {"median": statistics.median(p[metric] for p in phases), "maximum": max(p[metric] for p in phases)}
    for metric in ("cache_sampled_peak_entries", "cache_sampled_peak_approximate_bytes", "rss_sampled_peak_bytes"):
        if metric in phases[0]:
            result[metric] = {"median": statistics.median(p[metric] for p in phases), "maximum": max(p[metric] for p in phases)}
    for metric in ("raster_cache_entries", "raster_cache_bytes", "raster_cache_hits", "raster_cache_misses", "raster_cache_bypasses", "raster_cache_sampled_peak_entries", "raster_cache_sampled_peak_bytes"):
        if metric in phases[0]:
            result[metric] = {"median": statistics.median(p[metric] for p in phases), "maximum": max(p[metric] for p in phases)}
    if "raster_cache_byte_limit" in phases[0]:
        result["raster_cache_byte_limit"] = phases[0]["raster_cache_byte_limit"]
    result["rss_process_peak_bytes"] = max(report["rss_peak_bytes"] for report, _ in items)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign", type=Path)
    parser.add_argument("--expected-runs", type=int, default=3)
    parser.add_argument("--mode", choices=("profile", "release"), default="profile")
    parser.add_argument("--allow-partial", action="store_true")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    try:
        require(args.expected_runs > 0, "expected-runs must be positive")
        paths = sorted((p for p in args.campaign.glob("run-*.json") if re.fullmatch(r"run-\d+\.json", p.name)), key=lambda p: int(p.stem.split("-")[-1]))
        require(paths, "No completed run JSON found")
        require(len(paths) <= args.expected_runs, "More runs found than expected")
        require(args.allow_partial or len(paths) == args.expected_runs, f"Incomplete campaign: {len(paths)}/{args.expected_runs} reports; use --allow-partial for a labelled snapshot")
        reports = []
        groups = defaultdict(list)
        expected_keys = expected_environment = expected_configuration = None
        for i, path in enumerate(paths, start=1):
            require(path.name == f"run-{i}.json", "Run numbers must be consecutive from 1")
            report = json.loads(path.read_text(encoding="utf-8"))
            keys = validate_report(report, path, args.mode)
            environment = {k: report.get(k) for k in ("mode", "platform", "os_version", "dart", "physical_size", "device_pixel_ratio", "display_refresh_hz", "commit")}
            environment["harness_version"] = report.get("harness_version", 1)
            environment["retention_modes"] = retention_modes(report, path.name)
            environment["distinct_effects"] = report["phases"][0].get("distinct_effects", False)
            configuration_values = {configuration(p): {**{k: p[k] for k in ("warmup_ms", "measurement_ms", "traditional_blur", "studio_blur", "studio_length")}, "zoom": p.get("zoom", 1), "distinct_effects": p.get("distinct_effects", False), "requested_raster_scale": p.get("requested_raster_scale"), "raster_cache_byte_limit": p.get("raster_cache_byte_limit"), "controller_metrics": "raw_controller_updates" in p, "resource_metrics": "raw_resource_samples" in p} for p in report["phases"]}
            if expected_keys is None:
                expected_keys, expected_environment, expected_configuration = keys, environment, configuration_values
            require(keys == expected_keys, f"{path.name}: configuration matrix differs between processes")
            require(environment == expected_environment, f"{path.name}: build/device metadata differs between processes")
            require(configuration_values == expected_configuration, f"{path.name}: effect/duration settings differ between processes")
            reports.append(report)
            for phase in report["phases"]:
                groups[configuration(phase)].append((report, phase))
        rows = [aggregate(items) for key, items in sorted(groups.items())]
        summary = {
            "summary_version": 1, "complete": len(paths) == args.expected_runs,
            "validated_runs": len(paths), "expected_runs": args.expected_runs,
            "source_reports": [p.name for p in paths], "environment": expected_environment,
            "rss_process_peak_bytes": max(r["rss_peak_bytes"] for r in reports),
            "limitations": [
                "Engine work-budget fractions do not demonstrate displayed 60/120 FPS.",
                "Raster duration is not isolated GPU time; vsync intervals are engine scheduling.",
                "Cold means first frame of each renderer; GPU caches and allocators survive phases.",
                "RSS endpoints and process peak do not isolate GPU memory or demonstrate leak-free operation.",
                "Phase resource peaks, when present, use 500ms samples plus endpoints and can miss shorter-lived spikes.",
                "Short profile runs do not validate a sustained 10-minute workload or Android hardware.",
            ],
            "phases": rows,
        }
        output = args.output or args.campaign / ("summary.json" if summary["complete"] else "summary.partial.json")
        output.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
        print(f"Validated {len(paths)}/{args.expected_runs} processes; mode={args.mode}; complete={summary['complete']}; output={output}")
        print("scene/kind/cache/interaction        frames  pipeline95/99  raster95  CPU95   late60/120  coldCPUmed/max  controller95")
        for row in rows:
            label = f"{row['scene']}/{row['kind']}/{'keep' if row['retained'] else 'ref'}/{row['interaction']}"
            if row["distinct_effects"]:
                label += "/distinct"
            pipeline = row["pipeline_ms"]
            cold = row["cold_paint_cpu_ms"]
            controller = row.get("controller_update_cpu_ms", {}).get("median_p95")
            controller_text = f"{controller:.3f}" if controller is not None else "n/a"
            print(f"{label:35} {row['frames']:5} {pipeline['median_p95']:7.3f}/{pipeline['median_p99']:7.3f} {row['raster_ms']['median_p95']:8.3f} {row['cpu_paint_ms']['median_p95']:6.3f} {row['pipeline_over_16_667_ms']:5}/{row['pipeline_over_8_333_ms']:<5} {cold['median']:6.3f}/{cold['maximum']:6.3f} {controller_text:>10}")
        print(f"Process RSS peak: {summary['rss_process_peak_bytes'] / 2**20:.1f} MiB. Engine work timings do not establish displayed FPS.")
        return 0
    except (InvalidReport, OSError, json.JSONDecodeError, KeyError, TypeError, OverflowError) as error:
        print(f"INVALID CAMPAIGN: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
