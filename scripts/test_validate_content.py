"""Regression checks for progression config validation; no third-party dependencies."""

import copy
import json
import unittest
from unittest.mock import patch

import validate_content as validator


class DifficultyValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        path = validator.CONTENT / "config" / "difficulty.json"
        self.config = json.loads(path.read_text(encoding="utf-8"))

    def errors(self, config: dict) -> list[str]:
        report = validator.Report()
        with patch.object(validator, "load", return_value=config):
            validator.validate_difficulty(report)
        return report.errors

    def test_shipped_difficulty_is_valid(self) -> None:
        self.assertEqual(self.errors(self.config), [])

    def test_counts_and_due_intervals_must_be_whole_numbers(self) -> None:
        for section, key in [("adaptive", "window"), ("review", "boxes")]:
            with self.subTest(key=key):
                config = copy.deepcopy(self.config)
                config[section][key] = 2.5
                self.assertTrue(any("whole number" in e for e in self.errors(config)))
        for value in [0, -1, 0.5, True]:
            with self.subTest(interval=value):
                config = copy.deepcopy(self.config)
                config["review"]["due_every_sessions"][0] = value
                self.assertTrue(any("positive whole numbers" in e for e in self.errors(config)))

    def test_presentation_rejects_missing_or_invalid_timing(self) -> None:
        for key, value in [("fade_seconds", 0), ("flash_seconds", -1),
                           ("audible_at_ratio", 0), ("audible_at_ratio", 1)]:
            with self.subTest(key=key, value=value):
                config = copy.deepcopy(self.config)
                config["presentation"][key] = value
                self.assertTrue(self.errors(config))
        del self.config["presentation"]
        self.assertTrue(any("missing key 'presentation'" in e for e in self.errors(self.config)))

    def test_keep_bubble_and_version_are_explicit(self) -> None:
        self.config["modes"]["wizard"]["keep_bubble"] = "true"
        self.assertTrue(any("keep_bubble" in e for e in self.errors(self.config)))
        self.config["version"] = 1
        self.assertTrue(any("version 2" in e for e in self.errors(self.config)))


if __name__ == "__main__":
    unittest.main()
