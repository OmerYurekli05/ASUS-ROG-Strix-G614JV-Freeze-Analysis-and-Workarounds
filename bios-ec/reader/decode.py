#!/usr/bin/env python3
"""Explains saved EC reads. Usage: python3 decode.py ec-*.txt"""
import re, sys
from datetime import datetime, timedelta
def read_dump(f):
    m = {}
    for s in open(f):
        x = re.search(r'ec_log_reader: ([0-9A-Fa-f]{2}) ([0-9A-Fa-f]{2}) ((?:[0-9a-f]{2} ?){16})\s*$', s)
        if x:
            t = int(x[1] + x[2], 16)
            for i, b in enumerate(x[3].split()): m[t + i] = int(b, 16)
    return m
previous = None
for f in sys.argv[1:]:
    m = read_dump(f); n = lambda a, k=4: int.from_bytes(bytes(m[a + i] for i in range(k)), 'big')
    print('==', f.split('/')[-1])
    try:
        if bytes(m[0x8D00 + i] for i in range(16)) != b'%asus ec logger%': print('  log signature not found'); continue
        pos = n(0x8D15); ms = n(0x8D51)
        try: t = datetime(m[0x8D63] | m[0x8D64] << 8, *(m[0x8D65 + i] for i in range(5))); read_at = (t + timedelta(milliseconds=ms)).strftime('%H:%M:%S')
        except ValueError: t = read_at = 'unreadable'
        print(f'  Boot time (set by the BIOS): {t}   time of reading: about {read_at} (the EC clock can lag by about 4%)')
        print(f'  Write position: {pos} (range 1024-65535)')
        print(f'  Charge fault counter: cause 2 = {m[0x8D2E]}, cause 3 = {m[0x8D2F]}')
        print(f'  Last fault code field: {" ".join("%02x" % m[0x8D38 + i] for i in range(4))}')
        if previous is not None:
            print(f'  Written since the previous read: {(pos - previous) % (65536 - 1024)} bytes')
        previous = pos
    except KeyError as e: print('  missing line:', hex(e.args[0]))
