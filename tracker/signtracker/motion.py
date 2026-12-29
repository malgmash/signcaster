"""How far the hand moves between frames, measured in palm sizes. Pure numpy, no camera.

features.py removes position on purpose (a letter is the same anywhere in the frame), so the
letter model never sees movement. A repeated letter (the OO in MOON) keeps the same shape, so
movement is the only clue left. Dividing by palm size makes "moved 0.5 palms" mean the same
near the camera or far from it. This file measures movement only; which movement marks a
repeated letter is for someone fluent in ASL to tell us.
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from signtracker.features import MIDDLE_KNUCKLE, MIN_PALM_SIZE, WRIST, BadHand, Points, as_array

# The wrist and the four finger knuckles: they stay put while the fingers bend, so their
# middle point moves only when the whole hand moves.
PALM_POINTS = (0, 5, 9, 13, 17)


def _flat(points: Points, aspect: float) -> np.ndarray:
    """x and y only, with x stretched by width / height so both use the same units.

    MediaPipe's z is a rough depth guess that jumps around, so it is left out.
    """
    flat = as_array(points)[:, :2].copy()
    flat[:, 0] *= aspect
    return flat


def palm_center(points: Points, aspect: float = 1.0) -> np.ndarray:
    """The middle of the palm, as [x, y] in frame units."""
    return _flat(points, aspect)[list(PALM_POINTS)].mean(axis=0)


def palm_size(points: Points, aspect: float = 1.0) -> float:
    """Wrist to middle knuckle, in frame units. Raises BadHand when the points are all in one spot."""
    flat = _flat(points, aspect)
    size = float(np.linalg.norm(flat[MIDDLE_KNUCKLE] - flat[WRIST]))
    if size < MIN_PALM_SIZE:
        raise BadHand("the palm has no size")
    return size


def movement(previous: Points, current: Points, aspect: float = 1.0) -> float:
    """How far the palm moved from one frame to the next, in palm sizes."""
    size = (palm_size(previous, aspect) + palm_size(current, aspect)) / 2
    return float(np.linalg.norm(palm_center(current, aspect) - palm_center(previous, aspect)) / size)


@dataclass
class Run:
    """Frames in a row with the same confident guess, and how much the hand moved meanwhile."""

    letter: str
    start: int  # frame number of the first frame
    frames: int = 1
    travel: float = 0.0  # total movement in palm sizes, not counting the first frame
    peak: float = 0.0  # the biggest movement between two frames


class TravelLog:
    """Splits a stream of frames into runs of one confident letter.

    The movement into a run's first frame is left out: that is the hand arriving, not moving
    while it holds the shape.
    """

    def __init__(self) -> None:
        self.current: Run | None = None

    def update(self, frame: int, letter: str | None, confident: bool, moved: float | None) -> Run | None:
        """One frame. `moved` is None when there was no hand in the frame before. Returns a run that just ended."""
        if confident and letter is not None and self.current is not None and letter == self.current.letter:
            self.current.frames += 1
            if moved is not None:
                self.current.travel += moved
                self.current.peak = max(self.current.peak, moved)
            return None
        ended = self.current
        self.current = Run(letter, frame) if confident and letter is not None else None
        return ended

    def finish(self) -> Run | None:
        """The run still going when the recording stops."""
        ended, self.current = self.current, None
        return ended
