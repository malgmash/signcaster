"""motion.py: movement in palm sizes, and splitting frames into runs of one letter."""

from __future__ import annotations

import numpy as np
import pytest

from signtracker.features import BadHand
from signtracker.motion import TravelLog, movement, palm_center, palm_size

HAND = np.random.default_rng(3).random((21, 3)) * 0.2 + 0.4  # any hand-sized points mid-frame


def shifted(points: np.ndarray, dx: float = 0.0, dy: float = 0.0) -> np.ndarray:
    moved = points.copy()
    moved[:, 0] += dx
    moved[:, 1] += dy
    return moved


def scaled(points: np.ndarray, factor: float) -> np.ndarray:
    """The same hand nearer (factor > 1) or farther (factor < 1) from the camera."""
    center = points[:, :2].mean(axis=0)
    out = points.copy()
    out[:, :2] = center + (points[:, :2] - center) * factor
    return out


def test_a_still_hand_has_not_moved() -> None:
    assert movement(HAND, HAND) == 0.0


def test_movement_is_measured_in_palm_sizes() -> None:
    size = palm_size(HAND)
    assert movement(HAND, shifted(HAND, dy=size)) == pytest.approx(1.0)
    assert movement(HAND, shifted(HAND, dx=size / 2)) == pytest.approx(0.5)


def test_the_same_move_reads_the_same_near_or_far() -> None:
    far = scaled(HAND, 0.5)
    near = scaled(HAND, 2.0)
    far_move = movement(far, shifted(far, dx=palm_size(far) * 0.3))
    near_move = movement(near, shifted(near, dx=palm_size(near) * 0.3))
    assert far_move == pytest.approx(near_move) == pytest.approx(0.3)


def test_aspect_puts_x_and_y_in_the_same_units() -> None:
    # In a 16:9 frame, 0.1 of the width is wider than 0.1 of the height.
    aspect = 16 / 9
    across = movement(HAND, shifted(HAND, dx=0.1), aspect)
    down = movement(HAND, shifted(HAND, dy=0.1), aspect)
    assert across > down
    expected_center = HAND[[0, 5, 9, 13, 17], :2].mean(axis=0) * [aspect, 1.0]
    assert palm_center(HAND, aspect) == pytest.approx(expected_center)


def test_moving_fingers_alone_does_not_move_the_palm() -> None:
    bent = HAND.copy()
    bent[[8, 12, 16, 20], :2] += 0.05  # fingertips only
    assert movement(HAND, bent) == 0.0


def test_broken_points_are_refused() -> None:
    with pytest.raises(BadHand):
        palm_size(np.zeros((21, 3)))
    with pytest.raises(BadHand):
        movement(HAND, np.zeros((20, 3)))


def test_a_run_adds_up_travel_but_not_the_arrival() -> None:
    log = TravelLog()
    assert log.update(0, "O", True, 0.9) is None  # arriving into the shape: not counted
    log.update(1, "O", True, 0.1)
    log.update(2, "O", True, 0.3)
    log.update(3, "O", True, None)  # no hand the frame before: nothing to measure
    run = log.update(4, "N", True, 0.0)
    assert run is not None
    assert (run.letter, run.start, run.frames) == ("O", 0, 4)
    assert run.travel == pytest.approx(0.4)
    assert run.peak == pytest.approx(0.3)
    assert log.current is not None and log.current.letter == "N"


def test_an_unsure_frame_or_no_hand_ends_a_run() -> None:
    log = TravelLog()
    log.update(0, "O", True, None)
    ended = log.update(1, "O", False, 0.1)
    assert ended is not None and ended.frames == 1
    assert log.current is None
    assert log.update(2, None, False, None) is None
    log.update(3, "O", True, None)
    assert log.current is not None and log.current.start == 3


def test_finish_returns_the_last_run_once() -> None:
    log = TravelLog()
    log.update(0, "M", True, None)
    run = log.finish()
    assert run is not None and run.letter == "M"
    assert log.finish() is None
