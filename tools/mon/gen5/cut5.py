# 5세대 그림판 4장(준호님 12/8, 칸 96px + 아래 번호 7px, 가로 8칸) → 494~649 그림
import sys, os
from PIL import Image
import numpy as np
L=[str(n) for n in range(494,521)]+['521-F','521-M']+[str(n) for n in range(522,550)]+['550-00','550-01']+[str(n) for n in range(551,555)]+['555-00','555-01']+[str(n) for n in range(556,585)]+[f'585-0{k}' for k in range(4)]+[f'586-0{k}' for k in range(4)]+[str(n) for n in range(587,592)]+['592-F','592-M','593-F','593-M']+[str(n) for n in range(594,641)]+['641-00','641-01','642-00','642-01','643','644','645-00','645-01','646-00','646-01','646-02','647-00','647-01','648-00','648-01']+[f'649-0{k}' for k in range(4)]
def cells(path):
    im=np.array(Image.open(path).convert('RGBA'))
    out={}
    for k,lab in enumerate(L):
        r,c=divmod(k,8)
        out[lab]=im[r*103:r*103+96, c*96:c*96+96].copy()
    return out
def clear(a):
    bg=a[0,0,:3].copy(); h,w=a.shape[:2]
    same=(a[:,:,:3]==bg).all(2)
    seen=np.zeros((h,w),bool); st=[(y,x) for y in range(h) for x in (0,w-1)]+[(y,x) for x in range(w) for y in (0,h-1)]
    while st:
        y,x=st.pop()
        if seen[y,x] or not same[y,x]: continue
        seen[y,x]=True
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
            ny,nx=y+dy,x+dx
            if 0<=ny<h and 0<=nx<w and not seen[ny,nx]: st.append((ny,nx))
    a=a.copy(); a[seen]=0; return a
    
U='/mnt/user-data/uploads/'
SHEETS={'_sb':'5ce37781-image.png','_s':'a9e8f676-image.png','_b':'af1a08d0-image.png','':'9bba6250-image.png'}
PICK={'521':'521-M','592':'592-M','593':'593-M'}  # 암수 다른 건 수컷 (1~4세대와 같게), 여러 모습은 첫 모습
def label(n):
    s=str(n)
    if s in PICK: return PICK[s]
    return s if s in L else s+'-00'
def fit80(arrs):
    # 같은 포켓몬 앞·뒤·이로치는 같은 창으로 자름: 내용(불투명) 전체 범위
    m=np.zeros((96,96),bool)
    for a in arrs: m|=a[:,:,3]>0
    ys,xs=np.where(m)
    y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
    if y1-y0<=80 and x1-x0<=80:
        cx=(x0+x1)//2; wx=min(max(cx-40,0),16)
        wx=min(max(wx,x1-80),x0)
        wy=min(16,y0)  # 아래에 붙여서(발 위치 그대로), 머리가 위로 넘치면 올림
        wy=max(wy,y1-80)
        return [Image.fromarray(a[wy:wy+80,wx:wx+80]) for a in arrs],False
    return [Image.fromarray(a) for a in arrs],True  # 80에 안 들어가면 96 그대로(줄이면 픽셀이 뭉개짐) — 화면은 칸 크기에 맞춰 그림
def run(out):
    os.makedirs(out,exist_ok=True)
    S={k:cells(U+f) for k,f in SHEETS.items()}
    big=[]
    for n in range(494,650):
        lab=label(n); keys=['','_b','_s','_sb']
        arrs=[clear(S[k][lab]) for k in keys]
        ims,b=fit80(arrs)
        if b: big.append(n)
        for k,im in zip(keys,ims):
            im.save(f'{out}/{n}{k}.png')
        ims[0].save(f'{out}/{n}_2.png'); ims[2].save(f'{out}/{n}_s2.png')  # 5세대 그림판은 앞모습 한 장 → 2번째도 같은 그림
    print('80 넘어 줄인 것', big)
run('out')
