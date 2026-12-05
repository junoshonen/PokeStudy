// PokéStudy 모험 규칙: 지역(PokéRogue 바이옴) · 야생 출현 · 잡기(4세대 공식) · 경험치·레벨업·진화
import 'dart:convert';
import 'dart:math';

import 'fs.dart' as fs;
import 'dex.dart';
import 'items.dart' show items;
import 'px.dart' show gameContent;
import 'save.dart';

final _rnd = Random();

class Biome {
  final int id;
  final String key, name;
  final List<List<int>> pool; // 희귀도 단계 0~8 (흔함·조금 드묾·드묾·아주 드묾·매우 드묾·보스…)
  final List<List<String>> trainers;
  final int trainerChance;
  final List<List<int>> links; // [지역, 무게(1이면 늘, 2면 1/2 확률로 열림)]
  Biome(this.id, Map<String, dynamic> j)
      : key = j['key'],
        name = j['n'],
        pool = [for (final t in j['pool']) List<int>.from(t)],
        trainers = [for (final t in j['trainers']) List<String>.from(t)],
        trainerChance = j['trainerChance'] ?? 0,
        links = [for (final l in j['links']) List<int>.from(l)];
  bool get hasMons => pool.any((t) => t.isNotEmpty);
}

class World {
  final Map<int, Biome> biomes = {};
  bool ready = false;

  Future<void> load() async {
    if (ready) return;
    final t = await fs.fetchText(gameContent('mon/biomes.json'));
    if (t == null) throw '지역 자료를 불러오지 못했습니다';
    final j = jsonDecode(t);
    (j['biomes'] as Map).forEach((k, v) => biomes[int.parse(k)] = Biome(int.parse(k), Map<String, dynamic>.from(v)));
    _depth = {0: 0};
    final q = [0];
    while (q.isNotEmpty) {
      final x = q.removeAt(0);
      for (final l in biomes[x]?.links ?? const <List<int>>[]) {
        if (!_depth.containsKey(l[0])) {
          _depth[l[0]] = _depth[x]! + 1;
          q.add(l[0]);
        }
      }
    }
    ready = true;
  }

  /// 지역 레벨 (원작 스토리처럼 지역마다 정함, 준호님 11/20): 마을에서 몇 걸음 떨어졌는지로
  Map<int, int> _depth = {};
  static const _lvTable = [[2, 6], [7, 13], [13, 20], [20, 28], [28, 36], [36, 45], [45, 55]];
  int depthOf(Biome b) => _depth[b.id] ?? 6;
  List<int> lvRange(Biome b) => _lvTable[(_depth[b.id] ?? 6).clamp(0, _lvTable.length - 1)];

  /// 희귀도 단계별 실제 확률 (빈 칸은 아래 단계로 내려가는 것까지 셈) — 지도 '출현' 목록용
  List<double> tierOdds(Biome b) {
    const normal = [356, 124, 26, 5, 1], boss = [44, 14, 5, 1];
    final out = List<double>.filled(9, 0);
    void add(int t, double p, int floor) {
      while (t > floor && b.pool[t].isEmpty) {
        t--;
      }
      if (b.pool[t].isEmpty) t = b.pool.indexWhere((x) => x.isNotEmpty);
      if (t >= 0) out[t] += p;
    }
    for (var i = 0; i < 5; i++) {
      add(i, normal[i] / 512, 0);
    }
    for (var i = 0; i < 4; i++) {
      add(5 + i, boss[i] / 64, 5);
    }
    return out;
  }

  /// 다음 지역 후보 (PokéRogue: 무게 n이면 1/n 확률로 열림, 하나는 늘 열림). 포켓몬 없는 지역 뺌
  List<Biome> nextOf(Biome b) {
    final out = <Biome>[];
    for (final l in b.links) {
      final nb = biomes[l[0]];
      if (nb == null || !nb.hasMons) continue;
      if (l[1] <= 1 || _rnd.nextInt(l[1]) == 0) out.add(nb);
    }
    if (out.isEmpty) {
      final f = b.links.map((l) => biomes[l[0]]).whereType<Biome>().where((x) => x.hasMons).toList();
      if (f.isNotEmpty) out.add(f.first);
    }
    return out.isEmpty ? [biomes[0]!] : out;
  }

  /// 희귀도 뽑기 (PokéRogue arena.ts 그대로)
  int _tier(bool boss) {
    if (boss) {
      final v = _rnd.nextInt(64);
      return v >= 20 ? 5 : v >= 6 ? 6 : v >= 1 ? 7 : 8;
    }
    final v = _rnd.nextInt(512);
    return v >= 156 ? 0 : v >= 32 ? 1 : v >= 6 ? 2 : v >= 1 ? 3 : 4;
  }

  /// 야생 포켓몬 하나. 레벨 = 지역마다 정한 범위(lvRange), 모습 = 지역 목록 그대로 (partyAvg는 안 씀)
  Mon wild(Biome b, int partyAvg, {bool boss = false}) {
    var t = _tier(boss);
    while (t > (boss ? 5 : 0) && b.pool[t].isEmpty) {
      t--;
    }
    if (b.pool[t].isEmpty) t = 0;
    var pool = b.pool[t];
    if (pool.isEmpty) pool = b.pool.firstWhere((p) => p.isNotEmpty, orElse: () => [16]);
    var sp = pool[_rnd.nextInt(pool.length)];
    // 레벨 = 지역마다 정한 범위 (11/20 준호님: 원작 스토리처럼). 보스는 그 지역 최고 레벨 +0~3
    final r = lvRange(b);
    var lv = boss ? r[1] + _rnd.nextInt(4) : r[0] + _rnd.nextInt(r[1] - r[0] + 1);
    // 전설·환상은 보통 확률로는 안 나옴 — 관장·챔피언을 이겨 해금한 것만 따로 만남 (준호님 11/18, legendEncounter)
    for (var k = 0; k < 10 && (dex.sp(sp).tier == 'L' || dex.sp(sp).tier == 'M'); k++) {
      sp = b.pool[0].isEmpty ? 16 : b.pool[0][_rnd.nextInt(b.pool[0].length)];
    }
    sp = formFor(sp, lv);
    lv = max(lv, dex.sp(sp).minLv);
    return Mon.create(sp, lv); // 이로치 1/8192 (원작, 준호님)
  }

  /// 레벨이 모자라면 앞 단계로 (예: 5레벨 카스쿤 → 개무소)
  int formFor(int sp, int lv) {
    // 11/20: 원작 야생처럼 목록 모습 그대로 (레벨이 높다고 진화시키지 않음, 모자라면 앞 단계로만)
    for (var k = 0; k < 3 && dex.sp(sp).minLv > lv; k++) {
      final pre = _prev[sp];
      if (pre == null) break;
      sp = pre;
    }
    return sp;
  }

  /// 트레이너 포켓몬은 예전처럼 레벨 맞춰 진화한 모습
  int trainerForm(int sp, int lv) => formFor(wildForm(sp, lv), lv);

  /// 앞 단계 (진화 전)
  late final Map<int, int> _prev = {
    for (final e in dex.mons.entries)
      for (final ev in e.value.evo) ev['to'] as int: e.key,
  };

  /// 그 레벨에 맞는 진화 단계 (레벨 진화만, 갈래가 있으면 무작위)
  int wildForm(int sp, int lv) {
    var cur = sp;
    for (var k = 0; k < 3; k++) {
      final evs = dex.sp(cur).evo.where((e) => e['how'] == 'lv' && (e['lv'] as int) <= lv).toList();
      if (evs.isEmpty) break;
      cur = evs[_rnd.nextInt(evs.length)]['to'] as int;
    }
    return cur;
  }
}

final world = World();

// ───────── 볼 (4세대) ─────────
class Ball {
  final String id, name;
  const Ball(this.id, this.name);
}

const balls = [
  Ball('poke', '몬스터볼'),
  Ball('great', '슈퍼볼'),
  Ball('ultra', '하이퍼볼'),
  Ball('net', '넷트볼'),
  Ball('dusk', '다크볼'),
  Ball('quick', '퀵볼'),
  Ball('timer', '타이머볼'),
  Ball('repeat', '리피트볼'),
  Ball('nest', '네스트볼'),
  Ball('master', '마스터볼'),
];

String ballName(String id) => balls.firstWhere((b) => b.id == id, orElse: () => balls.first).name;

/// 4세대 포획 계산 (pokeplatinum 공식): 흔들림 수(0~3) 또는 4 = 잡음
int catchShakes({
  required Mon foe,
  required int hp,
  required int maxHp,
  required String status,
  required String ball,
  required int turn,
  required bool caughtBefore,
}) {
  if (ball == 'master') return 4;
  final s = foe.species;
  double mod = 10; // ×10
  switch (ball) {
    case 'great':
      mod = 15;
    case 'ultra':
      mod = 20;
    case 'net':
      mod = (s.types.contains(11) || s.types.contains(7)) ? 30 : 10;
    case 'nest':
      mod = max(10, 40 - foe.lv).toDouble();
    case 'repeat':
      mod = caughtBefore ? 30 : 10;
    case 'timer':
      mod = min(40, 10 + turn).toDouble();
    case 'dusk':
      mod = isNight() ? 35 : 10;
    case 'quick':
      mod = turn <= 1 ? 40 : 10;
  }
  var a = (s.catchRate * mod / 10) * (3 * maxHp - 2 * hp) / (3 * maxHp);
  if (status == 'slp' || status == 'frz') {
    a *= 2;
  } else if (status.isNotEmpty) {
    a *= 1.5;
  }
  if (a >= 255) return 4;
  if (a < 1) a = 1;
  final b = 1048560 / sqrt(sqrt(16711680 / a));
  var n = 0;
  for (; n < 4; n++) {
    if (_rnd.nextInt(65536) >= b) break;
  }
  return n;
}

// ───────── 경험치 ─────────
/// PokéStudy 경험치 배율: 원작의 5배 (준호님 11/18 — 퀴즈 한 판(200문제)쯤이면 최종 진화)
const expRate = 5;

/// 4세대: 기초경험치 × 상대 레벨 / 7 (트레이너면 ×1.5) ÷ 나눠 받는 수, × expRate
int expGain(Mon foe, {bool trainer = false, int share = 1}) {
  var e = foe.species.baseExp * foe.lv / 7 * expRate;
  if (trainer) e *= 1.5;
  return max(1, (e / max(1, share)).floor());
}

/// 레벨업 결과 (배울 기술·진화)
class LevelUp {
  final int from, to;
  final List<int> newMoves;
  LevelUp(this.from, this.to, this.newMoves);
}

/// 경험치 넣고 레벨 올리기 (100까지). 능력치는 계산식이라 저절로 바뀜, HP는 오른 만큼 더함
LevelUp addExp(Mon m, int gain) {
  final from = m.lv;
  final oldMax = m.maxHp;
  m.exp += gain;
  final g = m.species.growth;
  while (m.lv < 100 && m.exp >= dex.expAt(g, m.lv + 1)) {
    m.lv++;
    // 레벨업 때 친밀도 +10(100 미만) · +8(160 미만) · +5 — 원작보다 빠르게 (11/23 준호님: 너무 빡셈)
    m.happy = min(255, m.happy + (m.happy < 100 ? 10 : m.happy < 160 ? 8 : 5));
  }
  if (m.lv == 100) m.exp = min(m.exp, dex.expAt(g, 100));
  if (m.hp > 0) m.hp = min(m.maxHp, m.hp + (m.maxHp - oldMax));
  final nm = <int>[];
  for (final l in m.species.learn) {
    if (l[0] > from && l[0] <= m.lv && !nm.contains(l[1]) && !m.moves.any((x) => x[0] == l[1])) nm.add(l[1]);
  }
  return LevelUp(from, m.lv, nm);
}

/// 노력치 더하기 (한 능력치 255, 합 510까지)
void addEv(Mon m, Species foe) {
  for (var k = 0; k < 6; k++) {
    final total = m.ev.fold<int>(0, (a, b) => a + b);
    final add = min(foe.evYield[k], 510 - total);
    if (add > 0) m.ev[k] = min(255, m.ev[k] + add);
  }
}

/// 레벨·친밀도 진화할 수 있으면 진화할 포켓몬 번호
/// 밤 = 오후 6시 ~ 오전 6시 (11/24 준호님). 다크볼·밤낮 진화에 씀
bool isNight([DateTime? t]) {
  final h = (t ?? DateTime.now()).hour;
  return h >= 18 || h < 6;
}

/// 밤낮이 정해진 진화 (원작): 에브이·블래키 등. 다른 포켓몬은 언제든
const _dayOnly = {196}; // 에브이: 낮
const _nightOnly = {197}; // 블래키: 밤
bool evoTimeOk(int to) => _dayOnly.contains(to) ? !isNight() : (_nightOnly.contains(to) ? isNight() : true);

int? evolveTo(Mon m) {
  for (final e in m.species.evo) {
    if (!evoTimeOk(e['to'] as int)) continue;
    if (e['how'] == 'lv' && m.lv >= (e['lv'] as int)) return e['to'] as int;
    if (e['how'] == 'happy' && m.happy >= 160) return e['to'] as int;
    // 장소·기술·성별 등 PokéStudy에 없는 조건으로 진화하는 포켓몬은 그 레벨(자료상 30)이 되면 진화 (PokéStudy 규칙)
    //  단 진화의 돌로 대신하는 것(이브이 → 리피아 리프의돌·글레이시아 얼음의돌, 11/25)은 레벨로 저절로 진화하지 않음
    if (e['how'] == 'etc' && (items.evoOf[m.sp] ?? const []).any((x) => x.$1 == e['to'])) continue;
    if (e['how'] == 'etc' && m.lv >= (e['lv'] as int)) return e['to'] as int;
  }
  return null;
}

/// 진화. 토중몬 → 아이스크일 때 파티에 빈자리와 몬스터볼이 있으면 껍질몬이 생김 (원작, 11/24 준호님) — 생긴 껍질몬을 돌려줌
Mon? evolve(Mon m, int to) {
  final from = m.sp;
  final oldMax = m.maxHp;
  final keepNick = m.nick;
  m.sp = to;
  m.nick = keepNick;
  // 특성: 같은 칸 번호 유지
  final abs = m.species.abilities;
  if (abs.isNotEmpty && !abs.contains(m.ability)) m.ability = abs.first;
  if (m.hp > 0) m.hp = min(m.maxHp, m.hp + (m.maxHp - oldMax));
  if (from == 290 && to == 291 && save.party.length < 6 && save.count('poke-ball') > 0) {
    final s = Mon.create(292, m.lv, shiny: m.shiny);
    s.nature = m.nature;
    s.iv = List.of(m.iv);
    s.ev = List.of(m.ev);
    s.moves = [for (final x in m.moves) List.of(x)];
    s.gender = '';
    s.hp = s.maxHp;
    s.caughtAt = DateTime.now().millisecondsSinceEpoch;
    save.addItem('poke-ball', -1);
    save.party.add(s);
    save.seen.add(292);
    save.caught.add(292);
    return s;
  }
  return null;
}


// ───────── 전설의 포켓몬 해금 (준호님 11/18) ─────────
// 관장을 이기면 1점, 챔피언 3점 → 3점마다 아직 해금 안 한 전설·환상 하나가 무작위로 해금 (save.opts['legends'])
// 해금했지만 아직 못 잡은 전설은 모험하기에서 만날 때마다 20%로 나타남 (레벨 = 파티 평균 + 5)
List<int> unlockedLegends(Map<String, dynamic> opts) => [for (final x in (opts['legends'] as List? ?? const [])) (x as num).toInt()];

/// 점수 더하고, 해금된 전설 번호들을 돌려줌
List<int> addLegendPoints(Map<String, dynamic> opts, Map<String, int> stats, int pts) {
  stats['lp'] = (stats['lp'] ?? 0) + pts;
  final got = <int>[];
  final have = unlockedLegends(opts);
  while ((stats['lp'] ?? 0) >= 3) {
    stats['lp'] = stats['lp']! - 3;
    final left = [for (final s in dex.mons.values) if ((s.tier == 'L' || s.tier == 'M') && !have.contains(s.id)) s];
    if (left.isEmpty) break;
    // 종족값 합이 낮을수록 잘 나오고 높을수록 드물게, 이어지게 (11/19 준호님)
    //   무게 = ((740 - 종족값 합) / 30)² : 580(호수 셋) 28 · 600(뮤·세레비 등) 22 · 670(루기아·디아루가) 5.4 · 680(뮤츠) 4 · 720(아르세우스) 0.4
    double w(Species sp) {
      final bst = sp.base.reduce((a, b) => a + b);
      final x = max(20, 740 - bst) / 30;
      return x * x;
    }
    final total = left.fold<double>(0, (a, sp) => a + w(sp));
    var roll = _rnd.nextDouble() * total;
    var id = left.last.id;
    for (final sp in left) {
      roll -= w(sp);
      if (roll <= 0) {
        id = sp.id;
        break;
      }
    }
    have.add(id);
    got.add(id);
  }
  opts['legends'] = have;
  return got;
}

/// 모험에서 이번에 전설을 만날지 (해금했고 아직 안 잡은 것 중에서)
Mon? legendEncounter(Map<String, dynamic> opts, Set<int> caught, int partyAvg) {
  final wait = [for (final id in unlockedLegends(opts)) if (!caught.contains(id)) id];
  if (wait.isEmpty || _rnd.nextDouble() >= .2) return null;
  final id = wait[_rnd.nextInt(wait.length)];
  return Mon.create(id, (partyAvg + 2).clamp(5, 100));
}
