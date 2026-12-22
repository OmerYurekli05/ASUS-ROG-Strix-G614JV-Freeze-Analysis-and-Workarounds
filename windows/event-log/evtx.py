"""Small read-only EVTX parser. read(file) -> (record_id, time_utc, event_id, provider, values)"""
import struct, re
from datetime import datetime, timedelta, timezone
ft = lambda v: datetime(1601,1,1,tzinfo=timezone.utc)+timedelta(microseconds=v//10)
def value(t,b):
    try:
        if t==1: return b.decode('utf-16le','replace').rstrip('\0')
        if t in(4,6,8,10,20,21): return int.from_bytes(b,'little')
        if t in(3,5,7,9): return int.from_bytes(b,'little',signed=True)
        if t==13: return bool(int.from_bytes(b,'little'))
        if t==17: return ft(int.from_bytes(b,'little'))
        if t==18: return datetime(*struct.unpack('<8H',b)[:2],struct.unpack('<8H',b)[3],*struct.unpack('<8H',b)[4:7])
    except Exception: pass
    return b
def template(ch,p,end):
    """p: position of the 0x0c token -> (template offset, [(type, raw, position)])"""
    if ch[p]!=0x0c: return None
    t=struct.unpack_from('<I',ch,p+6)[0]; q=p+10
    if t==q: q+=24+struct.unpack_from('<I',ch,q+20)[0]
    n=struct.unpack_from('<I',ch,q)[0]; q+=4
    if n>400: return None
    d=[struct.unpack_from('<HB',ch,q+4*i) for i in range(n)]; q+=4*n; o=[]
    for s,ty in d: o.append((ty,ch[q:q+s],q)); q+=s
    return t,o
def names(ch,t):
    n=struct.unpack_from('<I',ch,t+20)[0]; return ch[t+24:t+24+n]
def read(f):
    D=open(f,'rb').read()
    for c in range(4096,len(D)-65535,65536):
        ch=D[c:c+65536]
        if ch[:8]!=b'ElfChnk\0': continue
        end=struct.unpack_from('<I',ch,48)[0]; p=512
        while p<min(end,65500) and ch[p:p+4]==b'**\0\0':
            sz,rid,tm=struct.unpack_from('<IQQ',ch,p+4)
            if sz<28: break
            try:
                r=template(ch,p+28,p+sz)
                if r:
                    t,v=r; no=None
                    if len(v)>3 and v[3][0]==6: no=value(6,v[3][1])
                    text=names(ch,t).decode('utf-16le','ignore')+names(ch,t)[1:].decode('utf-16le','ignore')
                    m=re.search(r'(Microsoft-Windows-[\w-]+|EventLog|Service Control Manager|nvlddmkm)',text); s=m[1] if m else ''
                    if not s:
                        s=next((value(1,b) for ty,b,_ in v if ty==1 and len(b)>6),'')
                    ic=[]
                    for ty,b,q in v:
                        if ty==0x21 and b:
                            k=q+4 if ch[q]==0x0f else q
                            x=template(ch,k,p+sz)
                            if x: ic=[value(a,b2) for a,b2,_ in x[1]]
                    yield rid,ft(tm),no,s,ic or [value(a,b) for a,b,_ in v[14:]]
            except (struct.error,IndexError): pass
            p+=sz
