"""Protect closing text highlights and all unrelated image/timing data."""
from pathlib import Path
import struct
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from closing_palette import BASE, BROWN_ROWS, brighten_closing_palette


class ClosingPaletteTests(unittest.TestCase):
    def setUp(self):
        self.original = (ROOT / "assets/recovered/megademo-data.bin").read_bytes()

    def test_only_brown_copper_data_changes(self):
        brighter = brighten_closing_palette(self.original)
        self.assertEqual(len(brighter), len(self.original))
        allowed = {address - BASE + 6 + i
                   for address, _, _, _ in BROWN_ROWS for i in range(2)}
        changed = {i for i, (a, b) in enumerate(zip(self.original, brighter)) if a != b}
        self.assertEqual(changed, allowed)
        for address, row, old, new in BROWN_ROWS:
            self.assertEqual(struct.unpack_from(">4H", brighter, address - BASE),
                             (row, 0xFFFE, 0x0182, new))
            for shift in (0, 4, 8):
                self.assertEqual((new >> shift) & 15, ((old >> shift) & 15) + 1)

    def test_rejects_modified_copper_instruction(self):
        altered = bytearray(self.original)
        altered[0x2814E - BASE] ^= 1
        with self.assertRaises(ValueError):
            brighten_closing_palette(altered)

    def test_rejects_wrong_bank(self):
        with self.assertRaises(ValueError):
            brighten_closing_palette(bytes(0x48100))
