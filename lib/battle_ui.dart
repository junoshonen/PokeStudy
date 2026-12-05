// PokéStudy 전투 화면 (PokéRogue 전투 화면 구성, 밝은 테마, 480×270 판)
// 위 오른쪽 지역·돈 / 상대 이름 상자(왼쪽 위) / 상대(오른쪽) / 내 포켓몬 뒷모습(왼쪽 아래) / 내 이름 상자(오른쪽)
// 아래: 대사창 + [싸운다 볼 / 포켓몬 도망간다], 기술 칸(타입·PP·위력·명중률), 볼 목록, 포켓몬 고르기
import 'dart:math';

import 'package:flutter/material.dart';

import 'battle.dart';
import 'dex.dart';
import 'items.dart';
import 'px.dart';
import 'save.dart';
import 'scenery.dart';
import 'world.dart';

class BattleView extends StatelessWidget {
  final BattleCtl ctl;
  final String place; // '마을 - 1'
  final String bg; // 지역 (배경)
  final String? badge; // 관장·챔피언이면 그 이름 (위에 금색 띠)
  const BattleView({super.key, required this.ctl, required this.place, this.bg = 'GRASS', this.badge});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ctl,
        builder: (context, _) {
          final ph = ctl.phase;
          // 늘 있는 칸에는 열쇠(key)를 붙임: 효과 칸이 생겼다 없어져도 HP 막대·별 같은 움직임이 처음부터 다시 그려지지 않게
          return Stack(children: [
            Positioned.fill(key: const ValueKey('bg'), child: BattleBg(bg)),
            // 발판
            Positioned(right: 30, top: 108, child: _Pad(w: 150, sc: sceneryOf(bg))),
            // 내 발판은 대사창에 반쯤 가려지게 (원작처럼 — 뒷모습 그림은 아래가 잘려 있어서 대사창 위에 서 있어야 자연스러움)
            Positioned(left: 30, bottom: 44, child: _Pad(w: 170, sc: sceneryOf(bg))),
            // 상대
            Positioned(key: const ValueKey('foe'), right: 55, top: 40, child: _FoeSprite(ctl: ctl)),
            // 내 포켓몬 (뒷모습)
            Positioned(
              key: const ValueKey('me'),
              left: 55,
              // 아래쪽은 대사창 뒤로 들어가게 (뒷모습 그림의 잘린 아랫부분이 보이지 않고 대사창에 가려진 느낌 — 11/19 준호님)
              bottom: 28,
              child: ctl.dispHp[ctl.myTag] == 0 && !(ctl.anim == 'faint' && ctl.animTag == ctl.myTag)
                  ? const SizedBox(width: 130, height: 130)
                  : _Fx(
                      anim: ctl.animTag == ctl.myTag ? ctl.anim : null,
                      seq: ctl.animSeq,
                      mine: true,
                      child: _Back(ctl.me),
                    ),
            ),
            // 볼 던지기: 왼쪽 아래에서 상대에게 포물선
            if (ctl.anim == 'throw') Positioned.fill(child: _ThrowFx(key: ValueKey('t${ctl.animSeq}'), ball: ctl.throwing)),
            // 기술·상태 이상·능력 변화 효과 (원작처럼 짧게)
            ..._effects(),
            // 위 오른쪽: 지역·돈
            Positioned(
              key: const ValueKey('place'),
              right: 6,
              top: 4,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                PText(place, size: 15, bold: true, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
                PText('₩${save.money}', size: 12, color: const Color(0xFFF4E27A), shadow: const Color(0xFF7F6E2A)),
                if (badge != null)
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.fromLTRB(8, 1, 8, 1),
                    decoration: BoxDecoration(
                      color: badge == '챔피언' ? const Color(0xFF7A3FB8) : const Color(0xFFC8961E),
                      border: Border.all(color: Colors.white, width: 1.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: PText('★ $badge ★', size: 12, bold: true, color: Colors.white, shadow: const Color(0x66000000)),
                  ),
              ]),
            ),
            if (ctl.anim != 'trainer') Positioned(key: const ValueKey('foeBox'), left: 8, top: 18, child: _FoeBox(ctl: ctl)),
            Positioned(key: const ValueKey('myBox'), right: 4, bottom: 66, child: _MyBox(ctl: ctl)),
            // 아래 줄
            Positioned(key: const ValueKey('bottom'), left: 0, right: 0, bottom: 0, child: _bottom(ph)),
            if (ph == Phase.bag) Positioned(right: 4, bottom: 66, child: BagList(ctl: ctl)),
            if (ph == Phase.party || ph == Phase.forceSwitch || ph == Phase.target) Positioned.fill(child: PartyPicker(ctl: ctl)),
            if (ctl.anim == 'lvup1' || ctl.anim == 'lvup2')
              Positioned(
                right: 4,
                top: 8,
                child: GestureDetector(onTap: ctl.tap, child: _LvWin(data: ctl.animData ?? const {}, total: ctl.anim == 'lvup2')),
              ),
            if (ctl.anim == 'evo0' || ctl.anim == 'evo1')
              Positioned.fill(
                bottom: 64,
                child: EvoFx(key: ValueKey('evo${ctl.anim}'), data: ctl.animData ?? const {}, done: ctl.anim == 'evo1'),
              ),
            if (ctl.anim == 'dex' && ctl.caughtMon != null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: ctl.tap,
                  child: DexEntry(mon: ctl.caughtMon!),
                ),
              ),
          ]);
        },
      );

  // 판(480×270) 위 포켓몬 자리 (가운데)
  static const _foePos = Offset(365, 95), _myPos = Offset(120, 140);
  Offset _posOf(String? tag) => tag != null && tag.startsWith('m') ? _myPos : _foePos;

  List<Widget> _effects() {
    final a = ctl.anim, d = ctl.animData, tag = ctl.animTag;
    String? kind;
    var at = _posOf(tag);
    if (a == 'move' && d != null) {
      final status = d['cls'] == 'X';
      // 공격 기술은 상대 쪽, 변화 기술은 자기 쪽
      at = status ? _posOf(tag) : _posOf(tag != null && tag.startsWith('m') ? 'e' : 'm');
      kind = status ? 'self' : 't${d['type']}';
    } else if (a == 'st' && d != null) {
      kind = 's${d['st']}';
    } else if (a == 'up' || a == 'down') {
      kind = a;
    }
    if (kind == null || save.opts['fx'] == false) return const []; // 설정에서 전투 효과를 끄면 없음
    return [
      Positioned(
        left: at.dx - 70,
        top: at.dy - 70,
        width: 140,
        height: 140,
        child: IgnorePointer(child: _Burst(key: ValueKey('fx${ctl.animSeq}'), kind: kind)),
      ),
    ];
  }

  /// 최근에 쓴 도구 바로 쓰기 (11/24 친구 의견: 볼 바로바로) — 볼은 야생에서만, 문제를 맞혀 행동할 수 있을 때만 눌림
  Widget _quickItem() {
    final id = save.opts['lastItem'] as String?;
    final it = id == null ? null : items[id];
    if (it == null || save.count(it.id) <= 0 || (it.cat == 'ball' && !ctl.wild)) return const SizedBox();
    final can = ctl.canAct && ctl.phase == Phase.menu;
    return MouseRegion(
      cursor: can ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: can ? () => ctl.useItem(it.id) : null,
        child: Opacity(
          opacity: can ? 1 : .45,
          child: PWindow(
            width: 96,
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 3),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const PText('바로 쓰기', size: 9, color: PX.inkDim, shadow: null),
              PText(it.name, size: 12, bold: true, maxLines: 1),
              PText('× ${save.count(it.id)}', size: 10, color: PX.inkDim, shadow: null),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bottom(Phase ph) {
    if (ph == Phase.moves) return _MoveBar(ctl: ctl);
    if (ph == Phase.learn) return _LearnBar(ctl: ctl);
    final showCmd = ph == Phase.menu || ph == Phase.question || ph == Phase.bag;
    return SizedBox(
      height: 64,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: ctl.tap,
            child: PWindow(
              padding: const EdgeInsets.fromLTRB(12, 6, 10, 4),
              child: Align(alignment: Alignment.topLeft, child: PText(ctl.text, size: 14, height: 1.4)),
            ),
          ),
        ),
        if (showCmd) _quickItem(),
        if (showCmd)
          PWindow(
            width: 168,
            padding: const EdgeInsets.fromLTRB(6, 3, 6, 2),
            child: PMenu(
              key: ValueKey('cmd${ctl.canAct}'),
              items: const ['싸운다', '가방', '포켓몬', '도망간다'],
              columns: 2,
              size: 13,
              gap: 4,
              colGap: 6,
              // 가방은 트레이너 배틀에서도 (볼만 못 던짐 — 예전 '볼' 메뉴 때 막아 둔 게 남아 있었음)
              disabled: ctl.canAct ? const {} : const {0, 1, 2},
              onPick: ctl.command,
            ),
          ),
      ]),
    );
  }
}

class _Pad extends StatelessWidget {
  final double w;
  final Scenery sc;
  const _Pad({required this.w, required this.sc});
  @override
  Widget build(BuildContext context) => Container(
        width: w,
        height: w * .22,
        decoration: BoxDecoration(
          color: sc.pad,
          borderRadius: BorderRadius.all(Radius.elliptical(w / 2, w * .11)),
          border: Border.all(color: sc.padEdge, width: 2),
        ),
      );
}

class _FoeSprite extends StatelessWidget {
  final BattleCtl ctl;
  const _FoeSprite({required this.ctl});
  @override
  Widget build(BuildContext context) {
    final anim = ctl.anim;
    final f = ctl.foe;
    final mine = ctl.animTag == ctl.foeTag || ctl.animTag == null;
    // 트레이너가 나와 있을 때 (승부 걸기·이겼을 때)
    if (anim == 'trainer' && ctl.foeImg != null) {
      return SizedBox(
        width: 120,
        height: 110,
        child: _Fx(
          anim: 'intro',
          seq: ctl.animSeq,
          mine: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Image.network(gameContent('game/img/tr/${ctl.foeImg}.png'),
                height: 104, filterQuality: FilterQuality.none, errorBuilder: (_, __, ___) => const SizedBox()),
          ),
        ),
      );
    }
    final caught = anim == 'caught' || ctl.caughtMon != null;
    final inBall = anim == 'shake' || caught;
    final gone = ctl.dispHp[ctl.foeTag] == 0 && !(anim == 'faint' && mine);
    return SizedBox(
      width: 120,
      height: 110,
      child: Center(
        child: inBall
            ? Padding(
                padding: const EdgeInsets.only(top: 50),
                child: _BallIcon(ball: ctl.throwing, shake: anim == 'shake', dark: caught, stars: anim == 'caught', size: 18),
              )
            : gone
                ? const SizedBox()
                : _Fx(
                    anim: anim == 'throw' ? 'suck' : (mine ? anim : null),
                    ball: ctl.throwing,
                    seq: ctl.animSeq,
                    mine: false,
                    child: MonSprite(f.sp, size: 110, shiny: f.shiny),
                  ),
      ),
    );
  }
}

/// 포켓몬 그림 움직임 (원작 느낌, 짧게)
/// hit: 맞으면 깜빡깜빡 · move: 공격하며 앞으로 콩 · faint: 아래로 쑥 사라짐 · send/out: 볼에서 하얗게 커지며 나옴
/// intro: 옆에서 미끄러져 들어옴 · shiny: 반짝이 · suck: 던진 볼에 빨려 들어감
class _Fx extends StatefulWidget {
  final String? anim;
  final int seq;
  final bool mine; // 내 쪽(왼쪽 아래)
  final Widget child;
  final String ball; // 던진 볼 (빨려 들어갈 때 그림)
  const _Fx({required this.anim, required this.seq, required this.mine, required this.child, this.ball = 'poke'});
  @override
  State<_Fx> createState() => _FxState();
}

class _FxState extends State<_Fx> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, value: 1);

  static int _ms(String a) => switch (a) {
        'hit' => 560,
        'move' => 320,
        'faint' => 520,
        'send' || 'out' => 380,
        'intro' => 520,
        'shiny' => 900,
        'suck' => 900,
        _ => 0,
      };

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant _Fx old) {
    super.didUpdateWidget(old);
    if (old.seq != widget.seq) _start();
  }

  void _start() {
    final a = widget.anim;
    final ms = a == null ? 0 : _ms(a);
    if (ms == 0) {
      _c.value = 1;
      return;
    }
    _c.duration = Duration(milliseconds: ms);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _white = ColorFilter.matrix([0, 0, 0, 0, 255, 0, 0, 0, 0, 255, 0, 0, 0, 0, 255, 0, 0, 0, 1, 0]);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final dir = widget.mine ? 1.0 : -1.0;
          switch (widget.anim) {
            case 'hit':
              // 4번 깜빡
              final on = t >= 1 || ((t * 8).floor() % 2 == 1);
              return Opacity(opacity: on ? 1 : 0, child: child);
            case 'move':
              return Transform.translate(offset: Offset(sin(pi * t) * 14 * dir, -sin(pi * t) * 4 * (widget.mine ? 1 : -1)), child: child);
            case 'faint':
              return ClipRect(
                child: Transform.translate(
                  offset: Offset(0, 90 * Curves.easeIn.transform(t)),
                  child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: child),
                ),
              );
            case 'send':
            case 'out':
              final k = Curves.easeOutBack.transform(t);
              return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                // 볼이 열리며 빛이 퍼짐
                if (t < .7) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FlashPainter(t / .7)))),
                Transform.scale(
                  scale: .2 + .8 * k,
                  alignment: Alignment.bottomCenter,
                  child: t < .55 ? ColorFiltered(colorFilter: _white, child: child) : child,
                ),
              ]);
            case 'intro':
              // 상대는 왼쪽에서, 나는 오른쪽에서 미끄러져 들어옴
              return Transform.translate(offset: Offset((widget.mine ? 260 : -260) * (1 - Curves.easeOut.transform(t)), 0), child: child);
            case 'shiny':
              return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                child!,
                Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _StarsPainter(t)))),
              ]);
            case 'suck':
              // 볼이 날아가는 동안(0~.55)은 그대로, 맞으면 하얗게 작아지며 빨려 들어감, 끝에 볼
              if (t < .55) return child!;
              if (t < .9) {
                // 열린 볼로 하얗게 작아지며 빨려 들어감
                final k = (t - .55) / .35;
                return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                  Transform.scale(
                    scale: 1 - k,
                    alignment: Alignment.bottomCenter,
                    child: ColorFiltered(colorFilter: _white, child: child),
                  ),
                  Positioned(top: 30, child: BallSprite(widget.ball, size: 20, open: true)),
                ]);
              }
              return Padding(padding: const EdgeInsets.only(top: 50), child: _BallIcon(ball: widget.ball, shake: false, size: 18));
            default:
              return child!;
          }
        },
      );
}

/// 반짝이·별 (이로치 · 잡았을 때)
class _StarsPainter extends CustomPainter {
  final double t;
  _StarsPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height / 2);
    final p = Paint()..color = const Color(0xFFFFF27A);
    final edge = Paint()
      ..color = const Color(0xFFE0A32A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3 + t * 1.2;
      final r = 10 + t * (s.width * .45);
      final o = ctr + Offset(cos(a) * r, sin(a) * r * .8);
      final z = 4.0 * (1 - (t - .5).abs() * 1.2).clamp(.2, 1);
      final path = Path();
      for (var k = 0; k < 8; k++) {
        final rr = k.isEven ? z : z * .35;
        final aa = k * pi / 4;
        final pt = o + Offset(cos(aa) * rr, sin(aa) * rr);
        k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      c.drawPath(path, p);
      c.drawPath(path, edge);
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter o) => o.t != t;
}

/// 던진 볼이 포물선으로 날아감 (판 480×270 기준 좌표)
class _ThrowFx extends StatefulWidget {
  final String ball;
  const _ThrowFx({super.key, this.ball = 'poke'});
  @override
  State<_ThrowFx> createState() => _ThrowFxState();
}

class _ThrowFxState extends State<_ThrowFx> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            if (t >= 1) return const SizedBox();
            const a = Offset(90, 190), b = Offset(355, 110);
            final x = a.dx + (b.dx - a.dx) * t;
            final y = a.dy + (b.dy - a.dy) * t - sin(pi * t) * 90;
            return Stack(children: [
              // 원작처럼 볼이 빙글빙글 (그림판의 도는 칸 6장)
              Positioned(left: x - 9, top: y - 9, child: BallSprite(widget.ball, size: 18, spin: (t * 18).floor())),
            ]);
          },
        ),
      );
}

class _Back extends StatelessWidget {
  final Mon m;
  const _Back(this.m);
  @override
  Widget build(BuildContext context) => Image.network(
        monImg(m.sp, back: true, shiny: m.shiny),
        width: 130,
        height: 130,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
        // 뒷모습 그림이 없으면(미리보기) 앞모습을 뒤집어서
        errorBuilder: (_, __, ___) =>
            Transform.flip(flipX: true, child: MonSprite(m.sp, size: 130, shiny: false)),
      );
}

class _BallIcon extends StatefulWidget {
  final bool shake, dark, stars;
  final double size;
  final String ball;
  const _BallIcon({required this.shake, this.dark = false, this.stars = false, this.size = 16, this.ball = 'poke'});
  @override
  State<_BallIcon> createState() => _BallIconState();
}

class _BallIconState extends State<_BallIcon> with TickerProviderStateMixin {
  // 흔들: 원작처럼 좌우로 기울었다 멈췄다
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  late final AnimationController _s = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void didUpdateWidget(covariant _BallIcon old) {
    super.didUpdateWidget(old);
    // 잡힌 순간 별을 처음부터 (흔들리던 같은 볼이 이어지므로)
    if (widget.stars && !old.stars) _s.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    _s.dispose();
    super.dispose();
  }

  static const _dark = ColorFilter.matrix([.45, 0, 0, 0, 0, 0, .45, 0, 0, 0, 0, 0, .45, 0, 0, 0, 0, 0, 1, 0]);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_a, _s]),
        builder: (_, __) {
          final v = _a.value;
          // 0~.5 동안 한 번 기울고(왼→오→왼) 나머지는 가만히
          final ang = widget.shake && v < .5 ? sin(v * 2 * pi * 2) * .45 : 0.0;
          Widget ball = BallSprite(widget.ball, size: widget.size);
          if (widget.dark) ball = ColorFiltered(colorFilter: _dark, child: ball);
          ball = Transform.rotate(angle: ang, alignment: Alignment.bottomCenter, child: ball);
          if (!widget.stars) return ball;
          return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            ball,
            Positioned(
              left: -24,
              top: -30,
              width: widget.size + 48,
              height: widget.size + 40,
              child: IgnorePointer(child: CustomPaint(painter: _StarsPainter(_s.value))),
            ),
          ]);
        },
      );
}

/// 몬스터볼 (그림 없이)
class BallPainter extends CustomPainter {
  final Color top;
  BallPainter({this.top = PX.hpRed});
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2, ctr = Offset(r, r);
    final rect = Rect.fromCircle(center: ctr, radius: r);
    c.drawArc(rect, pi, pi, true, Paint()..color = top);
    c.drawArc(rect, 0, pi, true, Paint()..color = Colors.white);
    final ink = Paint()
      ..color = PX.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, r * .14);
    c.drawCircle(ctr, r - r * .07, ink);
    c.drawLine(Offset(0, r), Offset(s.width, r), ink);
    c.drawCircle(ctr, r * .3, Paint()..color = Colors.white);
    c.drawCircle(ctr, r * .3, ink);
  }

  @override
  bool shouldRepaint(covariant BallPainter o) => o.top != top;
}

// ───────── 이름 상자 ─────────
class HpBar extends StatelessWidget {
  final int hp, max;
  final double width;
  const HpBar({super.key, required this.hp, required this.max, this.width = 96});
  @override
  Widget build(BuildContext context) {
    final f = max <= 0 ? 0.0 : (hp / max).clamp(0.0, 1.0);
    final col = f > .5 ? PX.hpGreen : f > .2 ? PX.hpYellow : PX.hpRed;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        color: PX.line,
        child: const PText('HP', size: 8, bold: true, color: Color(0xFFF7C84A), shadow: null),
      ),
      Container(
        width: width,
        height: 6,
        decoration: BoxDecoration(color: const Color(0xFF5B5468), border: Border.all(color: PX.line, width: 1)),
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
          widthFactor: f,
          heightFactor: 1,
          child: ColoredBox(color: col),
        ),
      ),
    ]);
  }
}

class _StatusTag extends StatelessWidget {
  final String st;
  const _StatusTag(this.st);
  @override
  Widget build(BuildContext context) {
    if (st.isEmpty) return const SizedBox();
    final (n, c) = switch (st) {
      'par' => ('마비', const Color(0xFFD9B22B)),
      'brn' => ('화상', const Color(0xFFE0672E)),
      'psn' || 'tox' => ('독', const Color(0xFF9B4FB8)),
      'slp' => ('잠듦', const Color(0xFF8C8C9C)),
      'frz' => ('얼음', const Color(0xFF5CB8E0)),
      _ => (st, Colors.grey),
    };
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      color: c,
      child: PText(n, size: 8, color: Colors.white, shadow: null),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final Widget child;
  final double width;
  const _InfoBox({required this.child, required this.width});
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 5),
        decoration: BoxDecoration(
          color: PX.fill,
          border: Border.all(color: PX.line, width: 1.5),
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(10), bottomRight: Radius.circular(10)),
          boxShadow: const [BoxShadow(color: Color(0x553B3045), offset: Offset(2, 2))],
        ),
        child: child,
      );
}

class _FoeBox extends StatelessWidget {
  final BattleCtl ctl;
  const _FoeBox({required this.ctl});
  @override
  Widget build(BuildContext context) {
    final f = ctl.foe;
    return _InfoBox(
      width: 168,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        // 이름은 줄이지 않고, 길면 글자를 작게 (11/23 준호님 — 예전엔 Spacer와 반씩 나눠 '네오라…'처럼 잘림)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                PText(f.name, size: 13, bold: true),
                GenderMark(f.gender, size: 11),
                if (save.caught.contains(f.sp) && ctl.wild)
                  const Padding(padding: EdgeInsets.only(left: 3), child: SizedBox(width: 8, height: 8, child: CustomPaint(painter: _DotBall()))),
              ]),
            ),
          ),
          const SizedBox(width: 4),
          PText('Lv.${f.lv}', size: 11),
        ]),
        const SizedBox(height: 2),
        Row(children: [
          HpBar(hp: ctl.dispHp[ctl.foeTag] ?? 0, max: ctl.maxHp[ctl.foeTag] ?? 1, width: 112),
          _StatusTag(ctl.dispSt[ctl.foeTag] ?? ''),
        ]),
      
        // 트레이너: 남은 포켓몬 (원작처럼 볼 줄, 쓰러진 건 회색)
        if (!ctl.wild && ctl.foes.length > 1) ...[
          const SizedBox(height: 3),
          Row(children: [
            for (var i = 0; i < ctl.foes.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 3),
                child: BallSprite('poke', size: 10, gray: (ctl.dispHp['e$i'] ?? 1) <= 0),
              ),
          ]),
        ],
      ]),
    );
  }
}

class _DotBall extends CustomPainter {
  const _DotBall();
  @override
  void paint(Canvas c, Size s) => BallPainter().paint(c, s);
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MyBox extends StatelessWidget {
  final BattleCtl ctl;
  const _MyBox({required this.ctl});
  @override
  Widget build(BuildContext context) {
    final m = ctl.me;
    final g = m.species.growth;
    final lo = dex.expAt(g, m.lv), hi = dex.expAt(g, min(100, m.lv + 1));
    final ef = hi <= lo ? 1.0 : ((m.exp - lo) / (hi - lo)).clamp(0.0, 1.0);
    final hp = ctl.dispHp[ctl.myTag] ?? 0, mx = ctl.maxHp[ctl.myTag] ?? 1;
    return _InfoBox(
      width: 186,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [PText(m.name, size: 13, bold: true), GenderMark(m.gender, size: 11)]),
            ),
          ),
          const SizedBox(width: 4),
          PText('Lv.${m.lv}', size: 11),
        ]),
        const SizedBox(height: 2),
        Row(children: [HpBar(hp: hp, max: mx, width: 120), _StatusTag(ctl.dispSt[ctl.myTag] ?? '')]),
        // 숫자도 HP 막대처럼 줄줄이 줄어듦
        Align(
          alignment: Alignment.centerRight,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: hp.toDouble()),
            duration: const Duration(milliseconds: 600),
            builder: (_, v, __) => PText('${v.round()} / $mx', size: 11),
          ),
        ),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            color: PX.line,
            child: const PText('EXP', size: 7, color: Color(0xFF5CC8F0), shadow: null),
          ),
          Expanded(
            child: Container(
              height: 4,
              color: const Color(0xFFD9D3C6),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOut,
                widthFactor: ef,
                heightFactor: 1,
                child: const ColoredBox(color: Color(0xFF3FA9E8)),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ───────── 기술 고르기 (PokéRogue: 왼쪽 기술 2×2, 오른쪽 타입·PP·위력·명중률) ─────────
class _MoveBar extends StatefulWidget {
  final BattleCtl ctl;
  const _MoveBar({required this.ctl});
  @override
  State<_MoveBar> createState() => _MoveBarState();
}

class _MoveBarState extends State<_MoveBar> {
  int _h = 0;
  @override
  Widget build(BuildContext context) {
    final m = widget.ctl.me;
    final mv = dex.moves[m.moves[_h.clamp(0, m.moves.length - 1)][0]];
    final cur = m.moves[_h.clamp(0, m.moves.length - 1)];
    return SizedBox(
      height: 64,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: PWindow(
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 2),
            child: Row(children: [
              Expanded(
                child: PMenu(
                  items: [for (final x in m.moves) dex.moves[x[0]]?.name ?? '?', if (m.moves.length < 4) for (var k = m.moves.length; k < 4; k++) '-'],
                  disabled: {for (var k = m.moves.length; k < 4; k++) k, ...widget.ctl.blockedMoves},
                  // 기술 이름은 타입 색 (밝은 바탕에서 읽히게 조금 어둡게) + 옆에 PP
                  colors: [for (final x in m.moves) typeInk(dex.moves[x[0]]?.type ?? 1)],
                  suffix: [for (final x in m.moves) '(${x[1]}/${dex.moves[x[0]]?.pp ?? 0})'],
                  touchAim: true,
                  columns: 2,
                  size: 13,
                  gap: 5,
                  colGap: 16,
                  onHover: (i) => setState(() => _h = i),
                  onPick: widget.ctl.useMove,
                ),
              ),
              PButton('취소', size: 10, padding: const EdgeInsets.fromLTRB(5, 1, 5, 1), onTap: widget.ctl.back),
            ]),
          ),
        ),
        PWindow(
          width: 128,
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              TypeTag(mv?.type ?? 1, dex.typeName[mv?.type ?? 1] ?? '', w: 40),
              const SizedBox(width: 4),
              PText(mv?.cls == 'P' ? '물리' : mv?.cls == 'S' ? '특수' : '변화', size: 9, color: PX.inkDim),
            ]),
            _kv('PP', '${cur[1]}/${mv?.pp ?? 0}'),
            _kv('위력', (mv?.power ?? 0) > 1 ? '${mv!.power}' : '-'),
            _kv('명중률', (mv?.acc ?? 0) > 0 ? '${mv!.acc}' : '-'),
          ]),
        ),
      ]),
    );
  }

  Widget _kv(String k, String v) => Row(children: [PText(k, size: 9), const Spacer(), PText(v, size: 9)]);
}

class _LearnBar extends StatelessWidget {
  final BattleCtl ctl;
  const _LearnBar({required this.ctl});
  @override
  Widget build(BuildContext context) {
    final l = ctl.learning;
    if (l == null) return const SizedBox(height: 64);
    return SizedBox(
      height: 64,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: PWindow(
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 4),
            child: PText(ctl.text, size: 12, height: 1.4),
          ),
        ),
        PWindow(
          width: 210,
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
          child: PMenu(
            items: [for (final x in l.mon.moves) dex.moves[x[0]]?.name ?? '?', '배우지 않는다'],
            columns: 2,
            size: 11,
            gap: 2,
            colGap: 8,
            onPick: (i) => ctl.learnPick(i >= l.mon.moves.length ? null : i),
          ),
        ),
      ]),
    );
  }
}

/// 가방 (전투 중): 볼 · 회복 · 배틀 주머니, 가진 것만, 아래에 설명
class BagList extends StatefulWidget {
  final BattleCtl ctl;
  const BagList({super.key, required this.ctl});
  @override
  State<BagList> createState() => _BagListState();
}

class _BagListState extends State<BagList> {
  late String _pocket = widget.ctl.wild ? 'ball' : 'med';
  int _hover = 0;

  @override
  Widget build(BuildContext context) {
    final have = [for (final it in items.list) if (inPocket(it, _pocket) && save.count(it.id) > 0) it];
    final cur = _hover < have.length ? have[_hover] : null;
    return PWindow(
      width: 250,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (final (id, n) in const [('ball', '볼'), ('med', '회복'), ('battle', '배틀')])
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: PButton(
                n,
                size: 11,
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
                selected: _pocket == id,
                onTap: () => setState(() {
                  _pocket = id;
                  _hover = 0;
                }),
              ),
            ),
          const Spacer(),
          PButton('닫기', size: 11, padding: const EdgeInsets.fromLTRB(6, 2, 6, 2), onTap: widget.ctl.back),
        ]),
        const SizedBox(height: 4),
        SizedBox(
          height: 96,
          child: have.isEmpty
              ? const Center(child: PText('아무것도 없다.', size: 12, color: PX.inkDim))
              : SingleChildScrollView(
                  child: PMenu(
                    key: ValueKey(_pocket),
                    items: [for (final it in have) '${it.name}  ×${save.count(it.id)}'],
                    icons: [for (final it in have) it.ball != null ? BallSprite(it.ball!, size: 12) : null],
                    size: 12,
                    gap: 2,
                    onHover: (i) => setState(() => _hover = i),
                    onPick: (i) => widget.ctl.useItem(have[i].id),
                  ),
                ),
        ),
        Container(height: 1, color: PX.line.withValues(alpha: .3)),
        SizedBox(
          height: 30,
          child: PText(cur?.desc ?? '', size: 9, color: PX.inkDim, maxLines: 2, height: 1.3),
        ),
      ]),
    );
  }
}

// ───────── 포켓몬 고르기 (PokéRogue: 왼쪽 맨 앞, 오른쪽 나머지, 아래 '포켓몬을 선택하세요' + 그만둔다) ─────────
class PartyPicker extends StatelessWidget {
  final BattleCtl ctl;
  const PartyPicker({super.key, required this.ctl});
  @override
  Widget build(BuildContext context) {
    final force = ctl.phase == Phase.forceSwitch;
    final target = ctl.phase == Phase.target; // 도구 쓸 포켓몬 고르기
    final ps = ctl.party;
    Widget card(int i, {bool big = false}) {
      final m = ps[i];
      final hp = ctl.dispHp['m$i'] ?? m.hp;
      final active = 'm$i' == ctl.myTag;
      final dead = hp <= 0;
      final can = target || !(dead || active);
      return GestureDetector(
        onTap: !can ? null : () => target ? ctl.pickTarget(i) : ctl.switchTo(i),
        child: MouseRegion(
          cursor: !can ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: Container(
            height: big ? 76 : 40,
            margin: const EdgeInsets.only(bottom: 5),
            padding: const EdgeInsets.fromLTRB(4, 2, 8, 2),
            decoration: BoxDecoration(
              color: dead ? const Color(0xFFE9D9D9) : active ? const Color(0xFFDDEFFF) : PX.fill,
              border: Border.all(color: active ? PX.blue : PX.line, width: 1.5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(children: [
              MonSprite(m.sp, size: big ? 60 : 36, shiny: m.shiny),
              const SizedBox(width: 4),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [PText(m.name, size: 12, bold: true), GenderMark(m.gender, size: 10)]),
                      ),
                    ),
                    const SizedBox(width: 4),
                    PText('Lv.${m.lv}', size: 10),
                  ]),
                  Row(children: [
                    HpBar(hp: hp, max: m.maxHp, width: big ? 90 : 80),
                    const SizedBox(width: 4),
                    PText('$hp/${m.maxHp}', size: 9),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return ColoredBox(
      color: const Color(0xFFE8EEF4),
      child: Stack(children: [
        Positioned(
          left: 8,
          top: 10,
          width: 190,
          child: card(int.parse(ctl.myTag.substring(1)), big: true),
        ),
        Positioned(
          right: 8,
          top: 10,
          width: 260,
          child: Column(children: [
            for (var i = 0; i < ps.length; i++)
              if ('m$i' != ctl.myTag) card(i),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SizedBox(
            height: 40,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: PWindow(
                  padding: const EdgeInsets.fromLTRB(12, 2, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PText(
                        target
                            ? '${josa(items[ctl.pendingItem ?? '']?.name ?? '', '을', '를')} 누구에게 쓸까?'
                            : force
                                ? '다음 포켓몬을 골라 주십시오.'
                                : '포켓몬을 골라 주십시오.',
                        size: 13),
                  ),
                ),
              ),
              if (!force)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: PButton('그만둔다', size: 12, onTap: ctl.back),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}


/// 도감 정보 한 장 (처음 잡았을 때 원작처럼): 왼쪽 그림·번호·이름 / 오른쪽 분류·타입·키·몸무게·설명
class DexEntry extends StatelessWidget {
  final Mon mon;
  final String head, tag; // 위 제목·오른쪽 작은 글 (전설 해금 때 바꿔 씀)
  const DexEntry({super.key, required this.mon, this.head = '포켓몬 도감', this.tag = '새로 등록!'});
  @override
  Widget build(BuildContext context) {
    final s = mon.species;
    return Container(
      color: const Color(0xCC2E3A4E),
      padding: const EdgeInsets.fromLTRB(26, 16, 26, 16),
      child: PWindow(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            PText(head, size: 12, bold: true, color: PX.frame),
            const Spacer(),
            PText(tag, size: 11, color: PX.blue),
          ]),
          const SizedBox(height: 4),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 150,
                child: Column(children: [
                  Container(
                    width: 140,
                    height: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3F8),
                      border: Border.all(color: const Color(0xFF8FA3B8), width: 1.5),
                    ),
                    child: Center(child: MonSprite(mon.sp, size: 110, shiny: mon.shiny)),
                  ),
                  const SizedBox(height: 4),
                  PText('No.${mon.sp.toString().padLeft(4, '0')}', size: 12, color: PX.inkDim),
                  PText(s.name, size: 17, bold: true),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PText(s.genus, size: 13, color: PX.inkDim),
                  const SizedBox(height: 4),
                  Row(children: [for (final t in s.types) ...[TypeTag(t, dex.typeName[t] ?? ''), const SizedBox(width: 4)]]),
                  const SizedBox(height: 6),
                  PText('키  ${s.height.toStringAsFixed(1)} m', size: 12),
                  PText('몸무게  ${s.weight.toStringAsFixed(1)} kg', size: 12),
                  const SizedBox(height: 6),
                  Expanded(child: PText(s.flavor, size: 12, height: 1.45)),
                ]),
              ),
            ]),
          ),
          const Align(alignment: Alignment.bottomRight, child: PNextMark()),
        ]),
      ),
    );
  }
}


/// 볼에서 나올 때 빛 (하얀 원 + 빛줄기)
class _FlashPainter extends CustomPainter {
  final double t;
  _FlashPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height * .62);
    final a = (1 - t).clamp(0.0, 1.0);
    c.drawCircle(ctr, 8 + t * 46, Paint()..color = Color.fromRGBO(255, 255, 255, a * .85));
    final ray = Paint()
      ..color = Color.fromRGBO(255, 244, 170, a)
      ..strokeWidth = 2;
    for (var i = 0; i < 8; i++) {
      final ang = i * pi / 4;
      final r0 = 10 + t * 30, r1 = 20 + t * 60;
      c.drawLine(ctr + Offset(cos(ang) * r0, sin(ang) * r0), ctr + Offset(cos(ang) * r1, sin(ang) * r1), ray);
    }
  }

  @override
  bool shouldRepaint(covariant _FlashPainter o) => o.t != t;
}

/// 기술 타입·상태 이상·능력 변화 효과 (한 번 재생)
class _Burst extends StatefulWidget {
  final String kind; // t1~t17 기술 타입 · self 변화 기술 · spsn spar sbrn sslp sfrz · up down
  const _Burst({super.key, required this.kind});
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _BurstPainter(widget.kind, _c.value), size: Size.infinite),
      );
}

class _BurstPainter extends CustomPainter {
  final String kind;
  final double t;
  _BurstPainter(this.kind, this.t);

  static const _typeCol = {
    1: Color(0xFFFFFFFF), 2: Color(0xFFE8704A), 3: Color(0xFFDDEBFF), 4: Color(0xFFA45BC4), 5: Color(0xFFC9A05A),
    6: Color(0xFFA89870), 7: Color(0xFF9CC23A), 8: Color(0xFF7A5BB0), 9: Color(0xFFC8CCD8), 10: Color(0xFFFF8A3A),
    11: Color(0xFF4DA6F0), 12: Color(0xFF5CC25A), 13: Color(0xFFFFD93A), 14: Color(0xFFF56FA8), 15: Color(0xFF9EE6F5),
    16: Color(0xFF7A6AF0), 17: Color(0xFF4A4050),
  };

  @override
  void paint(Canvas c, Size s) {
    if (t <= 0 || t >= 1) return;
    final ctr = Offset(s.width / 2, s.height / 2);
    final r = Random(kind.hashCode);
    final fade = (t < .8 ? 1.0 : (1 - t) / .2).clamp(0.0, 1.0);
    final p = Paint();
    Color col(Color x, [double a = 1]) => x.withValues(alpha: fade * a);

    if (kind.startsWith('t')) {
      final type = int.tryParse(kind.substring(1)) ?? 1;
      final base = _typeCol[type] ?? Colors.white;
      switch (type) {
        case 10: // 불꽃: 아래에서 위로 불길
          for (var i = 0; i < 14; i++) {
            final x = ctr.dx + (r.nextDouble() - .5) * 70;
            final y = ctr.dy + 30 - t * (40 + r.nextDouble() * 50);
            final sz = 6 + r.nextDouble() * 8 * (1 - t);
            c.drawCircle(Offset(x, y), sz, p..color = col(i.isEven ? base : const Color(0xFFFFD25A), .9));
          }
        case 11: // 물: 물방울 튐
          for (var i = 0; i < 14; i++) {
            final a = r.nextDouble() * 2 * pi;
            final d = t * (30 + r.nextDouble() * 40);
            c.drawOval(Rect.fromCenter(center: ctr + Offset(cos(a) * d, sin(a) * d - t * 10), width: 6, height: 9),
                p..color = col(base, .9));
          }
        case 12: // 풀: 잎이 빙글
          for (var i = 0; i < 10; i++) {
            final a = r.nextDouble() * 2 * pi + t * 4;
            final d = 20 + t * 30;
            c.save();
            c.translate(ctr.dx + cos(a) * d, ctr.dy + sin(a) * d * .7);
            c.rotate(a + t * 6);
            c.drawOval(const Rect.fromLTWH(-6, -3, 12, 6), p..color = col(i.isEven ? base : const Color(0xFF3E9A42)));
            c.restore();
          }
        case 13: // 전기: 번개 지그재그
          final lp = Paint()
            ..color = col(base)
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke;
          for (var k = 0; k < 4; k++) {
            if (((t * 10).floor() + k) % 2 == 1) continue;
            final a = k * pi / 2 + .4;
            final path = Path()..moveTo(ctr.dx + cos(a) * 50, ctr.dy + sin(a) * 50);
            for (var j = 1; j <= 4; j++) {
              final d = 50 - j * 12.0;
              path.lineTo(ctr.dx + cos(a) * d + (j.isEven ? 6 : -6), ctr.dy + sin(a) * d + (j.isEven ? -6 : 6));
            }
            c.drawPath(path, lp);
          }
        case 15: // 얼음: 얼음 조각
          for (var i = 0; i < 8; i++) {
            final a = i * pi / 4;
            final d = 10 + t * 40;
            c.save();
            c.translate(ctr.dx + cos(a) * d, ctr.dy + sin(a) * d);
            c.rotate(a);
            c.drawPath(
                Path()
                  ..moveTo(-3, 0)
                  ..lineTo(0, -9)
                  ..lineTo(3, 0)
                  ..lineTo(0, 9)
                  ..close(),
                p..color = col(base));
            c.restore();
          }
        case 14: // 에스퍼: 퍼지는 고리
        case 8: // 고스트
        case 16: // 드래곤
          final rp = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3;
          for (var k = 0; k < 3; k++) {
            final tt = (t - k * .15).clamp(0.0, 1.0);
            if (tt <= 0) continue;
            c.drawCircle(ctr, 8 + tt * 55, rp..color = col(base, (1 - tt)));
          }
        case 4: // 독: 거품
          for (var i = 0; i < 12; i++) {
            final x = ctr.dx + (r.nextDouble() - .5) * 70;
            final y = ctr.dy + 20 - t * (30 + r.nextDouble() * 40);
            c.drawCircle(Offset(x, y), 3 + r.nextDouble() * 5, p..color = col(base, .85));
          }
        case 5: // 땅
        case 6: // 바위: 돌이 떨어짐
          for (var i = 0; i < 7; i++) {
            final x = ctr.dx + (r.nextDouble() - .5) * 70;
            final y = ctr.dy - 60 + Curves.easeIn.transform(t) * (70 + r.nextDouble() * 20);
            c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 9, height: 8), p..color = col(base));
          }
        case 17: // 악: 할퀴는 검은 줄
          final lp = Paint()
            ..color = col(base)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round;
          for (var k = 0; k < 3; k++) {
            final o = Offset((k - 1) * 14.0, 0);
            final e = (t * 1.6).clamp(0.0, 1.0);
            c.drawLine(ctr + o + const Offset(-25, -30), ctr + o + Offset(-25 + 50 * e, -30 + 60 * e), lp);
          }
        default: // 노말·격투·비행·벌레·강철: 맞는 순간 별 모양 충격
          final k = Curves.easeOut.transform(t);
          final path = Path();
          for (var i = 0; i < 16; i++) {
            final rr = (i.isEven ? 30.0 : 13.0) * (.4 + k * .8);
            final a = i * pi / 8;
            final pt = ctr + Offset(cos(a) * rr, sin(a) * rr);
            i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          path.close();
          c.drawPath(path, p..color = col(base, .9));
          c.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = col(type == 1 ? const Color(0xFF9A9AA8) : _darker(base)));
      }
      return;
    }
    switch (kind) {
      case 'self': // 변화 기술: 몸 주위로 빛 고리
        final rp = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        for (var k = 0; k < 3; k++) {
          final tt = (t - k * .2).clamp(0.0, 1.0);
          c.drawOval(Rect.fromCenter(center: ctr + Offset(0, 30 - tt * 50), width: 70, height: 18), rp..color = col(const Color(0xFFFFF4A0), 1 - tt));
        }
      case 'up':
      case 'down': // 능력 올라감: 파란 화살표 위로 / 내려감: 빨간 화살표 아래로
        final up = kind == 'up';
        for (var i = 0; i < 6; i++) {
          final x = ctr.dx + (i - 2.5) * 14;
          final ph = (t + i * .13) % 1;
          final y = up ? ctr.dy + 30 - ph * 60 : ctr.dy - 30 + ph * 60;
          final path = Path()
            ..moveTo(x - 5, y + (up ? 4 : -4))
            ..lineTo(x, y + (up ? -4 : 4))
            ..lineTo(x + 5, y + (up ? 4 : -4));
          c.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5
                ..color = col(up ? const Color(0xFF4A8EF0) : const Color(0xFFE5574E)));
        }
      case 'spsn': // 독: 보라 거품
        for (var i = 0; i < 10; i++) {
          final x = ctr.dx + (r.nextDouble() - .5) * 60;
          final y = ctr.dy + 20 - t * (20 + r.nextDouble() * 40);
          c.drawCircle(Offset(x, y), 3 + r.nextDouble() * 4, p..color = col(const Color(0xFFA45BC4), .85));
        }
      case 'spar': // 마비: 노란 찌릿
        final lp = Paint()
          ..color = col(const Color(0xFFFFD93A))
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke;
        for (var k = 0; k < 5; k++) {
          if (((t * 12).floor() + k) % 2 == 0) continue;
          final o = ctr + Offset(r.nextDouble() * 60 - 30, r.nextDouble() * 50 - 25);
          c.drawPath(
              Path()
                ..moveTo(o.dx - 6, o.dy - 6)
                ..lineTo(o.dx + 2, o.dy - 1)
                ..lineTo(o.dx - 2, o.dy + 1)
                ..lineTo(o.dx + 6, o.dy + 6),
              lp);
        }
      case 'sbrn': // 화상: 불씨
        for (var i = 0; i < 10; i++) {
          final x = ctr.dx + (r.nextDouble() - .5) * 60;
          final y = ctr.dy + 25 - t * (30 + r.nextDouble() * 30);
          c.drawCircle(Offset(x, y), 4 * (1 - t) + 2, p..color = col(i.isEven ? const Color(0xFFFF7A3A) : const Color(0xFFFFC94A)));
        }
      case 'sslp': // 잠: Z가 떠오름
        for (var i = 0; i < 3; i++) {
          final tt = ((t * 1.3) - i * .2).clamp(0.0, 1.0);
          if (tt <= 0) continue;
          final o = ctr + Offset(10 + i * 12, -10 - tt * 40);
          final z = 5.0 + i * 2;
          c.drawPath(
              Path()
                ..moveTo(o.dx - z, o.dy - z)
                ..lineTo(o.dx + z, o.dy - z)
                ..lineTo(o.dx - z, o.dy + z)
                ..lineTo(o.dx + z, o.dy + z),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = col(const Color(0xFF5A6AB0), 1 - tt * .5));
        }
      case 'sfrz': // 얼음: 하얀 결정이 둘러쌈
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4 + t;
          c.drawCircle(ctr + Offset(cos(a) * 34, sin(a) * 28), 4, p..color = col(const Color(0xFFBFEFFF)));
        }
    }
  }

  static Color _darker(Color x) => Color.fromRGBO((x.r * 255 * .7).round(), (x.g * 255 * .7).round(), (x.b * 255 * .7).round(), 1);

  @override
  bool shouldRepaint(covariant _BurstPainter o) => o.t != t || o.kind != kind;
}

/// 레벨업 능력치 창 (원작: 처음엔 오른 만큼 +N, 누르면 지금 값)
class _LvWin extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool total;
  const _LvWin({required this.data, required this.total});
  static const _names = ['최대 HP', '공격', '방어', '특수공격', '특수방어', '스피드'];
  @override
  Widget build(BuildContext context) {
    final b = List<int>.from(data['b'] ?? const [0, 0, 0, 0, 0, 0]);
    final a = List<int>.from(data['a'] ?? const [0, 0, 0, 0, 0, 0]);
    return PWindow(
      width: 150,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 0; k < 6; k++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(children: [
              Expanded(child: PText(_names[k], size: 11)),
              PText(total ? '${a[k]}' : '+${a[k] - b[k]}', size: 12, bold: true, color: total ? PX.ink : PX.blue),
            ]),
          ),
        const Align(alignment: Alignment.bottomRight, child: PNextMark()),
      ]),
    );
  }
}

/// 진화 (원작처럼: 하얗게 빛나며 전 모습과 새 모습이 점점 빠르게 번갈아 → 새 모습 + 반짝)
class EvoFx extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool done;
  const EvoFx({super.key, required this.data, required this.done});
  @override
  State<EvoFx> createState() => EvoFxState();
}

class EvoFxState extends State<EvoFx> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: widget.done ? 1600 : 3200))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _white = ColorFilter.matrix([0, 0, 0, 0, 255, 0, 0, 0, 0, 255, 0, 0, 0, 0, 255, 0, 0, 0, 1, 0]);

  @override
  Widget build(BuildContext context) {
    final from = widget.data['from'] as int? ?? 1, to = widget.data['to'] as int? ?? 1;
    final sh = widget.data['sh'] == true;
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(colors: [Color(0xFF3B4C7A), Color(0xFF1A2038)], radius: .9),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          Widget sprite;
          if (widget.done) {
            sprite = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              MonSprite(to, size: 120, shiny: sh),
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _StarsPainter(t)))),
            ]);
          } else {
            // 0~.25: 하얗게 변함 · .25~1: 번갈아 (점점 빠르게)
            final speed = 2 + t * t * 26;
            final showNew = t > .25 && (t * speed).floor().isOdd;
            final s = MonSprite(showNew ? to : from, size: 120, shiny: sh);
            sprite = t < .12 ? s : ColorFiltered(colorFilter: _white, child: s);
          }
          return Center(child: sprite);
        },
      ),
    );
  }
}
