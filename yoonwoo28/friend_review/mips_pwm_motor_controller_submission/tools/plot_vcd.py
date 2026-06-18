#!/usr/bin/env python3
"""Create report-ready plots from the VCD produced by mips_tb.v.

This parser intentionally handles only the scalar/vector syntax used by Icarus VCD files.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

import matplotlib.pyplot as plt

TARGETS = {"pwm_duty", "pwm_enable", "pwm_out"}


def parse_vcd(path: Path):
    scopes: list[str] = []
    codes: dict[str, str] = {}
    widths: dict[str, int] = {}
    values: dict[str, int] = {}
    changes: dict[str, list[tuple[int, int]]] = {name: [] for name in TARGETS}
    current_time = 0
    in_definitions = True
    timescale_text = ""
    collecting_timescale = False
    time_unit_seconds = 1e-9

    with path.open("r", encoding="utf-8", errors="replace") as handle:
        for raw in handle:
            line = raw.strip()
            if not line:
                continue

            if in_definitions:
                if collecting_timescale:
                    timescale_text += " " + line
                    if "$end" in line:
                        match = re.search(r"(\d+)\s*(s|ms|us|ns|ps|fs)", timescale_text)
                        if match:
                            magnitude = int(match.group(1))
                            factors = {"s": 1.0, "ms": 1e-3, "us": 1e-6,
                                       "ns": 1e-9, "ps": 1e-12, "fs": 1e-15}
                            time_unit_seconds = magnitude * factors[match.group(2)]
                        collecting_timescale = False
                    continue
                if line.startswith("$timescale"):
                    timescale_text = line
                    collecting_timescale = True
                    if "$end" in line:
                        match = re.search(r"(\d+)\s*(s|ms|us|ns|ps|fs)", timescale_text)
                        if match:
                            magnitude = int(match.group(1))
                            factors = {"s": 1.0, "ms": 1e-3, "us": 1e-6,
                                       "ns": 1e-9, "ps": 1e-12, "fs": 1e-15}
                            time_unit_seconds = magnitude * factors[match.group(2)]
                        collecting_timescale = False
                elif line.startswith("$scope"):
                    parts = line.split()
                    scopes.append(parts[2])
                elif line.startswith("$upscope"):
                    if scopes:
                        scopes.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    width = int(parts[2])
                    code = parts[3]
                    reference = parts[4]
                    full_name = ".".join(scopes + [reference])
                    # Prefer the direct testbench signal; fall back to any exact leaf name.
                    if reference in TARGETS:
                        existing = codes.get(reference)
                        if existing is None or full_name == f"mips_tb.{reference}":
                            codes[reference] = code
                            widths[reference] = width
                elif line.startswith("$enddefinitions"):
                    in_definitions = False
                continue

            if line.startswith("#"):
                current_time = int(line[1:])
                continue

            if line[0] in "01xXzZ":
                bit = line[0]
                code = line[1:]
                for name, target_code in codes.items():
                    if code == target_code and bit in "01":
                        value = int(bit)
                        if values.get(name) != value:
                            values[name] = value
                            changes[name].append((current_time, value))
                continue

            if line[0] in "bB":
                parts = line.split()
                if len(parts) != 2:
                    continue
                bits = parts[0][1:]
                code = parts[1]
                if any(ch in bits.lower() for ch in "xz"):
                    continue
                for name, target_code in codes.items():
                    if code == target_code:
                        value = int(bits, 2)
                        if values.get(name) != value:
                            values[name] = value
                            changes[name].append((current_time, value))
                continue

    missing = TARGETS.difference(codes)
    if missing:
        raise RuntimeError(f"signals not found in VCD: {', '.join(sorted(missing))}")
    return changes, time_unit_seconds


def step_arrays(points: list[tuple[int, int]]):
    if not points:
        return [0], [0]
    x: list[int] = []
    y: list[int] = []
    previous_time, previous_value = points[0]
    x.append(previous_time)
    y.append(previous_value)
    for time, value in points[1:]:
        x.extend([time, time])
        y.extend([previous_value, value])
        previous_time, previous_value = time, value
    return x, y


def value_at(points: list[tuple[int, int]], time: int) -> int:
    value = 0
    for point_time, point_value in points:
        if point_time > time:
            break
        value = point_value
    return value


def make_profile_plot(changes, time_unit_seconds: float, output: Path):
    duty_t, duty_v = step_arrays(changes["pwm_duty"])
    en_t, en_v = step_arrays(changes["pwm_enable"])

    plt.figure(figsize=(12, 5))
    to_us = time_unit_seconds * 1e6
    plt.step([t * to_us for t in duty_t], duty_v, where="post", label="PWM duty [7:0]")
    plt.step([t * to_us for t in en_t], [v * 255 for v in en_v], where="post",
             label="PWM enable (scaled)")
    plt.xlabel("Time (µs)")
    plt.ylabel("Register value")
    plt.title("Option A motor profile: ramp-up, max hold, ramp-down, zero hold")
    plt.ylim(-10, 270)
    plt.grid(True)
    plt.legend()
    plt.tight_layout()
    plt.savefig(output, dpi=180)
    plt.close()


def make_pwm_zoom(changes, time_unit_seconds: float, output: Path):
    duty_points = changes["pwm_duty"]
    start = None
    for time, value in duty_points:
        if value == 128:
            start = time + max(1, int(0.1e-6 / time_unit_seconds))
            break
    if start is None:
        start = 0
    end = start + max(1, int(6e-6 / time_unit_seconds))

    pwm_points = [(t, v) for t, v in changes["pwm_out"] if start <= t <= end]
    if not pwm_points:
        pwm_points = [(start, value_at(changes["pwm_out"], start)),
                      (end, value_at(changes["pwm_out"], end))]
    else:
        pwm_points.insert(0, (start, value_at(changes["pwm_out"], start)))
        pwm_points.append((end, value_at(changes["pwm_out"], end)))

    pwm_t, pwm_v = step_arrays(pwm_points)
    duty_value = value_at(duty_points, start)

    plt.figure(figsize=(12, 3.5))
    to_us = time_unit_seconds * 1e6
    plt.step([(t - start) * to_us for t in pwm_t], pwm_v, where="post")
    plt.xlabel("Time from zoom start (µs)")
    plt.ylabel("pwm_out")
    plt.yticks([0, 1])
    plt.title(f"PWM pulse-width zoom while duty = {duty_value}")
    plt.ylim(-0.2, 1.2)
    plt.grid(True)
    plt.tight_layout()
    plt.savefig(output, dpi=180)
    plt.close()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("vcd", type=Path)
    parser.add_argument("profile_png", type=Path)
    args = parser.parse_args()

    changes, time_unit_seconds = parse_vcd(args.vcd)
    args.profile_png.parent.mkdir(parents=True, exist_ok=True)
    make_profile_plot(changes, time_unit_seconds, args.profile_png)
    zoom_path = args.profile_png.with_name("pwm_zoom.png")
    make_pwm_zoom(changes, time_unit_seconds, zoom_path)
    print(f"wrote {args.profile_png}")
    print(f"wrote {zoom_path}")


if __name__ == "__main__":
    main()
