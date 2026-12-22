"""8051 disassembler for the EC code inside G614JVAS.334.
Usage: python3 ec_dis.py G614JVAS.334 START-END [START-END ...]   (hex offsets inside the EC code)"""
import sys
d=open(sys.argv[1],'rb').read(); B=0x60dc9; E=d[B:B+0x3a000]
def mk():
    T={}
    def s(o,m,n): T[o]=(m,n)
    alu={0x20:'ADD A,',0x30:'ADDC A,',0x40:'ORL A,',0x50:'ANL A,',0x60:'XRL A,',0x90:'SUBB A,',0xE0:'MOV A,'}
    for b,m in alu.items():
        if b!=0xE0: s(b+4,m+'#%i',2)
        s(b+5,m+'%d',2)
        for i in(0,1): s(b+6+i,m+'@R%d'%i,1)
        for i in range(8): s(b+8+i,m+'R%d'%i,1)
    for b,m in((0,'INC'),(0x10,'DEC')):
        s(b+4,m+' A',1); s(b+5,m+' %d',2)
        for i in(0,1): s(b+6+i,m+' @R%d'%i,1)
        for i in range(8): s(b+8+i,m+' R%d'%i,1)
    s(0,'NOP',1);s(2,'LJMP %a',3);s(3,'RR A',1);s(0x10,'JBC %b,%r',3);s(0x12,'LCALL %a',3);s(0x13,'RRC A',1)
    s(0x20,'JB %b,%r',3);s(0x22,'RET',1);s(0x23,'RL A',1);s(0x30,'JNB %b,%r',3);s(0x32,'RETI',1);s(0x33,'RLC A',1)
    s(0x40,'JC %r',2);s(0x50,'JNC %r',2);s(0x60,'JZ %r',2);s(0x70,'JNZ %r',2);s(0x80,'SJMP %r',2)
    s(0x42,'ORL %d,A',2);s(0x43,'ORL %d,#%i',3);s(0x52,'ANL %d,A',2);s(0x53,'ANL %d,#%i',3);s(0x62,'XRL %d,A',2);s(0x63,'XRL %d,#%i',3)
    s(0x72,'ORL C,%b',2);s(0x73,'JMP @A+DPTR',1);s(0x74,'MOV A,#%i',2);s(0x75,'MOV %d,#%i',3);s(0x82,'ANL C,%b',2);s(0x83,'MOVC A,@A+PC',1);s(0x84,'DIV AB',1);s(0x85,'MOV2 %d<-%d',3)
    s(0x90,'MOV DPTR,#%w',3);s(0x92,'MOV %b,C',2);s(0x93,'MOVC A,@A+DPTR',1);s(0xA0,'ORL C,/%b',2);s(0xA2,'MOV C,%b',2);s(0xA3,'INC DPTR',1);s(0xA4,'MUL AB',1);s(0xA5,'DB A5',1)
    s(0xB0,'ANL C,/%b',2);s(0xB2,'CPL %b',2);s(0xB3,'CPL C',1);s(0xB4,'CJNE A,#%i,%r',3);s(0xB5,'CJNE A,%d,%r',3)
    s(0xC0,'PUSH %d',2);s(0xC2,'CLR %b',2);s(0xC3,'CLR C',1);s(0xC4,'SWAP A',1);s(0xC5,'XCH A,%d',2);s(0xD0,'POP %d',2);s(0xD2,'SETB %b',2);s(0xD3,'SETB C',1);s(0xD4,'DA A',1);s(0xD5,'DJNZ %d,%r',3)
    s(0xE0,'MOVX A,@DPTR',1);s(0xF0,'MOVX @DPTR,A',1);s(0xE4,'CLR A',1);s(0xF4,'CPL A',1);s(0xF5,'MOV %d,A',2)
    for i in(0,1):
        for o,m,n in((0x76,'MOV @R%d,#%%i',2),(0x86,'MOV %%d,@R%d',2),(0xA6,'MOV @R%d,%%d',2),(0xB6,'CJNE @R%d,#%%i,%%r',3),(0xC6,'XCH A,@R%d',1),(0xD6,'XCHD A,@R%d',1),(0xE2,'MOVX A,@R%d',1),(0xF2,'MOVX @R%d,A',1),(0xF6,'MOV @R%d,A',1)): s(o+i,(m%i).replace('%%','%'),n)
    for i in range(8):
        for o,m,n in((0x78,'MOV R%d,#%%i',2),(0x88,'MOV %%d,R%d',2),(0xA8,'MOV R%d,%%d',2),(0xB8,'CJNE R%d,#%%i,%%r',3),(0xC8,'XCH A,R%d',1),(0xD8,'DJNZ R%d,%%r',2),(0xF8,'MOV R%d,A',1)): s(o+i,m%i,n)
        s(0x01+0x20*i,'AJMP %j',2); s(0x11+0x20*i,'ACALL %j',2)
    return T
T=mk()
def dis(o,end):
    while o<end:
        c=E[o]; m,n=T.get(c,('?',1)); a=list(E[o+1:o+n]); r=''; i=0; out=''
        while i<len(m):
            if m[i]=='%':
                k=m[i+1]; i+=2
                if k in 'w': out+='%02X%02X'%(a.pop(0),a.pop(0))
                elif k=='a': out+='%02X%02X'%(a.pop(0),a.pop(0))
                elif k=='r': x=a.pop(0); out+='>%05X'%(o+n+(x-256 if x>127 else x))
                elif k=='j': out+='%04X'%(((o+2)&0xF800)|((c>>5)<<8)|a.pop(0))
                else: out+='%02X'%a.pop(0)
            else: out+=m[i]; i+=1
        yield o,n,out; o+=n
if __name__=='__main__':
    for s in sys.argv[2:]:
        a,b=[int(x,16) for x in s.split('-')]; print('-----',s)
        L=[f'{o:05X} {t}' for o,n,t in dis(a,b)]; print(' ; '.join(L))
