# 기술 설명(한국어)을 content/mon/mon.json moves[].d 에 넣음 (11/23 준호님: 기술머신 누르면 기술 정보)
# python3 tools/mon/move_desc.py <PokeAPI csv 폴더>   — 한국어 설명 중 가장 최근 판
import csv, json, sys, re
src = sys.argv[1]
best = {}
for r in csv.DictReader(open(f'{src}/move_flavor_text.csv', encoding='utf-8')):
    if r['language_id'] != '3':
        continue
    m, v = int(r['move_id']), int(r['version_group_id'])
    if m not in best or v > best[m][0]:
        best[m] = (v, re.sub(r'\s+', ' ', r['flavor_text'].replace('\xad', '')).strip())
p = 'content/mon/mon.json'
d = json.load(open(p))
n = 0
for k, mv in d['moves'].items():
    t = best.get(int(k))
    if t:
        mv['d'] = t[1]
        n += 1
json.dump(d, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
print('설명 넣은 기술', n, '/', len(d['moves']))
