import json, numpy as np
from PIL import Image, ImageDraw
W,H=2048,1024; SS=4
g=json.load(open('land.geojson'))
geom=g['geometry'] if 'geometry' in g else g['features'][0]['geometry']
polys=geom['coordinates'] if geom['type']=='MultiPolygon' else [geom['coordinates']]
def unwrap(r):
    out=[list(r[0])]
    for x,y in r[1:]:
        px=out[-1][0]
        while x-px>180: x-=360
        while x-px<-180: x+=360
        out.append([x,y])
    return out
img=Image.new('L',(W*SS,H*SS),0); d=ImageDraw.Draw(img)
def draw(r,f):
    u=unwrap(r)
    for off in (-360,0,360):
        d.polygon([((x+off+180)/360*W*SS,(90-y)/180*H*SS) for x,y in u],fill=f)
for poly in polys:
    draw(poly[0],255)
    for h in poly[1:]: draw(h,0)
a=np.asarray(img,dtype=np.float32).reshape(H,SS,W,SS).mean(axis=(1,3))
land=(a>=127).astype(np.int32)
I=np.pad(land.cumsum(0).cumsum(1),((1,0),(1,0)))
s=lambda x,y,n:I[y+n,x+n]-I[y,x+n]-I[y+n,x]+I[y,x]
rects=[]
def q(x,y,n):
    t=s(x,y,n)
    if t==0: return
    if t==n*n: rects.append((x,y,n,n)); return
    h=n//2
    for dx,dy in((0,0),(h,0),(0,h),(h,h)): q(x+dx,y+dy,h)
q(0,0,1024); q(1024,0,1024)
# merge equal-size horizontally/vertically adjacent quadtree siblings into 2:1 rectangles
print(len(rects), land.sum(), sum(w*h for *_,w,h in rects))
json.dump({'W':W,'H':H,'r':rects},open('rects.json','w'))
