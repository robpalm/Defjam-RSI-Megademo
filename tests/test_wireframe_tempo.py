"""Fixed wall-clock wireframe timing, interpolation and 68000 assembly."""
from pathlib import Path
import importlib.util
import math
import shutil
import struct
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location("precision",ROOT/"tools/precision.py")
precision=importlib.util.module_from_spec(spec)
spec.loader.exec_module(precision)
BANK=(ROOT/"assets/recovered/megademo-data.bin").read_bytes()
BASE=0x28000


def interp_table(scale):
    trig=precision.trig_q15()
    out=[]
    for i,a in enumerate(trig):
        b=trig[i+1] if i+1<len(trig) else 32767
        out.append(a)
        if scale==2:
            out.append((a+b+1)>>1)
        elif scale==3:
            delta=b-a
            q=(abs(delta)+1)//3
            q=-q if delta<0 else q
            out.extend((a+q,b-q))
        else:
            raise ValueError("unsupported scale")
    return out


def matrix_scaled(angles,scale,table):
    quarter=90*scale
    X,Y,Z=angles
    sx,cx=table[X],table[X+quarter]
    sy,cy=table[Y],table[Y+quarter]
    sz,cz=table[Z],table[Z+quarter]
    cols=[]
    for j in range(3):
        x,y,z=(16384 if i==j else 0 for i in range(3))
        rnd=precision.rounded_shift
        y,z=rnd(y*cx+z*sx,15),rnd(-y*sx+z*cx,15)
        x,z=rnd(x*cy-z*sy,15),rnd(x*sy+z*cy,15)
        x,y=rnd(x*cz+y*sz,15),rnd(-x*sz+y*cz,15)
        cols.append((x,y,z))
    return tuple(zip(*cols))


def midpoint(old,new):
    delta=new-old
    if delta>180:
        delta-=360
    if delta<-180:
        delta+=360
    return (2*old+delta)%720


def signed_div(n,d):
    q=abs(n)//d
    return -q if n<0 else q


def project(vertex,mat,d,cy):
    x,y,z=precision.transform(vertex,mat)
    return 160+signed_div(200*x,d+z),cy+signed_div(200*y,d+z),d+z


def words(addr,n):
    return struct.unpack_from(">"+str(n)+"h",BANK,addr-BASE)


def points(addr,n):
    vals=words(addr,n*3)
    return list(zip(vals[::3],vals[1::3],vals[2::3]))


class WireframeTempoTests(unittest.TestCase):
    def test_interpolation_exact_at_old_samples_and_bounded(self):
        old=precision.trig_q15()
        for scale,start,end in ((2,0x7d132,0x7d83a),(3,0x7c642,0x7d0ce)):
            table=interp_table(scale)
            self.assertEqual(len(table),450*scale)
            self.assertEqual(table[::scale],list(old))
            self.assertEqual(start+2*len(table),end)
            self.assertLessEqual(end,0x7dc00)
            self.assertLessEqual(max(abs(v) for v in table),32767)
            # Linear interpolation of a smooth 1-degree Q15 sine is
            # within a tiny handful of coefficient units of true sine.
            self.assertLess(max(abs(v-32768*math.sin(math.radians(i/scale)))
                                for i,v in enumerate(table)),3)
            for i in range(360):
                angles=(i,2*i%360,i)
                self.assertEqual(matrix_scaled(tuple(a*scale for a in angles),
                                               scale,table),
                                 precision.rotation_matrix(angles,old))

    def test_globe_pal_clock_and_all_subdegree_poses(self):
        table=interp_table(3)
        globe=points(0x288ec,72)
        # 25Hz rendering: every second frame, elapsed-based phase remains
        # exact (rather than 1 degree per update => 50% speed increase).
        phase=3
        last=65534
        for elapsed in (2,2,1,3,2,6,2):
            now=(last+elapsed)&65535
            phase=(phase+((now-last)&65535))%1080
            last=now
        self.assertEqual(phase,(3+18)%1080)
        # All 1080 third-degree poses fit the same bitmap, and every
        # original 3-frame integer pose has *exactly* its prior matrix.
        for phase in range(1080):
            mat=matrix_scaled((phase,2*phase%1080,phase),3,table)
            for v in globe:
                x,y,d=project(v,mat,1200,106)
                self.assertTrue(0<=x<320 and 0<=y<200 and 0<d<=32767)
        for old_step in range(360):
            phase=(3+3*old_step)%1080
            expected=(1+old_step)%360
            self.assertEqual((phase,2*phase%1080,phase),
                             tuple(3*a for a in (expected,2*expected%360,expected)))

    def test_wireframe_midpoints_and_exact_planar_projection(self):
        table=interp_table(2)
        mesh=points(0x4eaac,60)+points(0x4ecee,8)
        self.assertTrue(all(v[2]==0 for v in mesh[:60]))
        self.assertEqual(midpoint(359,0),719)
        self.assertEqual(midpoint(0,359),719)
        self.assertEqual(midpoint(356,0),716)
        self.assertEqual(midpoint(0,355),715)
        # Scripted steady rotations (at camera distance 260) and all
        # half-steps between them. Conservative near-camera state pairs
        # include either adjacent X-axis update order.
        states=set()
        for a in range(0x4edb8,0x4ee1e,6):
            speed=words(a,3)
            for i in range(360):
                old=tuple(i*k%360 for k in speed)
                new=tuple((i+1)*k%360 for k in speed)
                states.add((tuple(midpoint(a,b) for a,b in zip(old,new)),260*8))
        for i in range(45):
            for delta in (-1,0,1):
                old=(8*(i+delta)%360,0,0)
                new=(8*(i+delta+1)%360,0,0)
                states.add((tuple(midpoint(a,b) for a,b in zip(old,new)),
                            (170+2*i)*8+8))
        # Camera approach uses the exact midpoint in Q3 and doesn't alter
        # the historical full-step endpoints.
        for d in range(3000,169,-25):
            new=max(170,d-25)
            old_q,new_q=d*8,new*8
            middle=old_q+((new_q-old_q)>>1)
            self.assertEqual(middle,(old_q+new_q)//2)
            states.add(((0,0,0),middle))
        for angles,d in states:
            mat=matrix_scaled(angles,2,table)
            for v in mesh:
                if v[2]==0:
                    planar=tuple(precision.rounded_shift(8*(v[0]*row[0]+v[1]*row[1]),14)
                                 for row in mat)
                    self.assertEqual(planar,precision.transform(v,mat))
                x,y,den=project(v,mat,d,100)
                self.assertTrue(0<=x<320 and 0<=y<200 and 0<den<=32767,
                                (angles,d,v,x,y,den))

    def test_both_68000_include_variants_assemble(self):
        local=ROOT.parent.parent/"tools/bin/vasmm68k_mot"
        vasm=str(local) if local.is_file() else shutil.which("vasmm68k_mot")
        if not vasm:
            self.skipTest("vasm not installed")
        body=(ROOT/"src/experiments/wireframe-tempo.i").read_text()
        with tempfile.TemporaryDirectory() as tmp:
            for merged in (0,1):
                tempo=Path(tmp)/"tempo.i"
                src=Path(tmp)/"tempo.s"
                dst=Path(tmp)/"tempo.o"
                # Also works when the checked-in default is fallback.
                import re
                tempo.write_text(re.sub(r"WireframePart4Merged equ [01]",
                                        f"WireframePart4Merged equ {merged}",body))
                src.write_text(
                    'HistoricalBase equ $28000\nCIAA_PRA equ $bfe001\n'
                    '        section TestCode,code\n'
                    '        bsr.w InstallWireframeSpeed\n'
                    '        bsr.w InstallWireframeTempo\n'
                    '        rts\n'
                    '        include "src/experiments/wireframe-speed.i"\n'
                    f'        include "{tempo}"\n'
                    '        section TestState,bss\n'
                    'ArenaBase: ds.l 1\nRenderFrameCounter: ds.w 1\n'
                )
                subprocess.run([vasm,"-m68000","-Fhunk","-no-opt","-o",str(dst),str(src)],
                               cwd=ROOT,check=True)
                self.assertGreater(dst.stat().st_size,1200)

if __name__=="__main__":
    unittest.main()
