"""The Director's Cut resampling must keep the original layout safe."""
import importlib.util
import math
from pathlib import Path
import struct
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('stone_paths',ROOT/'tools/stone_paths.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)


class StonePathTests(unittest.TestCase):
    def test_smoothing_endpoints_speeds_and_memory_bounds(self):
        data=(ROOT/'assets/recovered/megademo-data.bin').read_bytes()
        smoothed=m.smooth_stone_paths(data)
        self.assertEqual(len(smoothed),len(data))
        self.assertEqual(smoothed[:m.PATHS[0]-m.BASE],data[:m.PATHS[0]-m.BASE])
        self.assertEqual(smoothed[m.PATHS[-1]-m.BASE+0x200:],data[m.PATHS[-1]-m.BASE+0x200:])
        for k,address in enumerate(m.PATHS):
            old=m.read_path(data,address)
            new=m.read_path(smoothed,address)
            self.assertEqual(new[0],old[0])
            self.assertEqual(new[-1],old[-1])
            self.assertGreater(len(new),len(old))
            self.assertLess(len(new),90)
            old_max=max(math.dist(a,b) for a,b in zip(old,old[1:]))
            new_max=max(math.dist(a,b) for a,b in zip(new,new[1:]))
            self.assertLess(new_max,old_max)
            width,height=struct.unpack_from('>HH',data,0x4d9a8+k*46-m.BASE+10)
            hidden=False
            for x,y in new:
                self.assertTrue(0<=x<320 and 0<=y<=202)
                self.assertLessEqual((y+height-1)*40+(x//16)*2+width//8,0x2680)
                if y>=201:hidden=True
                if hidden:self.assertGreaterEqual(y,201)
            self.assertTrue(hidden)
            self.assertEqual(smoothed[address-m.BASE-4:address-m.BASE],bytes.fromhex('00001234'))

    def test_sword_step_total(self):
        self.assertEqual(sum(-4 if step%3==0 else -3 for step in range(1,91)),-300)


if __name__=='__main__':unittest.main()
