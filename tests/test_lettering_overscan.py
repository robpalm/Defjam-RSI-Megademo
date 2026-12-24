"""Center the original 352-pixel hardware overscan without resampling artwork."""
import importlib.util
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('megademo', ROOT/'tools/analyze-megademo.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

BASE = 0x28000
class LetteringOverscanTests(unittest.TestCase):
    def test_only_copper_values_change(self):
        before = (ROOT/'assets/recovered/megademo-data.bin').read_bytes()
        after = m.center_lettering(before)
        self.assertEqual(len(after), len(before))
        words = {0x4C138: 0x44, 0x4C178: 0x1965, 0x4C17C: 0x28C5,
                 0x4C180: 0x28, 0x4C184: 0xD0}
        for address, value in words.items():
            self.assertEqual(struct.unpack_from('>H', after, address-BASE)[0], value)
        allowed = {address-BASE+i for address in words for i in range(2)}
        self.assertTrue(all(i in allowed for i, (a, b) in enumerate(zip(before, after)) if a != b))
        # Fetch still 22 words / 44 bytes per line; 352 pixels.
        self.assertEqual(((words[0x4C184]-words[0x4C180])//8+1)*16, 352)
        start = words[0x4C178]&0xff
        stop = (words[0x4C17C]&0xff)+256
        self.assertEqual(stop-start, 352)

    def test_wrong_input_rejected(self):
        with self.assertRaises(ValueError):
            m.center_lettering(bytes(m.IMAGE_BYTES))
