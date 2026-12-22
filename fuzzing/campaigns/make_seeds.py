#!/usr/bin/env python3
"""Generate a few small, valid uncompressed SWF files as fuzzing seeds.
A real campaign seeds from a corpus of real-world files; these just give
AFL a structurally valid starting point so early mutations reach the parser."""
import struct, sys, os

def swf(tags: bytes, version=6):
    body = b'\x00' + struct.pack('<H', 0x0c00) + struct.pack('<H', 1) + tags  # RECT(nbits=0)+rate+frames
    return b'FWS' + bytes([version]) + struct.pack('<I', 8 + len(body)) + body

def tag(code, data=b''):
    if len(data) < 0x3f:
        return struct.pack('<H', (code << 6) | len(data)) + data
    return struct.pack('<H', (code << 6) | 0x3f) + struct.pack('<I', len(data)) + data

seeds = {
    'empty.swf':      swf(tag(0)),
    'setbg.swf':      swf(tag(9, b'\xff\x00\x00') + tag(0)),
    'showframe.swf':  swf(tag(9, b'\x30\x40\x50') + tag(1) + tag(0)),
    'protect.swf':    swf(tag(24) + tag(9, b'\x10\x20\x30') + tag(0)),
    'jpegtables.swf': swf(tag(8, b'\xff\xd8\xff\xd9') + tag(0)),
}
out = sys.argv[1] if len(sys.argv) > 1 else 'seeds'
os.makedirs(out, exist_ok=True)
for name, data in seeds.items():
    open(os.path.join(out, name), 'wb').write(data)
print(f"wrote {len(seeds)} seeds to {out}/")
