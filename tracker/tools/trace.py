"""Watch how much the hand moves while it holds a letter: `python tools/trace.py [--word MOON]`.

For designing double letters (the OO in MOON). Sign a word and the console prints one line
per run of the same confident guess: how many frames it lasted, how far the hand travelled
(in palm sizes) and the biggest single jump. Compare a word with a double letter to the same
word without it (MOON and MON) to see how big the repeat movement is next to ordinary drift.
Nothing is saved and nothing is sent: numbers go to the console only.
"""

from __future__ import annotations

import argparse
import time
from typing import Any

from signtracker.__main__ import Settings
from signtracker.capture import Camera
from signtracker.classifier import BadLetterModel, LetterModel, LetterModelMissing, pick
from signtracker.dataset import SIGNING_HANDS
from signtracker.features import BadHand, feature_vector
from signtracker.landmarks import Hand, HandFinder, ModelMissing
from signtracker.motion import Run, TravelLog, movement

WINDOW = "Signcaster trace (numbers only, nothing is saved)"
# The game's default bar for a confident guess, so runs match what the smoother counts.
MIN_CONFIDENCE = Settings().min_confidence
# Runs shorter than this are flicker between two shapes, not a held letter.
MIN_RUN_FRAMES = 3
QUIT_KEYS = (ord("q"), 27)
DOT_RADIUS = 4
DOT_COLOR = (80, 220, 120)
TEXT_COLOR = (255, 255, 255)
SHADOW_COLOR = (0, 0, 0)
LINE_HEIGHT = 34


def describe(run: Run) -> str:
    """One console line for a finished run."""
    last = run.start + run.frames - 1
    return (
        f"{run.letter}  frames {run.start}-{last} ({run.frames})  "
        f"travel {run.travel:.2f} palms  biggest jump {run.peak:.2f}"
    )


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(prog="python tools/trace.py", description=__doc__.splitlines()[0])
    parser.add_argument("--word", default="", help="a word to show on screen as a reminder, like MOON")
    parser.add_argument("--hand", choices=SIGNING_HANDS, default="right", help="the hand you sign with")
    parser.add_argument("--camera", type=int, default=0, help="webcam index (default 0)")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        model = LetterModel.load()
        finder = HandFinder()
    except (LetterModelMissing, BadLetterModel, ModelMissing) as problem:
        print(problem)
        return 1
    camera = Camera(args.camera)
    if not camera.open():
        print(f"Camera index {args.camera} could not be opened. Try --camera 1.")
        finder.close()
        return 1
    import cv2

    mirror = args.hand == "left"
    log = TravelLog()
    previous: Hand | None = None
    frame_number = 0
    print(f"Runs of one letter at confidence {MIN_CONFIDENCE:.0%} or more. Press Q in the window to stop.")
    try:
        while True:
            frame = camera.read()
            if frame is None:
                print("The camera stopped giving frames.")
                break
            hand = finder.find(frame, int(time.monotonic() * 1000))
            letter, confidence, moved = None, 0.0, None
            if hand is not None:
                try:
                    probabilities = model.predict(feature_vector(hand.points, hand.aspect, mirror))
                    letter, confidence = pick(probabilities, model.letters, "")
                    if previous is not None:
                        moved = movement(previous.points, hand.points, hand.aspect)
                except BadHand:
                    hand = None
            ended = log.update(frame_number, letter, confidence >= MIN_CONFIDENCE, moved)
            if ended is not None and ended.frames >= MIN_RUN_FRAMES:
                print(describe(ended))
            previous = hand
            frame_number += 1
            if not show(cv2, frame, hand, args.word, letter, confidence, log.current):
                break
        last = log.finish()
        if last is not None and last.frames >= MIN_RUN_FRAMES:
            print(describe(last))
        return 0
    finally:
        cv2.destroyAllWindows()
        camera.release()
        finder.close()


def show(
    cv2: Any, frame: Any, hand: Hand | None, word: str, letter: str | None, confidence: float, run: Run | None
) -> bool:
    """Draws the dots and the live numbers. False when the person pressed Q or Esc."""
    if hand is not None:
        height, width = frame.shape[:2]
        for x, y, _z in hand.points:
            cv2.circle(frame, (int(x * width), int(y * height)), DOT_RADIUS, DOT_COLOR, -1)
    # Shown like a mirror. Only the picture is flipped; the points measured are not.
    view = cv2.flip(frame, 1)
    lines = [f"Sign: {word}" if word else "Sign a word", "Q to stop"]
    if letter is not None:
        lines.insert(1, f"{letter} {confidence:.0%}   travel {run.travel if run else 0.0:.2f} palms")
    for row, text in enumerate(lines):
        origin = (16, 40 + row * LINE_HEIGHT)
        cv2.putText(view, text, origin, cv2.FONT_HERSHEY_SIMPLEX, 0.9, SHADOW_COLOR, 4)
        cv2.putText(view, text, origin, cv2.FONT_HERSHEY_SIMPLEX, 0.9, TEXT_COLOR, 2)
    cv2.imshow(WINDOW, view)
    return (cv2.waitKey(1) & 0xFF) not in QUIT_KEYS


if __name__ == "__main__":
    raise SystemExit(main())
