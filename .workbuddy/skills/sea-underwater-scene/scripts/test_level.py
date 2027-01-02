"""Run with python3 -B test_level.py. All generated files stay in temporary folders."""
import csv
import io
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import check_road_debris as debris
import level


class DebrisTest(unittest.TestCase):
    def measure(self, *spans):
        parts = [SimpleNamespace(name=n, paint=False) for n in debris.STRUCTURE]
        parts.append(SimpleNamespace(name="stripe", paint=True))
        for left, right in spans:
            poly = [(left, -.15), (right, -.15), (right, .15), (left, .15)]
            parts.append(SimpleNamespace(name="fragment", paint=False, poly=poly))
        return debris.measure(parts)

    def test_empty_and_asymmetric(self):
        self.assertEqual(self.measure(), (0, 0, 1))
        self.assertAlmostEqual(self.measure((-.5, -.1), (.3, .6))[2], .2)

    def test_clutter(self):
        with self.assertRaisesRegex(ValueError, "超过 3 块"):
            self.measure(*[(.3, .4)] * 4)
        with self.assertRaisesRegex(ValueError, "投影"):
            self.measure(*[(.08, .78)] * 3)

    def test_clear_band(self):
        with self.assertRaisesRegex(ValueError, "中心线"):
            self.measure((-.45, .45))
        with self.assertRaisesRegex(ValueError, "留白"):
            self.measure((-.3, -.1), (.21, .4))


class LevelTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def cli(self, *args, ok=True):
        output = io.StringIO()
        with patch("sys.argv", ["level.py", *map(str, args)]), redirect_stdout(output), redirect_stderr(output):
            try:
                level.main()
                code = 0
            except SystemExit as exc:
                code = exc.code
        self.assertEqual(code, 0 if ok else 1, output.getvalue())

    def test_chart(self):
        zones = ["H"] + [f"{d}{n}" for d in ("N", "E", "S", "W", "NE", "SE", "SW", "NW")
                         for n in range(1, 5 if len(d) == 1 else 4)]
        for zone in zones:
            with self.subTest(zone=zone):
                dest = self.root / zone
                self.cli("init", zone.lower(), dest)
                scene = "sunroom_region" if zone == "H" else "offshore/" + zone.lower()
                card = (dest / "level.md").read_text(encoding="utf-8")
                self.assertIn(scene + ".tscn", card)
                self.assertIn("| 04b 残块与留白 |", card)
                ids = (dest / "buildings.txt").read_text(encoding="utf-8").splitlines()
                with (dest / "damage.csv").open(encoding="utf-8-sig", newline="") as file:
                    rows = list(csv.reader(file))
                self.assertEqual(rows[0], level.FIELDS)
                self.assertEqual([row[0] for row in rows[1:]], ids)
                if zone in ("W1", "S1", "E1", "N1"):
                    self.assertTrue(ids)
                self.cli("check", dest, ok=False)

    def test_init_refuses_bad_id_and_overwrite(self):
        dest = self.root / "work"
        self.cli("init", "W99", dest, ok=False)
        self.assertFalse(dest.exists())
        self.cli("init", "W1", dest)
        card = dest / "level.md"
        card.write_bytes(b"my edits")
        self.cli("init", "S1", dest, ok=False)
        self.assertEqual(card.read_bytes(), b"my edits")

    @staticmethod
    def row(key="A", structure="2", glass="4", panes="8", reason="", proof="proof.txt"):
        return [key, "10", structure, panes, glass, "东角切面，砖块落在墙脚", reason, proof]

    def check(self, *rows, ids=("A",), header=level.FIELDS, ok=False):
        (self.root / "buildings.txt").write_text("\n".join(ids), encoding="utf-8")
        (self.root / "proof.txt").write_bytes(b"test evidence")
        with (self.root / "damage.csv").open("w", encoding="utf-8-sig", newline="") as file:
            csv.writer(file).writerows([header, *rows])
        self.cli("check", self.root, ok=ok)

    def test_inclusive_percentages(self):
        self.check(self.row("A", "1.5", "2.4"), self.row("B", "3", "6.4"), ids=("A", "B"), ok=True)
        for structure, glass in [("1.49999999999999999", "4"), ("3.0000001", "4"),
                                 ("2", "2.3999999"), ("2", "6.4000001")]:
            with self.subTest(structure=structure, glass=glass):
                self.check(self.row("A", structure, glass))

    def test_district_average_cannot_hide_one_failure(self):
        for row in [self.row(structure="1.4"), self.row(glass="6.5")]:
            self.check(row, self.row("B"), ids=("A", "B"))

    def test_coverage(self):
        row = self.row()
        self.check(row, header=level.FIELDS[::-1])
        self.check(row[:-1])
        self.check(row, ids=())
        self.check(row, ids=("A", "B"))
        self.check(row, ids=("A", "A"))
        self.check(row, row)
        self.check(row, self.row("B"))

    def test_measurements_and_evidence(self):
        for column in (0, 1, 2, 3, 4, 5, 7):
            row = self.row()
            row[column] = " "
            self.check(row)
        for value in ("NaN", "Infinity", "-1", "0", "15", "abc"):
            with self.subTest(value=value):
                self.check(self.row(structure=value))
                self.check(self.row(panes=value))
        (self.root / "empty").touch()
        for name in ("empty", "missing", "."):
            self.check(self.row(proof=name))

    def test_glassless_requires_zero_pair_and_reason(self):
        self.check(self.row(glass="0", panes="0", reason="原型为露天车棚"), ok=True)
        self.check(self.row(glass="0", panes="0"))
        self.check(self.row(glass="2", panes="0", reason="原型为露天车棚"))
        self.check(self.row(reason="原型为露天车棚"))


if __name__ == "__main__":
    unittest.main()
