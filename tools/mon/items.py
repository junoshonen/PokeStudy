# PokéStudy 상점·가방 자료 — PokeAPI CSV(한국어 이름·설명, 4세대 기술머신·진화 도구) → content/mon/items.json
#   python3 tools/mon/items.py <PokeAPI data/v2/csv 폴더>
# 값: 4세대(플라티나) 프렌들리숍·백화점 값. 원작에서 안 파는 것(진화의 돌·연결의 끈·기술머신 전부)은 PokéStudy 규칙 값 (아래 RULE 표시)
import csv, json, os, sys, collections
P = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'content', 'mon', 'items.json')
KO = 3
def rd(n): return list(csv.DictReader(open(os.path.join(P, n), encoding='utf-8')))
def i(v, d=None): return int(v) if v not in (None, '') else d

items = {r['identifier']: r for r in rd('items.csv')}
byid = {i(r['id']): r['identifier'] for r in rd('items.csv')}
ko = {i(r['item_id']): r['name'] for r in rd('item_names.csv') if i(r['local_language_id']) == KO}
desc = {}
for r in rd('item_flavor_text.csv'):
    if i(r['language_id']) == KO:
        k = i(r['item_id']); vg = i(r['version_group_id'])
        if k not in desc or vg > desc[k][0]: desc[k] = (vg, ' '.join(r['flavor_text'].split()))

# (식별자, 분류, 값, 효과) — 분류: ball 볼 · med 회복 · status 상태 · pp · revive 기력 · battle 배틀 · evo 진화
# 효과: hp=회복량(0=전부) / cure=고치는 상태 / revive=기력 회복 비율 / stat=올리는 능력치 / ball=볼 이름
LIST = [
    ('poke-ball', 'ball', 200, {'ball': 'poke'}),
    ('great-ball', 'ball', 600, {'ball': 'great'}),
    ('ultra-ball', 'ball', 1200, {'ball': 'ultra'}),
    ('net-ball', 'ball', 1000, {'ball': 'net'}),
    ('nest-ball', 'ball', 1000, {'ball': 'nest'}),
    ('repeat-ball', 'ball', 1000, {'ball': 'repeat'}),
    ('timer-ball', 'ball', 1000, {'ball': 'timer'}),
    ('dusk-ball', 'ball', 1000, {'ball': 'dusk'}),
    ('quick-ball', 'ball', 1000, {'ball': 'quick'}),
    ('heal-ball', 'ball', 300, {'ball': 'heal'}),
    ('potion', 'med', 300, {'hp': 20}),
    ('super-potion', 'med', 700, {'hp': 50}),
    ('hyper-potion', 'med', 1200, {'hp': 200}),
    ('max-potion', 'med', 2500, {'hp': 0}),
    ('full-restore', 'med', 3000, {'hp': 0, 'cure': 'all'}),
    ('fresh-water', 'med', 200, {'hp': 50}),
    ('soda-pop', 'med', 300, {'hp': 60}),
    ('lemonade', 'med', 350, {'hp': 80}),
    ('moomoo-milk', 'med', 500, {'hp': 100}),
    ('antidote', 'status', 100, {'cure': 'psn'}),
    ('paralyze-heal', 'status', 200, {'cure': 'par'}),
    ('burn-heal', 'status', 250, {'cure': 'brn'}),
    ('ice-heal', 'status', 250, {'cure': 'frz'}),
    ('awakening', 'status', 250, {'cure': 'slp'}),
    ('full-heal', 'status', 600, {'cure': 'all'}),
    ('revive', 'revive', 1500, {'revive': 50}),
    ('max-revive', 'revive', 4000, {'revive': 100}),  # RULE (원작은 안 팖)
    ('ether', 'pp', 1200, {'pp': 10, 'one': 1}),  # RULE
    ('max-ether', 'pp', 2000, {'pp': 0, 'one': 1}),  # RULE
    ('elixir', 'pp', 3000, {'pp': 10}),  # RULE
    ('max-elixir', 'pp', 4500, {'pp': 0}),  # RULE
    ('x-attack', 'battle', 500, {'stat': 'atk'}),
    ('x-defense', 'battle', 550, {'stat': 'def'}),
    ('x-sp-atk', 'battle', 350, {'stat': 'spa'}),
    ('x-sp-def', 'battle', 350, {'stat': 'spd'}),
    ('x-speed', 'battle', 350, {'stat': 'spe'}),
    ('x-accuracy', 'battle', 950, {'stat': 'accuracy'}),
    ('dire-hit', 'battle', 650, {'crit': 1}),
    ('guard-spec', 'battle', 700, {'mist': 1}),
    ('fire-stone', 'evo', 2100, {}),  # RULE: 진화의 돌·연결의 끈
    ('water-stone', 'evo', 2100, {}),
    ('thunder-stone', 'evo', 2100, {}),
    ('leaf-stone', 'evo', 2100, {}),
    ('moon-stone', 'evo', 2100, {}),
    ('sun-stone', 'evo', 2100, {}),
    ('shiny-stone', 'evo', 2100, {}),
    ('dusk-stone', 'evo', 2100, {}),
    ('dawn-stone', 'evo', 2100, {}),
    ('ice-stone', 'evo', 2100, {}),  # RULE: 글레이시아용 (원작 4세대는 얼음바위, 11/25 준호님)
    ('linking-cord', 'evo', 3000, {}),  # 교환 진화 대신 (준호님)
    ('deep-sea-tooth', 'evo', 3000, {}),  # 진주몽 → 헌테일 (11/25 준호님: 연결의 끈은 늘 헌테일이라 분홍장이를 못 얻었음)
    ('deep-sea-scale', 'evo', 3000, {}),  # 진주몽 → 분홍장이
]
out = []
for ident, cat, price, eff in LIST:
    r = items[ident]; k = i(r['id'])
    name = ko.get(k, ident)
    d = desc.get(k, (0, ''))[1]
    if ident == 'linking-cord':
        name = '연결의 끈'
        d = '교환해야 진화하는 포켓몬에게 쓰면 진화한다. (PokéStudy에서는 교환 대신)'
    if ident == 'deep-sea-tooth':
        d = '진주몽에게 쓰면 헌테일로 진화한다. (PokéStudy에서는 지니고 교환 대신)'
    if ident == 'deep-sea-scale':
        d = '진주몽에게 쓰면 분홍장이로 진화한다. (PokéStudy에서는 지니고 교환 대신)'
    out.append({'id': ident, 'n': name, 'c': cat, 'p': price, 'd': d, **eff})

# 기술머신 (플라티나 TM01~92) — 값: 위력 100 이상 5000 · 70 이상 3000 · 그 밖 2000 (RULE)
moves = {i(r['id']): r for r in rd('moves.csv')}
mko = {i(r['move_id']): r['name'] for r in rd('move_names.csv') if i(r['local_language_id']) == KO}
tms = {}
for r in rd('machines.csv'):
    if i(r['version_group_id']) == 9 and i(r['machine_number']) <= 92:
        n = i(r['machine_number']); mv = i(r['move_id'])
        pw = i(moves[mv]['power'], 0)
        price = 5000 if pw >= 100 else 3000 if pw >= 70 else 2000
        nm = mko.get(mv, '')
        jo = '을' if nm and (ord(nm[-1]) - 0xAC00) % 28 else '를'
        out.append({'id': f'tm{n:02d}', 'n': f'기술머신{n:02d} {nm}', 'c': 'tm', 'p': price, 'move': mv,
                    'd': f'{nm}{jo} 포켓몬에게 가르친다. 한 번 쓰면 없어진다.'})
        tms[mv] = n

# 비전머신 01~08 (플라티나, 11/23 준호님) — 원작 비매품, 값 3000 (RULE). 번호는 101~108로 (id tm101…)
for r in rd('machines.csv'):
    if i(r['version_group_id']) == 9 and i(r['machine_number']) > 100:
        n = i(r['machine_number']); mv = i(r['move_id']); nm = mko.get(mv, '')
        jo = '을' if nm and (ord(nm[-1]) - 0xAC00) % 28 else '를'
        out.append({'id': f'tm{n}', 'n': f'비전머신{n - 100:02d} {nm}', 'c': 'tm', 'p': 3000, 'move': mv,
                    'd': f'{nm}{jo} 포켓몬에게 가르친다. 몇 번이든 쓸 수 있다.', 'keep': 1})
        tms[mv] = n

# 궁극기·용성군 (원작은 기술 가르침, 11/23 준호님: 기술머신처럼) — 값 10000 (RULE), 번호 201~, 배울 수 있는 포켓몬 = 플라티나 가르침(방법 3)
ULT = [338, 307, 308, 434]  # 하드플랜트·블래스트번·하이드로캐논·용성군
for j, mv in enumerate(ULT):
    nm = mko.get(mv, ''); n = 201 + j
    jo = '을' if nm and (ord(nm[-1]) - 0xAC00) % 28 else '를'
    out.append({'id': f'tm{n}', 'n': f'궁극기 {nm}', 'c': 'tm', 'p': 10000, 'move': mv,
                'd': f'{nm}{jo} 포켓몬에게 가르친다. 한 번 쓰면 없어진다.'})
ult = {mv: 201 + j for j, mv in enumerate(ULT)}

# 모든 기술 (11/23 준호님: 존재하는 모든 기술을 기술머신으로) — PokéStudy 기술 중 위에 없는 것, 번호 1000+기술번호 (id tm1NNN), cat 'tmx'
import json as _json
_have = {int(k) for k in _json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'content', 'mon', 'mon.json')))['moves']}
_known = set(tms) | set(ult)
allmv = {}
for mv in sorted(_have - _known - {165}):  # 165 몸부림 뺌
    nm = mko.get(mv, '')
    if not nm: continue
    pw = i(moves[mv]['power'], 0)
    price = 5000 if pw >= 100 else 3000 if pw >= 70 else 2000
    jo = '을' if (ord(nm[-1]) - 0xAC00) % 28 else '를'
    out.append({'id': f'tm{1000 + mv}', 'n': f'기술머신 {nm}', 'c': 'tmx', 'p': price, 'move': mv,
                'd': f'{nm}{jo} 포켓몬에게 가르친다. 한 번 쓰면 없어진다.'})
    allmv[mv] = 1000 + mv

# 기술머신으로 배울 수 있는 포켓몬 (플라티나 기준, pokemon_move_method 4 = machine)
can = collections.defaultdict(set)
for r in rd('pokemon_moves.csv'):
    if (i(r['version_group_id']) == 9 and i(r['pokemon_move_method_id']) == 4 and i(r['pokemon_id']) <= 493) or \
       (i(r['version_group_id']) == 11 and i(r['pokemon_move_method_id']) == 4 and 494 <= i(r['pokemon_id']) <= 649):  # 5세대 포켓몬: 블랙·화이트 기술머신
        mv = i(r['move_id'])
        if mv in tms: can[i(r['pokemon_id'])].add(tms[mv])
# 모든 기술: 4세대(DP·Pt·HGSS)에서 어떤 방법으로든 배우는 포켓몬
for r in rd('pokemon_moves.csv'):
    pid_ = i(r['pokemon_id'])
    if i(r['move_id']) in allmv and ((i(r['version_group_id']) in (8, 9, 10) and pid_ <= 493) or (i(r['version_group_id']) == 11 and pid_ <= 649)):  # 5세대 포켓몬·5세대 기술은 블랙·화이트
        can[i(r['pokemon_id'])].add(allmv[i(r['move_id'])])
for r in rd('pokemon_moves.csv'):
    if ((i(r['version_group_id']) == 9 and i(r['pokemon_id']) <= 493) or (i(r['version_group_id']) == 11 and 494 <= i(r['pokemon_id']) <= 649)) and i(r['pokemon_move_method_id']) == 3 and i(r['move_id']) in ult:
        can[i(r['pokemon_id'])].add(ult[i(r['move_id'])])

# 진화 도구: {포켓몬: [[진화 후, 도구 id]]} — 교환 진화(도구 지니고 교환 포함)는 '연결의 끈'
evo = collections.defaultdict(list)
spec = {i(r['id']): r for r in rd('pokemon_species.csv')}
for r in rd('pokemon_evolution.csv'):
    to = i(r['evolved_species_id'])
    if to > 649: continue
    frm = i(spec[to]['evolves_from_species_id'])
    trig = i(r['evolution_trigger_id'])
    if trig == 3 and r['trigger_item_id']:
        it = byid[i(r['trigger_item_id'])]
        if it == 'ice-stone' and to != 471: continue  # 얼음의돌은 글레이시아만 (식스테일·모래두지 알로라 모습 진화 빼기)
        if any(x['id'] == it for x in out): evo[frm].append([to, it])
    elif trig == 2:
        held = byid.get(i(r['held_item_id'])) if r.get('held_item_id') else None
        evo[frm].append([to, held if held in ('deep-sea-tooth', 'deep-sea-scale') else 'linking-cord'])
for k in evo:
    seen = set(); evo[k] = [e for e in evo[k] if not (tuple(e) in seen or seen.add(tuple(e)))]

# 학습장치 (11/23 준호님: 상점에서 한 번만, 켜면 안 싸운 파티도 경험치 절반 — 원작 4세대는 비매품)
# 포핀 (PokéStudy 규칙, 11/24): 친밀도 +30, 진화 주머니. 원작의 포핀(콘테스트용)과 다름 — pc.dart _useItem
out.append({'id': 'poffin', 'n': '포핀', 'c': 'happy', 'p': 700, 'happy': 30, 'd': '포켓몬이 좋아하는 과자. 먹이면 친밀도가 오른다. 친밀도로 진화하는 포켓몬은 아주 친해지면 바로 진화한다.'})
out.append({'id': 'exp-share', 'n': '학습장치', 'c': 'key', 'p': 30000, 'd': '켜 두면 싸우지 않은 파티 포켓몬도 경험치를 절반 받는다. 설정에서 켜고 끈다. 하나만 살 수 있다.'})

json.dump({'v': 1, 'items': out, 'tm': {str(k): sorted(v) for k, v in sorted(can.items())}, 'evo': {str(k): v for k, v in sorted(evo.items())}},
          open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'items', len(can), 'tm mons', len(evo), 'evo')
