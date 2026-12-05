import json, sys, numpy as np
from PIL import Image, ImageDraw
N=int(sys.argv[1]); D=json.load(open(f'rects{N}.json')); W,H=D['W'],D['H']
L=np.zeros((H,W),bool)
for x,y,w,h in D['r']: L[y:y+h,x:x+w]=True
segs=[]
# horizontal edges at y (between row y-1 and y); skip bottom map edge (south pole)
for y in range(H):
    up=L[y-1] if y>0 else np.zeros(W,bool)
    e=L[y]!=up; x=0
    while x<W:
        if e[x]:
            s=x
            while x<W and e[x]: x+=1
            segs.append((s,y,x,y))
        else: x+=1
# vertical edges at x (between col x-1 and x), wrapping across the antimeridian
for x in range(W):
    e=L[:,x]!=L[:,x-1]; y=0
    while y<H:
        if e[y]:
            s=y
            while y<H and e[y]: y+=1
            segs.append((x,s,x,y))
        else: y+=1
p=''.join(f'M{a} {b}{"H"+str(c) if b==d else "V"+str(d)}' for a,b,c,d in segs)
sw=W/2048*0.8
open(f'world-outline-{N}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-W/500} {-W/500} {W*1.004} {H+W*0.004}" width="4096" height="2048"><rect x="-10" y="-10" width="{W+20}" height="{H+20}" fill="#fff"/><path d="{p}" fill="none" stroke="#000" stroke-width="{sw:.4f}" stroke-linecap="square"/></svg>')
S=6144//W; im=Image.new('RGB',(W*S+1,H*S+1),'white'); dr=ImageDraw.Draw(im)
for a,b,c,d in segs: dr.line([a*S,b*S,c*S,d*S],fill='black',width=3)
im.save(f'world-outline-{N}.png'); im.resize((2000,1000)).save(f'oprev{N}.png')
print(N,len(segs))
