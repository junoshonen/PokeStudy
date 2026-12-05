// PokéStudy 배틀하기: 랜덤 트레이너 (직업·이름·파티) + 상금
// 난이도 = 내 파티 세기(레벨 높은 순 앞 3마리 평균, 마릿수) + 이번 배틀의 연승 수
// 상금 = 직업별 기본 금액(반바지 꼬마 8 ~ 엘리트 100 · 신사 240, 11/19 준호님 차등) × 상대 파티 최고 레벨 / 지면 내 파티 최고 레벨 × 8 (배지 0개 기준)
import 'dart:math';

import 'dex.dart';
import 'world.dart';

final _rnd = Random();

class TrainerClass {
  final String name; // 직업 이름 (예: 반바지 꼬마)
  final String sex; // m f
  final int pay; // 기본 상금
  final List<int> types; // 즐겨 쓰는 타입 (비면 아무 타입)
  final int minLv; // 이 레벨쯤부터 나옴
  final int img; // 그림 번호 (content/game/img/tr/번호.png — 준호님이 준 트레이너 그림판에서 자름, tools/game/trainers)
  const TrainerClass(this.name, this.sex, this.pay, this.types, this.img, {this.minLv = 0});
}

// 타입: 1 노말 2 격투 3 비행 4 독 5 땅 6 바위 7 벌레 8 고스트 9 강철 10 불꽃 11 물 12 풀 13 전기 14 에스퍼 15 얼음 16 드래곤 17 악
const trainerClasses = [
  TrainerClass('반바지 꼬마', 'm', 8, [1, 7, 3], 2),
  TrainerClass('짧은 치마', 'f', 8, [1, 12], 5),
  TrainerClass('곤충채집 소년', 'm', 10, [7], 99),
  TrainerClass('캠핑보이', 'm', 12, [5, 6, 1], 23),
  TrainerClass('피크닉걸', 'f', 12, [12, 1], 9),
  TrainerClass('새조련사', 'f', 24, [3], 18, minLv: 8),
  TrainerClass('낚시꾼', 'm', 28, [11], 25, minLv: 8),
  TrainerClass('등산가', 'm', 36, [6, 5, 2], 65, minLv: 10),
  TrainerClass('태권왕', 'm', 40, [2], 44, minLv: 12),
  TrainerClass('배틀걸', 'f', 40, [2], 55, minLv: 12),
  TrainerClass('오컬트마니아', 'f', 32, [8, 14], 62, minLv: 14),
  TrainerClass('초능력자', 'f', 44, [14], 95, minLv: 14),
  TrainerClass('선원', 'm', 36, [11, 2], 38, minLv: 14),
  TrainerClass('폭주족', 'm', 40, [4, 10, 17], 54, minLv: 16),
  TrainerClass('과학자', 'm', 56, [13, 9, 4], 45, minLv: 18),
  TrainerClass('포켓몬 브리더', 'f', 48, [], 41, minLv: 10),
  TrainerClass('포켓몬 레인저', 'm', 72, [12, 7, 3], 34, minLv: 20),
  TrainerClass('포켓몬 레인저', 'f', 72, [12, 11, 1], 33, minLv: 20),
  TrainerClass('엘리트 트레이너', 'm', 100, [], 10, minLv: 22),
  TrainerClass('엘리트 트레이너', 'f', 100, [], 12, minLv: 22),
  TrainerClass('드래곤 조련사', 'm', 96, [16], 90, minLv: 35),
  TrainerClass('신사', 'm', 240, [1, 10], 67, minLv: 25),
];

const _boyNames = ['민수', '지훈', '현우', '준서', '도윤', '시우', '하준', '태양', '건우', '성민', '재원', '동현', '우진', '승호', '영재'];
const _girlNames = ['서연', '지민', '수아', '하은', '유나', '예린', '다은', '소율', '민지', '채원', '나연', '세아', '지우', '하린', '은비'];

/// 상금 배율: 원작의 4배 (준호님 11/18 — 돈 벌기가 너무 빡셈)
const prizeRate = 4;

class Trainer {
  final TrainerClass cls;
  final String given;
  final List<Mon> mons;
  final List<(String, int)> gifts; // 이기면 받는 도구 (관장·챔피언)
  final bool special;
  Trainer(this.cls, this.given, this.mons, {this.gifts = const [], this.special = false});
  String get name => '${cls.name} $given';
  int get prize => cls.pay * mons.map((m) => m.lv).reduce(max) * prizeRate;
}

/// 내 파티 세기: 레벨 높은 순 앞 3마리 평균
int partyPower(List<Mon> party) {
  final lv = [for (final m in party) m.lv]..sort((a, b) => b - a);
  final top = lv.take(3).toList();
  return (top.reduce((a, b) => a + b) / top.length).round();
}

/// 지면 잃는 돈 (원작: 내 파티 최고 레벨 × 배지 수에 따른 금액, 배지 0개 = 8)
int loseMoney(List<Mon> party, int have) {
  final top = party.map((m) => m.lv).reduce(max);
  return min(have, top * 8);
}

/// 랜덤 트레이너 하나. streak = 이번 배틀에서 이긴 수 (조금씩 세짐)
// ───────── 관장·챔피언 (가끔 나옴, 원작 팀의 희귀한 포켓몬, 보상 많음 — 준호님 11/18) ─────────
// 그림 = 준호님이 준 BW2 트레이너 그림판(월드 토너먼트 그림)에서 자름. 팀 = 원작(플라티나 등) 팀, 레벨이 모자라면 앞 단계로
class Special {
  final String title, name, sex;
  final int img, pay;
  final List<int> team; // 마지막이 에이스
  final bool champ;
  const Special(this.title, this.name, this.sex, this.img, this.pay, this.team, {this.champ = false});
}

const specials = [
  Special('관장', '강석', 'm', 118, 300, [74, 95, 408]),
  Special('관장', '유채', 'f', 119, 300, [420, 387, 407]),
  Special('관장', '자두', 'f', 121, 300, [307, 67, 448]),
  Special('관장', '맥시', 'm', 122, 300, [130, 195, 419]),
  Special('관장', '멜리사', 'f', 120, 300, [355, 93, 429]),
  Special('관장', '동관', 'm', 123, 300, [82, 208, 411]),
  Special('관장', '무청', 'f', 124, 300, [215, 221, 478, 460]),
  Special('관장', '전진', 'm', 125, 300, [26, 135, 405, 466]),
  Special('관장', '사도', 'm', 109, 300, [57, 62]),
  Special('관장', '민지', 'f', 110, 300, [218, 324, 219]),
  Special('관장', '이향', 'f', 105, 300, [148, 230, 334]),
  Special('챔피언', '난천', 'f', 81, 600, [442, 407, 468, 448, 350, 445], champ: true),
  Special('챔피언', '목호', 'm', 127, 600, [130, 142, 230, 6, 373, 149], champ: true),
  Special('챔피언', '성호', 'm', 128, 600, [227, 344, 346, 348, 306, 376], champ: true),
  Special('챔피언', '윤진', 'm', 129, 600, [73, 340, 272, 321, 130, 350], champ: true),
  Special('챔피언', '그린', 'm', 126, 600, [18, 65, 112, 103, 59, 130], champ: true),
];

Trainer? _special(List<Mon> party, int pow) {
  final r = _rnd.nextDouble();
  // 챔피언 3% (내 파티가 30레벨쯤부터) · 관장 10%
  final champ = pow >= 30 && r < .03;
  if (!champ && (r >= .13 || pow < 8)) return null; // 관장은 8레벨쯤부터
  final pool = [for (final s in specials) if (s.champ == champ) s];
  final sp = pool[_rnd.nextInt(pool.length)];
  final n = champ ? min(sp.team.length, max(3, party.length + 2)) : min(sp.team.length, max(2, party.length + 1));
  final team = sp.team.sublist(sp.team.length - n);
  final mons = <Mon>[];
  for (var i = 0; i < team.length; i++) {
    final ace = i == team.length - 1;
    // 관장: 내 레벨 -2 ~ +0, 에이스 +1 / 챔피언: +0 ~ +2, 에이스 +3
    final lv = (pow + (champ ? 0 : -2) + (ace ? 3 : _rnd.nextInt(3))).clamp(2, 100).toInt();
    var id = world.trainerForm(team[i], lv);
    mons.add(Mon.create(id, max(lv, dex.sp(id).minLv), shiny: false));
  }
  // 보상: 하이퍼볼 + 아무 기술머신 (챔피언은 더 많이 + 기력의덩어리)
  String tm() => 'tm${(1 + _rnd.nextInt(92)).toString().padLeft(2, '0')}';
  final gifts = champ
      ? [('ultra-ball', 10), (tm(), 1), (tm(), 1), ('max-revive', 2)]
      : [('ultra-ball', 3), (tm(), 1)];
  return Trainer(TrainerClass(sp.title, sp.sex, sp.pay, const [], sp.img), sp.name, mons, gifts: gifts, special: true);
}

Trainer randomTrainer(List<Mon> party, {int streak = 0}) {
  final int pow = (partyPower(party) + min(6, streak ~/ 2)).toInt();
  final sp = streak >= 1 ? _special(party, pow) : null; // 첫 판은 보통 트레이너
  if (sp != null) return sp;
  final ok = [for (final c in trainerClasses) if (c.minLv <= pow) c];
  final cls = ok[_rnd.nextInt(ok.length)];
  final given = (cls.sex == 'f' ? _girlNames : _boyNames)[_rnd.nextInt(15)];
  // 마릿수: 보통 트레이너는 1~3마리 (11/19 준호님 — 너무 많았음). 연승할수록 3마리가 잘 나옴
  final n = (1 + _rnd.nextInt(2) + (streak >= 3 && _rnd.nextBool() ? 1 : 0)).clamp(1, min(3, 1 + pow ~/ 6)).toInt();
  final mons = <Mon>[];
  final used = <int>{};
  for (var i = 0; i < n; i++) {
    // 마지막(에이스)이 가장 높음
    final ace = i == n - 1;
    // 처음 두 판은 조금 더 약하게 (원작 첫 길의 트레이너처럼)
    final easy = streak < 2 ? 1 : 0;
    // 보통 트레이너: 에이스 -1 ~ -4, 나머지 -3 ~ -7 (주로 내 포켓몬보다 낮게)
    final lv = (pow - easy + (ace ? -1 - _rnd.nextInt(4) : -3 - _rnd.nextInt(5))).clamp(2, 100).toInt();
    var sp = _pick(cls.types, lv, used);
    used.add(sp);
    mons.add(Mon.create(sp, lv, shiny: false));
  }
  return Trainer(cls, given, mons);
}

int _bst(int sp) => dex.sp(sp).base.reduce((a, b) => a + b);

/// 그 레벨에 어울리는 세기 한도 (종족값 합): 5레벨 315 · 20레벨 420 · 40레벨 560
/// (진화가 없는 센 포켓몬 — 노라키·켄타로스 등 — 이 낮은 레벨에 나오지 않게)
int _cap(int lv) => 280 + lv * 7;

/// 그 타입(없으면 아무거나)에서, 그 레벨에 맞는 모습으로 (전설·환상·아기 제외, 세기 한도 안)
int _pick(List<int> types, int lv, Set<int> used) {
  List<int> pool(List<int> ts) => [
        for (final s in dex.mons.values)
          if (s.tier == 'N' && (ts.isEmpty || s.types.any(ts.contains)))
            if (_bst(world.trainerForm(s.id, lv)) <= _cap(lv)) world.trainerForm(s.id, lv)
      ];
  var base = pool(types);
  if (base.length < 3) base = pool(const []); // 그 타입에 약한 포켓몬이 없으면 아무 타입
  if (base.isEmpty) return world.trainerForm(16, lv);
  for (var k = 0; k < 20; k++) {
    final sp = base[_rnd.nextInt(base.length)];
    if (!used.contains(sp) || k > 15) return sp;
  }
  return base.first;
}

/// 타입 상성 배수 (공격 타입 → 방어 타입들)
double typeEff(int atk, List<int> def) {
  var m = 1.0;
  for (final d in def) {
    m *= (dex.chart[atk]?[d] ?? 100) / 100;
  }
  return m;
}
