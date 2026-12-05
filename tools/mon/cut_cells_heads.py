import numpy as np, subprocess, json, os, sys
from PIL import Image
from scipy import ndimage
SRC='/mnt/user-data/attachments/2f47b1a4-5f67-508c-8fe3-c21525fae4d9/62b9f332-image.png'
im=Image.open(SRC).convert('RGB'); a=np.array(im).astype(int)
BG=np.array([147,187,236])
bg=(np.abs(a-BG).sum(2)<6)
# big cells: components of (not dark-line) regions — use bg|sprite inside; approximate via dark grid lines
DARK=np.array([50,97,168])
line=(np.abs(a-DARK).sum(2)<6)
lab,n=ndimage.label(~line)
cells=[]
for i,sl in enumerate(ndimage.find_objects(lab)):
    h=sl[0].stop-sl[0].start; w=sl[1].stop-sl[1].start
    if 70<=h<=90 and 70<=w<=90:
        # must be mostly bg (cell), not a header strip
        cells.append((sl[0].start,sl[1].start,h,w))
print('cells',len(cells))
# rows of cells by y
ys=sorted(set(c[0] for c in cells)); print('row ys',ys[:40], len(ys))
json.dump(cells,open('cells.json','w'))
import numpy as np, subprocess, json, os, re, io
from PIL import Image
SRC='/mnt/user-data/attachments/2f47b1a4-5f67-508c-8fe3-c21525fae4d9/62b9f332-image.png'
im=Image.open(SRC).convert('RGB')
cells=[tuple(c) for c in json.load(open('cells.json'))]
ys=sorted(set(c[0] for c in cells))
pairs=[(ys[i],ys[i+1]) for i in range(0,len(ys),2)]
prev=0; out=[]
for (y0,y1) in pairs:
    top=prev; strip=im.crop((0,top,im.width,top+19))
    # white text only -> black on white
    s=np.array(strip).astype(int); wmask=(s.min(2)>230)
    b=Image.fromarray(np.where(wmask,0,255).astype('uint8')).resize((im.width*3,19*3),Image.NEAREST)
    b.save('/tmp/claude-0/mon/hd.png')
    tsv=subprocess.run(['tesseract','/tmp/claude-0/mon/hd.png','-','--psm','11','tsv'],capture_output=True,text=True).stdout
    words=[]
    for ln in tsv.splitlines()[1:]:
        f=ln.split('\t')
        if len(f)>=12 and f[11].strip():
            words.append((int(f[6])//3,f[11].strip()))
    nums=[(x,w) for x,w in sorted(words) if re.fullmatch(r'\d{3}',w)]
    out.append({'top':top,'y0':y0,'y1':y1,'nums':nums,'words':sorted(words)})
    prev=y1+81
json.dump(out,open('heads.json','w'),ensure_ascii=False)
for o in out: print(o['y0'],o['nums'])
