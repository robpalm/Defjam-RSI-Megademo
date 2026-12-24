"""Experimental 3:2 resampling of Fenzie's seven recorded mouse paths.

The source image and reviewed compatibility hash remain unchanged. Transform
only the runtime copy, after compatibility patches. Coordinates remain whole
pixels; offline smoothing/interpolation costs no additional 68000 work.
"""
import math
import struct

BASE = 0x28000
PATHS = tuple(range(0x50000, 0x50e00, 0x200))


def read_path(bank, address):
    start = address - BASE
    result = []
    for i in range(127):
        x, y = struct.unpack_from('>HH', bank, start + i * 4)
        if x == 0x1234:
            return result
        result.append((x, y))
    raise ValueError(f'No end marker in path {address:#x}')


def resample(points):
    """Low-pass the recorded anchors, then interpolate with a clamped cubic.

    Keep original endpoints and clamp local extrema so no hidden fragment
    pops above the bottom or moves outside its recorded coordinate bounds.
    """
    anchors = [tuple(map(float, points[0]))]
    for i in range(1, len(points) - 1):
        v = tuple((points[i-1][j] + 2*points[i][j] + points[i+1][j])/4
                  for j in range(2))
        if points[i][1] >= 201:
            v = (v[0], float(points[i][1]))
        anchors.append(v)
    anchors.append(tuple(map(float, points[-1])))
    n = math.ceil((len(points)-1)*1.5) + 1
    result = []
    for i in range(n):
        t = i*(len(points)-1)/(n-1)
        k = min(int(t),len(points)-2)
        u = t-k
        p0,p1,p2,p3 = (anchors[max(0,k-1)], anchors[k], anchors[k+1],
                        anchors[min(len(points)-1,k+2)])
        values = []
        for a,b,c,d in zip(p0,p1,p2,p3):
            v = .5*((2*b)+(-a+c)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u*u*u)
            v = min(max(v,min(b,c)),max(b,c))
            values.append(round(v))
        result.append(tuple(values))
    result[0],result[-1] = points[0],points[-1]
    return result


def smooth_stone_paths(bank):
    out = bytearray(bank)
    for address in PATHS:
        start = address - BASE
        if out[start-4:start] != bytes.fromhex('00001234'):
            raise ValueError(f'Missing reverse path guard at {address:#x}')
        points = resample(read_path(bank,address))
        if not len(points) < 127:
            raise ValueError('Smoothed path does not fit its 512-byte slot')
        for i,(x,y) in enumerate(points):
            struct.pack_into('>HH',out,start+i*4,x,y)
        struct.pack_into('>HH',out,start+len(points)*4,0x1234,0)
        assert out[start-4:start] == bytes.fromhex('00001234')
    return bytes(out)
