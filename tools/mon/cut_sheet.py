# 포켓몬 그림판(DS 다이아·펄 스프라이트 시트) 자르기 — 1~4세대 공용
# 사용: python3 cut_sheet.py <그림판.png> <첫 번호> <마지막 번호> <저장 폴더> [확인그림.png]
# 1) 짙은 파란 선으로 나뉜 80px 칸 찾기  2) 두 줄(위 보통·아래 이로치) 묶음마다 머리말 첫 줄에
#    글자가 칸 왼쪽에서 시작하면 새 포켓몬  3) 포켓몬마다 첫 3칸(앞1·앞2·뒤) 위/아래 → id, id_2, id_b, id_s, id_s2, id_sb
#    (하늘색 배경 투명). 머리말 번호는 글자 읽기(tesseract)로 대조해서 다르면 알려 줌
import json, re, subprocess, sys, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage

SRC, FIRST, LAST, OUT = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
DEBUG = bool(__import__('os').environ.get('DEBUG'))
# 손으로 더하는 시작 칸 (줄y:칸x) — 2세대 델리버드(머리말이 칸 중간에서 시작)
EXTRA = set(__import__('os').environ.get('EXTRA', '').split(','))
CHECK = sys.argv[5] if len(sys.argv) > 5 else None
im = Image.open(SRC).convert('RGB')
A = np.array(im).astype(int)
BG = np.array([147, 187, 236])
DARK = np.array([50, 97, 168])

line = np.abs(A - DARK).sum(2) < 6
lab, _ = ndimage.label(~line)
cells = []
for sl in ndimage.find_objects(lab):
    h = sl[0].stop - sl[0].start
    w = sl[1].stop - sl[1].start
    if 70 <= h <= 90 and 70 <= w <= 90:
        cells.append((sl[0].start, sl[1].start, h, w))
ys = sorted(set(c[0] for c in cells))
# 칸 줄을 두 줄씩 (위 보통 / 아래 이로치). 줄 사이가 칸 높이만큼이면 한 쌍
pairs = []
i = 0
while i < len(ys) - 1:
    if 75 <= ys[i + 1] - ys[i] <= 95:
        pairs.append((ys[i], ys[i + 1]))
        i += 2
    else:
        i += 1


def ocr_num(x, top):
    s = A[top:top + 19, x:x + 26]
    m = s.min(2) > 230
    b = Image.fromarray(np.where(m, 0, 255).astype('uint8')).resize((26 * 4, 19 * 4), Image.NEAREST)
    with tempfile.NamedTemporaryFile(suffix='.png') as f:
        b.save(f.name)
        t = subprocess.run(['tesseract', f.name, '-', '--psm', '7', '-c', 'tessedit_char_whitelist=0123456789'],
                           capture_output=True, text=True).stdout
    d = re.findall(r'\d+', t)
    return int(d[0]) if d else None


blocks = []
prev = 0
for (y0, y1) in pairs:
    top, prev = prev, y1 + 81  # 머리말 = 앞 묶음 이로치 줄 바로 아래부터
    r1 = sorted([c for c in cells if c[0] == y0], key=lambda c: c[1])
    r2 = sorted([c for c in cells if c[0] == y1], key=lambda c: c[1])
    for c in r1:
        x = c[1]
        reg = A[top + 2:top + 17, x:x + 40]
        dark = (np.abs(reg - DARK).sum(2) < 6).mean()
        white = (reg.min(2) > 235).mean()
        # 새 포켓몬 머리말은 앞 포켓몬 머리말 오른쪽 끝의 밝은 아이콘 칸 바로 뒤(또는 맨 왼쪽)에서 시작
        left = A[top + 2:top + 30, max(x - 5, 0):max(x - 1, 1)]
        after_icon = x < 6 or (np.abs(left - DARK).sum(2) < 6).mean() < 0.5
        if dark > 0.4 and white > 0.03:
            want = (blocks[-1]['ocr'] + 1) if blocks else FIRST
            got = ocr_num(x, top)
            # 아이콘 칸 바로 뒤가 아니어도 번호가 다음 차례로 읽히면 새 포켓몬
            if not after_icon and got != want and f'{y0}:{x}' not in EXTRA:
                continue
            if DEBUG: print('후보', y0, x, got)
            if got != want:
                print('  번호 확인', want, '읽음', got, 'y', y0, 'x', x)
            blocks.append({'y0': y0, 'y1': y1, 'x': x, 'top': top, 'r1': r1, 'r2': r2, 'ocr': want, 'read': got})
# 묶음마다 다음 시작 전까지의 칸
for k, b in enumerate(blocks):
    nxt = [o['x'] for o in blocks if o['y0'] == b['y0'] and o['x'] > b['x']]
    xe = min(nxt) if nxt else 10 ** 9
    b['n'] = [c for c in b['r1'] if b['x'] <= c[1] < xe]
    b['s'] = [c for c in b['r2'] if b['x'] <= c[1] < xe]

print('칸', len(cells), '묶음', len(blocks), '기대', LAST - FIRST + 1)
print('번호 빠짐', [b['ocr'] for b in blocks if b.get('gap')])
json.dump([{k: v for k, v in b.items() if k not in ('r1', 'r2')} for b in blocks], open(OUT + '/_blocks.json', 'w'))


def clear(c):
    y, x, h, w = c
    t = A[y:y + h, x:x + w]
    t = t[:80, :80] if h >= 80 and w >= 80 else t
    rgba = np.dstack([t, np.where(np.abs(t - BG).sum(2) < 6, 0, 255)]).astype('uint8')
    out = np.zeros((80, 80, 4), 'uint8')
    out[:rgba.shape[0], :rgba.shape[1]] = rgba[:80, :80]
    return Image.fromarray(out, 'RGBA')


saved = 0
for b in blocks:
    n = b['ocr']
    names = ['', '_2', '_b']
    for j, suf in enumerate(names):
        if j < len(b['n']):
            clear(b['n'][j]).save(f'{OUT}/{n}{suf}.png')
        if j < len(b['s']):
            clear(b['s'][j]).save(f'{OUT}/{n}{"_s" + suf[1:] if suf else "_s"}.png')
    saved += 1
print('저장', saved)

if CHECK:  # 확인 그림: 번호마다 앞모습(보통·이로치) + 번호
    from PIL import ImageDraw
    cols = 20
    saved = LAST - FIRST + 1
    rows = (saved + cols - 1) // cols
    sheet = Image.new('RGB', (cols * 84, rows * 100), 'white')
    d = ImageDraw.Draw(sheet)
    for k, n in enumerate(range(FIRST, FIRST + saved)):
        x, y = (k % cols) * 84, (k // cols) * 100
        try:
            sheet.paste(Image.open(f'{OUT}/{n}.png'), (x + 2, y), Image.open(f'{OUT}/{n}.png'))
        except FileNotFoundError:
            pass
        d.text((x + 4, y + 82), str(n), fill='black')
    sheet.save(CHECK)
