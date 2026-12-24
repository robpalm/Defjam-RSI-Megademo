"""Experimental fixed-point geometry and orbit tests (only on feature branch)."""
import importlib.util
import math
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("precision", ROOT / "tools/precision.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

BASE = 0x28000
BANK = (ROOT / "assets/recovered/megademo-data.bin").read_bytes()


def words(a, n):
    return struct.unpack_from(">" + str(n) + "h", BANK, a - BASE)


def points(a, n):
    raw = words(a, n * 3)
    return list(zip(raw[::3], raw[1::3], raw[2::3]))


def legacy(v, angles, trig):
    x, y, z = v
    X, Y, Z = angles
    y, z = (y*trig[X+90]+z*trig[X]) >> 8, (-y*trig[X]+z*trig[X+90]) >> 8
    x, z = (x*trig[Y+90]-z*trig[Y]) >> 8, (x*trig[Y]+z*trig[Y+90]) >> 8
    x, y = (x*trig[Z+90]+y*trig[Z]) >> 8, (-x*trig[Z]+y*trig[Z+90]) >> 8
    return x, y, z


def ideal(v, angles, distance):
    x, y, z = v
    X, Y, Z = map(math.radians, angles)
    y, z = y*math.cos(X)+z*math.sin(X), -y*math.sin(X)+z*math.cos(X)
    x, z = x*math.cos(Y)-z*math.sin(Y), x*math.sin(Y)+z*math.cos(Y)
    x, y = x*math.cos(Z)+y*math.sin(Z), -x*math.sin(Z)+y*math.cos(Z)
    return 200*x/(distance+z), 200*y/(distance+z)


class PrecisionTests(unittest.TestCase):
    def test_tables_reproducible_and_symmetric(self):
        self.assertEqual(m.TABLE_PATH.read_text(), m.render_tables())
        trig = m.trig_q15()
        self.assertEqual(len(trig), 450)
        self.assertEqual(max(trig), 32767)
        self.assertEqual(min(trig), -32767)
        self.assertEqual(trig[:90], trig[360:])
        self.assertTrue(all(trig[i] == -trig[i+180] for i in range(180)))
        for r in (124, 70):
            tab = m.orbit_offsets(r)
            self.assertEqual(len(tab), 360)
            self.assertEqual(min(tab), -r)
            self.assertEqual(max(tab), r)
            self.assertTrue(all(tab[i] == -tab[i+180] for i in range(180)))
            ideal_values = [r*math.cos(math.radians(i)) for i in range(360)]
            self.assertLessEqual(max(abs(x-y) for x, y in zip(tab, ideal_values)), 0.500001)
            old = [(r*c) >> 8 for c in words(0x495c8, 360)]
            self.assertLess(sum((x-y)**2 for x, y in zip(tab, ideal_values)),
                            sum((x-y)**2 for x, y in zip(old, ideal_values)))

    def test_retained_geometry_and_projection(self):
        trig = m.trig_q15()
        old_trig = words(0x4e6de, 450)
        self.assertEqual(old_trig, words(0x28534, 450))
        self.assertEqual(words(0x4ed74, 1), (3000,))
        self.assertEqual(words(0x288ea, 1), (150,))
        self.assertEqual(words(0x48b86, 2), (124, 70))
        mesh4 = points(0x4eaac, 60) + points(0x4ecee, 8)
        mesh6 = points(0x288ec, 72)
        # Camera approach and single-axis rotation. Allow one adjacent
        # frame in either direction to exercise the update order.
        states4 = {((0,0,0), max(170,d)) for d in range(3000,169,-25)}
        states4.add(((0,0,0),170))
        for i in range(46):
            for delta in (-1,0,1):
                states4.add((((i+delta)*8 % 360, 0, 0),170+2*i))
        # Entire scripted animation cycles at the steady distance, with
        # positive and negative integer angle increments.
        for addr in range(0x4edb8,0x4ee1e,6):
            speed = words(addr,3)
            for i in range(360):
                states4.add((tuple(i*k % 360 for k in speed),260))
        self.check_projection(mesh4, states4, 100, old_trig, trig, improvement=0.90)
        speed6 = words(0x288d0,3)
        self.assertEqual(speed6, (1,2,1))
        states6 = [(tuple(i*k % 360 for k in speed6),150) for i in range(360)]
        self.check_projection(mesh6, states6, 106, old_trig, trig, improvement=0.60)

    def check_projection(self, mesh, states, cy, old_trig, trig, improvement):
        err_old = err_new = 0.0
        for angles,d in states:
            matrix = m.rotation_matrix(angles, trig)
            self.assertLessEqual(max(abs(c) for row in matrix for c in row), 16386)
            for v in mesh:
                # Matrix products and doubling before SWAP fit signed 32 bits.
                for row in matrix:
                    total = sum(x*m.GEOMETRY_SCALE*c for x,c in zip(v,row))
                    self.assertLess(abs(total + 8192)*4, 1<<31)
                x,y,z = m.transform(v,matrix)
                denom = d*m.GEOMETRY_SCALE + z
                self.assertTrue(0 < denom <= 32767)
                p = (int(200*x/denom), int(200*y/denom))
                self.assertTrue(0 <= 160+p[0] < 320)
                self.assertTrue(0 <= cy+p[1] < 200)
                ox,oy,oz = legacy(v,angles,old_trig)
                old = (int(200*ox/(d+oz)),int(200*oy/(d+oz)))
                f = ideal(v,angles,d)
                err_old += sum((a-b)**2 for a,b in zip(old,f))
                err_new += sum((a-b)**2 for a,b in zip(p,f))
        self.assertLess(math.sqrt(err_new/err_old),improvement)

    def test_experimental_include_assembles_on_68000(self):
        local = ROOT.parent.parent/"tools/bin/vasmm68k_mot"
        vasm = str(local) if local.is_file() else shutil.which("vasmm68k_mot")
        if not vasm:
            self.skipTest("vasm not installed")
        # Deliberately independent of the full executable/other experiments.
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp)/"precision.s"
            dst = Path(tmp)/"precision.o"
            src.write_text(
                'HistoricalBase equ $28000\n'
                '        section TestCode,code\n'
                '        bsr.w InstallPreciseEffects\n'
                '        rts\n'
                '        include "src/experiments/precision.i"\n'
                '        section TestState,bss\n'
                'ArenaBase: ds.l 1\n'
            )
            subprocess.run([vasm,"-m68000","-Fhunk","-no-opt","-o",str(dst),str(src)],
                           cwd=ROOT,check=True)
            self.assertGreater(dst.stat().st_size, 2000)


if __name__ == "__main__":
    unittest.main()
