#!/usr/bin/env python3
"""Verify/extract the 1988 disk and build the reviewed Megademo runtime bank."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ADF_SHA = 'a6f0731cc1806987ff339579293a6b1257f2b310cbbbaad6b4441ae078bf62f3'
HUNK_SHA = 'f393427cdb304d99a44b86bf87a3c35df1c31c39043ddf6b43757dea173ee04c'
STAGE1_SHA = '831285690f1bafbd0f4f9ac05e56303a69ba4d5489616de7857bd4aaf2cf06c0'
PAYLOAD_SHA = '354b746336f1ff21e7bfbb185b5f5bd7048eacc311b16f8dc025fb1bd8bd1b3c'
IMAGE_BYTES=0x48100

def sha(data):
    return hashlib.sha256(data).hexdigest()

def verified(data, expected):
    if sha(data) != expected:
        raise ValueError(f'Unexpected SHA-256: {sha(data)}, wanted {expected}')
    return data

def unpack_backwards(data, size):
    if not 0 < size <= 0x60000 or len(data) % 4:
        raise ValueError("invalid input or output size")
    cursor = len(data)
    pos = size
    result = bytearray(size)

    def word():
        nonlocal cursor
        cursor -= 4
        if cursor < 0:
            raise ValueError("truncated bitstream")
        return struct.unpack_from(">I", data, cursor)[0]

    buffer = word()

    def bit():
        nonlocal buffer
        carry = buffer & 1
        buffer >>= 1
        if not buffer:
            value = word()
            carry = value & 1
            buffer = (value >> 1) | 0x80000000
        return carry

    def bits(count):
        value = 0
        for _ in range(count):
            value = (value << 1) | bit()
        return value

    while pos:
        distance = None
        if not bit():
            if not bit():
                count = bits(3) + 1
            else:
                count, distance = 2, bits(8)
        else:
            kind = bits(2)
            if kind == 3:
                count = bits(7) + 9
            elif kind == 2:
                count, distance = bits(8) + 5, bits(9)
            else:
                count, distance = kind + 3, bits(9)
        if count > pos:
            raise ValueError("output underflow")
        for _ in range(count):
            pos -= 1
            if distance is None:
                result[pos] = bits(8)
            elif not 0 < distance < size-pos:
                raise ValueError("invalid back-reference")
            else:
                result[pos] = result[pos+distance]
    if cursor:
        raise ValueError("unused input words")
    return bytes(result)

def unpack_rle(data, size):
    if not 0 <= size <= 0x60000:
        raise ValueError("invalid output size")
    pos = 0
    result = bytearray()
    while pos < len(data):
        value = data[pos]
        pos += 1
        count = 1
        if value == 0x5e:
            if pos == len(data):
                raise ValueError("truncated RLE escape")
            n = data[pos]
            pos += 1
            if n:
                if pos == len(data):
                    raise ValueError("truncated RLE run")
                value = data[pos]
                pos += 1
                count = n + 3
        if len(result) + count > size:
            raise ValueError("RLE output overflow")
        result.extend(bytes([value])*count)
    if len(result) != size:
        raise ValueError("unexpected RLE output length")
    return bytes(result)


def decode(hunk):
    verified(hunk,HUNK_SHA)
    end=0x108+0x1f39c
    size=struct.unpack_from('>I',hunk,end-4)[0]
    if size != 184670: raise ValueError('Invalid first-stage length')
    stage1=unpack_backwards(hunk[0x108:end-4],size)
    verified(stage1,STAGE1_SHA)
    payload=unpack_rle(stage1,IMAGE_BYTES)
    return stage1,verified(payload,PAYLOAD_SHA)

def apply_patches(image, manifest):
    verified(image,manifest['image_sha256'])
    bank=bytearray(image)
    last_end=0
    for patch in manifest['patches']:
        offset=patch['offset']; old=bytes.fromhex(patch['before']); new=bytes.fromhex(patch['after'])
        if offset < last_end or len(old)!=len(new) or bank[offset:offset+len(old)] != old:
            raise ValueError('Invalid or overlapping patch at '+hex(offset))
        bank[offset:offset+len(new)]=new
        last_end=offset+len(old)
    return verified(bytes(bank),manifest['patched_image_sha256'])

def center_lettering(bank):
    """Retain the eleven 32-pixel glyphs and their 352-pixel overscan.
    Fetch 16 pixels earlier and delay both playfields four pixels; shift
    the display window by the resulting -12 pixels. Full-overscan output
    can then show both ends without shrinking the original art."""
    out = bytearray(bank)
    for address, original, centered in (
        (0x4C138, 0x0000, 0x0044),  # BPLCON1: both playfields
        (0x4C178, 0x1971, 0x1965),  # DIWSTRT
        (0x4C17C, 0x28D1, 0x28C5),  # DIWSTOP
        (0x4C180, 0x0030, 0x0028),  # DDFSTRT
        (0x4C184, 0x00D8, 0x00D0),  # DDFSTOP
    ):
        offset = address - 0x28000
        if struct.unpack_from('>H', bank, offset)[0] != original:
            raise ValueError(f"Unexpected original lettering Copper word at {address:#x}")
        struct.pack_into('>H', out, offset, centered)
    return bytes(out)


def shorten_intertitle(bank):
    """Director's Cut: keep the original animation and music, but hold 150
    instead of 350 PAL frames (three rather than seven seconds)."""
    offset = 0x4B82A - 0x28000
    original = bytes.fromhex("33fc015e0004b896")
    if bank[offset:offset+len(original)] != original:
        raise ValueError("Unexpected original intertitle countdown")
    out = bytearray(bank)
    struct.pack_into('>H', out, offset+2, 150)
    return bytes(out)


def shorten_sword_intro(bank):
    """Halve the original still-logo wait, keeping both motion scripts and
    the later pause between the outward and return sequences unchanged."""
    offset = 0x4D084 - 0x28000
    original = bytes.fromhex("103c00ff323c07d0")
    if bank[offset:offset+len(original)] != original:
        raise ValueError("Unexpected original sword intro countdown")
    out = bytearray(bank)
    struct.pack_into('>H', out, offset+2, 128)
    return bytes(out)


def pack(bank):
    if len(bank)!=IMAGE_BYTES: raise ValueError('Unexpected bank size')
    checksum=sum(word[0] for word in struct.iter_unpack('>I', bank)) & 0xffffffff
    return b'MEGA'+struct.pack('>II',len(bank),checksum)+bank

def prepare(root=ROOT):
    manifest=json.loads((root/'analysis/relocations.json').read_text())
    (root/'build').mkdir(exist_ok=True)
    local=root.parent.parent/'tools/bin/vasmm68k_mot'
    vasm=os.environ.get('VASM',str(local) if local.is_file() else 'vasmm68k_mot')
    # Assemble the actual named 68000 effect routines, plus data gaps.
    # The complete verified image hash keeps relocation/patch offsets honest.
    with tempfile.TemporaryDirectory(dir=root/'build') as tmp:
        image_path=Path(tmp)/'effects.raw'
        subprocess.run([vasm,'-Fbin','-m68000','-no-opt','-o',str(image_path),
                        'src/effects.s'],cwd=root,check=True)
        image=verified(image_path.read_bytes(),PAYLOAD_SHA)
    from stone_paths import smooth_stone_paths
    from closing_palette import brighten_closing_palette
    bank=apply_patches(image,manifest)
    bank=smooth_stone_paths(bank)
    bank=shorten_intertitle(bank)
    bank=center_lettering(bank)
    bank=shorten_sword_intro(bank)
    bank=brighten_closing_palette(bank)
    data=pack(bank)
    (root/'build/megademo.dat').write_bytes(data)
    return data

def original(root=ROOT,xdftool='xdftool',save_build=False):
    meta=json.loads((root/'demo.json').read_text())
    path=(root/meta['original']['path']).resolve()
    if path.parent!=(root/'original').resolve(): raise ValueError('Original path must stay under original/')
    data=verified(path.read_bytes(),ADF_SHA)
    with tempfile.TemporaryDirectory() as tmp:
        exe=Path(tmp)/'megademo.hunk'
        subprocess.run([xdftool,str(path),'read','1',str(exe)],check=True)
        hunk=verified(exe.read_bytes(),HUNK_SHA)
    stage1,payload=decode(hunk)
    out=root/'analysis/generated'
    out.mkdir(parents=True,exist_ok=True)
    for name,value in [('megademo.hunk',hunk),('stage1.raw',stage1),('payload.raw',payload)]:
        (out/name).write_bytes(value)
    report={'adf_sha256':ADF_SHA,'hunk_sha256':HUNK_SHA,'stage1_sha256':STAGE1_SHA,
            'payload_sha256':PAYLOAD_SHA,'loader':'Tetragon variant, RLE $5e',
            'load_address':0x28000,'entry':0x4b000,'size':len(payload),'disk_member':'1'}
    (out/'megademo.json').write_text(json.dumps(report,indent=2)+'\n')
    if save_build:
        (root/'build').mkdir(exist_ok=True)
        (root/'build/Defjam-RSI-Megademo-original.adf').write_bytes(data)
    return payload

def adf(executable,ctl,xdftool):
    exe=executable.resolve(strict=True)
    resource=exe.with_name('megademo.dat')
    data=resource.read_bytes()
    if data!=prepare(): raise ValueError('Unexpected resource pack')
    dest=exe.with_name(exe.name+'.adf')
    with tempfile.TemporaryDirectory(dir=exe.parent) as tmp:
        target=Path(tmp)/'refined.adf'
        subprocess.run([ctl,'exe2adf',str(exe),'--boot','--out',str(target)],check=True)
        subprocess.run([xdftool,str(target),'write',str(resource),'megademo.dat'],check=True)
        check=Path(tmp)/'megademo.dat'
        subprocess.run([xdftool,str(target),'read','megademo.dat',str(check)],check=True)
        if check.read_bytes()!=data: raise ValueError('ADF resource verification failed')
        os.replace(target,dest)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepare-refined',action='store_true')
    parser.add_argument('--original-adf',action='store_true')
    parser.add_argument('--make-refined-adf',type=Path)
    parser.add_argument('--copperline-ctl',default=os.environ.get('COPPERLINE_CTL','copperline-ctl'))
    parser.add_argument('--xdftool',default=os.environ.get('XDFTOOL','xdftool'))
    args=parser.parse_args()
    if args.prepare_refined: prepare()
    elif args.make_refined_adf: adf(args.make_refined_adf,args.copperline_ctl,args.xdftool)
    else: original(ROOT,args.xdftool,args.original_adf)

if __name__=='__main__': main()
