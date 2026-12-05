import json, numpy as np
from collections import deque
from PIL import Image, ImageDraw
F=256; FW,FH=F,F//2
L=np.zeros((FH,FW),bool)
for x,y,w,h in json.load(open('rects256.json'))['r']: L[y:y+h,x:x+w]=True
L[int((90+84)/180*FH):,:]=True  # close polar raster gap
# connected components (4-neighbour, wrap in longitude)
lab=np.zeros(L.shape,int); n=0
for sy in range(FH):
  for sx in range(FW):
    if L[sy,sx] and not lab[sy,sx]:
      n+=1; q=deque([(sy,sx)]); lab[sy,sx]=n
      while q:
        y,x=q.popleft()
        for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
          yy,xx=y+dy,(x+dx)%FW
          if 0<=yy<FH and L[yy,xx] and not lab[yy,xx]: lab[yy,xx]=n; q.append((yy,xx))
cell=lambda lon,lat:(int((90-lat)/180*FH),int((lon+180)/360*FW))
seeds={'Africa':(20,5),'Eurasia':(90,55),'Europe':(10,50),'N America':(-100,45),'S America':(-60,-10),'Australia':(135,-25),'Antarctica':(60,-78)}
cont=set()
for k,(lo,la) in seeds.items():
  y,x=cell(lo,la); print(k,lab[y,x],(lab==lab[y,x]).sum()); cont.add(lab[y,x])
C=np.isin(lab,list(cont)); I=L&~C
print('components',n,'island cells',I.sum())
for k in (2,4):   # continent block = 2x (vs 256) and 4x
  N=F//k; Cc=C.reshape(FH//k,k,FW//k,k).mean(axis=(1,3))>=0.5
  Cup=np.repeat(np.repeat(Cc,k,0),k,1)
  M=Cup|I
  # remove corner-only (diagonal) touches by filling one cell
  ch=True
  while ch:
    ch=False
    for y in range(FH-1):
      for x in range(FW):
        x2=(x+1)%FW; a,b,c,d=M[y,x],M[y,x2],M[y+1,x],M[y+1,x2]
        if a and d and not b and not c: M[y,x2]=True; ch=True
        elif b and c and not a and not d: M[y,x]=True; ch=True
  np.save(f'hyb{N}.npy',M)
