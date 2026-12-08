# 앞모습(보통) 649장(1~5세대)을 한 장(content/mon/front.png)으로: 도감·목록에서 한 번에 받아 씀 (미리보기 파일 수도 줄임)
# 칸 80px, 가로 25칸, 번호 n → 칸 (n-1)
import os
from PIL import Image
D = os.path.join(os.path.dirname(__file__), '..', '..', 'content', 'mon')
N, C, S = 649, 25, 80
rows = (N + C - 1) // C
im = Image.new('RGBA', (C * S, rows * S), (0, 0, 0, 0))
for n in range(1, N + 1):
    t = Image.open(os.path.join(D, 'img', f'{n}.png')).convert('RGBA')
    if t.size != (S, S): t = t.resize((S, S), Image.NEAREST)  # 5세대 큰 포켓몬(96px)은 칸에 맞춰 줄임
    im.paste(t, (((n - 1) % C) * S, ((n - 1) // C) * S))
im = im.quantize(colors=256, method=Image.FASTOCTREE, dither=Image.NONE)
im.save(os.path.join(D, 'front.png'), optimize=True)
print(im.size, os.path.getsize(os.path.join(D, 'front.png')))
