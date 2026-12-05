# 준호님이 준 BW 볼 그림판(17종 × 17칸) → content/game/img/ball/{볼}.png(닫힘) · _o(열림) · _s0~5(던질 때 도는 모습), 배경 청록 → 투명, 40×40
import sys, os, numpy as np
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
im = Image.open(src).convert('RGBA'); a = np.array(im)
bg = (a[..., 0] == 0) & (a[..., 1] == 128) & (a[..., 2] == 128)
a[bg] = [0, 0, 0, 0]; im = Image.fromarray(a)
cols = [(6, 36), (48, 76), (89, 117), (130, 158), (171, 199), (211, 240), (253, 281), (294, 322), (335, 363), (376, 404), (417, 445), (458, 486), (499, 527), (540, 568), (581, 609), (622, 650), (663, 691)]
rows = [(9, 32), (49, 72), (89, 113), (130, 153), (170, 193), (210, 232), (249, 272), (289, 312), (331, 354), (370, 394), (405, 434), (449, 472), (489, 512), (529, 552), (569, 592), (609, 632), (649, 672)]
names = ['master', 'ultra', 'great', 'poke', 'safari', 'net', 'dive', 'nest', 'repeat', 'timer', 'luxury', 'premier', 'dusk', 'heal', 'quick', 'cherish', 'dream']
def cell(c, r):
    x0, x1 = cols[c]; y0, y1 = rows[r]
    g = im.crop((x0 - 4, y0 - 4, x1 + 4, y1 + 4))
    bb = g.getbbox(); g = g.crop(bb)
    o = Image.new('RGBA', (40, 40), (0, 0, 0, 0))
    o.paste(g, ((40 - g.width) // 2, (40 - g.height) // 2))
    return o
for c, n in enumerate(names):
    cell(c, 0).save(f'{out}/{n}.png')
    cell(c, 10).save(f'{out}/{n}_o.png')
    for k in range(6): cell(c, k).save(f'{out}/{n}_s{k}.png')
print(len(os.listdir(out)))
