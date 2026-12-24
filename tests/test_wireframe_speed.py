"""Director's Cut exact projection and duplicate-edge checks."""
from collections import Counter
import importlib.util
from pathlib import Path
import math
import shutil
import struct
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]

def load(name):
    spec=importlib.util.spec_from_file_location(name,ROOT/"tools"/(name+".py"))
    mod=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

m=load("wireframe_speed")
precision=load("precision")
BANK=m.BANK_PATH.read_bytes()

class WireframeSpeedTests(unittest.TestCase):
    def test_exact_reciprocal_full_operand_domain(self):
        # Actual coordinate magnitude is < 920 (Q3). Exhaust 0..1024 for
        # every denominator generated, and both signs for known boundary
        # cases. Negative sign is restored after identical abs arithmetic.
        cases=0
        corrected=0
        for d in range(m.RECIP_MIN,m.RECIP_MAX4+1):
            R=m.reciprocal(d)
            self.assertTrue(0 < R <= 16384)
            for n in range(1025):
                p=n*R
                q=p>>16
                if (p&65535)+n>=65536 and (q+1)*d<=200*n:
                    q+=1
                    corrected+=1
                expected=200*n//d
                if q!=expected:
                    self.fail(f"reciprocal quotient mismatch: n={n}, d={d}")
                cases+=1
        self.assertGreater(cases,2_000_000)
        self.assertGreater(corrected,0)
        for d in (800,801,999,1164,1200,1600,2080,2999,3000,3001,24000):
            for x in (-1024,-920,-321,-1,0,1,321,920,1024):
                self.assertEqual(m.project_recip(x,d),m.project_exact(x,d))
        # Early part 4 camera approach is deliberately outside table range.
        for d in range(3001,24001,17):
            for x in (-920,-9,0,9,920):
                self.assertEqual(m.project_recip(x,d),m.project_exact(x,d))
        # Globe table is shorter, with an explicit range guard.
        for d in (799,800,1599,1600,1601,3000):
            self.assertEqual(m.project_recip(-400,d,m.RECIP_MAX6),
                             m.project_exact(-400,d))

    def test_scratch_does_not_overlap_phase_display_or_intertitle(self):
        self.assertGreaterEqual(m.RECIP_START,0x79000)
        size4=2*(m.RECIP_MAX4-m.RECIP_MIN+1)
        size6=2*(m.RECIP_MAX6-m.RECIP_MIN+1)
        self.assertEqual(m.RECIP_START+size4,0x7D132)
        self.assertEqual(m.RECIP_START+size6,0x7C642)
        self.assertLessEqual(m.RECIP_START+size4,m.ARENA_END)
        # Intertitle builds header and tail around 9*4*5 8-byte
        # Copper entries. It may still be visible before phase setup.
        offset=0x4B8A2-m.BASE
        def count_longs(offset):
            n=0
            while struct.unpack_from(">I",BANK,offset+4*n)[0]!=0:
                n+=1
            return n
        header=count_longs(offset)
        tail=count_longs(offset+4*(header+1))
        intertitle_end=0x7A000+4*(header+tail)+9*4*5*8
        self.assertLess(intertitle_end,m.RECIP_START)
        # The line renderer receives the same high pointer word as its
        # historical immediate relocation, for all congruent arenas.
        for base in range(0x8000,0x200000,0x10000):
            self.assertEqual((base+(0x70000-m.BASE))>>16,
                             7+((base-m.BASE)>>16))

    def test_unique_globe_edge_coverage(self):
        old=m.globe_edges(BANK)
        new=m.unique_edges(BANK)
        self.assertEqual(len(old),308)
        self.assertEqual(len(new),154)
        counts=Counter(tuple(sorted(edge)) for edge in old)
        self.assertEqual(set(counts),set(new))
        self.assertEqual(set(counts.values()),{2})
        self.assertEqual(m.EDGE_PATH.read_text(),m.render_edges(BANK))
        vertices=[struct.unpack_from(">3h",BANK,0x288ec-m.BASE+6*i)
                  for i in range(72)]
        trig=precision.trig_q15()
        vertical=0
        # Validate all 360 scripted poses, including lines whose distinct
        # 3D endpoints project to a vertical or zero-length segment.
        for i in range(360):
            matrix=precision.rotation_matrix((i,2*i%360,i),trig)
            xy=[]
            for v in vertices:
                x,y,z=precision.transform(v,matrix)
                den=1200+z
                xy.append((160+m.project_recip(x,den,m.RECIP_MAX6),
                           106+m.project_recip(y,den,m.RECIP_MAX6)))
            old_segments={m.canonical_segment(xy[a],xy[b]) for a,b in old}
            new_segments={m.canonical_segment(xy[a],xy[b]) for a,b in new}
            self.assertEqual(old_segments,new_segments)
            for a,b in old:
                if xy[a][0]==xy[b][0]:
                    vertical+=1
                    self.assertEqual(m.raster_segment(xy[a],xy[b]),
                                     m.raster_segment(xy[b],xy[a]))
            # Check union of inclusive pixels at a spread of representative
            # poses in addition to the stronger input equality above.
            if i%15==0:
                old_pixels=set().union(*(m.raster_segment(xy[a],xy[b]) for a,b in old))
                new_pixels=set().union(*(m.raster_segment(xy[a],xy[b]) for a,b in new))
                self.assertEqual(old_pixels,new_pixels)
        self.assertGreater(vertical,0)

    def test_include_assembles_on_68000(self):
        local=ROOT.parent.parent/"tools/bin/vasmm68k_mot"
        vasm=str(local) if local.is_file() else shutil.which("vasmm68k_mot")
        if not vasm:
            self.skipTest("vasm not installed")
        with tempfile.TemporaryDirectory() as tmp:
            src=Path(tmp)/"wireframe.s"
            dst=Path(tmp)/"wireframe.o"
            src.write_text(
                'HistoricalBase equ $28000\n'
                '        section TestCode,code\n'
                '        bsr.w InstallWireframeSpeed\n'
                '        rts\n'
                '        include "src/experiments/wireframe-speed.i"\n'
                '        section TestState,bss\n'
                'ArenaBase: ds.l 1\n'
            )
            subprocess.run([vasm,"-m68000","-Fhunk","-no-opt","-o",str(dst),str(src)],
                           cwd=ROOT,check=True)
            self.assertGreater(dst.stat().st_size,800)

if __name__=="__main__":
    unittest.main()
