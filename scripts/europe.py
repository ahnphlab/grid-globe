import json, sys, numpy as np
from collections import deque
from PIL import Image, ImageDraw
def load(N):
    L=np.zeros((N//2,N),bool)
    for x,y,w,h in json.load(open(f'rects{N}.json'))['r']: L[y:y+h,x:x+w]=True
    L[int((90+84)/180*(N//2)):,:]=True
    return L
def label(L):
    H,W=L.shape; lab=np.zeros(L.shape,int); n=0
    for sy in range(H):
      for sx in range(W):
        if L[sy,sx] and not lab[sy,sx]:
          n+=1; q=deque([(sy,sx)]); lab[sy,sx]=n
          while q:
            y,x=q.popleft()
            for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
              yy,xx=y+dy,(x+dx)%W
              if 0<=yy<H and L[yy,xx] and not lab[yy,xx]: lab[yy,xx]=n; q.append((yy,xx))
    return lab,n
def continents(L):
    H,W=L.shape; lab,n=label(L)
    seeds=[(20,5),(90,55),(-100,45),(-60,-10),(135,-25),(60,-78)]
    ids={lab[int((90-la)/180*H),int((lo+180)/360*W)] for lo,la in seeds}
    return np.isin(lab,list(ids))
up=lambda A,k:np.repeat(np.repeat(A,k,0),k,1)
L256,L512=load(256),load(512)
C256=continents(L256); I256=L256&~C256
C512=continents(L512); I512=L512&~C512
# Europe box (lon -28..50, lat 34..73), snapped to 5.625° grid so it aligns with every block size
def snap(v,s=5.625): return round(v/s)*s
lo0,lo1,la0,la1=snap(-28),snap(50),snap(33.75),snap(73.125)
x0,x1=int((lo0+180)/360*512),int((lo1+180)/360*512); y0,y1=int((90-la1)/180*256),int((90-la0)/180*256)
print('box',lo0,lo1,la0,la1)
for k in (2,4):
    Cc=C256.reshape(128//k,k,256//k,k).mean(axis=(1,3))>=0.5
    M=up(up(Cc,k)|I256,2)                       # existing map on a 512 grid
    box=np.zeros_like(M); box[y0:y1,x0:x1]=True
    # islands: 0.7° if the island's centre lies in the Europe box, else unchanged (1.4°)
    lab,n=label(I512); ys,xs=np.nonzero(lab); keep=np.zeros(n+1,bool)
    for i in range(1,n+1):
        m=lab==i; cy,cx=np.argwhere(m).mean(0); keep[i]=y0<=cy<y1 and x0<=cx<x1
    IE=keep[lab]&I512
    lab2,n2=label(up(I256,2)); keep2=np.zeros(n2+1,bool)
    for i in range(1,n2+1):
        cy,cx=np.argwhere(lab2==i).mean(0); keep2[i]=not(y0<=cy<y1 and x0<=cx<x1)
    IO=keep2[lab2]&up(I256,2)
    CONT=np.where(box,up(C256,2),up(up(Cc,k),2))
    ISL=IE|IO
    M=CONT|ISL
    uk=np.zeros_like(M); uk[int((90-61)/180*256):int((90-49.5)/180*256),int((180-11)/360*512):int((180+2.5)/360*512)]=True
    CON=CONT
    P=np.pad(CON,1); near=np.zeros_like(CON)
    near2=np.zeros_like(CON)
    for dy in(-2,-1,0,1,2):
        for dx in(-2,-1,0,1,2):
            sh=np.roll(P,(dy,dx),(0,1))[1:-1,1:-1]; near2|=sh
            if abs(dy)<=1 and abs(dx)<=1: near|=sh
    near=np.where(uk,near2,near)   # wider gap only for the Strait of Dover
    M[ISL&near]=False      # keep a 1-cell sea gap between islands and the mainland (e.g. Dover, Messina)
    H,W=M.shape; ch=True
    while ch:
        ch=False
        for y in range(H-1):
            a,b=M[y],M[y+1]; a2,b2=np.roll(a,-1),np.roll(b,-1)
            d1=a&b2&~a2&~b; d2=a2&b&~a&~b2
            if d1.any() or d2.any():
                ch=True
                for x in np.where(d1)[0]:   # a=(y,x), b2=(y+1,x+1)
                    if ISL[y,x]: M[y,x]=False
                    elif ISL[y+1,(x+1)%W]: M[y+1,(x+1)%W]=False
                    else: M[y,(x+1)%W]=True
                for x in np.where(d2)[0]:   # a2=(y,x+1), b=(y+1,x)
                    if ISL[y,(x+1)%W]: M[y,(x+1)%W]=False
                    elif ISL[y+1,x]: M[y+1,x]=False
                    else: M[y,x]=True
    np.save(f"M{k}.npy",M); N=256//k; name=f'world-outline-continent{N}-europe-detail'
    segs=[]
    for y in range(H):
        upr=M[y-1] if y>0 else np.zeros(W,bool); e=M[y]!=upr; x=0
        while x<W:
            if e[x]:
                s=x
                while x<W and e[x]: x+=1
                segs.append((s,y,x,y))
            else: x+=1
    for x in range(W):
        e=M[:,x]!=M[:,x-1]; y=0
        while y<H:
            if e[y]:
                s=y
                while y<H and e[y]: y+=1
                segs.append((x,s,x,y))
            else: y+=1
    p=''.join(f'M{a} {b}{"H"+str(c) if b==d else "V"+str(d)}' for a,b,c,d in segs)
    open(name+'.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-1 -1 {W+2} {H+2}" width="4096" height="2048"><rect x="-10" y="-10" width="{W+20}" height="{H+20}" fill="#fff"/><path d="{p}" fill="none" stroke="#000" stroke-width="0.2" stroke-linecap="square"/></svg>')
    S=12; im=Image.new('RGB',(W*S+1,H*S+1),'white'); dr=ImageDraw.Draw(im)
    for a,b,c,d in segs: dr.line([a*S,b*S,c*S,d*S],fill='black',width=3)
    im.save(name+'.png'); im.resize((2000,1000)).save(f'eprev{N}.png')
    im.crop((int(x0*S)-200,int(y0*S)-100,int(x1*S)+200,int(y1*S)+100)).save(f'ecrop{N}.png')
