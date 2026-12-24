"""Preserve original sword motion and reduce only the first still-logo wait."""
import importlib.util
from pathlib import Path
import struct
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('megademo', ROOT/'tools/analyze-megademo.py')
m=importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class SwordIntroTests(unittest.TestCase):
    def test_only_intro_countdown_changes(self):
        off=0x4D084-0x28000
        before=bytearray(m.IMAGE_BYTES)
        before[off:off+8]=bytes.fromhex('103c00ff323c07d0')
        after=m.shorten_sword_intro(before)
        self.assertEqual(len(after),len(before))
        self.assertEqual(after[:off+2],before[:off+2])
        self.assertEqual(after[off+4:],before[off+4:])
        self.assertEqual(struct.unpack_from('>H',after,off+2)[0],128)

    def test_wrong_input_rejected(self):
        with self.assertRaises(ValueError):
            m.shorten_sword_intro(bytes(m.IMAGE_BYTES))
