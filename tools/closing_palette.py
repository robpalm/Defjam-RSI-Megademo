"""One-step brightness lift of the closing page's two brown text colors.

The original Copper list switches COLOR01 by raster row to highlight the
center section of the text. Leave its raster timing, blue globe, sprites,
and all other palette registers untouched.
"""
import struct

BASE = 0x28000
# Address of Copper WAIT, expected WAIT and old/new 12-bit RGB.
BROWN_ROWS = (
    (0x2814E, 0x2A01, 0x510, 0x621),
    (0x28156, 0x6401, 0x830, 0x941),
    (0x2815E, 0x6C01, 0x830, 0x941),
    (0x28166, 0x7401, 0x510, 0x621),
)


def brighten_closing_palette(bank):
    """Raise each brown RGB component one hardware step; no CPU work."""
    out = bytearray(bank)
    for address, wait, original, brighter in BROWN_ROWS:
        offset = address - BASE
        expected = struct.pack(">4H", wait, 0xFFFE, 0x0182, original)
        if bank[offset:offset+8] != expected:
            raise ValueError(f"Unexpected closing Copper row at {address:#x}")
        struct.pack_into(">H", out, offset+6, brighter)
    return bytes(out)
