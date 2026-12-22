# Decodes Keil C51 switch tables (LCALL 613C); bank 3 = offset 0x18000
# Usage: python3 switch_tables.py ADDRESS [ADDRESS ...]
d=open('G614JVAS.334','rb').read()[0x60dc9:0x60dc9+0x3a000]
import sys
def tab(a):
    r=[]
    while True:
        t=d[a]<<8|d[a+1]
        if t==0: r.append(('default',hex((d[a+2]<<8|d[a+3])+0x18000))); break
        r.append((hex(d[a+2]),hex(t+0x18000))); a+=3
    return r
for x in sys.argv[1:]: a=int(x,16); assert d[a:a+3]==b'\x12\x61\x3c',d[a:a+3].hex(); print(x,tab(a+3))
