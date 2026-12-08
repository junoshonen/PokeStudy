// PokéStudy 픽셀 화면 도구 (PokéRogue 화면 구성을 따라 새로 그림, 밝은 테마)
// 화면은 480×270 기준 판을 PC 화면에 맞게 늘려 씀(GameStage). 글꼴 = 갈무리(OFL, content/game/font)
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fs.dart' as fs;

/// 사이트 자료 주소 (미리보기는 같은 폴더의 content/)
/// 게임 자료(도감·그림·엔진·글꼴)는 게임 사이트 자기 content/ (PokéStudy 사이트·미리보기 모두)
String gameContent(String p) => 'content/$p';

/// 조사: 받침 있으면 a, 없으면 b (예: josa('파이리', '과', '와') → 파이리와). '로'는 ㄹ받침도 '로'
String josa(String w, String withBatchim, String noBatchim) {
  if (w.isEmpty) return w + noBatchim;
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return w + noBatchim;
  final jong = (c - 0xAC00) % 28;
  if (noBatchim == '로' && jong == 8) return '$w로';
  return w + (jong == 0 ? noBatchim : withBatchim);
}

/// 포켓몬 그림
String monImg(int id, {bool back = false, bool shiny = false, bool alt = false}) {
  final s = shiny ? (back ? '_sb' : (alt ? '_s2' : '_s')) : (back ? '_b' : (alt ? '_2' : ''));
  return gameContent('mon/img/$id$s.png');
}

class PX {
  // 밝은 테마 (준호님 11/18: 대체로 밝게)
  static const sky1 = Color(0xFFD7EEFC);
  static const sky2 = Color(0xFFC3E3F8);
  static const sky3 = Color(0xFFB0D8F2);
  static const grass1 = Color(0xFF9ED993);
  static const grass2 = Color(0xFF8CCD82);
  static const grass3 = Color(0xFF7DC174);
  static const frame = Color(0xFFE0533F); // 창 테두리 (빨강)
  static const frameDark = Color(0xFFB23A2B);
  static const line = Color(0xFF3B3045); // 바깥 선
  static const fill = Color(0xFFFFFAF0); // 창 안 (크림)
  static const fillShade = Color(0xFFF1E6D3);
  static const ink = Color(0xFF3B3346);
  static const inkShadow = Color(0xFFD8CCBA);
  static const inkDim = Color(0xFF8B8195);
  static const gold = Color(0xFFE8A92A);
  static const blue = Color(0xFF3F8FE0);
  static const pink = Color(0xFFE5578A);
  static const hpGreen = Color(0xFF3CC75A);
  static const hpYellow = Color(0xFFF2C230);
  static const hpRed = Color(0xFFE5483B);
}

/// 타입 색 (4세대 1~17)
const typeColors = <int, Color>{
  1: Color(0xFFA8A878), 2: Color(0xFFC03028), 3: Color(0xFFA890F0), 4: Color(0xFFA040A0), 5: Color(0xFFE0C068),
  6: Color(0xFFB8A038), 7: Color(0xFFA8B820), 8: Color(0xFF705898), 9: Color(0xFFB8B8D0), 10: Color(0xFFF08030),
  11: Color(0xFF6890F0), 12: Color(0xFF78C850), 13: Color(0xFFF8D030), 14: Color(0xFFF85888), 15: Color(0xFF98D8D8),
  16: Color(0xFF7038F8), 17: Color(0xFF705848),
};

/// 글씨용 타입 색 (밝은 바탕에서 읽히게 어둡게)
Color typeInk(int t) => Color.lerp(typeColors[t] ?? Colors.grey, Colors.black, t == 13 || t == 15 || t == 5 || t == 1 || t == 9 ? .42 : .22)!;

/// 대사 속도 (설정): 0 느리게 · 1 보통 · 2 빠르게
int gameTextSpeed = 2;
const textCharMs = [38, 20, 9]; // 글자 하나 나오는 시간
const textStepMs = [1400, 950, 650]; // 전투 대사 하나가 머무는 시간

bool _fontsTried = false;
final fontsReady = ValueNotifier<bool>(false);

Future<void> loadGameFonts() async {
  if (_fontsTried) return;
  _fontsTried = true;
  for (final (fam, f) in [('Galmuri11', 'galmuri11.ttf'), ('Galmuri11B', 'galmuri11-b.ttf')]) {
    try {
      final b = await fs.fetchBytes(gameContent('game/font/$f'));
      if (b == null) continue;
      await (FontLoader(fam)..addFont(Future.value(ByteData.view(b.buffer)))).load();
    } catch (_) {}
  }
  fontsReady.value = true;
}

/// 픽셀 글자 (그림자 있음)
class PText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final Color? shadow;
  final bool bold;
  final TextAlign? align;
  final int? maxLines;
  final double height;
  const PText(this.text,
      {super.key,
      this.size = 11,
      this.color = PX.ink,
      this.shadow = PX.inkShadow,
      this.bold = false,
      this.align,
      this.maxLines,
      this.height = 1.25});

  static TextStyle style(double size, Color color, {bool bold = false, Color? shadow = PX.inkShadow, double height = 1.25}) =>
      TextStyle(
        fontFamily: bold ? 'Galmuri11B' : 'Galmuri11',
        fontFamilyFallback: const ['Galmuri11', 'GothicA1'],
        fontSize: size,
        height: height,
        color: color,
        letterSpacing: 0,
        shadows: shadow == null ? null : [Shadow(color: shadow, offset: Offset(size / 11, size / 11))],
      );

  @override
  Widget build(BuildContext context) => Text(text,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style(size, color, bold: bold, shadow: shadow, height: height));
}

/// 480×270 판을 화면 가운데에 늘려 놓음 (가장자리는 아주 연한 베이지)
class GameStage extends StatelessWidget {
  final Widget child;
  static const w = 480.0, h = 270.0;
  const GameStage({super.key, required this.child});
  static const outside = Color(0xFFF8F3E8); // 판 밖 배경: 아주 연한 베이지 (준호님 11/18)
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: outside,
        child: Center(
          child: AspectRatio(
            aspectRatio: w / h,
            child: FittedBox(
              child: SizedBox(width: w, height: h, child: ClipRect(child: child)),
            ),
          ),
        ),
      );
}

/// 높이 270 판, 너비는 칸 비율대로 늘림 (빈 곳 없이 꽉 참) — 모험 오른쪽 전투 칸
class FlexStage extends StatelessWidget {
  final Widget child;
  const FlexStage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final vw = GameStage.h * box.maxWidth / box.maxHeight;
        return FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(width: vw, height: GameStage.h, child: ClipRect(child: child)),
        );
      });
}

/// 하늘·풀밭 배경 (PokéRogue 처음 화면처럼 가로 줄무늬)
class FieldBg extends StatelessWidget {
  const FieldBg({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _FieldPainter(), size: Size.infinite);
}

class _FieldPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final h = s.height, w = s.width;
    void band(double y0, double y1, Color col) => c.drawRect(Rect.fromLTRB(0, y0 * h, w, y1 * h), Paint()..color = col);
    band(0, .52, PX.sky1);
    band(.06, .07, PX.sky2);
    band(.10, .115, PX.sky2);
    band(.13, .30, PX.sky2);
    band(.21, .225, PX.sky1);
    band(.30, .52, PX.sky3);
    band(.36, .375, PX.sky2);
    band(.42, .435, PX.sky1);
    band(.52, 1, PX.grass3);
    band(.6, .615, PX.grass2);
    band(.64, .70, PX.grass2);
    band(.70, .715, PX.grass1);
    band(.74, 1, PX.grass2);
    band(.80, .815, PX.grass1);
    band(.85, 1, PX.grass1);
    band(.9, .91, PX.grass2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 창 (바깥 선 + 빨간 테두리 + 크림색 안)
class PWindow extends StatelessWidget {
  final Widget? child;
  final EdgeInsets padding;
  final Color frame;
  final Color fill;
  final double? width, height;
  const PWindow(
      {super.key,
      this.child,
      this.padding = const EdgeInsets.fromLTRB(10, 8, 10, 8),
      this.frame = PX.frame,
      this.fill = PX.fill,
      this.width,
      this.height});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _WinPainter(frame, fill),
          child: Padding(padding: padding + const EdgeInsets.all(4), child: child),
        ),
      );
}

class _WinPainter extends CustomPainter {
  final Color frame, fill;
  _WinPainter(this.frame, this.fill);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    final p = Paint();
    // 바깥 선 (모서리 1칸 깎음)
    c.drawRect(r, p..color = PX.line);
    p.color = frame;
    c.drawRect(r.deflate(1), p);
    p.color = Color.lerp(frame, Colors.black, .22)!;
    c.drawRect(Rect.fromLTRB(1, s.height - 2, s.width - 1, s.height - 1), p);
    p.color = PX.line.withValues(alpha: .55);
    c.drawRect(r.deflate(3.5), p);
    p.color = fill;
    c.drawRect(r.deflate(4), p);
    p.color = Color.lerp(fill, PX.fillShade, .9)!;
    c.drawRect(Rect.fromLTRB(4, s.height - 6, s.width - 4, s.height - 4), p);
    c.drawRect(Rect.fromLTRB(4, 4, s.width - 4, 6), p..color = Color.lerp(fill, Colors.white, .5)!);
  }

  @override
  bool shouldRepaint(covariant _WinPainter o) => o.frame != frame || o.fill != fill;
}

/// ▶ 커서
class PCursor extends StatelessWidget {
  final double size;
  final Color color;
  const PCursor({super.key, this.size = 9, this.color = PX.ink});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size * .75, height: size, child: CustomPaint(painter: _TriPainter(color)));
}

class _TriPainter extends CustomPainter {
  final Color color;
  _TriPainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(path.shift(const Offset(1, 1)), Paint()..color = PX.inkShadow);
    c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// ▼ 다음 표시 (깜빡)
class PNextMark extends StatefulWidget {
  const PNextMark({super.key});
  @override
  State<PNextMark> createState() => _PNextMarkState();
}

class _PNextMarkState extends State<PNextMark> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, __) => Transform.translate(
          offset: Offset(0, _a.value * 2),
          child: Transform.rotate(angle: 1.5708, child: const PCursor(size: 8)),
        ),
      );
}

/// 메뉴: 줄마다 ▶ 커서. 마우스를 올리면 커서가 가고, 누르면 고름 (화살표·Enter도)
class PMenu extends StatefulWidget {
  final List<String> items;
  final void Function(int) onPick;
  final int columns;
  final double size;
  final double gap;
  final double colGap;
  final Set<int> disabled;
  final int initial;
  final void Function(int)? onHover;
  final List<Color?>? colors; // 칸마다 글씨 색 (기술 = 타입 색)
  final List<String>? suffix; // 칸마다 뒤에 작게 (기술 PP 12/15)
  final List<Widget?>? icons; // 칸마다 앞에 작은 그림 (가방의 볼)
  final bool touchAim; // 폰·태블릿: 처음 누르면 커서만 옮기고, 커서 있는 칸을 다시 누르면 실행 (11/19 준호님 — 기술 정보 보기)
  const PMenu(
      {super.key,
      required this.items,
      required this.onPick,
      this.columns = 1,
      this.size = 14,
      this.gap = 6,
      this.colGap = 22,
      this.disabled = const {},
      this.initial = 0,
      this.onHover,
      this.colors,
      this.suffix,
      this.icons,
      this.touchAim = false});
  @override
  State<PMenu> createState() => _PMenuState();
}

class _PMenuState extends State<PMenu> {
  late int _i = widget.initial;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _set(int i) {
    if (i < 0 || i >= widget.items.length || i == _i) return;
    setState(() => _i = i);
    widget.onHover?.call(i);
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final cols = widget.columns;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowDown) {
      _set(_i + cols);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _set(_i - cols);
    } else if (k == LogicalKeyboardKey.arrowRight && cols > 1) {
      _set(_i + 1);
    } else if (k == LogicalKeyboardKey.arrowLeft && cols > 1) {
      _set(_i - 1);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.keyZ) {
      if (!widget.disabled.contains(_i)) widget.onPick(_i);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  ui.PointerDeviceKind? _kind;
  Widget _item(int i) {
    final off = widget.disabled.contains(i);
    final col = widget.colors != null && i < widget.colors!.length ? widget.colors![i] : null;
    final suf = widget.suffix != null && i < widget.suffix!.length ? widget.suffix![i] : '';
    return MouseRegion(
      cursor: off ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => _set(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _kind = d.kind,
        onTap: off
            ? null
            : () {
                if (widget.touchAim && _kind != ui.PointerDeviceKind.mouse && i != _i) {
                  _set(i); // 폰: 처음엔 커서만
                  return;
                }
                widget.onPick(i);
              },
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.gap / 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: widget.size * .9,
                child: i == _i ? Align(alignment: Alignment.centerLeft, child: PCursor(size: widget.size * .75)) : null),
            if (widget.icons != null && i < widget.icons!.length && widget.icons![i] != null) ...[widget.icons![i]!, const SizedBox(width: 4)],
            PText(widget.items[i], size: widget.size, color: off ? PX.inkDim : (col ?? PX.ink)),
            if (suf.isNotEmpty) ...[
              SizedBox(width: widget.size * .35),
              PText(suf, size: widget.size * .72, color: off ? PX.inkDim : PX.ink),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cols = widget.columns;
    final rows = (widget.items.length / cols).ceil();
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var r = 0; r < rows; r++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var c = 0; c < cols; c++)
              if (r * cols + c < widget.items.length)
                Padding(
                  padding: EdgeInsets.only(right: c < cols - 1 ? widget.colGap : 0),
                  child: _item(r * cols + c),
                ),
          ]),
      ]),
    );
  }
}

/// 아래 대화창 (한 글자씩, 다 나오면 ▼ · 누르면 다음)
class PMessage extends StatefulWidget {
  final String text;
  final VoidCallback? onNext;
  final bool showNext;
  final double size;
  final Widget? trailing; // 오른쪽 메뉴 칸 등
  const PMessage(this.text, {super.key, this.onNext, this.showNext = true, this.size = 15, this.trailing});
  @override
  State<PMessage> createState() => _PMessageState();
}

class _PMessageState extends State<PMessage> with SingleTickerProviderStateMixin {
  late AnimationController _a;
  @override
  void initState() {
    super.initState();
    _a = AnimationController(vsync: this);
    _start();
  }

  void _start() {
    _a.duration = Duration(milliseconds: (widget.text.length * textCharMs[gameTextSpeed]).clamp(80, 2200));
    _a.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant PMessage old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _start();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _tap() {
    if (_a.isAnimating) {
      _a.value = 1;
    } else {
      widget.onNext?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.onNext != null,
      onKeyEvent: (n, e) {
        if (e is KeyDownEvent &&
            (e.logicalKey == LogicalKeyboardKey.enter ||
                e.logicalKey == LogicalKeyboardKey.space ||
                e.logicalKey == LogicalKeyboardKey.keyZ) &&
            widget.onNext != null) {
          _tap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onNext == null ? null : _tap,
        child: MouseRegion(
          cursor: widget.onNext == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: SizedBox(
            height: 62,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: PWindow(
                  padding: const EdgeInsets.fromLTRB(14, 6, 12, 4),
                  child: AnimatedBuilder(
                    animation: _a,
                    builder: (_, __) {
                      final n = (widget.text.length * _a.value).round();
                      final done = !_a.isAnimating;
                      return Stack(children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: PText(widget.text.substring(0, n), size: widget.size, height: 1.4),
                        ),
                        if (done && widget.showNext && widget.onNext != null)
                          const Positioned(right: 0, bottom: 2, child: PNextMark()),
                      ]);
                    },
                  ),
                ),
              ),
              if (widget.trailing != null) widget.trailing!,
            ]),
          ),
        ),
      ),
    );
  }
}

/// 버튼 (작은 창 모양)
class PButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Widget? icon;
  final EdgeInsets padding;
  final bool selected; // 고른 칸 (주머니 등)
  const PButton(this.label,
      {super.key,
      this.onTap,
      this.size = 13,
      this.icon,
      this.padding = const EdgeInsets.fromLTRB(10, 4, 10, 4),
      this.selected = false});
  @override
  State<PButton> createState() => _PButtonState();
}

class _PButtonState extends State<PButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) { if (mounted) setState(() => _hover = true); },
        onExit: (_) { if (mounted) setState(() => _hover = false); },
        child: GestureDetector(
          onTap: widget.onTap,
          child: PWindow(
            frame: widget.selected ? PX.blue : (_hover && widget.onTap != null ? PX.gold : PX.frame),
            fill: widget.selected ? const Color(0xFFE3F0FF) : PX.fill,
            padding: widget.padding,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.icon != null) ...[widget.icon!, const SizedBox(width: 6)],
              PText(widget.label, size: widget.size, color: widget.onTap == null ? PX.inkDim : PX.ink),
            ]),
          ),
        ),
      );
}

/// 타입 딱지
class TypeTag extends StatelessWidget {
  final int type;
  final String name;
  final double w;
  const TypeTag(this.type, this.name, {super.key, this.w = 38});
  @override
  Widget build(BuildContext context) {
    final col = typeColors[type] ?? Colors.grey;
    return Container(
      width: w,
      height: 13,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: col,
        border: Border.all(color: Color.lerp(col, Colors.black, .35)!, width: 1),
        borderRadius: BorderRadius.circular(2),
      ),
      child: PText(name, size: 9, color: Colors.white, shadow: Color.lerp(col, Colors.black, .4)),
    );
  }
}

/// 앞모습(보통) 649장(1~5세대)을 모은 한 장 (content/mon/front.png, tools/mon/atlas.py): 칸 80px, 가로 25칸
final frontAtlas = ValueNotifier<ui.Image?>(null);
bool _atlasTried = false;
Future<void> loadFrontAtlas() async {
  if (_atlasTried) return;
  _atlasTried = true;
  try {
    final b = await fs.fetchBytes(gameContent('mon/front.png'));
    if (b == null) return;
    final codec = await ui.instantiateImageCodec(b);
    frontAtlas.value = (await codec.getNextFrame()).image;
  } catch (_) {}
}

class _AtlasPainter extends CustomPainter {
  final ui.Image img;
  final int id;
  _AtlasPainter(this.img, this.id);
  @override
  void paint(Canvas c, Size s) {
    final k = id - 1;
    final src = Rect.fromLTWH((k % 25) * 80.0, (k ~/ 25) * 80.0, 80, 80);
    // 칸이 정사각형이 아니어도 그림 비율은 그대로 (가운데)
    final d = s.shortestSide;
    final dst = Rect.fromLTWH((s.width - d) / 2, (s.height - d) / 2, d, d);
    c.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.none);
  }

  @override
  bool shouldRepaint(covariant _AtlasPainter o) => o.id != id || o.img != img;
}

/// 포켓몬 그림 (픽셀 그대로 키움)
class MonSprite extends StatelessWidget {
  final int id;
  final double size;
  final bool back, shiny;
  final bool dim;
  const MonSprite(this.id, {super.key, this.size = 80, this.back = false, this.shiny = false, this.dim = false});
  @override
  Widget build(BuildContext context) {
    if (!back && !shiny && id >= 1 && id <= 649) {
      return ValueListenableBuilder<ui.Image?>(
        valueListenable: frontAtlas,
        builder: (_, atlas, __) {
          if (atlas == null) return _net();
          Widget w = SizedBox(width: size, height: size, child: CustomPaint(painter: _AtlasPainter(atlas, id)));
          if (dim) w = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF3B3045), BlendMode.srcATop), child: w);
          return w;
        },
      );
    }
    return _net();
  }

  Widget _net() {
    Widget img = Image.network(
      monImg(id, back: back, shiny: shiny),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
    );
    if (dim) {
      img = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF3B3045), BlendMode.srcATop), child: img);
    }
    return img;
  }
}

/// 성별 기호
class GenderMark extends StatelessWidget {
  final String g; // 'm' | 'f' | ''
  final double size;
  const GenderMark(this.g, {super.key, this.size = 12});
  @override
  Widget build(BuildContext context) => g.isEmpty
      ? const SizedBox()
      : PText(g == 'm' ? '♂' : '♀', size: size, color: g == 'm' ? PX.blue : PX.pink, shadow: null);
}

/// 로고: PokéStudy (두꺼운 테두리 글자)
class PLogo extends StatelessWidget {
  final double size;
  const PLogo({super.key, this.size = 46});
  @override
  Widget build(BuildContext context) {
    Text t(Color c, {Paint? p}) => Text('PokéStudy',
        style: TextStyle(
          fontFamily: 'Galmuri11B',
          fontSize: size,
          height: 1,
          color: p == null ? c : null,
          foreground: p,
          letterSpacing: 1,
        ));
    // 밝은 로고 (준호님 11/18: 어두운 색 말고): 노랑→주황 글자 + 밝은 파랑 테두리 + 연한 그림자
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size / 6
      ..color = const Color(0xFF3D86E0)
      ..strokeJoin = StrokeJoin.miter;
    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size / 6
      ..color = const Color(0xFF9DCBF5)
      ..strokeJoin = StrokeJoin.miter;
    final outline2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size / 13
      ..color = Colors.white
      ..strokeJoin = StrokeJoin.miter;
    return Stack(children: [
      Transform.translate(offset: Offset(size / 14, size / 10), child: t(Colors.black, p: shadow)),
      t(Colors.black, p: outline),
      t(Colors.black, p: outline2),
      ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF27A), Color(0xFFFFC93A), Color(0xFFFF9E2C)],
        ).createShader(r),
        child: t(Colors.white),
      ),
    ]);
  }
}

/// 왼쪽 위 작은 아이콘 (설정·저장·언어) — 그림 없이 그림
class PIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tip;
  const PIconButton(this.icon, {super.key, required this.onTap, required this.tip});
  @override
  State<PIconButton> createState() => _PIconButtonState();
}

class _PIconButtonState extends State<PIconButton> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) { if (mounted) setState(() => _h = true); },
        onExit: (_) { if (mounted) setState(() => _h = false); },
        child: GestureDetector(
          onTap: widget.onTap,
          child: Tooltip(
            message: widget.tip,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: _h ? Colors.white : PX.fill,
                border: Border.all(color: PX.line, width: 1.5),
                boxShadow: const [BoxShadow(color: PX.line, offset: Offset(1.5, 1.5))],
              ),
              child: Icon(widget.icon, size: 18, color: PX.ink),
            ),
          ),
        ),
      );
}


// ───────── 볼 그림 (준호님이 준 BW 볼 그림판에서 자름 — content/game/img/ball, tools/game/balls/cut.py) ─────────
const ballNames = {'master', 'ultra', 'great', 'poke', 'safari', 'net', 'dive', 'nest', 'repeat', 'timer', 'luxury', 'premier', 'dusk', 'heal', 'quick', 'cherish', 'dream'};

/// 볼 하나. ball = 'poke' 'great' … / open = 열린 모양 / spin = 던질 때 도는 칸(0~5) / gray = 회색(쓰러진 포켓몬)
class BallSprite extends StatelessWidget {
  final String ball;
  final double size;
  final bool open, gray;
  final int? spin;
  const BallSprite(this.ball, {super.key, this.size = 16, this.open = false, this.gray = false, this.spin});
  static const _grayF = ColorFilter.matrix([.33, .33, .33, 0, 20, .33, .33, .33, 0, 20, .33, .33, .33, 0, 20, 0, 0, 0, .8, 0]);
  @override
  Widget build(BuildContext context) {
    final b = ballNames.contains(ball) ? ball : 'poke';
    final f = open ? '${b}_o' : spin != null ? '${b}_s${spin! % 6}' : b;
    // 그림 40칸 안에 볼이 약 28 → 보이는 볼 크기를 size에 맞춤
    Widget w = Image.network(gameContent('game/img/ball/$f.png'),
        width: size * 40 / 28,
        height: size * 40 / 28,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));
    if (gray) w = ColorFiltered(colorFilter: _grayF, child: w);
    return SizedBox(width: size, height: size, child: OverflowBox(maxWidth: size * 2, maxHeight: size * 2, child: w));
  }
}
