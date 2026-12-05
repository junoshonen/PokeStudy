// PokéStudy 전투 배경 — 지역(PokéRogue 바이옴)마다 다른 하늘·땅·발판·장식 (원작 그림 없이 직접 그림)
import 'dart:math';

import 'package:flutter/material.dart';

class Scenery {
  final List<Color> sky; // 위에서 아래로 3색
  final List<Color> ground; // 3색
  final Color pad, padEdge;
  final String deco; // 장식 종류
  const Scenery(this.sky, this.ground, this.pad, this.padEdge, this.deco);
}

const _grass = Scenery([Color(0xFFBFE3F7), Color(0xFFD4ECF8), Color(0xFFE6F4FA)],
    [Color(0xFF8CCB78), Color(0xFF7BBE68), Color(0xFF9AD486)], Color(0xFFB8D99A), Color(0xFF8DBB72), 'bands');

const sceneries = <String, Scenery>{
  'TOWN': Scenery([Color(0xFFBFE3F7), Color(0xFFD4ECF8), Color(0xFFE6F4FA)],
      [Color(0xFFB9D98F), Color(0xFFA8CF7E), Color(0xFFCFE3A8)], Color(0xFFE2D3A8), Color(0xFFBFA978), 'houses'),
  'PLAINS': _grass,
  'GRASS': _grass,
  'MEADOW': Scenery([Color(0xFFC6E8FA), Color(0xFFDDF1FB), Color(0xFFF0F8FC)],
      [Color(0xFF9FD68A), Color(0xFF8ECC79), Color(0xFFB4E29C)], Color(0xFFC4E4A6), Color(0xFF94C57A), 'flowers'),
  'TALL_GRASS': Scenery([Color(0xFFB6DDF2), Color(0xFFCCE8F5), Color(0xFFE0F1F8)],
      [Color(0xFF6DB55B), Color(0xFF5EA94E), Color(0xFF7FC36A)], Color(0xFFA9D18C), Color(0xFF7FAE66), 'tallgrass'),
  'FOREST': Scenery([Color(0xFF9FCFA0), Color(0xFFB7DDB4), Color(0xFFCDE8C6)],
      [Color(0xFF5E9E55), Color(0xFF4F8F48), Color(0xFF6DAE62)], Color(0xFF9CC68A), Color(0xFF6E9C5F), 'trees'),
  'JUNGLE': Scenery([Color(0xFF8CC79A), Color(0xFFA6D6A8), Color(0xFFBFE2B8)],
      [Color(0xFF4B8F48), Color(0xFF3F7F3D), Color(0xFF5C9F57)], Color(0xFF8EBF7C), Color(0xFF5E8F52), 'trees'),
  'SNOWY_FOREST': Scenery([Color(0xFFDCE8F2), Color(0xFFE8F0F7), Color(0xFFF3F7FB)],
      [Color(0xFFEFF4F8), Color(0xFFE2EAF1), Color(0xFFF7FAFC)], Color(0xFFDDE7EF), Color(0xFFB4C4D2), 'snowpines'),
  'SEA': Scenery([Color(0xFFA9D8F5), Color(0xFFC3E4F8), Color(0xFFDDF0FA)],
      [Color(0xFF4FA6DE), Color(0xFF4398D2), Color(0xFF62B4E6)], Color(0xFF9FD1EE), Color(0xFF6FAFD8), 'waves'),
  'LAKE': Scenery([Color(0xFFB4DEF6), Color(0xFFCCE9F8), Color(0xFFE2F2FA)],
      [Color(0xFF6CB8E2), Color(0xFF5BA9D8), Color(0xFF86C9EA)], Color(0xFFB6DDA0), Color(0xFF86B874), 'waves'),
  'BEACH': Scenery([Color(0xFFADDCF6), Color(0xFFC8E8F8), Color(0xFFE0F2FA)],
      [Color(0xFFF0DFA8), Color(0xFFE8D396), Color(0xFFF6E9BE)], Color(0xFFF2E3B4), Color(0xFFD0BB80), 'shore'),
  'ISLAND': Scenery([Color(0xFFA5D9F6), Color(0xFFC1E6F8), Color(0xFFDCF1FA)],
      [Color(0xFFEFDDA2), Color(0xFFE5CF8E), Color(0xFFF5E7B8)], Color(0xFFBFE0A0), Color(0xFF8EBF76), 'palms'),
  'SEABED': Scenery([Color(0xFF2F6FA8), Color(0xFF3B80B8), Color(0xFF4A90C4)],
      [Color(0xFF3E7F9E), Color(0xFF356F8C), Color(0xFF4B8FAD)], Color(0xFF6FA6BF), Color(0xFF4A7F99), 'bubbles'),
  'ABYSS': Scenery([Color(0xFF2A2440), Color(0xFF332C4E), Color(0xFF3E365C)],
      [Color(0xFF3A3352), Color(0xFF2F2945), Color(0xFF463E62)], Color(0xFF5A5078), Color(0xFF3E3658), 'stars'),
  'SWAMP': Scenery([Color(0xFFB9CBB0), Color(0xFFC9D7C0), Color(0xFFD9E3D2)],
      [Color(0xFF6F8F5E), Color(0xFF607F52), Color(0xFF7F9E6C)], Color(0xFF9DB58A), Color(0xFF6F8A5E), 'fog'),
  'MOUNTAIN': Scenery([Color(0xFFB8DAF0), Color(0xFFCDE5F4), Color(0xFFE2F0F8)],
      [Color(0xFFB59B7C), Color(0xFFA58C6E), Color(0xFFC6AE90)], Color(0xFFCDB89C), Color(0xFF9E8466), 'peaks'),
  'BADLANDS': Scenery([Color(0xFFF2D7B0), Color(0xFFF6E2C4), Color(0xFFF9ECD8)],
      [Color(0xFFC98E5E), Color(0xFFB97F52), Color(0xFFD9A070)], Color(0xFFDDB088), Color(0xFFB0815A), 'mesas'),
  'DESERT': Scenery([Color(0xFFF5DCA8), Color(0xFFF8E7C2), Color(0xFFFBF1DA)],
      [Color(0xFFE8C77E), Color(0xFFDDBA6E), Color(0xFFF0D594)], Color(0xFFF0D8A0), Color(0xFFC9AA68), 'dunes'),
  'WASTELAND': Scenery([Color(0xFFD9C8B8), Color(0xFFE3D6C8), Color(0xFFEDE3D8)],
      [Color(0xFFA8957E), Color(0xFF98866F), Color(0xFFB8A58E)], Color(0xFFC2B19A), Color(0xFF8F7E68), 'rocks'),
  'CAVE': Scenery([Color(0xFF6B5A4E), Color(0xFF7A685B), Color(0xFF8A7768)],
      [Color(0xFF8C7A68), Color(0xFF7E6C5B), Color(0xFF9C8A77)], Color(0xFFA6937E), Color(0xFF746350), 'cave'),
  'ICE_CAVE': Scenery([Color(0xFF9EC3DE), Color(0xFFB2D2E8), Color(0xFFC8E0F0)],
      [Color(0xFFCFE4F2), Color(0xFFBFD8EA), Color(0xFFDDEDF7)], Color(0xFFE3F0F8), Color(0xFF9FC0D8), 'ice'),
  'FAIRY_CAVE': Scenery([Color(0xFFE9C6E6), Color(0xFFF0D6EE), Color(0xFFF6E5F4)],
      [Color(0xFFDDB0D8), Color(0xFFD0A0CB), Color(0xFFE8C2E3)], Color(0xFFF0D3EC), Color(0xFFC490BE), 'crystals'),
  'VOLCANO': Scenery([Color(0xFF8E4A3A), Color(0xFFA85A44), Color(0xFFC06C4E)],
      [Color(0xFF5E3A32), Color(0xFF4E302A), Color(0xFF6E463C)], Color(0xFF8A5A4C), Color(0xFF5E3C33), 'lava'),
  'GRAVEYARD': Scenery([Color(0xFF6F6A8E), Color(0xFF807A9E), Color(0xFF928CAE)],
      [Color(0xFF6A7A62), Color(0xFF5C6B55), Color(0xFF788970)], Color(0xFF8E9A86), Color(0xFF5E6B57), 'graves'),
  'METROPOLIS': Scenery([Color(0xFFB4D2EC), Color(0xFFC8DFF2), Color(0xFFDCEBF7)],
      [Color(0xFFA9A9B4), Color(0xFF9A9AA6), Color(0xFFB8B8C2)], Color(0xFFCACAD2), Color(0xFF8E8E9A), 'city'),
  'SLUM': Scenery([Color(0xFF9A9AAE), Color(0xFFAAAABE), Color(0xFFBABACC)],
      [Color(0xFF8A8478), Color(0xFF7B766B), Color(0xFF999386)], Color(0xFFA8A296), Color(0xFF77726A), 'city'),
  'CONSTRUCTION_SITE': Scenery([Color(0xFFBFD8EC), Color(0xFFD0E3F2), Color(0xFFE2EEF8)],
      [Color(0xFFC9AE7E), Color(0xFFBBA070), Color(0xFFD7BC8C)], Color(0xFFDCC69A), Color(0xFFA88E62), 'girders'),
  'FACTORY': Scenery([Color(0xFFA8B4BE), Color(0xFFB8C3CC), Color(0xFFC8D1D9)],
      [Color(0xFF8E959C), Color(0xFF80878E), Color(0xFF9CA3AA)], Color(0xFFB3B9BF), Color(0xFF7D848B), 'pipes'),
  'POWER_PLANT': Scenery([Color(0xFF8C9AB0), Color(0xFF9EABBF), Color(0xFFB0BCCE)],
      [Color(0xFF7E8798), Color(0xFF707989), Color(0xFF8C95A6)], Color(0xFFE6D27A), Color(0xFFB09A48), 'pipes'),
  'LABORATORY': Scenery([Color(0xFFDCE6EE), Color(0xFFE6EEF4), Color(0xFFF0F5F9)],
      [Color(0xFFC6D2DC), Color(0xFFB8C5D0), Color(0xFFD4DEE6)], Color(0xFFE4ECF2), Color(0xFFA6B6C4), 'tiles'),
  'DOJO': Scenery([Color(0xFFE6D2B0), Color(0xFFEEDCBE), Color(0xFFF4E6CE)],
      [Color(0xFFC9A26E), Color(0xFFBA9461), Color(0xFFD6B07C)], Color(0xFFE6CC9E), Color(0xFFA98756), 'tiles'),
  'RUINS': Scenery([Color(0xFFD8CDB2), Color(0xFFE2D8C0), Color(0xFFECE4D0)],
      [Color(0xFFB8A988), Color(0xFFA99A7A), Color(0xFFC6B898)], Color(0xFFD0C3A2), Color(0xFF9C8E6E), 'pillars'),
  'TEMPLE': Scenery([Color(0xFFE9D9A8), Color(0xFFF0E3BC), Color(0xFFF6ECD0)],
      [Color(0xFFC9B27C), Color(0xFFBBA36E), Color(0xFFD7C08A)], Color(0xFFE6D29E), Color(0xFFA88F58), 'pillars'),
  'SPACE': Scenery([Color(0xFF15122E), Color(0xFF1D1940), Color(0xFF272254)],
      [Color(0xFF3A3560), Color(0xFF302B52), Color(0xFF46406E)], Color(0xFF6A63A0), Color(0xFF453F78), 'stars'),
  'END': Scenery([Color(0xFF2A1E3A), Color(0xFF34264A), Color(0xFF402F5A)],
      [Color(0xFF4A3A60), Color(0xFF3E3052), Color(0xFF574670)], Color(0xFF7A6498), Color(0xFF4E3E68), 'stars'),
};

Scenery sceneryOf(String key) => sceneries[key] ?? _grass;

/// 전투 배경 그림 (480×270 판)
class BattleBg extends StatelessWidget {
  final String biome;
  const BattleBg(this.biome, {super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BgPainter(sceneryOf(biome)), size: Size.infinite);
}

class _BgPainter extends CustomPainter {
  final Scenery sc;
  _BgPainter(this.sc);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Paint();
    void band(double y0, double y1, Color col) => c.drawRect(Rect.fromLTRB(0, y0 * h, w, y1 * h), p..color = col);
    // 하늘 (원작처럼 가로 줄무늬)
    band(0, .52, sc.sky[0]);
    band(.10, .115, sc.sky[1]);
    band(.13, .30, sc.sky[1]);
    band(.21, .225, sc.sky[0]);
    band(.30, .52, sc.sky[2]);
    band(.36, .375, sc.sky[1]);
    band(.42, .435, sc.sky[0]);
    _decoBack(c, w, h);
    // 땅
    band(.52, 1, sc.ground[0]);
    band(.6, .615, sc.ground[1]);
    band(.64, .70, sc.ground[1]);
    band(.70, .715, sc.ground[2]);
    band(.74, 1, sc.ground[1]);
    band(.80, .815, sc.ground[2]);
    band(.85, 1, sc.ground[2]);
    band(.9, .91, sc.ground[1]);
    _decoFront(c, w, h);
  }

  Color _dk(Color c, [double k = .82]) =>
      Color.fromARGB(255, (c.r * 255 * k).round(), (c.g * 255 * k).round(), (c.b * 255 * k).round());

  /// 하늘 쪽 장식 (먼 풍경)
  void _decoBack(Canvas c, double w, double h) {
    final hz = .52 * h;
    final p = Paint();
    final r = Random(sc.deco.hashCode);
    switch (sc.deco) {
      case 'trees':
      case 'snowpines':
      case 'palms':
        p.color = _dk(sc.ground[0], .78);
        for (var x = -10.0; x < w + 20; x += 22 + r.nextDouble() * 10) {
          final th = 30 + r.nextDouble() * 26;
          if (sc.deco == 'palms') {
            if (r.nextDouble() < .6) continue;
            c.drawRect(Rect.fromLTWH(x, hz - th, 3, th), p);
            c.drawOval(Rect.fromCenter(center: Offset(x + 1.5, hz - th), width: 24, height: 8), p);
            continue;
          }
          final path = Path()
            ..moveTo(x, hz)
            ..lineTo(x + 10, hz - th)
            ..lineTo(x + 20, hz)
            ..close();
          c.drawPath(path, p);
          if (sc.deco == 'snowpines') {
            final cap = Path()
              ..moveTo(x + 5, hz - th / 2)
              ..lineTo(x + 10, hz - th)
              ..lineTo(x + 15, hz - th / 2)
              ..close();
            c.drawPath(cap, Paint()..color = Colors.white);
          }
        }
      case 'houses':
        for (var x = 8.0; x < w; x += 70 + r.nextDouble() * 30) {
          final bw = 34 + r.nextDouble() * 12, bh = 20 + r.nextDouble() * 8;
          c.drawRect(Rect.fromLTWH(x, hz - bh, bw, bh), p..color = const Color(0xFFF2EBDC));
          final roof = Path()
            ..moveTo(x - 4, hz - bh)
            ..lineTo(x + bw / 2, hz - bh - 14)
            ..lineTo(x + bw + 4, hz - bh)
            ..close();
          c.drawPath(roof, p..color = r.nextBool() ? const Color(0xFFD9675A) : const Color(0xFF5B87C9));
          c.drawRect(Rect.fromLTWH(x + bw / 2 - 4, hz - 10, 8, 10), p..color = const Color(0xFF9C7A5A));
        }
      case 'city':
        for (var x = 0.0; x < w; x += 26 + r.nextDouble() * 14) {
          final bh = 30 + r.nextDouble() * 60;
          c.drawRect(Rect.fromLTWH(x, hz - bh, 24, bh), p..color = _dk(sc.sky[2], .78));
          for (var y = hz - bh + 5; y < hz - 6; y += 9) {
            c.drawRect(Rect.fromLTWH(x + 5, y, 4, 4), p..color = const Color(0x55FFFFFF));
            c.drawRect(Rect.fromLTWH(x + 14, y, 4, 4), p..color = const Color(0x55FFFFFF));
          }
        }
      case 'peaks':
      case 'mesas':
        p.color = _dk(sc.ground[0], .85);
        final path = Path()..moveTo(0, hz);
        for (var x = 0.0; x <= w; x += 60) {
          final top = hz - 40 - r.nextDouble() * 50;
          if (sc.deco == 'mesas') {
            path.lineTo(x + 8, top);
            path.lineTo(x + 46, top);
            path.lineTo(x + 54, hz);
          } else {
            path.lineTo(x + 30, top);
            path.lineTo(x + 60, hz);
          }
        }
        path.close();
        c.drawPath(path, p);
        if (sc.deco == 'peaks') {
          // 눈 덮인 꼭대기 느낌
          c.drawRect(Rect.fromLTWH(0, hz - 2, w, 2), Paint()..color = _dk(sc.ground[0], .7));
        }
      case 'dunes':
        p.color = _dk(sc.ground[0], .93);
        for (var x = -40.0; x < w; x += 110) {
          c.drawOval(Rect.fromLTWH(x, hz - 22, 150, 44), p);
        }
      case 'waves':
      case 'shore':
        // 먼 바다
        if (sc.deco == 'shore') c.drawRect(Rect.fromLTWH(0, hz - 26, w, 26), p..color = const Color(0xFF6CB8E2));
        p
          ..color = const Color(0x88FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        for (var i = 0; i < 12; i++) {
          final x = r.nextDouble() * w, y = hz - 4 - r.nextDouble() * (sc.deco == 'shore' ? 20 : 8);
          c.drawArc(Rect.fromLTWH(x, y, 14, 6), pi, pi, false, p);
        }
      case 'cave':
      case 'ice':
      case 'crystals':
        // 천장의 고드름·종유석
        p.color = sc.deco == 'cave' ? _dk(sc.sky[0], .75) : sc.deco == 'ice' ? const Color(0xFFE8F4FB) : const Color(0xFFF7DDF4);
        for (var x = 0.0; x < w; x += 18 + r.nextDouble() * 16) {
          final l = 14 + r.nextDouble() * 34;
          final path = Path()
            ..moveTo(x, 0)
            ..lineTo(x + 6, l)
            ..lineTo(x + 12, 0)
            ..close();
          c.drawPath(path, p);
        }
      case 'stars':
        for (var i = 0; i < 60; i++) {
          final o = Offset(r.nextDouble() * w, r.nextDouble() * hz);
          c.drawCircle(o, r.nextDouble() * 1.3 + .3, p..color = Color.fromARGB(150 + r.nextInt(100), 255, 255, 255));
        }
      case 'bubbles':
        p
          ..color = const Color(0x66FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        for (var i = 0; i < 25; i++) {
          c.drawCircle(Offset(r.nextDouble() * w, r.nextDouble() * hz), 2 + r.nextDouble() * 4, p);
        }
      case 'lava':
        p.color = const Color(0xFF5E3A32);
        final path = Path()
          ..moveTo(w * .35, hz)
          ..lineTo(w * .5, hz - 70)
          ..lineTo(w * .58, hz - 70)
          ..lineTo(w * .75, hz)
          ..close();
        c.drawPath(path, p);
        c.drawRect(Rect.fromLTWH(w * .5, hz - 72, w * .08, 5), Paint()..color = const Color(0xFFF08A3C));
      case 'graves':
        for (var x = 20.0; x < w; x += 44 + r.nextDouble() * 20) {
          final rr = RRect.fromRectAndCorners(Rect.fromLTWH(x, hz - 18, 14, 18), topLeft: const Radius.circular(7), topRight: const Radius.circular(7));
          c.drawRRect(rr, p..color = const Color(0xFF9A98A8));
        }
      case 'pillars':
        for (var x = 16.0; x < w; x += 64) {
          c.drawRect(Rect.fromLTWH(x, hz - 60, 14, 60), p..color = _dk(sc.ground[2], .95));
          c.drawRect(Rect.fromLTWH(x - 3, hz - 64, 20, 5), p..color = _dk(sc.ground[2], .85));
        }
      case 'pipes':
      case 'girders':
        p.color = sc.deco == 'girders' ? const Color(0xFFE0A33A) : _dk(sc.sky[0], .75);
        c.drawRect(Rect.fromLTWH(0, hz - 50, w, 6), p);
        for (var x = 20.0; x < w; x += 80) {
          c.drawRect(Rect.fromLTWH(x, hz - 50, 6, 50), p);
        }
      case 'fog':
        p.color = const Color(0x44FFFFFF);
        for (var i = 0; i < 6; i++) {
          c.drawOval(Rect.fromLTWH(r.nextDouble() * w - 40, hz - 20 - r.nextDouble() * 30, 140, 22), p);
        }
    }
  }

  /// 땅 쪽 장식 (가까운 풀·꽃·돌)
  void _decoFront(Canvas c, double w, double h) {
    final p = Paint();
    final r = Random(sc.deco.hashCode + 7);
    switch (sc.deco) {
      case 'flowers':
        for (var i = 0; i < 26; i++) {
          final o = Offset(r.nextDouble() * w, h * (.56 + r.nextDouble() * .4));
          c.drawCircle(o, 2, p..color = [const Color(0xFFF7A8C8), const Color(0xFFFFF29A), Colors.white][i % 3]);
        }
      case 'tallgrass':
        p.color = _dk(sc.ground[0], .8);
        for (var x = 0.0; x < w; x += 7) {
          final y = h * (.55 + (x * 7 % 13) / 100);
          final path = Path()
            ..moveTo(x, y + 8)
            ..lineTo(x + 3, y)
            ..lineTo(x + 6, y + 8)
            ..close();
          c.drawPath(path, p);
        }
      case 'rocks':
      case 'cave':
      case 'mesas':
        for (var i = 0; i < 10; i++) {
          final o = Offset(r.nextDouble() * w, h * (.58 + r.nextDouble() * .38));
          c.drawOval(Rect.fromCenter(center: o, width: 10, height: 6), p..color = _dk(sc.ground[0], .8));
        }
      case 'snowpines':
      case 'ice':
        for (var i = 0; i < 40; i++) {
          c.drawCircle(Offset(r.nextDouble() * w, r.nextDouble() * h), 1.2, p..color = const Color(0xCCFFFFFF));
        }
      case 'lava':
        for (var i = 0; i < 8; i++) {
          final o = Offset(r.nextDouble() * w, h * (.6 + r.nextDouble() * .35));
          c.drawOval(Rect.fromCenter(center: o, width: 22, height: 5), p..color = const Color(0xFFE8763A));
        }
      case 'tiles':
        p
          ..color = _dk(sc.ground[1], .9)
          ..strokeWidth = 1;
        for (var x = 0.0; x < w; x += 24) {
          c.drawLine(Offset(x, h * .52), Offset(x - 30, h), p);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _BgPainter o) => o.sc != sc;
}
