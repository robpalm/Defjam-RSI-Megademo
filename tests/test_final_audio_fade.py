"""Final fade affects existing replay volume only, preserving song material."""
from pathlib import Path
import collections
import struct
import unittest

ROOT=Path(__file__).resolve().parents[1]
BANK=(ROOT/"assets/recovered/megademo-data.bin").read_bytes()
BASE=0x28000

class FinalAudioFadeTests(unittest.TestCase):
    def test_exact_replay_write_sites(self):
        replay=(ROOT/"src/effects/music-replay.i").read_text()
        for addr in [0x4B344,0x4B360,0x4B598,0x4B5B0]:
            self.assertRegex(replay, rf"A{addr:X}: MOVE.W +18\(A6\),8\(A5\) ; 3b6e00120008")
        self.assertRegex(replay, r"A4B66A: MOVE.B +3\(A6\),8\(A5\) ; 1b6e00030008")

    def test_module_requires_cxx_and_no_volume_modulation(self):
        module=BANK[0x30000-BASE:]
        orders=module[0x1d8:0x1d8+module[0x1d6]]
        effects=collections.Counter()
        for p in set(orders):
            pattern=module[0x258+p*1024:0x258+(p+1)*1024]
            for i in range(0,1024,4):
                effects[pattern[i+2]&15]+=1
                if pattern[i+2]&15==12:
                    self.assertLessEqual(pattern[i+3],64)
        self.assertEqual(set(effects),{0,12})
        self.assertGreater(effects[12],0)
        for i in range(15):
            self.assertLessEqual(struct.unpack_from(">H",module,0xc+(i+1)*30+2)[0],64)

    def test_gain_exact_endpoints_monotone_no_overflow(self):
        for vol in range(65):
            values=[(vol*remaining+64)>>7 for remaining in range(128,-1,-1)]
            self.assertEqual((values[0],values[-1]),(vol,0))
            self.assertEqual(values,sorted(values,reverse=True))
            self.assertLess(vol*128+64,65536)
            self.assertTrue(all(0<=v<=64 for v in values))
        self.assertEqual((64*64+64)>>7,32)
        self.assertEqual(len(values)-1,128)

    def test_paula_channel_shadow_indices(self):
        self.assertEqual([((a&65535)-0xf0a0)>>3 for a in range(0xdff0a0,0xdff0e0,16)],[0,2,4,6])
