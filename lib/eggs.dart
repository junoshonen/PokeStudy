// 알 (11/20 준호님, 11/24 바꿈): 배틀하기에서 관장을 이기면 알, 챔피언을 이기면 엄청 희귀한 알 하나 — 저절로 채워지지 않음.
// 개수 제한 없이 쌓임(11/20 준호님). 휴대폰이나 PC '산책하기'(11/24)에서 공부를 시작할 때 키울 알을 고르고(save.opts['egg'] = 알 id), 풀 때마다(맞든 틀리든) 그 알이 자람 → 다 차면 부화
// 부화: 그 포켓몬의 첫 단계 · 레벨 1 · 개체값 셋은 31 → 파티(6마리면 박준호의 PC)
// 세이브: save.opts['eggs'] = [{id, sp, need, got, r(지역 id), k(등급 0~3)}], save.opts['egg'] = 키우는 알 id
import 'dart:math';

import 'package:flutter/material.dart';

import 'dex.dart';
import 'save.dart';
import 'world.dart';

final _rnd = Random();

List<Map<String, dynamic>> eggList() {
  final l = [for (final e in (save.opts['eggs'] as List? ?? const [])) _half(Map<String, dynamic>.from(e))];
  // 11/24 준호님: 예전 알(흔한 포켓몬)도 새 규칙(원작 희귀 목록)으로 한 번 다시 뽑음 — 키운 수는 그대로
  if (l.any((e) => e['r3'] != 1)) {
    for (final e in l) {
      if (e['r3'] == 1) continue;
      final k = _rollRank();
      e['sp'] = _rare[k]![_rnd.nextInt(_rare[k]!.length)];
      e['k'] = k;
      e['need'] = _needOf[k];
      final got = (e['got'] as num?)?.toInt() ?? 0;
      if (got >= _needOf[k]) e['got'] = _needOf[k] - 1;
      e['r3'] = 1;
    }
    _put(l);
  }
  // 목록에서 빠진 포켓몬이 든 알은 같은 종류 안에서 다시 뽑음
  if (l.any((e) => !(_rare[(e['k'] == 3) ? 3 : 0]!.contains((e['sp'] as num).toInt())) && e['k'] != 1 && e['k'] != 2)) {
    for (final e in l) {
      final k = e['k'] == 3 ? 3 : (e['k'] == 0 ? 0 : -1);
      if (k < 0 || _rare[k]!.contains((e['sp'] as num).toInt())) continue;
      e['sp'] = _rare[k]![_rnd.nextInt(_rare[k]!.length)];
    }
    _put(l);
  }
  // 11/24 준호님: 알 두 가지만 — 예전 '드문·아주 드문 알'(1·2)은 그냥 알로 (포켓몬은 그대로)
  if (l.any((e) => e['k'] == 1 || e['k'] == 2)) {
    for (final e in l) {
      if (e['k'] != 1 && e['k'] != 2) continue;
      e['k'] = 0;
      e['need'] = _needOf[0];
      if (!_rare[0]!.contains((e['sp'] as num).toInt())) e['sp'] = _rare[0]![_rnd.nextInt(_rare[0]!.length)];
      final got = (e['got'] as num?)?.toInt() ?? 0;
      if (got >= _needOf[0]) e['got'] = _needOf[0] - 1;
    }
    _put(l);
  }
  return l;
}

/// 11/24 준호님: 알에 필요한 문제 수 절반 — 예전 알('h' 없음)도 절반으로 (이미 넘겼으면 한 문제만 더 맞히면 깨어남)
Map<String, dynamic> _half(Map<String, dynamic> e) {
  if (e['h'] == 1) return e;
  final need = (((e['need'] as num?)?.toInt() ?? 20) / 2).ceil();
  e['need'] = need;
  final got = (e['got'] as num?)?.toInt() ?? 0;
  if (got >= need) e['got'] = need - 1;
  e['h'] = 1;
  return e;
}

void _put(List<Map<String, dynamic>> l) {
  save.opts['eggs'] = l;
  save.changed();
}

/// 등급 이름·색 (0 보통 · 1 드묾 · 2 아주 드묾 · 3 특별(600족·보스))
const eggRankName = ['알', '알', '알', '엄청 희귀한 알']; // 11/24: 두 가지만 (1·2는 예전 알 — eggList가 0으로 바꿈)
const eggRankColor = [Color(0xFF7CC16B), Color(0xFF5B9BE0), Color(0xFFA36BE0), Color(0xFFE0A63A)];
const _needOf = [10, 20, 35, 50]; // 11/24 준호님: 절반으로 (예전 20·40·70·100)

/// 키우는 알 (고른 알이 없으면 맨 앞)
Map<String, dynamic>? currentEgg([List<Map<String, dynamic>>? l]) {
  l ??= eggList();
  if (l.isEmpty) return null;
  final id = save.opts['egg'];
  return l.where((e) => e['id'] == id).firstOrNull ?? l.first;
}

void pickEgg(Object? id) {
  save.opts['egg'] = id;
  save.changed();
}

/// 지역 보스를 이겼을 때 알 하나 받기 (개수 제한 없음)
/// 알 하나 받기. rank: 0 알 · 3 엄청 희귀한 알 (없으면 90:10 뽑기). 11/24 준호님: 관장 → 알, 챔피언 → 엄청 희귀한 알
Map<String, dynamic>? giveEgg(Biome? b, {int? rank}) {
  final l = eggList();
  // 예전 알에 id가 없으면 붙임
  for (var i = 0; i < l.length; i++) {
    l[i]['id'] ??= DateTime.now().millisecondsSinceEpoch - 1000 - i;
  }
  // 원작에서 귀한 포켓몬만 알로 (지역 상관없이 아래 목록에서)
  final k = rank ?? _rollRank();
  final sp = _rare[k]![_rnd.nextInt(_rare[k]!.length)];
  final base = sp;
  final e = {'id': DateTime.now().millisecondsSinceEpoch + _rnd.nextInt(1000), 'sp': base, 'need': _needOf[k], 'got': 0, 'r': b?.id ?? -1, 'k': k, 'h': 1, 'r3': 1};
  _put(l..add(e));
  return e;
}

/// 원작에서 귀한 포켓몬 (첫 모습). 등급 1 드묾 · 2 아주 드묾 · 3 특별(600족)
/// 11/24 준호님: 알은 두 가지 — 그냥 알(0)과 엄청 희귀한 알(3)
const Map<int, List<int>> _rare = {
  // 그냥 알 = 원작에서 희귀 + 최종 진화 종족값 합 500 이상 (11/24 준호님: 성능도 좋아야)
  // 스라크·쁘사이저·헤라크로스·랄토스·에레키드·마그비 · 스타팅 12 · 프테라 · 이브이·라프라스·먹고자·리오르·토게피·폴리곤·핑복·빈티나
  0: [123, 127, 214, 280, 239, 240,
      1, 4, 7, 152, 155, 158, 252, 255, 258, 387, 390, 393, 142, 133, 131, 446, 447, 175, 137, 440, 349,
      // 5세대 (12/8): 스타팅 3 · 조로아 · 불켜미 — 원작에서 드물고 최종 진화가 센 것
      495, 498, 501, 570, 607],
  // 엄청 희귀한 알: 600족 — 미뇽·애버라스·아공이·메탕·딥상어동 + 5세대 모노두·활화르바(12/8)
  3: [147, 246, 371, 374, 443, 633, 636],
};

int _rollRank() => _rnd.nextInt(100) < 90 ? 0 : 3; // 엄청 희귀한 알 10%


/// 문제를 맞혔을 때 키우는 알이 자람. 다 차면 부화한 포켓몬을 돌려줌
Mon? growEgg() {
  final l = eggList();
  final e = currentEgg(l);
  if (e == null) return null;
  e['got'] = ((e['got'] as num?)?.toInt() ?? 0) + 1;
  save.stats['eggq'] = (save.stats['eggq'] ?? 0) + 1;
  if ((e['got'] as int) < (e['need'] as num).toInt()) {
    _put(l);
    return null;
  }
  l.remove(e);
  save.opts.remove('egg');
  final m = Mon.create((e['sp'] as num).toInt(), 1);
  final idx = [0, 1, 2, 3, 4, 5]..shuffle(_rnd);
  for (final i in idx.take(3)) {
    m.iv[i] = 31;
  }
  m.caughtAt = DateTime.now().millisecondsSinceEpoch;
  save.seen.add(m.sp);
  save.caught.add(m.sp);
  save.stats['hatch'] = (save.stats['hatch'] ?? 0) + 1;
  if (save.party.length >= 6) {
    save.box.add(m);
  } else {
    save.party.add(m);
  }
  _put(l);
  save.flush();
  return m;
}

/// 알 그림 (등급 색 무늬, t = 자란 정도 0~1이면 금이 감)
class EggArt extends StatelessWidget {
  final int rank;
  final double size;
  final double t;
  const EggArt({super.key, required this.rank, this.size = 40, this.t = 0});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * .82,
        height: size,
        child: CustomPaint(painter: _EggPainter(eggRankColor[rank.clamp(0, 3)], t)),
      );
}

class _EggPainter extends CustomPainter {
  final Color c;
  final double t;
  _EggPainter(this.c, this.t);
  @override
  void paint(Canvas cv, Size s) {
    final w = s.width, h = s.height;
    final path = Path()
      ..moveTo(w / 2, 0)
      ..cubicTo(w * 1.02, 0, w, h * .62, w, h * .66)
      ..cubicTo(w, h * .9, w * .78, h, w / 2, h)
      ..cubicTo(w * .22, h, 0, h * .9, 0, h * .66)
      ..cubicTo(0, h * .62, -w * .02, 0, w / 2, 0)
      ..close();
    cv.drawPath(path, Paint()..color = const Color(0xFFFFFBEF));
    cv.save();
    cv.clipPath(path);
    final sp = Paint()..color = c;
    cv.drawOval(Rect.fromCenter(center: Offset(w * .3, h * .35), width: w * .3, height: h * .2), sp);
    cv.drawOval(Rect.fromCenter(center: Offset(w * .72, h * .55), width: w * .34, height: h * .22), sp);
    cv.drawOval(Rect.fromCenter(center: Offset(w * .4, h * .8), width: w * .36, height: h * .18), sp);
    cv.drawRect(Rect.fromLTWH(w * .62, 0, w * .4, h), Paint()..color = const Color(0x14000000));
    cv.restore();
    if (t >= .5) {
      final cr = Paint()
        ..color = const Color(0xFF5A4A3A)
        ..strokeWidth = max(1.2, w * .04)
        ..style = PaintingStyle.stroke;
      final p = Path()
        ..moveTo(w * .22, h * .42)
        ..lineTo(w * .36, h * .5)
        ..lineTo(w * .48, h * .4);
      if (t >= .8) {
        p
          ..lineTo(w * .62, h * .52)
          ..lineTo(w * .78, h * .44);
      }
      cv.drawPath(p, cr);
    }
    cv.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF3B3045)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, w * .05));
  }

  @override
  bool shouldRepaint(_EggPainter o) => o.c != c || o.t != t;
}
