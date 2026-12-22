# Finds code that loads a RAM address into DPTR. Usage: python3 refs.py 86E2 [ADDRESS ...]
import re,sys,importlib.util
sys.argv=['x','G614JVAS.334']+sys.argv[1:]
sp=importlib.util.spec_from_file_location('ec_dis','ec_dis.py'); m=importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
for a in sys.argv[2:]:
    for h in re.finditer(b'\x90'+re.escape(bytes.fromhex(a)),m.E):
        o=h.start(); print(a,f'{o:05X}:',' ; '.join(t for _,_,t in list(m.dis(o,o+26))[:11]))
