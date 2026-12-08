# 포켓몬 자료 만들기 — 1~5세대(1~649, 12/8 5세대 추가) 공식 데이터(PokeAPI CSV) → content/mon/mon.json
#   python3 tools/mon/build.py <PokeAPI data/v2/csv 폴더> <잘라 둔 그림 폴더(id.png, id_b.png, id_s.png, id_sb.png, id_2.png, id_s2.png)>
# 그림은 content/mon/img/ 로 복사. 4세대 기준(다이아몬드·펄 기술표, 4세대 타입·상성·능력치, 페어리 없음)
import csv, json, os, shutil, sys, collections
P, IMG = sys.argv[1], sys.argv[2]
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'content', 'mon')
KO, EN = 3, 9
GEN, VG = 4, 8  # 4세대, diamond-pearl
LO, HI = 1, 649  # 1~5세대 (11/18 1~3세대, 12/8 준호님이 5세대 그림판 줌)
G4 = 493  # 4세대까지: 다이아·펄 기술표·4세대 특성. 5세대(494~)는 블랙·화이트 기술표·5세대 특성 (전투 규칙은 그대로 4세대)
VG5 = 11  # black-white
def rd(n): return list(csv.DictReader(open(os.path.join(P, n), encoding='utf-8')))
def i(v, d=None): return int(v) if v not in (None, '') else d

names = {}
for r in rd('pokemon_species_names.csv'):
    if i(r['local_language_id']) in (KO, EN): names.setdefault(i(r['pokemon_species_id']), {})[i(r['local_language_id'])] = r['name']
types_ko = {i(r['type_id']): r['name'] for r in rd('type_names.csv') if i(r['local_language_id']) == KO}
types_en = {i(r['id']): r['identifier'] for r in rd('types.csv')}
TYPES = [t for t in range(1, 18)]  # 1~17 (18 페어리 없음)

# 타입: 지금 것 + 4세대 이전 기록(past: 그 세대까지 그랬음)
ptypes = collections.defaultdict(list)
for r in rd('pokemon_types.csv'): ptypes[i(r['pokemon_id'])].append((i(r['slot']), i(r['type_id'])))
past = collections.defaultdict(dict)
for r in rd('pokemon_types_past.csv'):
    g = i(r['generation_id'])
    if g >= GEN: past[i(r['pokemon_id'])].setdefault(g, []).append((i(r['slot']), i(r['type_id'])))
for pid, d in past.items(): ptypes[pid] = d[min(d)]
stats = collections.defaultdict(dict)
effort = collections.defaultdict(lambda: [0] * 6)  # 노력치 주는 양
for r in rd('pokemon_stats.csv'):
    stats[i(r['pokemon_id'])][i(r['stat_id'])] = i(r['base_stat'])
    if 1 <= i(r['stat_id']) <= 6: effort[i(r['pokemon_id'])][i(r['stat_id']) - 1] = i(r['effort'])
sp = collections.defaultdict(dict)
for r in rd('pokemon_stats_past.csv'):
    g = i(r['generation_id'])
    if g >= GEN: sp[(i(r['pokemon_id']), i(r['stat_id']))][g] = i(r['base_stat'])
for (pid, st), d in sp.items(): stats[pid][st] = d[min(d)]
pk = {i(r['id']): r for r in rd('pokemon.csv')}
spec = {i(r['id']): r for r in rd('pokemon_species.csv')}

# 진화 (이 범위 안에서만)
evo = collections.defaultdict(list)
outmin = {}  # 앞 단계가 4세대 밖인 진화형(대코파스·자포코일 등): 그 진화 레벨(레벨 진화가 아니면 30)부터 나옴
for r in rd('pokemon_evolution.csv'):
    to = i(r['evolved_species_id'])
    if not (LO <= to <= HI): continue
    frm = i(spec[to]['evolves_from_species_id'])
    if frm is not None and not (LO <= frm <= HI):
        lv = i(r['minimum_level']) if i(r['evolution_trigger_id']) == 1 and i(r['minimum_level']) else 30
        outmin[to] = max(outmin.get(to, 0), lv)
        continue
    if frm is None: continue
    trig = i(r['evolution_trigger_id'])  # 1 레벨 2 교환 3 도구 4 기타
    lv = i(r['minimum_level'])
    how = 'lv' if trig == 1 and lv else ('happy' if trig == 1 and r['minimum_happiness'] else ('item' if trig == 3 else ('trade' if trig == 2 else 'etc')))
    evo[frm].append({'to': to, 'lv': lv or 30, 'how': how})
for k in evo:  # 같은 진화가 여러 줄이면 하나만 (레벨 진화 우선)
    best = {}
    for e in evo[k]:
        if e['to'] not in best or (e['how'] == 'lv' and best[e['to']]['how'] != 'lv'): best[e['to']] = e
    evo[k] = list(best.values())
# 진화형은 앞 단계 진화 레벨부터 나옴
minlv = {}
for frm, es in evo.items():
    for e in es: minlv[e['to']] = e['lv']
def min_of(s):
    f = i(spec[s]['evolves_from_species_id'])
    return max(minlv.get(s, 1), outmin.get(s, 1), min_of(f) if f and LO <= f <= HI else 1)

# 기술: 다이아·펄 레벨업 기술
learn = collections.defaultdict(list)
for r in rd('pokemon_moves.csv'):
    pid = i(r['pokemon_id'])
    if LO <= pid <= HI and i(r['version_group_id']) == (VG if pid <= G4 else VG5) and i(r['pokemon_move_method_id']) == 1:
        learn[pid].append((i(r['level']), i(r['move_id'])))
used = {m for v in learn.values() for _, m in v} | {i(r['id']) for r in rd('moves.csv') if i(r['generation_id'], 9) <= GEN and i(r['id']) < 10000}  # 4세대까지 기술 전부 (기술머신 등)
mv = {i(r['id']): r for r in rd('moves.csv')}
mko = {i(r['move_id']): r['name'] for r in rd('move_names.csv') if i(r['local_language_id']) == KO}
men = {i(r['move_id']): r['name'] for r in rd('move_names.csv') if i(r['local_language_id']) == EN}
meta = {i(r['move_id']): r for r in rd('move_meta.csv')}
stch = collections.defaultdict(list)
for r in rd('move_meta_stat_changes.csv'): stch[i(r['move_id'])].append([i(r['stat_id']), i(r['change'])])
chg = collections.defaultdict(list)
for r in rd('move_changelog.csv'):
    chg[i(r['move_id'])].append(r)
AIL = {1: 'par', 2: 'slp', 3: 'frz', 4: 'brn', 5: 'psn', 6: 'cnf'}
moves = {}
for m in sorted(used):
    r = dict(mv[m])
    th = VG if i(r['generation_id'], 9) <= GEN else VG5  # 5세대 기술은 블랙·화이트 때 값
    for c in sorted([c for c in chg[m] if i(c['changed_in_version_group_id']) > th], key=lambda x: i(x['changed_in_version_group_id'])):  # 4세대 값 = 그 뒤 처음 바뀌기 전 값
        for f in ('type_id', 'power', 'pp', 'accuracy', 'priority'):
            if c[f] != '' and f + '_set' not in r: r[f] = c[f]; r[f + '_set'] = 1
    me = meta.get(m, {})
    t = i(r['type_id'])
    if t == 18: t = 1  # 페어리 → 노말(4세대엔 없음)
    moves[m] = {k: v for k, v in {
        'n': mko.get(m) or men.get(m) or r['identifier'], 'en': men.get(m) or r['identifier'], 't': t, 'c': {1: 'X', 2: 'P', 3: 'S'}[i(r['damage_class_id'])],
        'p': i(r['power'], 0), 'a': i(r['accuracy'], 0), 'pp': i(r['pp'], 0), 'pri': i(r['priority'], 0),
        'cr': i(me.get('crit_rate'), 0), 'ail': AIL.get(i(me.get('meta_ailment_id'), 0)), 'ac': i(me.get('ailment_chance'), 0),
        'st': stch.get(m), 'sc': i(me.get('stat_chance'), 0), 'dr': i(me.get('drain'), 0), 'hl': i(me.get('healing'), 0),
        'tg': i(r['target_id']),
    }.items() if v not in (None, 0, []) or k in ('p', 't', 'c')}
mons = {}
for s in range(LO, HI + 1):
    p = pk[s]; e = spec[s]
    tp = [t for _, t in sorted(ptypes[s])]
    tier = 'M' if e['is_mythical'] == '1' else 'L' if e['is_legendary'] == '1' else 'B' if e['is_baby'] == '1' else 'N'
    mons[s] = {'n': names[s].get(KO, ''), 'en': names[s].get(EN, ''), 't': tp,
               's': [stats[s][k] for k in range(1, 7)], 'cr': i(e['capture_rate']), 'bx': i(p['base_experience'], 60),
               'g': i(e['growth_rate_id']), 'tier': tier, 'min': min_of(s),
               'learn': sorted(learn[s]), 'evo': evo.get(s, []), 'ey': effort[s]}
# 상성: 지금 + 과거(4세대 때 값)
# 특성(4세대엔 숨겨진 특성 없음) · 성별 비율 · 성격
pab = collections.defaultdict(list)
for r in rd('pokemon_abilities.csv'):
    if i(r['pokemon_id']) <= HI and r['is_hidden'] == '0': pab[i(r['pokemon_id'])].append((i(r['slot']), i(r['ability_id'])))
abko = {i(r['ability_id']): r['name'] for r in rd('ability_names.csv') if i(r['local_language_id']) == KO}
aben = {i(r['ability_id']): r['name'] for r in rd('ability_names.csv') if i(r['local_language_id']) == EN}
abtx = {}
for r in rd('ability_flavor_text.csv'):
    if i(r['language_id']) == KO: abtx[i(r['ability_id'])] = (i(r['version_group_id']), r['flavor_text'].replace('\n', ' '))
abil_used = set()
for s in mons:
    a_ = [a for _, a in sorted(pab[s]) if a <= (123 if s <= G4 else 164)]  # 4세대 특성(1~123), 5세대 포켓몬은 5세대 특성까지(~164)
    mons[s]['ab'] = a_; abil_used.update(a_)
    mons[s]['gr'] = i(spec[s]['gender_rate'])  # -1 무성, 0 수컷만 … 8 암컷만 (암컷 비율 = gr/8)
abilities = {a: {'n': abko.get(a, ''), 'en': aben.get(a, ''), 'd': abtx.get(a, (0, ''))[1]} for a in sorted(abil_used)}
# 도감: 분류(○○포켓몬)·설명(한국어 있는 X판)·키(m)·몸무게(kg)
genus = {i(r['pokemon_species_id']): r['genus'] for r in rd('pokemon_species_names.csv') if i(r['local_language_id']) == KO}
flav = {}
for r in rd('pokemon_species_flavor_text.csv'):
    if i(r['language_id']) == KO:  # X판(23) 우선, 없으면 가장 이른 한국어 판
        k_ = i(r['species_id']); v_ = i(r['version_id'])
        if k_ not in flav or v_ == 23 or (flav[k_][0] != 23 and v_ < flav[k_][0]): flav[k_] = (v_, ' '.join(r['flavor_text'].split()))
for s_ in mons:
    mons[s_]['gn'] = genus.get(s_, '')
    mons[s_]['fx'] = flav.get(s_, (0, ''))[1]
    mons[s_]['ht'] = i(pk[s_]['height'], 0) / 10
    mons[s_]['wt'] = i(pk[s_]['weight'], 0) / 10
STAT = {2: 'atk', 3: 'def', 4: 'spa', 5: 'spd', 6: 'spe'}
nko = {i(r['nature_id']): r['name'] for r in rd('nature_names.csv') if i(r['local_language_id']) == KO}
natures = [{'id': i(r['id']), 'n': nko.get(i(r['id']), r['identifier']), 'en': r['identifier'].capitalize(), 'up': i(r['increased_stat_id']), 'dn': i(r['decreased_stat_id'])}
           for r in rd('natures.csv')]
GR_KO = {1: '느림', 2: '보통', 3: '빠름', 4: '조금 느림', 5: '변동', 6: '요동'}

eff = {(i(r['damage_type_id']), i(r['target_type_id'])): i(r['damage_factor']) for r in rd('type_efficacy.csv')}
pe = collections.defaultdict(dict)
for r in rd('type_efficacy_past.csv'):
    g = i(r['generation_id'])
    if g >= GEN: pe[(i(r['damage_type_id']), i(r['target_type_id']))][g] = i(r['damage_factor'])
for k, d in pe.items(): eff[k] = d[min(d)]
chart = {f'{a}': {f'{b}': eff.get((a, b), 100) for b in TYPES if eff.get((a, b), 100) != 100} for a in TYPES}
exp = collections.defaultdict(dict)
for r in rd('experience.csv'): exp[i(r['growth_rate_id'])][i(r['level'])] = i(r['experience'])
data = {'v': 1, 'types': {t: {'n': types_ko[t], 'en': types_en[t]} for t in TYPES}, 'chart': chart,
        'exp': {g: [exp[g][l] for l in range(1, 101)] for g in exp}, 'mons': mons, 'moves': moves,
        'starters': [387, 390, 393],
        # PokéStudy 스타팅: 1~5세대 스타팅 15마리
        'starters4': [1, 4, 7, 152, 155, 158, 252, 255, 258, 387, 390, 393, 495, 498, 501],
        'abilities': abilities, 'natures': natures, 'growth': GR_KO}
os.makedirs(os.path.join(OUT, 'img'), exist_ok=True)
json.dump(data, open(os.path.join(OUT, 'mon.json'), 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
n = 0
for f in os.listdir(IMG):
    if f.endswith('.png'): shutil.copy(os.path.join(IMG, f), os.path.join(OUT, 'img', f)); n += 1
print('mons', len(mons), 'moves', len(moves), 'img', n, 'bytes', os.path.getsize(os.path.join(OUT, 'mon.json')))
noevo = [(s, mons[s]['n']) for s in mons if not mons[s]['learn']]
print('기술 없음', noevo)
print('특성', len(abilities), '성격', len(natures))
