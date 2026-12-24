"""Fade every color MOVE without altering timing or artwork."""
from pathlib import Path
import re
import struct
import unittest

ROOT=Path(__file__).resolve().parents[1]
class FinalVisualFadeTests(unittest.TestCase):
    def test_all_closing_palette_words(self):
        image=(ROOT/'assets/recovered/megademo-data.bin').read_bytes()
        expected=[]
        for off in range(0xbe,0x212,4):
            reg,value=struct.unpack_from('>HH',image,off)
            if 0x180<=reg<=0x1be and reg%2==0:
                expected.append(off+2)
        source=(ROOT/'src/experiments/final-visual-fade.i').read_text()
        offsets=[int(n,16) for n in re.findall(r'\$([a-fA-F0-9]+)',source.split('FinalVisualColorOffsets:')[-1])]
        self.assertEqual(len(expected),31)
        self.assertEqual(offsets,expected)

    def test_linear_nibble_fade(self):
        for nibble in range(16):
            levels=[(nibble*gain+64)//128 for gain in range(128,-1,-1)]
            self.assertEqual(levels[0],nibble)
            self.assertEqual(levels[-1],0)
            self.assertTrue(all(b<=a for a,b in zip(levels,levels[1:])))

if __name__=='__main__': unittest.main()
