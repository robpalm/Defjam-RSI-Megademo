"""Validate the original source masks and exact sword-band coverage."""
from pathlib import Path
import struct
import unittest
ROOT=Path(__file__).resolve().parents[1]
DATA=(ROOT/'assets/recovered/megademo-data.bin').read_bytes()
BASE=0x28000

def word(a): return struct.unpack_from('>H',DATA,a-BASE)[0]
def long(a): return struct.unpack_from('>I',DATA,a-BASE)[0]

class SwordDrawTests(unittest.TestCase):
    def test_artwork_is_already_masked(self):
        for a in [0x4daea,0x4db18]+list(range(0x4d9a8,0x4daea,46)):
            width,height=word(a+10),word(a+12)
            row=word(a+14)//8
            plane=row*word(a+16)
            art,mask=long(a+18),long(a+22)
            for i in range(5):
                for y in range(height):
                    for x in range(width//16):
                        b=word(art+i*plane+y*row+x*2)
                        m=word(mask+y*row+x*2)
                        self.assertEqual(b & ~m,0)

    def test_sword_bands_contain_all_opaque_pixels(self):
        bands=([(0,200,2,2)],[(0,78,2,2),(78,88,0,6),(88,103,2,2),
                              (103,174,1,4),(174,200,3,2)])
        for mask,table in zip((0x56cc0,0x57620),bands):
            self.assertEqual(sum(end-start for start,end,_,_ in table),200)
            self.assertLess(sum((end-start)*width for start,end,_,width in table),1200)
            for y in range(200):
                for x in range(6):
                    if word(mask+y*12+x*2):
                        self.assertTrue(any(start<=y<end and first<=x<first+width
                                            for start,end,first,width in table))

if __name__=='__main__':unittest.main()
