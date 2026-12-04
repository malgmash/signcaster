"""Measure the tracker against its budgets: `python tools/benchmark.py [--seconds 30] [--camera N] [--show]`.

Runs the real tracker loop on the webcam while you sign letters you trained, then reports
frame rate, time per stage, letter latency and CPU use against docs/ARCHITECTURE.md.
Nothing is sent anywhere: messages the tracker would send to the game are only counted.

Latency is measured from the first frame of an unbroken run of the same guess to the moment
that letter is sent. The camera's own delay (light to frame) happens before Python sees the
frame, so it cannot be measured here and is not included.
"""

from __future__ import annotations

import argparse
import json
import os
import platform
import time
from collections.abc import Callable
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np

from signtracker import protocol
from signtracker.__main__ import ACTIVE_FPS, Tracker, handle_control
from signtracker.__main__ import parse_args as tracker_args
from signtracker.classifier import LetterModel
from signtracker.landmarks import Hand, HandFinder

# Budgets from docs/ARCHITECTURE.md, "Performance budgets".
LATENCY_BUDGET_MS = 300.0
CPU_BUDGET_PERCENT = 35.0
MIN_FPS = 20.0
DEFAULT_SECONDS = 30.0
WARMUP_FRAMES = 10
# Below this many letters, p95 is really just the slowest one.
FEW_LETTERS = 20
CAMERA_WAIT_SECONDS = 15.0
GAME_CONFIG = Path(__file__).resolve().parents[2] / "game" / "content" / "config" / "tracker.json"
CONFIG_KEYS = ("min_confidence", "hold_frames", "release_frames")
MS = 1000.0


class BenchmarkProblem(RuntimeError):
    """Something stopped the benchmark before it could measure anything."""


class TimedFinder:
    """Wraps the hand finder: times each call and remembers when the latest frame was read."""

    def __init__(self, finder: HandFinder, clock: Callable[[], float]) -> None:
        self.finder = finder
        self.clock = clock
        self.calls = 0
        self.last_start = 0.0
        self.ms: list[float] = []

    def find(self, frame: Any, timestamp_ms: int) -> Hand | None:
        start = self.clock()
        hand = self.finder.find(frame, timestamp_ms)
        self.ms.append((self.clock() - start) * MS)
        self.calls += 1
        self.last_start = start
        return hand

    def close(self) -> None:
        self.finder.close()


class TimedModel:
    """Wraps the letter model and times each prediction."""

    def __init__(self, model: LetterModel, clock: Callable[[], float]) -> None:
        self.model = model
        self.letters = model.letters
        self.clock = clock
        self.ms: list[float] = []

    def predict(self, features: np.ndarray) -> np.ndarray:
        start = self.clock()
        probabilities = self.model.predict(features)
        self.ms.append((self.clock() - start) * MS)
        return probabilities


class RecordingSender:
    """Stands in for the UDP sender: sends nothing, only notes when each letter went out."""

    def __init__(self, clock: Callable[[], float]) -> None:
        self.clock = clock
        self.letters: list[tuple[float, str]] = []

    def send(self, msg: protocol.Message) -> None:
        if msg.get("type") == "letter":
            self.letters.append((self.clock(), str(msg["letter"])))

    def close(self) -> None:
        pass


class NullReceiver:
    """No game is talking to us, and the real control port may be in use by a running tracker."""

    def poll(self) -> list[protocol.Message]:
        return []

    def close(self) -> None:
        pass


@dataclass
class Result:
    wall_seconds: float
    cpu_seconds: float
    cores: int
    frames: int
    find_ms: list[float]
    predict_ms: list[float]
    latencies: list[tuple[str, float]]  # (letter, ms) from the hand held steady: the budget
    guess_latencies: list[tuple[str, float]]  # (letter, ms) from the first guess, shape still forming
    hold_frames: int
    min_confidence: float
    config_source: str
    preview: bool = False
    cpu_name: str = field(default_factory=lambda: cpu_name())


def percentile(values: list[float], q: float) -> float | None:
    """The q-th percentile (0 to 100), or None when there is nothing to measure."""
    return float(np.percentile(values, q)) if values else None


def cpu_percent(cpu_seconds: float, wall_seconds: float, cores: int) -> float:
    """Share of the whole machine used. 1 busy core out of 4 is 25%."""
    if wall_seconds <= 0 or cores <= 0:
        return 0.0
    return 100.0 * cpu_seconds / (wall_seconds * cores)


def streak_latencies(
    frames: list[tuple[float, str | None, float]],
    accepted: list[tuple[float, str]],
    min_confidence: float = 0.0,
) -> list[tuple[str, float]]:
    """For each accepted letter, ms from the first frame of the unbroken run of that guess to its sending.

    `frames` is (time the frame was read, the model's guess or None, its confidence), in time order.
    With min_confidence set, the run only counts confident frames: the frames the smoother counts,
    which is when the hand is held steady in the shape. With 0, it starts at the first guess.
    """
    results = []
    for sent_at, letter in accepted:
        start = None
        for frame_at, seen, confidence in reversed([f for f in frames if f[0] <= sent_at]):
            if seen != letter or confidence < min_confidence:
                break
            start = frame_at
        if start is not None:
            results.append((letter, (sent_at - start) * MS))
    return results


def cpu_name() -> str:
    """The processor's marketing name when Windows has it, so a result is tied to the right laptop."""
    try:
        import winreg

        key = winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"HARDWARE\DESCRIPTION\System\CentralProcessor\0")
        return str(winreg.QueryValueEx(key, "ProcessorNameString")[0]).strip()
    except (ImportError, OSError):
        return platform.processor() or platform.machine() or "unknown"


def load_game_config(path: Path = GAME_CONFIG) -> dict[str, Any] | None:
    """The smoother settings the game sends at start-up, or None if the file is not there."""
    if not path.is_file():
        return None
    data = json.loads(path.read_text(encoding="utf-8"))
    return {key: data[key] for key in CONFIG_KEYS if key in data}


def run(
    seconds: float,
    args: argparse.Namespace,
    config: dict[str, Any] | None = None,
    camera: Any = None,
    make_finder: Callable[[], Any] = HandFinder,
    make_model: Callable[[], Any] = LetterModel.load,
    clock: Callable[[], float] = time.monotonic,
    cpu_clock: Callable[[], float] = time.process_time,
) -> Result:
    """Runs the real tracker loop for `seconds` and collects the timings."""
    sender = RecordingSender(clock)
    tracker = Tracker(
        args,
        sender=sender,
        receiver=NullReceiver(),
        camera=camera,
        make_finder=lambda: TimedFinder(make_finder(), clock),
        make_model=lambda: TimedModel(make_model(), clock),
        clock=clock,
    )
    try:
        finder, model = tracker.finder, tracker.model
        if not isinstance(finder, TimedFinder) or not isinstance(model, TimedModel):
            raise BenchmarkProblem("The hand model or the letter model is missing; the message above says which.")
        if config:
            handle_control({"type": "config", **config}, tracker.settings, None, clock())
        # Opening a webcam can take seconds on Windows, and MediaPipe's first frames are slow.
        # Neither is what a player feels mid-game, so they happen before the timer starts.
        warm_start = clock()
        while finder.calls < WARMUP_FRAMES and clock() - warm_start < CAMERA_WAIT_SECONDS:
            if not tracker.step():
                break
        if finder.calls == 0:
            raise BenchmarkProblem(
                f"No frames from camera {args.camera} after {CAMERA_WAIT_SECONDS:.0f} s. "
                "Is another app (or the tracker) using it? Try --camera 1."
            )
        finder.ms.clear()
        model.ms.clear()
        sender.letters.clear()
        frames: list[tuple[float, str | None, float]] = []
        wall_start, cpu_start = clock(), cpu_clock()
        while clock() - wall_start < seconds:
            before = finder.calls
            if not tracker.step():
                break
            if finder.calls > before:
                letter, confidence = tracker.top if tracker.top else (None, 0.0)
                frames.append((finder.last_start, letter, confidence))
        wall, cpu = clock() - wall_start, cpu_clock() - cpu_start
    finally:
        tracker.close()
    if not frames:
        raise BenchmarkProblem(f"Camera {args.camera} stopped giving frames during the run.")
    return Result(
        wall_seconds=wall,
        cpu_seconds=cpu,
        cores=os.cpu_count() or 1,
        frames=len(frames),
        find_ms=finder.ms,
        predict_ms=model.ms,
        latencies=streak_latencies(frames, sender.letters, tracker.settings.min_confidence),
        guess_latencies=streak_latencies(frames, sender.letters),
        hold_frames=tracker.settings.hold_frames,
        min_confidence=tracker.settings.min_confidence,
        config_source="game/content/config/tracker.json" if config else "tracker defaults",
        preview=bool(args.show),
    )


def _ms(value: float | None) -> str:
    return "  n/a" if value is None else f"{value:5.1f}"


def _spread(values: list[float]) -> str:
    return (
        f"p50 {percentile(values, 50) or 0:.0f} ms, p95 {percentile(values, 95) or 0:.0f} ms, "
        f"max {max(values, default=0):.0f} ms"
    )


def _verdict(ok: bool) -> str:
    return "PASS" if ok else "FAIL"


def format_report(result: Result) -> list[str]:
    """The report as lines of text, with PASS or FAIL for each budget."""
    fps = result.frames / result.wall_seconds if result.wall_seconds > 0 else 0.0
    cpu = cpu_percent(result.cpu_seconds, result.wall_seconds, result.cores)
    busy_cores = result.cpu_seconds / result.wall_seconds if result.wall_seconds > 0 else 0.0
    lines = [
        f"Benchmark: {result.wall_seconds:.1f} s, {result.frames} frames ({fps:.0f} fps)",
        f"Machine: {result.cpu_name}, {result.cores} logical cores",
        f"Settings: hold_frames {result.hold_frames}, min_confidence {result.min_confidence} "
        f"(from {result.config_source})",
    ]
    if result.preview:
        lines.append("Preview window was on: CPU includes drawing it, which the game never asks for.")
    lines += [
        "",
        "Time per frame (ms)          p50     p95",
        f"  hand finder (MediaPipe)  {_ms(percentile(result.find_ms, 50))}   {_ms(percentile(result.find_ms, 95))}",
        f"  letter model (predict)   {_ms(percentile(result.predict_ms, 50))}   "
        f"{_ms(percentile(result.predict_ms, 95))}",
        "",
        f"Letters accepted: {len(result.latencies)}",
    ]
    latency_ms = [ms for _letter, ms in result.latencies]
    guess_ms = [ms for _letter, ms in result.guess_latencies]
    if result.latencies:
        lines.append("  " + ", ".join(f"{letter} {ms:.0f} ms" for letter, ms in result.latencies))
        lines.append(f"Latency, hand steady to sent: {_spread(latency_ms)}")
        lines.append(f"Latency, first guess to sent (includes forming the shape): {_spread(guess_ms)}")
        lines.append("  (from the frame reaching Python; the camera's own delay, often 30 to 70 ms, is not in it)")
        if len(latency_ms) < FEW_LETTERS:
            lines.append(f"  Only {len(latency_ms)} letters: p95 is close to the slowest one. Run longer for more.")
    lines += [
        f"CPU: {cpu:.0f}% of the whole machine ({busy_cores:.1f} cores busy)",
        "",
        "Budgets (docs/ARCHITECTURE.md):",
        f"  {_verdict(fps >= MIN_FPS)}  frame rate {fps:.0f} fps (target {ACTIVE_FPS}, minimum {MIN_FPS:.0f})",
    ]
    p95 = percentile(latency_ms, 95)
    if p95 is None:
        lines.append("  ----  letter latency not measured: no letters accepted. Hold trained letters still.")
    else:
        lines.append(
            f"  {_verdict(p95 < LATENCY_BUDGET_MS)}  letter latency p95 {p95:.0f} ms, hand steady to sent "
            f"(under {LATENCY_BUDGET_MS:.0f})"
        )
    lines.append(f"  {_verdict(cpu < CPU_BUDGET_PERCENT)}  CPU {cpu:.0f}% (under {CPU_BUDGET_PERCENT:.0f}%)")
    return lines


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(prog="python tools/benchmark.py", description=__doc__.splitlines()[0])
    parser.add_argument("--seconds", type=float, default=DEFAULT_SECONDS, help="how long to measure (default 30)")
    parser.add_argument("--camera", type=int, default=0, help="webcam index (default 0)")
    parser.add_argument("--show", action="store_true", help="open the preview window (adds CPU)")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None, show: Callable[[str], None] = print) -> int:
    args = parse_args(argv)
    if args.seconds <= 0:
        show("--seconds must be more than 0")
        return 2
    flags = ["--camera", str(args.camera)] + (["--show"] if args.show else [])
    show(
        f"Measuring for {args.seconds:.0f} s. Close the game and any running tracker first.\n"
        "Sign letters you trained, one at a time: hold each still until it prints, then drop your hand."
    )
    try:
        result = run(args.seconds, tracker_args(flags), load_game_config())
    except BenchmarkProblem as problem:
        show(str(problem))
        return 1
    show("")
    for line in format_report(result):
        show(line)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
