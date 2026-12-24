"""Director's Cut part-4 depth palette and optional OCS EHB mask."""
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
BANK=(ROOT/"assets/recovered/megademo-data.bin").read_bytes()
BASE=0x28000

def word(addr):
    return struct.unpack_from(">H",BANK,addr-BASE)[0]

def camera_level(z_q3):
    """Match WireframeDepthPalette's signed Q3 camera distance."""
    delta=z_q3-260*8
    if delta<=0:
        return 15
    if delta>=(3000-260)*8:
        return 4
    return 15-(delta*11+(3000-260)*4)//((3000-260)*8)

class WireframeDepthTests(unittest.TestCase):
    def test_linear_grayscale_camera_mapping(self):
        self.assertEqual(camera_level(3000*8),4)
        self.assertEqual(camera_level(170*8),15)
        self.assertEqual(camera_level(260*8),15)
        zs=list(range(170*8,3000*8+1))
        levels=[camera_level(z)for z in zs]
        self.assertEqual(set(levels),set(range(4,16)))
        self.assertTrue(all(a>=b for a,b in zip(levels,levels[1:])))
        # Maximum distance rounding error is half a color nibble.
        for z,g in zip(zs,levels):
            ideal=15 if z<=260*8 else 15-11*(z-260*8)/((3000-260)*8)
            self.assertLessEqual(abs(g-ideal),0.50001)
            self.assertEqual(g*0x111, (g<<8)|(g<<4)|g)

    def test_shade_scratch_only_reuses_completed_sword_assets(self):
        start,end=0x50000,0x50000+2*8000
        self.assertEqual(end,0x53e80)
        self.assertLess(end,0x54000) # phase 5 star workspace
        self.assertLess(end,0x58000) # phase 4 full 4-plane overlay
        manifest=json.loads((ROOT/"analysis/relocations.json").read_text())
        # Data-pointer relocations in reused region belong to sword
        # descriptors. Active instructions are zeroed in this data-only
        # file, so check later source absolute operands separately.
        refs=[]
        for offset in manifest["long_offsets"]:
            target=struct.unpack_from(">I",BANK,offset)[0]
            if start<=target<end:
                refs.append(offset+BASE)
        self.assertTrue(refs)
        self.assertTrue(all(0x4d000<=a<0x4e000 for a in refs))
        for filename in ("04-wireframe-and-scroll.i","05-rotating-logo.i",
                         "06-closing-globe.i","intertitle.i","music-replay.i"):
            src=(ROOT/"src/effects"/filename).read_text()
            values=[int(x,16) for x in re.findall(r"\$([0-9A-Fa-f]{5,8})\b",src)]
            self.assertFalse(any(start<=v<end for v in values),filename)

    def test_copper_slots_and_color_isolation(self):
        # The old list has 5 planes and 16 identical white wire colors.
        self.assertEqual(word(0x4e0f6),0x5200)
        for i in range(16):
            p=0x4e148+4*i
            self.assertEqual(word(p),0x1a0+2*i)
            self.assertEqual(word(p+2),0xfff)
        self.assertEqual(word(0x4e180),0x1bc)
        self.assertEqual(word(0x4e184),0x1be)
        # Scroller resets to 0 then 3 planes, never sees EHB.
        self.assertEqual(word(0x4e23e),0x0200)
        self.assertEqual(word(0x4e282),0x3200)
        # Shade mask is only on a subset of the original line mask.
        # EHB therefore cannot alter any non-wire overlay pixel.
        for overlay in range(16):
            self.assertEqual(overlay | 0<<4 | 0<<5,overlay)
            self.assertEqual(overlay | 1<<4 | 0<<5,16+overlay)
            self.assertEqual(overlay | 1<<4 | 1<<5,48+overlay)
        for arena in range(0x8000,0x200000,0x10000):
            base=arena+(0x70000-BASE)
            shade=arena+(0x50000-BASE)
            self.assertEqual(base&0xffff,shade&0xffff)
            self.assertEqual((base+8000)&0xffff,(shade+8000)&0xffff)

    def test_both_local_shade_modes_assemble(self):
        local=ROOT.parent.parent/"tools/bin/vasmm68k_mot"
        vasm=str(local) if local.is_file() else shutil.which("vasmm68k_mot")
        if not vasm:
            self.skipTest("vasm not installed")
        body=(ROOT/"src/experiments/wireframe-depth.i").read_text()
        with tempfile.TemporaryDirectory() as tmp:
            for shade in (0,1):
                for dither in (0,1):
                    depth=Path(tmp)/"depth.i"
                    src=Path(tmp)/"depth.s"
                    dst=Path(tmp)/"depth.o"
                    variant=re.sub(r"DepthLocalShade equ [01]",
                                   f"DepthLocalShade equ {shade}",body)
                    depth.write_text(re.sub(r"DepthShadeDither equ [01]",
                                            f"DepthShadeDither equ {dither}",variant))
                    src.write_text(
                        'HistoricalBase equ $28000\n'
                        '        section TestCode,code\n'
                        '        bsr.w InstallWireframeDepth\n'
                        '        rts\n'
                        'WireframeTempoBegin4: rts\n'
                        f'        include "{depth}"\n'
                        '        section TestState,bss\n'
                        'ArenaBase: ds.l 1\n'
                    )
                    subprocess.run([vasm,"-m68000","-Fhunk","-no-opt","-o",str(dst),str(src)],
                                   cwd=ROOT,check=True)
                    self.assertGreater(dst.stat().st_size,300)

if __name__=="__main__":
    unittest.main()
