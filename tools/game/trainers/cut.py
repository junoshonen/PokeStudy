import numpy as np, sys
from PIL import Image, ImageDraw
from scipy import ndimage
im=Image.open(sys.argv[1]).convert('RGB'); a=np.array(im).astype(int)
H=a.shape[0]
xs=[2,259,517,775]; out=[]
k=0
y0=2
rows=[]
d=np.abs(np.diff(a,axis=0)).sum(axis=(1,2))
lines=[i for i in range(len(d)) if d[i]>d.mean()*6]
# panel tops: after each separator pair
tops=[2]+[l+2 for l in lines if l>3 and (l-1) in lines]
tops=[2+130*k for k in range((H-2)//130)]
print(len(tops))
for ty in tops:
  for x0 in xs:
    p=a[ty:ty+127, x0:x0+255]
    cols,cnt=np.unique(p.reshape(-1,3),axis=0,return_counts=True)
    bg=cols[cnt.argmax()]
    m=(np.abs(p-bg).sum(axis=2)>40)
    lab,n=ndimage.label(m)
    objs=ndimage.find_objects(lab)
    tall=[(s[1].stop,s,i+1) for i,s in enumerate(objs) if s[0].stop-s[0].start>=40]
    if not tall:
      out.append(None); continue
    tall.sort(key=lambda t:t[0])
    _,s,lid=tall[-1]
    yA,yB=s[0].start,s[0].stop; xA,xB=s[1].start,s[1].stop
    # include components mostly within the expanded box
    xA2,xB2,yA2,yB2=max(0,xA-6),min(255,xB+6),max(0,yA-6),min(127,yB+4)
    keep=np.zeros_like(m)
    for i,o in enumerate(objs):
      if o[0].start>=yA2 and o[0].stop<=yB2 and o[1].start>=xA2 and o[1].stop<=xB2: keep|=(lab==i+1)
    rgba=np.zeros((p.shape[0],p.shape[1],4),np.uint8)
    rgba[...,:3]=p; rgba[...,3]=keep*255
    ys,xs_=np.nonzero(keep)
    crop=Image.fromarray(rgba).crop((xs_.min(),ys.min(),xs_.max()+1,ys.max()+1))
    out.append(crop)
for i,c in enumerate(out):
  if c: c.save(f'out/t{i:03d}.png')
# contact sheet
W=12; cell=96
sh=Image.new('RGB',(W*cell,((len(out)+W-1)//W)*(cell+14)),'white'); dr=ImageDraw.Draw(sh)
for i,c in enumerate(out):
  x=(i%W)*cell; y=(i//W)*(cell+14)
  if c:
    s=min(80/c.height,1.4); c2=c.resize((int(c.width*s),int(c.height*s)),0)
    sh.paste(c2,(x+(cell-c2.width)//2,y+12),c2)
  dr.text((x+2,y),str(i),fill='black')
sh.save('sheet.png'); print(len(out), sum(1 for c in out if c))
