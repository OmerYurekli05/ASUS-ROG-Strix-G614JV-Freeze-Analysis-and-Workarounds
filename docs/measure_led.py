"""Measures when the red LED turns on and off in a video.
Usage: python3 measure_led.py video.mp4 FOLDER   (FOLDER/ts.txt holds the frame times)
The region and colour limits fit our own video only."""
import subprocess,numpy as np,sys
from scipy import ndimage as nd
V,S=sys.argv[1:3]; W,H=720,1280
ts=[float(x) for x in open(S+'/ts.txt') if x.strip()]
p=subprocess.Popen(['ffmpeg','-v','quiet','-i',V,'-vsync','0','-pix_fmt','rgb24','-f','rawvideo','-'],stdout=subprocess.PIPE)
n=0;o=[]
while True:
    b=p.stdout.read(W*H*3)
    if len(b)<W*H*3: break
    f=np.frombuffer(b,np.uint8).reshape(H,W,3).astype(int); y0=int(.555*H); g=f[y0:int(.68*H)]
    m=(g[...,0]>150)&(g[...,0]-g[...,1]>95)&(g[...,0]-g[...,2]>95)
    l,k=nd.label(m); a=0
    for i,s in enumerate(nd.find_objects(l)):
        h=s[0].stop-s[0].start;w=s[1].stop-s[1].start; c=(l[s]==i+1).sum()
        if 9<=h<=40 and w<=35 and h>=.8*w and c>a: a=c
    o.append((ts[min(n,len(ts)-1)],a)); n+=1
st=None;ed=[]
for t,a in o:
    q=a>=30
    if q!=st: ed.append((t,int(q),int(a))); st=q
print(' '.join(f'{t:.2f}:{q}({a})' for t,q,a in ed))
on=[t for t,q,a in ed if q]; print('seconds between flashes',[round(b-a,2) for a,b in zip(on,on[1:])])
