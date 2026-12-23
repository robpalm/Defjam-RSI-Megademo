"""Checks for the Megademo source-lift/compatibility bank."""
import importlib.util
import json
from pathlib import Path
import struct
import unittest
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('megademo',ROOT/'tools/analyze-megademo.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class MegademoTests(unittest.TestCase):
    def test_patch_validation(self):
        image=b'abcdef'
        patch={'image_sha256':m.sha(image),'patched_image_sha256':m.sha(b'abXXef'),
               'patches':[{'offset':2,'before':'6364','after':'5858'}]}
        self.assertEqual(m.apply_patches(image,patch),b'abXXef')
        patch['patches'][0]['before']='0000'
        with self.assertRaises(ValueError): m.apply_patches(image,patch)
    def test_rle_marker(self):
        self.assertEqual(m.unpack_rle(b'a\x5e\0\x5e\x03z',8),b'a^zzzzzz')
        with self.assertRaises(ValueError):m.unpack_rle(b'\x5e',1)
        with self.assertRaises(ValueError):m.unpack_rle(b'\x5e\x05a',2)
    def test_checked_pack(self):
        image=bytes([0,1,2,3])*(m.IMAGE_BYTES//4)
        p=m.pack(image)
        self.assertEqual(p[:4],b'MEGA')
        self.assertEqual(struct.unpack_from('>I',p,4)[0],len(image))
        self.assertEqual(struct.unpack_from('>I',p,8)[0],(0x10203*(len(image)//4))&0xffffffff)
        self.assertEqual(p[12:],image)
    def test_relocation_table_bounds_and_patch_layout(self):
        manifest=json.loads((ROOT/'analysis/relocations.json').read_text())
        for field,width in [('long_offsets',4),('high_offsets',2),('graphics_offsets',4),
                            ('random_offsets',4),('silent_offsets',4)]:
            offsets=manifest[field]
            self.assertEqual(len(offsets),len(set(offsets)))
            self.assertTrue(all(0<=x<=m.IMAGE_BYTES-width and x%2==0 for x in offsets))
        last=0
        for p in manifest['patches']:
            self.assertGreaterEqual(p['offset'],last)
            self.assertEqual(len(p['before']),len(p['after']))
            last=p['offset']+len(bytes.fromhex(p['before']))
            self.assertLessEqual(last,m.IMAGE_BYTES)
    def test_active_source_build(self):
        local=ROOT.parent.parent/'tools/bin/vasmm68k_mot'
        vasm=str(local) if local.is_file() else shutil.which('vasmm68k_mot')
        if not vasm:self.skipTest('vasm not installed')
        with tempfile.TemporaryDirectory() as tmp:
            out=Path(tmp)/'effects.raw'
            subprocess.run([vasm,'-Fbin','-m68000','-no-opt','-o',str(out),'src/effects.s'],
                           cwd=ROOT,check=True,capture_output=True)
            data=out.read_bytes()
        manifest=json.loads((ROOT/'analysis/relocations.json').read_text())
        self.assertEqual(m.sha(data),m.PAYLOAD_SHA)
        patched=m.apply_patches(data,manifest)
        self.assertEqual(m.sha(patched),manifest['patched_image_sha256'])
        # Signed clipping and the five-plane sword buffer layout with hidden rows.
        word=lambda a:struct.unpack_from('>H',patched,a-0x28000)[0]
        long=lambda a:struct.unpack_from('>I',patched,a-0x28000)[0]
        self.assertEqual(word(0x4d600),0xc3fc)
        for a in (0x4d2ec,0x4d670,0x4d6e6,0x4d742,0x4d7be):
            self.assertEqual(word(a),0x2680)
        self.assertEqual(long(0x4d010),0x65b00)
        self.assertEqual(long(0x4d014),0x71b80)
        self.assertEqual(long(0x4d99e),0x71b80)
        self.assertEqual(word(0x4d998),616)
        self.assertEqual(word(0x4d9a4),616)
        for i in range(5):
            self.assertEqual(word(0x4d1a6+8*i+6),(0x65b00+i*0x2680)&0xffff)
        # The seven fragment paths must fit including rows below the display.
        for k, path in enumerate(range(0x50000, 0x50e00, 0x200)):
            width,height=struct.unpack_from('>HH',data,0x4d9a8+k*46-0x28000+10)
            for i in range(128):
                x,y=struct.unpack_from('>HH',data,path-0x28000+i*4)
                if x==0x1234: break
                end=(y+height-1)*40+(x//16)*2+width//8
                self.assertLessEqual(end,0x2680)
        self.assertLessEqual(201*40,0x2680)
        self.assertEqual(0x65b00+5*0x2680,0x71b80)
        self.assertLessEqual(0x71b80+5*0x2680,manifest['base']+manifest['arena_bytes'])
    def test_archive_decode(self):
        xdftool=shutil.which('xdftool')
        meta=json.loads((ROOT/'demo.json').read_text())
        path=ROOT/meta['original']['path']
        if not path.is_file() or not xdftool:self.skipTest('archive or xdftool unavailable')
        self.assertEqual(m.sha(path.read_bytes()),m.ADF_SHA)
        with tempfile.TemporaryDirectory() as tmp:
            hunk=Path(tmp)/'demo.hunk'
            subprocess.run([xdftool,str(path),'read','1',str(hunk)],check=True,capture_output=True)
            stage,image=m.decode(hunk.read_bytes())
        self.assertEqual(m.sha(stage),m.STAGE1_SHA)
        self.assertEqual(m.sha(image),m.PAYLOAD_SHA)
        self.assertEqual(m.sha(path.read_bytes()),m.ADF_SHA)

if __name__=='__main__':unittest.main()
