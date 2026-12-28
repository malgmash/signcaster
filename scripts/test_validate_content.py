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


class StoreValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.catalogs = {
            mode: json.loads((validator.CONTENT / "store" / f"{mode}_catalog.json").read_text())
            for mode in ("qb", "wizard")
        }

    def errors(self) -> list[str]:
        report = validator.Report()
        def load_catalog(path, _report):
            return self.catalogs[path.stem.removesuffix("_catalog")]
        with patch.object(validator, "load", side_effect=load_catalog):
            validator.validate_store(report, {"group_1", "group_2", "group_3", "group_4"})
        return report.errors

    def test_shipped_cosmetics_are_valid(self) -> None:
        self.assertEqual(self.errors(), [])

    def test_gameplay_fields_are_rejected_at_any_depth(self) -> None:
        item = self.catalogs["qb"]["items"][6]
        for key in validator.GAMEPLAY_KEYS:
            with self.subTest(key=key):
                item[key] = 1
                self.assertTrue(any("cosmetic only" in e for e in self.errors()))
                del item[key]
                item["extra"] = [{"nested": {key: 1}}]
                self.assertTrue(any("cosmetic only" in e for e in self.errors()))
                del item["extra"]

    def test_prices_and_free_defaults_are_checked(self) -> None:
        item = self.catalogs["qb"]["items"][6]
        for price in [-1, 1.5, True]:
            item["price"] = price
            self.assertTrue(any("price must" in e for e in self.errors()))
        item["price"] = 0
        item["unlock"] = {"type": "stars", "stars": 30}
        self.assertTrue(any("free starting" in e for e in self.errors()))

    def test_level_unlocks_cannot_cross_modes(self) -> None:
        self.catalogs["qb"]["items"][6]["unlock"] = {"type": "level", "level_id": "wizard.group_1.1"}
        self.assertTrue(any("catalog's mode" in e for e in self.errors()))


class DailyValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = validator.CONTENT / "config"
        self.daily = json.loads((folder / "daily.json").read_text(encoding="utf-8"))
        self.difficulty = json.loads((folder / "difficulty.json").read_text(encoding="utf-8"))

    def errors(self, daily: object) -> list[str]:
        report = validator.Report()
        with patch.object(validator, "load", side_effect=[daily, self.difficulty]):
            validator.validate_daily(report)
        return report.errors

    def test_shipped_daily_is_valid(self) -> None:
        self.assertEqual(self.errors(self.daily), [])

    def test_daily_count_and_version_must_be_valid_integers(self) -> None:
        for count in [0, -1, True, 2.5, 13]:
            with self.subTest(count=count):
                daily = copy.deepcopy(self.daily)
                daily["challenges"] = count
                self.assertTrue(self.errors(daily))
        self.daily["version"] = True
        self.assertTrue(self.errors(self.daily))

    def test_daily_base_cannot_be_missing_cross_mode_or_boss(self) -> None:
        for base in ["qb.group_9.1", "wizard.group_1.1", "qb.group_1.4", None]:
            with self.subTest(base=base):
                self.daily["base_level"]["qb"] = base
                self.assertTrue(self.errors(self.daily))

    def test_daily_root_and_base_types_are_checked(self) -> None:
        for daily in [None, [], {"version": 1, "challenges": 3, "base_level": []}]:
            self.assertTrue(self.errors(daily))

    def test_freeze_interval_cannot_be_zero_or_fractional(self) -> None:
        original = validator.load
        economy = json.loads((validator.CONTENT / "config/economy.json").read_text(encoding="utf-8"))
        for invalid in [0, -1, True, 1.5]:
            economy["streak_freeze_every_days"] = invalid
            report = validator.Report()

            def patched_load(path, rep):
                return economy if path.name == "economy.json" else original(path, rep)

            with patch.object(validator, "load", side_effect=patched_load):
                validator.validate_simple_config(report)
            self.assertTrue(report.errors)


if __name__ == "__main__":
    unittest.main()
