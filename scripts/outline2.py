import sys, numpy as np
from PIL import Image, ImageDraw
N=int(sys.argv[1]); L=np.load(f'hyb{N}.npy'); H,W=L.shape
segs=[]
for y in range(H):
    up=L[y-1] if y>0 else np.zeros(W,bool); e=L[y]!=up; x=0
    while x<W:
        if e[x]:
            s=x
            while x<W and e[x]: x+=1
            segs.append((s,y,x,y))
        else: x+=1
for x in range(W):
    e=L[:,x]!=L[:,x-1]; y=0
    while y<H:
        if e[y]:
            s=y
            while y<H and e[y]: y+=1
            segs.append((x,s,x,y))
        else: y+=1
p=''.join(f'M{a} {b}{"H"+str(c) if b==d else "V"+str(d)}' for a,b,c,d in segs)
open(f'world-outline-continent{N}-islands256.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-0.5 -0.5 {W+1} {H+1}" width="4096" height="2048"><rect x="-10" y="-10" width="{W+20}" height="{H+20}" fill="#fff"/><path d="{p}" fill="none" stroke="#000" stroke-width="0.1" stroke-linecap="square"/></svg>')
S=24; im=Image.new('RGB',(W*S+1,H*S+1),'white'); dr=ImageDraw.Draw(im)
for a,b,c,d in segs: dr.line([a*S,b*S,c*S,d*S],fill='black',width=3)
im.save(f'world-outline-continent{N}-islands256.png'); im.resize((2000,1000)).save(f'hprev{N}.png')
