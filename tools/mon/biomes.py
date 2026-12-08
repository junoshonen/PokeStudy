# PokéRogue(오픈소스, AGPL-3.0, github.com/pagefaultgames/pokerogue) 지역(바이옴)별 출현 자료 → content/mon/biomes.json
#   python3 tools/mon/biomes.py <pokerogue 저장소 폴더>
# 지역마다 희귀도 단계별 포켓몬(시간대 구분 없이 합침, 1~5세대 649까지 (12/8 5세대 추가)) + 다음 지역 연결 + 트레이너 종류
# 뽑기(PokéRogue arena.ts): 0~511 중 ≥156 흔함, ≥32 조금 드묾, ≥6 드묾, ≥1 아주 드묾, 0 매우 드묾 / 보스 0~63: ≥20 보스, ≥6 보스 드묾, ≥1 아주, 0 매우
import json, os, re, sys
R = sys.argv[1]
src = open(os.path.join(R, 'src/enums/species-id.ts')).read()
sp, n = {}, 0
for m in re.finditer(r'^\s*([A-Z0-9_]+)(\s*=\s*(\d+))?,', src, re.M):
    n = int(m.group(3)) if m.group(3) else n + 1
    sp[m.group(1)] = n
bid = {k: int(v) for k, v in re.findall(r'([A-Z_]+):\s*(\d+)', open(os.path.join(R, 'src/enums/biome-id.ts')).read())}
TIERS = ['COMMON', 'UNCOMMON', 'RARE', 'SUPER_RARE', 'ULTRA_RARE', 'BOSS', 'BOSS_RARE', 'BOSS_SUPER_RARE', 'BOSS_ULTRA_RARE']
KO = {'TOWN': '마을', 'PLAINS': '평원', 'GRASS': '풀밭', 'TALL_GRASS': '긴 풀숲', 'METROPOLIS': '대도시', 'FOREST': '숲',
      'SEA': '바다', 'SWAMP': '늪', 'BEACH': '해변', 'LAKE': '호수', 'SEABED': '해저', 'MOUNTAIN': '산', 'BADLANDS': '황야',
      'CAVE': '동굴', 'DESERT': '사막', 'ICE_CAVE': '얼음 동굴', 'MEADOW': '초원', 'POWER_PLANT': '발전소', 'VOLCANO': '화산',
      'GRAVEYARD': '묘지', 'DOJO': '도장', 'FACTORY': '공장', 'RUINS': '고대 유적', 'WASTELAND': '황무지', 'ABYSS': '심연',
      'SPACE': '우주', 'CONSTRUCTION_SITE': '공사장', 'JUNGLE': '정글', 'FAIRY_CAVE': '요정 동굴', 'TEMPLE': '사원',
      'SLUM': '뒷골목', 'SNOWY_FOREST': '눈 덮인 숲', 'ISLAND': '섬', 'LABORATORY': '연구소', 'END': '끝'}
out = {}
for f in sorted(os.listdir(os.path.join(R, 'src/data/balance/biomes'))):
    t = open(os.path.join(R, 'src/data/balance/biomes', f)).read()
    name = re.search(r'biomeId:\s*BiomeId\.([A-Z_]+)', t).group(1)
    pool_src = t[t.index('const pokemonPool'):t.index('const trainerPool') if 'const trainerPool' in t else len(t)]
    pools = {}
    parts = re.split(r'\[BiomePoolTier\.([A-Z_]+)\]', pool_src)
    for k in range(1, len(parts), 2):
        ids = sorted({sp[x] for x in re.findall(r'SpeciesId\.([A-Z0-9_]+)', parts[k + 1]) if x in sp and sp[x] <= 649})
        pools[parts[k]] = ids
    tr_src = t[t.index('const trainerPool'):] if 'const trainerPool' in t else ''
    tr = {}
    tparts = re.split(r'\[BiomePoolTier\.([A-Z_]+)\]', tr_src.split('const biomeLinks')[0])
    for k in range(1, len(tparts), 2):
        tr[tparts[k]] = re.findall(r'TrainerType\.([A-Z0-9_]+)', tparts[k + 1])
    lk = re.search(r'const biomeLinks: BiomeLinks = \[(.*?)\];', t, re.S).group(1)
    links = [[bid[a], int(w) if w else 1] for a, w in re.findall(r'BiomeId\.([A-Z_]+)(?:,\s*(\d+)\])?', lk)]
    tc = re.search(r'trainerChance:\s*(\d+)', t)
    out[bid[name]] = {'key': name, 'n': KO.get(name, name), 'pool': [pools.get(x, []) for x in TIERS],
                      'trainers': [tr.get(x, []) for x in TIERS], 'trainerChance': int(tc.group(1)) if tc else 0, 'links': links}
# 11/25 준호님: 아기 포켓몬이 야생에 없어 못 얻던 것 — 루리리(호수)·꼬몽울(풀밭)·흉내내(대도시)·마자(동굴), 단계 = TIERS 번호
EXTRA = {'LAKE': (1, 298), 'GRASS': (2, 406), 'METROPOLIS': (2, 439), 'CAVE': (2, 360)}
for key, (tier, spid) in EXTRA.items():
    for v in out.values():
        if v['key'] == key and spid not in v['pool'][tier]:
            v['pool'][tier].append(spid)
# 11/26 준호님: 아기 포켓몬을 진화형이 나오는 지역·같은 희귀도(보스 칸 빼고)에도 넣음
BABY = {183: 298, 202: 360, 315: 406, 122: 439}  # 마릴→루리리, 마자용→마자, 로젤리아→꼬몽울, 마임맨→흉내내
for v in out.values():
    for ti, tier in enumerate(v['pool'][:5]):
        for evo, baby in BABY.items():
            if evo in tier and baby not in tier: tier.insert(tier.index(evo), baby)
D = os.path.join(os.path.dirname(__file__), '..', '..', 'content', 'mon', 'biomes.json')
json.dump({'src': 'PokéRogue (AGPL-3.0) src/data/balance/biomes', 'tiers': TIERS, 'biomes': out}, open(D, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
for b, v in sorted(out.items()):
    print(b, v['n'], [len(x) for x in v['pool']], v['links'])
print(os.path.getsize(D))
