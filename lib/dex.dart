// PokéStudy 도감 자료 (content/mon/mon.json: 1~5세대 649마리 (12/8 5세대 추가), PokeAPI 공식 자료 → tools/mon/build.py)
// + 내 포켓몬 한 마리(개체값·노력치·성격·특성·기술) — 4세대 규칙
import 'dart:convert';
import 'dart:math';

import 'fs.dart' as fs;
import 'px.dart' show gameContent;

class Species {
  final int id;
  final String name, en;
  final List<int> types;
  final List<int> base; // HP 공 방 특공 특방 스피드
  final int catchRate, baseExp, growth, genderRate; // genderRate: -1 무성, 0~8 (암컷 비율 = /8)
  final String tier; // N 보통 · B 아기 · L 전설 · M 환상
  final int minLv;
  final List<List<int>> learn; // [레벨, 기술]
  final List<Map<String, dynamic>> evo;
  final List<int> abilities;
  final String genus, flavor; // 분류(○○포켓몬)·도감 설명
  final double height, weight; // m · kg
  final List<int> evYield; // 쓰러뜨리면 주는 노력치
  Species.fromJson(this.id, Map<String, dynamic> j)
      : name = j['n'] ?? '',
        en = j['en'] ?? '',
        types = List<int>.from(j['t']),
        base = List<int>.from(j['s']),
        catchRate = j['cr'] ?? 45,
        baseExp = j['bx'] ?? 60,
        growth = j['g'] ?? 2,
        genderRate = j['gr'] ?? 4,
        tier = j['tier'] ?? 'N',
        minLv = j['min'] ?? 1,
        learn = [for (final x in (j['learn'] as List? ?? [])) List<int>.from(x)],
        evo = [for (final x in (j['evo'] as List? ?? [])) Map<String, dynamic>.from(x)],
        abilities = List<int>.from(j['ab'] ?? const []),
        genus = j['gn'] ?? '',
        flavor = j['fx'] ?? '',
        height = ((j['ht'] ?? 0) as num).toDouble(),
        weight = ((j['wt'] ?? 0) as num).toDouble(),
        evYield = List<int>.from(j['ey'] ?? const [0, 0, 0, 0, 0, 0]);

  int get gen => id <= 151 ? 1 : id <= 251 ? 2 : id <= 386 ? 3 : id <= 493 ? 4 : 5;
}

class MoveData {
  final int id, type, power, acc, pp, pri;
  final String name, en, cls; // P 물리 · S 특수 · X 변화
  final String desc; // 한국어 설명 (tools/mon/move_desc.py)
  MoveData.fromJson(this.id, Map<String, dynamic> j)
      : name = j['n'] ?? '',
        desc = j['d'] ?? '',
        en = j['en'] ?? '',
        type = j['t'] ?? 1,
        cls = j['c'] ?? 'P',
        power = j['p'] ?? 0,
        acc = j['a'] ?? 0,
        pp = j['pp'] ?? 20,
        pri = j['pri'] ?? 0;
}

String typeNameOf(int t) => dex.typeName[t] ?? '';
String clsName(MoveData m) => m.cls == 'P' ? '물리' : m.cls == 'S' ? '특수' : '변화';

class Dex {
  bool ready = false;
  String? error;
  final Map<int, Species> mons = {};
  final Map<int, MoveData> moves = {};
  final Map<int, String> typeName = {};
  final Map<int, Map<int, int>> chart = {}; // 공격 타입 → {방어 타입: 배율%} (없으면 100)
  final Map<int, ({String n, String en, String d})> abilities = {};
  final List<({int id, String n, String en, int up, int dn})> natures = [];
  final Map<String, int> moveByEn = {}; // 쇼다운 id(소문자·기호 없음) → 기술 번호
  final Map<String, int> monByEn = {};
  final Map<int, String> growthName = {};
  final Map<int, List<int>> exp = {};
  List<int> starters = const [];

  Future<void> load() async {
    if (ready) return;
    try {
      final t = await fs.fetchText(gameContent('mon/mon.json'));
      if (t == null) throw '자료 없음';
      final j = jsonDecode(t) as Map<String, dynamic>;
      (j['mons'] as Map).forEach((k, v) => mons[int.parse(k)] = Species.fromJson(int.parse(k), Map<String, dynamic>.from(v)));
      (j['moves'] as Map).forEach((k, v) => moves[int.parse(k)] = MoveData.fromJson(int.parse(k), Map<String, dynamic>.from(v)));
      (j['types'] as Map).forEach((k, v) => typeName[int.parse(k)] = v['n']);
      (j['chart'] as Map? ?? {}).forEach((k, v) => chart[int.parse(k)] = {
            for (final e in (v as Map).entries) int.parse(e.key): (e.value as num).toInt()
          });
      (j['abilities'] as Map? ?? {})
          .forEach((k, v) => abilities[int.parse(k)] = (n: v['n'] ?? '', en: v['en'] ?? '', d: v['d'] ?? ''));
      for (final n in (j['natures'] as List? ?? [])) {
        natures.add((id: n['id'], n: n['n'], en: n['en'] ?? 'Hardy', up: n['up'], dn: n['dn']));
      }
      moves.forEach((k, m) => moveByEn[sdId(m.en)] = k);
      mons.forEach((k, m) => monByEn[sdId(sdSpecies(m.en))] = k);
      (j['growth'] as Map? ?? {}).forEach((k, v) => growthName[int.parse(k)] = v);
      (j['exp'] as Map).forEach((k, v) => exp[int.parse(k)] = List<int>.from(v));
      starters = List<int>.from(j['starters4'] ?? j['starters'] ?? const []);
      ready = true;
    } catch (e) {
      error = '$e';
    }
  }

  Species sp(int id) => mons[id]!;

  /// 쇼다운식 이름 (소문자, 글자·숫자만): "Thunder Shock" → thundershock
  /// 쇼다운 이름: 니드런♀·♂ = Nidoran-F·M (11/24: 예전엔 'nidoran'이 돼 엔진이 못 만들어 한 번도 안 나왔음)
  static String sdSpecies(String en) => en.replaceAll('♀', '-F').replaceAll('♂', '-M');
  static String sdId(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  int expAt(int growth, int lv) => exp[growth]?[(lv - 1).clamp(0, 99)] ?? lv * lv * lv;
}

final dex = Dex();
final _rnd = Random();

/// 내 포켓몬 한 마리 (세이브에 그대로 들어감)
class Mon {
  String uid;
  int sp;
  String? nick;
  int lv, exp;
  int nature; // 1~25
  int ability; // 특성 번호
  List<int> iv; // 0~31
  List<int> ev; // 0~255 (합 510)
  List<List<int>> moves; // [기술, 남은 PP]
  bool shiny;
  String gender; // m f ''
  int hp; // 지금 HP
  int? bp; // 박스 칸 번호 (박스 30칸 × 몇 번째, 빈칸 있게 — PC 끌어 옮기기)
  String status; // par brn psn tox slp frz ''
  int happy;
  String? item;
  int caughtAt;
  String ball;

  Mon({
    required this.uid,
    required this.sp,
    this.nick,
    required this.lv,
    required this.exp,
    required this.nature,
    required this.ability,
    required this.iv,
    required this.ev,
    required this.moves,
    required this.shiny,
    required this.gender,
    required this.hp,
    this.status = '',
    this.happy = 70,
    this.item,
    required this.caughtAt,
    this.ball = 'poke',
  });

  Species get species => dex.sp(sp);
  String get name => nick ?? species.name;

  /// 4세대 능력치 계산
  List<int> get stats {
    final b = species.base;
    final n = dex.natures.firstWhere((x) => x.id == nature, orElse: () => dex.natures.first);
    final out = <int>[];
    for (var k = 0; k < 6; k++) {
      final core = ((2 * b[k] + iv[k] + ev[k] ~/ 4) * lv) ~/ 100;
      if (k == 0) {
        out.add(sp == 292 ? 1 : core + lv + 10); // 껍질몬 HP 1
      } else {
        var v = core + 5;
        if (n.up != n.dn) {
          if (n.up == k + 1) v = v * 110 ~/ 100;
          if (n.dn == k + 1) v = v * 90 ~/ 100;
        }
        out.add(v);
      }
    }
    return out;
  }

  int get maxHp => stats[0];

  Map<String, dynamic> toJson() => {
        'u': uid,
        's': sp,
        if (nick != null) 'nk': nick,
        'l': lv,
        'x': exp,
        'na': nature,
        'ab': ability,
        'iv': iv,
        'ev': ev,
        // Firestore는 배열 안의 배열을 못 받음 → 기술은 {i: 번호, p: 남은 PP}로
        'm': [for (final x in moves) {'i': x[0], 'p': x[1]}],
        if (shiny) 'sh': 1,
        'g': gender,
        'hp': hp,
        if (status.isNotEmpty) 'st': status,
        'hap': happy,
        if (item != null) 'it': item,
        'at': caughtAt,
        'b': ball,
        if (bp != null) 'bp': bp,
      };

  factory Mon.fromJson(Map<String, dynamic> j) => Mon(
        uid: j['u'],
        sp: j['s'],
        nick: j['nk'],
        lv: j['l'],
        exp: j['x'] ?? 0,
        nature: j['na'] ?? 1,
        ability: j['ab'] ?? 0,
        iv: List<int>.from(j['iv']),
        ev: List<int>.from(j['ev']),
        moves: [
          for (final m in j['m'])
            m is Map ? [(m['i'] as num).toInt(), (m['p'] as num).toInt()] : List<int>.from(m as List)
        ],
        shiny: j['sh'] == 1,
        gender: j['g'] ?? '',
        hp: j['hp'] ?? 1,
        status: j['st'] ?? '',
        happy: j['hap'] ?? 70,
        item: j['it'],
        caughtAt: j['at'] ?? 0,
        ball: j['b'] ?? 'poke',
      )..bp = (j['bp'] as num?)?.toInt();

  /// 새로 만들기 (야생·스타팅): 개체값 무작위, 성격·특성·성별 무작위, 그 레벨까지 배운 마지막 기술 4개
  factory Mon.create(int sp, int lv, {bool? shiny}) {
    final s = dex.sp(sp);
    final known = <int>[];
    for (final l in s.learn) {
      if (l[0] <= lv && !known.contains(l[1])) known.add(l[1]);
    }
    final last4 = known.length > 4 ? known.sublist(known.length - 4) : known;
    String g;
    if (s.genderRate < 0) {
      g = '';
    } else {
      g = _rnd.nextInt(8) < s.genderRate ? 'f' : 'm';
    }
    final m = Mon(
      uid: '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36)}',
      sp: sp,
      lv: lv,
      exp: dex.expAt(s.growth, lv),
      nature: 1 + _rnd.nextInt(25),
      ability: s.abilities.isEmpty ? 0 : s.abilities[_rnd.nextInt(s.abilities.length)],
      iv: List.generate(6, (_) => _rnd.nextInt(32)),
      ev: List.filled(6, 0),
      moves: [for (final mv in last4) [mv, dex.moves[mv]?.pp ?? 20]],
      shiny: shiny ?? _rnd.nextInt(8192) == 0, // 4세대 이로치 1/8192
      gender: g,
      hp: 1,
      caughtAt: DateTime.now().millisecondsSinceEpoch,
    );
    m.hp = m.maxHp;
    return m;
  }
}
