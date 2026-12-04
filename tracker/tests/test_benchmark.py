"""tools/benchmark.py: the math with made-up times, and one run of the real loop on fakes."""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path
from types import ModuleType
from typing import Any

import numpy as np
import pytest

from signtracker.__main__ import parse_args
from signtracker.classifier import LetterModelMissing
from signtracker.landmarks import Hand

BENCHMARK_PATH = Path(__file__).resolve().parent.parent / "tools" / "benchmark.py"
POINTS = np.random.default_rng(5).random((21, 3)).tolist()  # any points with a real palm size


def load_benchmark() -> ModuleType:
    spec = importlib.util.spec_from_file_location("benchmark_tool", BENCHMARK_PATH)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    # @dataclass looks its module up in sys.modules, so it must be registered before it runs.
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


bench = load_benchmark()


class StepClock:
    """Moves forward a little on every read, so a run of fake frames takes fake time."""

    def __init__(self, step: float = 0.005) -> None:
        self.now = 100.0
        self.step = step

    def __call__(self) -> float:
        self.now += self.step
        return self.now


class FakeCamera:
    is_open = False

    def open(self) -> bool:
        self.is_open = True
        return True

    def read(self) -> Any:
        return object()

    def release(self) -> None:
        self.is_open = False


class HandFinder:
    """No hand during the warm-up, then a hand held still: like a player raising their hand."""

    def __init__(self) -> None:
        self.calls = 0

    def find(self, _frame: Any, _timestamp_ms: int) -> Hand | None:
        self.calls += 1
        return Hand("Right", POINTS) if self.calls > bench.WARMUP_FRAMES else None

    def close(self) -> None:
        pass


class SureModel:
    letters = ("A", "B")

    def predict(self, _features: np.ndarray) -> np.ndarray:
        return np.array([0.95, 0.05])


def no_model() -> SureModel:
    raise LetterModelMissing(Path("models/letters.npz"))


def make_result(**changes: Any) -> Any:
    values = dict(
        wall_seconds=10.0,
        cpu_seconds=4.0,
        cores=8,
        frames=300,
        find_ms=[10.0, 12.0],
        predict_ms=[0.1],
        latencies=[("A", 200.0), ("D", 250.0)],
        guess_latencies=[("A", 300.0), ("D", 400.0)],
        hold_frames=6,
        min_confidence=0.8,
        config_source="tracker defaults",
        cpu_name="Test CPU",
    )
    values.update(changes)
    return bench.Result(**values)


def test_percentile_and_empty() -> None:
    assert bench.percentile([1.0, 2.0, 3.0], 50) == 2.0
    assert bench.percentile([], 95) is None


def test_cpu_percent_is_a_share_of_the_whole_machine() -> None:
    assert bench.cpu_percent(2.0, 10.0, 4) == pytest.approx(5.0)  # 0.2 cores busy out of 4
    assert bench.cpu_percent(1.0, 0.0, 4) == 0.0


def test_latency_counts_from_the_start_of_the_unbroken_run() -> None:
    frames = [(0.0, None, 0.0), (0.1, "A", 0.9), (0.2, "A", 0.9), (0.3, "B", 0.9)]
    frames += [(0.4, "A", 0.9), (0.5, "A", 0.9), (0.6, "A", 0.9)]
    # The A run that led to the accept starts at 0.4; the earlier A at 0.1 was broken by B.
    [(letter, ms)] = bench.streak_latencies(frames, [(0.65, "A")])
    assert letter == "A" and ms == pytest.approx(250.0)


def test_steady_latency_starts_at_the_first_confident_frame() -> None:
    # The hand forms the shape (guessed A, unsure) at 0.1 and 0.2, then holds it steady from 0.3.
    frames = [(0.1, "A", 0.4), (0.2, "A", 0.6), (0.3, "A", 0.9), (0.4, "A", 0.95), (0.5, "A", 0.9)]
    [(_letter, steady)] = bench.streak_latencies(frames, [(0.55, "A")], min_confidence=0.8)
    [(_letter, from_guess)] = bench.streak_latencies(frames, [(0.55, "A")])
    assert steady == pytest.approx(250.0)
    assert from_guess == pytest.approx(450.0)


def test_a_letter_with_no_matching_frame_is_skipped() -> None:
    assert bench.streak_latencies([(0.1, "B", 0.9)], [(0.2, "A")]) == []


def test_report_passes_and_fails_each_budget() -> None:
    passing = "\n".join(bench.format_report(make_result()))
    assert "PASS  frame rate 30 fps" in passing
    assert "PASS  letter latency p95 248 ms" in passing
    assert "first guess to sent (includes forming the shape): p50 350 ms" in passing
    assert "Only 2 letters" in passing
    assert "PASS  CPU 5%" in passing
    failing = "\n".join(bench.format_report(make_result(frames=150, latencies=[("A", 400.0)], cpu_seconds=32.0)))
    assert "FAIL  frame rate 15 fps" in failing
    assert "FAIL  letter latency p95 400 ms" in failing
    assert "FAIL  CPU 40%" in failing


def test_no_letters_means_latency_is_not_measured() -> None:
    text = "\n".join(bench.format_report(make_result(latencies=[])))
    assert "letter latency not measured" in text


def test_the_game_config_file_sets_the_smoother(tmp_path: Path) -> None:
    path = tmp_path / "tracker.json"
    path.write_text('{"version": 1, "min_confidence": 0.7, "hold_frames": 4, "release_frames": 3}', "utf-8")
    assert bench.load_game_config(path) == {"min_confidence": 0.7, "hold_frames": 4, "release_frames": 3}
    assert bench.load_game_config(tmp_path / "missing.json") is None


def test_runs_the_real_loop_and_times_a_held_letter() -> None:
    config = {"hold_frames": 4, "min_confidence": 0.8, "release_frames": 4}
    result = bench.run(
        1.0,
        parse_args([]),
        config,
        camera=FakeCamera(),
        make_finder=HandFinder,
        make_model=SureModel,
        clock=StepClock(),
        cpu_clock=lambda: 0.0,
    )
    assert result.frames > config["hold_frames"]
    assert result.hold_frames == 4  # the config was applied
    assert len(result.find_ms) == result.frames and result.predict_ms
    # One held letter, accepted once, after at least the 3 frame gaps of a 4-frame hold.
    [(letter, ms)] = result.latencies
    assert letter == "A" and ms > 0


def test_a_missing_letter_model_stops_the_benchmark() -> None:
    with pytest.raises(bench.BenchmarkProblem):
        bench.run(1.0, parse_args([]), camera=FakeCamera(), make_finder=HandFinder, make_model=no_model)
