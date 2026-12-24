"""Director's Cut holds the original transition animation for three seconds."""
import importlib.util
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('megademo', ROOT/'tools/analyze-megademo.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class IntertitleTests(unittest.TestCase):
    def test_only_countdown_changes(self):
        # The original MOVE.W #350,$4B896 opcode and surrounding bytes.
        offset = 0x4B82A - 0x28000
        before = bytearray(m.IMAGE_BYTES)
        before[offset:offset+8] = bytes.fromhex('33fc015e0004b896')
        after = m.shorten_intertitle(before)
        self.assertEqual(len(after), len(before))
        self.assertEqual(after[:offset+2], before[:offset+2])
        self.assertEqual(after[offset+4:], before[offset+4:])
        self.assertEqual(struct.unpack_from('>H', after, offset+2)[0], 150)
        self.assertEqual(struct.unpack_from('>H', before, offset+2)[0], 350)
        self.assertEqual(150/50, 3)

    def test_wrong_input_rejected(self):
        with self.assertRaises(ValueError):
            m.shorten_intertitle(bytes(m.IMAGE_BYTES))
