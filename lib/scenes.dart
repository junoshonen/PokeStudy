// PokéStudy 처음 화면들: 시작(로그인) → 호박사 소개(이름·성별) → 스타팅 고르기 → 시작 메뉴
// 화면 구성은 PokéRogue(오픈소스)를 따라 새로 그림. 밝은 테마.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dex.dart';
import 'eggs.dart';
import 'link.dart';
import 'px.dart';
import 'save.dart';

// ───────── 시작 화면 (구글 로그인) ─────────
class TitleScene extends StatefulWidget {
  final VoidCallback onSettings;
  const TitleScene({super.key, required this.onSettings});
  @override
  State<TitleScene> createState() => _TitleSceneState();
}

class _TitleSceneState extends State<TitleScene> {
  String? _msg;
  bool _busy = false;

  Future<void> _login() async {
    if (!gameOnline) {
      link.startDemo();
      return;
    }
    setState(() {
      _busy = true;
      _msg = null;
    });
    final r = await link.signIn();
    if (mounted) {
      setState(() {
        _busy = false;
        _msg = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = !link.ready || link.loading || _busy || (link.loaded && !save.loaded);
    final text = _msg ??
        link.error ??
        (waiting
            ? '불러오는 중입니다…'
            : gameOnline
                ? '구글 계정으로 로그인해 주십시오.\nDaily Anatomy와 같은 계정을 사용합니다.'
                : '미리보기입니다. 로그인 없이 체험할 수 있습니다.\n(기록은 저장되지 않습니다)');
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      Positioned(
        left: 14,
        top: 10,
        child: Row(children: [
          PIconButton(Icons.settings, tip: '설정', onTap: widget.onSettings),
          const SizedBox(width: 10),
          PIconButton(Icons.save, tip: '저장', onTap: () => setState(() => _msg = '게임은 자동으로 저장됩니다.\n구글 계정 하나에 세이브는 하나입니다.')),
          const SizedBox(width: 10),
          PIconButton(Icons.translate, tip: '언어', onTap: () => setState(() => _msg = '현재는 한국어만 지원합니다.')),
        ]),
      ),
      const Positioned(top: 44, left: 0, right: 0, child: Center(child: PLogo(size: 40))),
      Positioned(
        top: 112,
        left: 0,
        right: 0,
        child: Center(
          child: waiting
              ? const SizedBox(height: 40)
              : PWindow(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: PButton(
                    gameOnline ? '구글로 로그인' : '체험하기',
                    size: 15,
                    icon: gameOnline ? const _GoogleG() : null,
                    onTap: _login,
                  ),
                ),
        ),
      ),
      Positioned(left: 0, right: 0, bottom: 0, child: PMessage(text, key: ValueKey(text))),
    ]);
  }
}

/// 구글 G (색 네 칸, 그림 없이)
class _GoogleG extends StatelessWidget {
  const _GoogleG();
  @override
  Widget build(BuildContext context) => Container(
        width: 16,
        height: 16,
        color: Colors.white,
        alignment: Alignment.center,
        child: const Text('G',
            style: TextStyle(fontFamily: 'Galmuri11B', fontSize: 13, height: 1, color: Color(0xFF4285F4))),
      );
}

// ───────── 호박사 소개: 이름 → 성별 (박준호는 PC 주인 이름) ─────────
class IntroScene extends StatefulWidget {
  final void Function(String name, String gender) onDone;
  const IntroScene({super.key, required this.onDone});
  @override
  State<IntroScene> createState() => _IntroSceneState();
}

class _IntroSceneState extends State<IntroScene> {
  int _step = 0;
  String _name = '';
  String _gender = 'm';
  int _hoverG = 0;
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  String? _nameErr;

  static const _lines = [
    '어서 와!\nPokéStudy의 세계에 온 걸 환영해!',
    '나는 호박사.\n모두 나를 포켓몬 박사라고 부르지.',
    '이 세계에는 포켓몬이라고 불리는\n신기한 생물들이 살고 있어.',
    '사람들은 포켓몬과 함께 배우고,\n함께 강해지지.',
    '그럼 너에 대해 알려 주겠니?\n이름이 뭐니?', // 4: 이름 입력
  ];

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _next() => setState(() => _step++);

  void _setName() {
    final v = _ctl.text.trim();
    if (v.isEmpty) {
      setState(() => _nameErr = '이름을 입력해 주십시오');
      return;
    }
    if (v.characters.length > 10) {
      setState(() => _nameErr = '10글자까지 입력할 수 있습니다');
      return;
    }
    setState(() {
      _name = v;
      _nameErr = null;
      _step = 5;
    });
  }

  @override
  Widget build(BuildContext context) {
    String text;
    Widget? side;
    VoidCallback? onNext = _next;
    if (_step < 4) {
      text = _lines[_step];
    } else if (_step == 4) {
      text = _lines[4];
      onNext = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focus.hasFocus) _focus.requestFocus();
      });
    } else if (_step == 5) {
      text = '$_name!\n좋은 이름이구나.';
    } else if (_step == 6) {
      text = '너는 남자니?\n아니면 여자니?';
      onNext = null;
      side = PWindow(
        padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
        child: PMenu(
          items: const ['남자', '여자'],
          size: 15,
          onHover: (i) => setState(() => _hoverG = i),
          onPick: (i) => setState(() {
            _gender = i == 0 ? 'm' : 'f';
            _step = 7;
          }),
        ),
      );
    } else if (_step == 7) {
      text = '좋아, $_name!\n이제 너만의 이야기가 시작된다!';
    } else {
      text = '먼저, 여정을 함께할\n포켓몬을 골라 볼까?';
      onNext = () => widget.onDone(_name, _gender);
    }
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      // 호박사 (그림: 준호님이 준 그림을 줄여 content/game/img/ho.png, 11/20 오박사에서 바꿈)
      if (_step < 4 || _step == 5)
        Positioned(
          bottom: 66,
          left: 0,
          right: 0,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Person('ho'),
              if (_step == 2) const Padding(padding: EdgeInsets.only(left: 6, bottom: 4), child: GameImg('nidorino', scale: 1.6)),
            ]),
          ),
        ),
      // 남자/여자 고를 때·고른 뒤: 주인공
      if (_step >= 6)
        Positioned(
          bottom: 66,
          left: 0,
          right: 0,
          child: Center(child: Person(_step == 6 ? (_hoverG == 0 ? 'boy' : 'girl') : (_gender == 'm' ? 'boy' : 'girl'))),
        ),
      if (_step == 4)
        Positioned(
          top: 80,
          left: 0,
          right: 0,
          child: Center(
            child: PWindow(
              width: 260,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const PText('이름', size: 14, color: PX.gold),
                const SizedBox(height: 8),
                _NameField(ctl: _ctl, focus: _focus, onSubmit: _setName),
                if (_nameErr != null) ...[
                  const SizedBox(height: 4),
                  PText(_nameErr!, size: 10, color: PX.hpRed),
                ],
                const SizedBox(height: 8),
                PButton('결정', onTap: _setName),
              ]),
            ),
          ),
        ),
      if (side != null) Positioned(right: 0, bottom: 64, child: side),
      Positioned(left: 0, right: 0, bottom: 0, child: PMessage(text, key: ValueKey(text), onNext: onNext)),
    ]);
  }
}

class _NameField extends StatelessWidget {
  final TextEditingController ctl;
  final FocusNode focus;
  final VoidCallback onSubmit;
  const _NameField({required this.ctl, required this.focus, required this.onSubmit});
  @override
  Widget build(BuildContext context) => Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: PX.frame, width: 2),
        ),
        child: TextField(
          controller: ctl,
          focusNode: focus,
          onSubmitted: (_) => onSubmit(),
          maxLength: 10,
          style: PText.style(13, PX.ink, shadow: null, height: 1.2),
          cursorColor: PX.ink,
          decoration: const InputDecoration(
            border: InputBorder.none,
            counterText: '',
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 5),
          ),
        ),
      );
}

// ───────── 스타팅 고르기 (PokéRogue 스타팅 화면 구성) ─────────
class StarterScene extends StatefulWidget {
  final void Function(int sp) onPick;
  const StarterScene({super.key, required this.onPick});
  @override
  State<StarterScene> createState() => _StarterSceneState();
}

class _StarterSceneState extends State<StarterScene> {
  int _cur = 0;
  int? _gen; // 세대 거르기
  int? _type; // 타입 거르기
  int _sort = 0; // 0 번호 1 이름
  int? _confirm; // 고른 포켓몬 (예/아니오 묻는 중)
  String? _filterOpen;
  int _tip = 0;
  static const _tips = [
    '여정을 함께할 포켓몬을 선택해 주십시오.\n이 포켓몬이 당신의 첫 번째 파티 멤버가 됩니다.',
    '포켓몬을 누르면 고를 수 있습니다.\n위쪽 줄에서 세대·타입별로 볼 수 있습니다.',
    '야생 포켓몬을 잡아 파티를 늘리고,\n문제를 풀며 함께 강해집시다!',
  ];

  List<int> get _list {
    var l = dex.starters.where((s) {
      final sp = dex.sp(s);
      return (_gen == null || sp.gen == _gen) && (_type == null || sp.types.contains(_type));
    }).toList();
    if (_sort == 1) l.sort((a, b) => dex.sp(a).name.compareTo(dex.sp(b).name));
    return l;
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final curId = list.isEmpty ? dex.starters.first : list[_cur.clamp(0, list.length - 1)];
    final s = dex.sp(curId);
    return Stack(children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFEFF4F8))),
      // 왼쪽: 고른 포켓몬 자세히
      Positioned(left: 4, top: 4, width: 150, bottom: 66, child: _detail(s)),
      // 위: 거르기 줄
      Positioned(left: 158, right: 4, top: 4, height: 26, child: _filterBar()),
      // 가운데: 포켓몬 칸
      Positioned(left: 158, right: 62, top: 34, bottom: 66, child: _grid(list)),
      // 오른쪽: 랜덤 + 파티 칸
      Positioned(right: 4, top: 34, width: 54, bottom: 66, child: _partyCol(list)),
      if (_filterOpen != null) Positioned(left: 158, right: 4, top: 30, child: _filterMenu()),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: _confirm != null
            ? PMessage('정말 ${josa(dex.sp(_confirm!).name, '으로', '로')} 하겠니?',
                key: ValueKey('c$_confirm'),
                trailing: PWindow(
                  padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
                  child: PMenu(
                    items: const ['예', '아니오'],
                    size: 14,
                    gap: 4,
                    onPick: (i) {
                      if (i == 0) {
                        widget.onPick(_confirm!);
                      } else {
                        setState(() => _confirm = null);
                      }
                    },
                  ),
                ))
            : Stack(clipBehavior: Clip.none, children: [
                PMessage(_tips[_tip], key: ValueKey(_tip), onNext: () => setState(() => _tip = (_tip + 1) % _tips.length)),
                const Positioned(left: 10, top: -14, child: _Badge('튜토리얼')),
              ]),
      ),
    ]);
  }

  Widget _detail(Species s) {
    final ab = s.abilities.map((a) => dex.abilities[a]?.n ?? '').where((x) => x.isNotEmpty).join(' / ');
    final lv5 = <int>[];
    for (final l in s.learn) {
      if (l[0] <= 5 && !lv5.contains(l[1])) lv5.add(l[1]);
    }
    final moves = lv5.length > 4 ? lv5.sublist(lv5.length - 4) : lv5;
    return PWindow(
      frame: const Color(0xFF8FA3B8),
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PText('No.${s.id.toString().padLeft(4, '0')}', size: 14, bold: true, color: PX.inkDim),
          const Spacer(),
          PText('${s.gen}세대', size: 9, color: PX.inkDim),
        ]),
        Expanded(child: Center(child: MonSprite(s.id, size: 96))),
        Row(children: [
          Expanded(child: PText(s.name, size: 16, bold: true)),
          if (s.genderRate >= 0 && s.genderRate < 8) const GenderMark('m', size: 11),
          if (s.genderRate > 0) const GenderMark('f', size: 11),
        ]),
        const SizedBox(height: 3),
        Row(children: [
          for (final t in s.types) ...[TypeTag(t, dex.typeName[t] ?? ''), const SizedBox(width: 3)],
        ]),
        const SizedBox(height: 4),
        PText('성장 속도: ${dex.growthName[s.growth] ?? ''}', size: 9, color: PX.blue),
        PText('특성: $ab', size: 9, maxLines: 1),
        const SizedBox(height: 3),
        const PText('처음 기술', size: 9, color: PX.inkDim),
        for (final m in moves) _moveBar(m),
      ]),
    );
  }

  Widget _moveBar(int id) {
    final mv = dex.moves[id];
    final col = typeColors[mv?.type ?? 1] ?? Colors.grey;
    return Container(
      margin: const EdgeInsets.only(top: 2),
      height: 12,
      alignment: Alignment.center,
      color: col.withValues(alpha: .85),
      child: PText(mv?.name ?? '?', size: 9, color: Colors.white, shadow: Color.lerp(col, Colors.black, .4)),
    );
  }

  static const _filters = ['세대', '타입', '포획', '해금', '기타', '정렬'];

  Widget _filterBar() => PWindow(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
        child: Row(children: [
          for (final f in _filters)
            Expanded(
              child: Hover(
                onTap: () => setState(() => _filterOpen = _filterOpen == f ? null : f),
                builder: (h) => Center(
                  child: PText(
                    f == '세대' && _gen != null
                        ? '$_gen세대'
                        : f == '타입' && _type != null
                            ? (dex.typeName[_type] ?? f)
                            : f == '정렬'
                                ? (_sort == 0 ? '번호순' : '이름순')
                                : f,
                    size: 12,
                    color: _filterOpen == f || h ? PX.gold : PX.ink,
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _filterMenu() {
    final f = _filterOpen!;
    List<String> items;
    void Function(int) pick;
    switch (f) {
      case '세대':
        items = ['전체', '1세대', '2세대', '3세대', '4세대', '5세대'];
        pick = (i) => _gen = i == 0 ? null : i;
      case '타입':
        final ts = {for (final s in dex.starters) ...dex.sp(s).types}.toList()..sort();
        items = ['전체', for (final t in ts) dex.typeName[t] ?? ''];
        pick = (i) => _type = i == 0 ? null : ts[i - 1];
      case '정렬':
        items = ['번호순', '이름순'];
        pick = (i) => _sort = i;
      default:
        items = f == '포획' ? ['전체', '잡은 적 있음', '잡은 적 없음'] : f == '해금' ? ['전체'] : ['전체', '이로치'];
        pick = (_) {};
    }
    final idx = _filters.indexOf(f);
    return Align(
      alignment: Alignment(-1 + idx * 2 / 5, -1),
      child: PWindow(
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        child: PMenu(
          items: items,
          size: 12,
          gap: 3,
          onPick: (i) => setState(() {
            pick(i);
            _cur = 0;
            _filterOpen = null;
          }),
        ),
      ),
    );
  }

  Widget _grid(List<int> list) => PWindow(
        frame: const Color(0xFF8FA3B8),
        fill: const Color(0xFFF7F9FB),
        padding: const EdgeInsets.all(4),
        child: CustomPaint(
          painter: DotsPainter(),
          child: Wrap(children: [
            for (var i = 0; i < list.length; i++)
              Hover(
                onEnter: () => setState(() => _cur = i),
                onTap: () => setState(() {
                  _cur = i;
                  _confirm = list[i];
                }),
                builder: (h) => Container(
                  width: 32,
                  height: 32,
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    border: i == _cur ? Border.all(color: PX.frame, width: 1.5) : null,
                    color: i == _cur ? const Color(0x22E0533F) : null,
                  ),
                  child: Stack(children: [
                    Center(child: MonSprite(list[i], size: 30)),
                    if (save.caught.contains(list[i]))
                      const Positioned(left: 1, top: 0, child: PText('●', size: 6, color: PX.frame, shadow: null)),
                  ]),
                ),
              ),
          ]),
        ),
      );

  Widget _partyCol(List<int> list) => Column(children: [
        PButton('랜덤', size: 11, padding: const EdgeInsets.fromLTRB(5, 3, 5, 3), onTap: () {
          if (list.isEmpty) return;
          final i = Random().nextInt(list.length);
          setState(() {
            _cur = i;
            _confirm = list[i];
          });
        }),
        const SizedBox(height: 4),
        Expanded(
          child: PWindow(
            padding: const EdgeInsets.all(2),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (var k = 0; k < 6; k++)
                Container(
                  width: 34,
                  height: 19,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PX.fillShade,
                    border: Border.all(color: PX.inkShadow),
                  ),
                  child: k == 0 && _confirm != null
                      ? MonSprite(_confirm!, size: 22)
                      : const PText('?', size: 10, color: PX.inkDim, shadow: null),
                ),
            ]),
          ),
        ),
      ]);
}

class DotsPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xFFE3E9EF);
    for (double y = 2; y < s.height; y += 6) {
      for (double x = 2; x < s.width; x += 6) {
        c.drawRect(Rect.fromLTWH(x, y, 1, 1), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge(this.text);
  @override
  Widget build(BuildContext context) => PWindow(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
        child: PText(text, size: 12, bold: true),
      );
}

class Hover extends StatefulWidget {
  final Widget Function(bool hover) builder;
  final VoidCallback? onTap, onEnter;
  const Hover({required this.builder, this.onTap, this.onEnter});
  @override
  State<Hover> createState() => HoverState();
}

class HoverState extends State<Hover> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _h = true);
          widget.onEnter?.call();
        },
        onExit: (_) { if (mounted) setState(() => _h = false); },
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: widget.builder(_h)),
      );
}

// ───────── 시작 메뉴 ─────────
class MenuScene extends StatefulWidget {
  final void Function(int) onPick;
  final String? note;
  final VoidCallback? onPhone; // 휴대폰에서 PC 화면으로 들어왔을 때: 휴대폰 화면으로 돌아가기 (11/29)
  const MenuScene({super.key, required this.onPick, this.note, this.onPhone});
  @override
  State<MenuScene> createState() => _MenuSceneState();
}

class _MenuSceneState extends State<MenuScene> {
  static const items = ['모험하기', '배틀하기', '산책하기', '프렌들리숍', '박준호의 PC', '도감', '설명서', '설정']; // 산책하기 = PC 알 깨기 (11/24)
  String? _saveMsg; // 저장 버튼을 누른 뒤 말
  bool _saving = false;

  /// 원작 '레포트' 쓰기: 지금 바로 서버에 저장
  Future<void> _save() async {
    if (_saving) return;
    if (!gameOnline || link.demo) {
      setState(() => _saveMsg = '체험 중에는 저장되지 않습니다.');
      return;
    }
    setState(() {
      _saving = true;
      _saveMsg = '레포트를 쓰고 있습니다…\n잠시만 기다려 주십시오.';
    });
    final ok = await save.flush();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveMsg = ok
          ? '${josa(save.name, '은', '는')} 레포트에\n확실히 기록했다!'
          : save.lastError == 'permission-denied'
              ? '저장하지 못했습니다.\n서버 규칙을 바꿔야 합니다.'
              : '저장하지 못했습니다.\n(${save.lastError ?? '인터넷 연결을 확인해 주십시오'})';
    });
  }

  @override
  Widget build(BuildContext context) {
    final lead = save.party.isEmpty ? null : save.party.first;
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      const Positioned(top: 22, left: 0, right: 0, child: Center(child: PLogo(size: 40))),
      // 내 알 (보스를 이기면 받고 휴대폰·산책하기에서 공부하면 깨어남, 11/20·11/24) — [저장] 버튼 아래
      Positioned(
        left: 6,
        top: 40,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const PText('알', size: 9, bold: true, color: PX.frame),
            if (eggList().isEmpty) const Padding(padding: EdgeInsets.only(left: 5), child: PText('없음', size: 8, color: PX.inkDim, shadow: null)),
            for (final e in eggList().take(1)) // 알은 하나만 보이고 나머지는 +N (11/23 준호님: 로고를 가림)
              Padding(
                padding: const EdgeInsets.only(left: 5),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  EggArt(rank: (e['k'] as num).toInt(), size: 16, t: (e['got'] as num) / (e['need'] as num)),
                  PText('${e['got']}/${e['need']}', size: 6, color: PX.inkDim, shadow: null),
                ]),
              ),
            if (eggList().length > 1) Padding(padding: const EdgeInsets.only(left: 4), child: PText('+${eggList().length - 1}', size: 8, color: PX.inkDim, shadow: null)),
          ]),
        ),
      ),
      // 나(주인공) + 맨 앞 포켓몬
      Positioned(
        left: 24,
        bottom: 66,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Person(save.gender == 'f' ? 'girl' : 'boy'),
          if (lead != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MonSprite(lead.sp, size: 96, shiny: lead.shiny),
            ),
        ]),
      ),
      Positioned(
        right: 8,
        bottom: 192,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PText('${save.name}  ·  ${save.party.length}마리', size: 12, color: Colors.white, shadow: const Color(0xFF4F7F4A)),
          PText('₩${save.money}', size: 12, color: const Color(0xFFF4E27A), shadow: const Color(0xFF7F6E2A)),
        ]),
      ),
      Positioned(
        right: 4,
        bottom: 4,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(8, 6, 18, 6),
          child: PMenu(items: items, size: 14, gap: 2, onPick: widget.onPick),
        ),
      ),
      // 저장 (원작 '레포트')
      Positioned(
        left: 6,
        top: 6,
        child: PButton(
          _saving ? '저장 중…' : '저장',
          size: 12,
          padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
          icon: const Icon(Icons.save_rounded, size: 14, color: PX.ink),
          onTap: _saving ? null : _save,
        ),
      ),
      if (widget.onPhone != null)
        Positioned(
          right: 6,
          top: 6,
          child: PButton('휴대폰 화면', size: 12, padding: const EdgeInsets.fromLTRB(8, 3, 10, 3), icon: const Icon(Icons.phone_iphone_rounded, size: 14, color: PX.ink), onTap: widget.onPhone),
        ),
      if (_saveMsg != null || widget.note != null)
        Positioned(
          left: 4,
          right: 158,
          bottom: 4,
          child: PMessage(_saveMsg ?? widget.note!, key: ValueKey(_saveMsg ?? widget.note)),
        ),
    ]);
  }
}

/// content/game/img 그림 (픽셀 그대로 키움)
class GameImg extends StatelessWidget {
  final String name;
  final double scale;
  const GameImg(this.name, {super.key, this.scale = 1.6});
  @override
  Widget build(BuildContext context) => Image.network(
        gameContent('game/img/$name.png'),
        scale: 1 / scale,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox(),
      );
}

/// 사람 (발판 위에 서 있음)
class Person extends StatelessWidget {
  final String who;
  const Person(this.who, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 160,
        height: 168,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          const Positioned(bottom: 0, child: GameImg('stand', scale: 1.6)),
          Positioned(bottom: 10, child: GameImg(who, scale: who == 'ho' ? 0.8 : 1.6)), // 호박사 그림은 두 배 크기 (준호님이 준 그림, 11/20)
        ]),
      );
}
