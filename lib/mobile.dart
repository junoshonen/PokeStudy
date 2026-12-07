// PokéStudy 휴대폰 화면 (11/20 준호님): 휴대폰은 배틀 칸을 같이 띄울 자리가 없어서 '공부하며 알 깨기'만.
// 위: 키우는 알 진행 줄(눌러서 알 바꾸기) · 아래: Daily Anatomy 화면 그대로(da_frame.dart) — 거기서 학습·퀴즈를 골라 풂.
// 풀 때마다(맞든 틀리든, 한 번 푼 문제는 이번에 한 번만 — 11/24) 고른 알 +1 → 다 차면 부화 창. 모험·배틀은 PC에서만.
// 푼 기록은 Daily Anatomy가 저장함.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'da_frame.dart';
import 'dex.dart';
import 'eggs.dart';
import 'link.dart';
import 'px.dart';
import 'save.dart';
import 'world.dart';

/// 휴대폰처럼 좁은 화면
bool isPhone(BuildContext context) => MediaQuery.sizeOf(context).shortestSide < 600;

class MobileHome extends StatefulWidget {
  final VoidCallback onSettings;
  final VoidCallback? onBack; // PC '산책하기'로 들어왔을 때 시작 메뉴로 (11/24)
  final VoidCallback? onPc; // 휴대폰에서 PC 화면(모험·배틀)으로 (11/29)
  const MobileHome({super.key, required this.onSettings, this.onBack, this.onPc});
  @override
  State<MobileHome> createState() => _MobileHomeState();
}

class _MobileHomeState extends State<MobileHome> {
  final _frameKey = GlobalKey();
  final Set<String> _counted = {}; // 이번에 알을 키운 문제 (같은 문제를 다시 채점해도 한 번만)
  Mon? _hatched;

  @override
  void initState() {
    super.initState();
    daBridge.listen(_onDa);
    daBridge.lock(false);
    world.load().then((_) {
      // 미리보기(서버 없음)에서는 화면을 볼 수 있게 알 몇 개를 넣어 둠
      if (!gameOnline && save.opts['eggs'] == null) {
        for (final id in [0, 23, 11, 14]) {
          final b = world.biomes[id];
          if (b != null) giveEgg(b);
        }
        final l = eggList();
        if (l.isNotEmpty) {
          l.first['got'] = (l.first['need'] as num).toInt() - 2;
          save.opts['eggs'] = l;
        }
      }
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  @override
  void dispose() {
    daBridge.unlisten(_onDa);
    Future(save.changed);
    super.dispose();
  }

  /// Daily Anatomy에서 온 신호 (DATA.md)
  void _onDa(DaEvent e) {
    if (!mounted) return;
    switch (e.t) {
      case 'start':
        save.lastSet = e.qid;
        _counted.clear();
      case 'graded':
        _graded(e.qid, e.card, e.right);
      case 'done' || 'exit':
        save.changed();
        save.flush();
    }
  }

  void _graded(String qid, String cardId, bool right) {
    save.stats['q'] = (save.stats['q'] ?? 0) + 1;
    if (right) save.stats['r'] = (save.stats['r'] ?? 0) + 1;
    // 산책 = 같이 공부하기: 학습·퀴즈 모두 맞든 틀리든 한 문제 풀 때마다 +1 (11/24 준호님, 예전엔 맞힐 때만)
    if (!_counted.add('$qid/$cardId')) {
      save.changed();
      return;
    }
    final mon = growEgg();
    save.changed();
    setState(() => _hatched = mon ?? _hatched);
  }

  /// 키울 알 고르기 창 (고르면 true, 닫으면 false)
  Future<bool> _pickEggSheet() async {
    final eggs = eggList();
    if (eggs.isEmpty) return true;
    final cur = currentEgg(eggs);
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: GameStage.outside,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .75, maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PText('어떤 알을 키울까?', size: 16, bold: true, color: PX.frame),
              const SizedBox(height: 2),
              const PText('한 문제 풀 때마다 이 알이 자라요', size: 10, color: PX.inkDim, shadow: null),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final e in eggs) ...[
                    _EggRow(e: e, on: e['id'] == cur?['id'], onTap: () => Navigator.pop(c, e['id'] ?? '')),
                    const SizedBox(height: 8),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return false;
    if (picked != '') pickEgg(picked);
    setState(() {});
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final eggs = eggList();
    return ColoredBox(
      color: GameStage.outside,
      child: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Row(children: [
                  const PText('PokéStudy', size: 16, bold: true, color: PX.frame),
                  const SizedBox(width: 8),
                  Expanded(child: PText(widget.onBack != null ? '산책하기 · 공부하며 알 깨기' : save.name, size: 11, color: PX.inkDim, shadow: null, maxLines: 1)),
                  if (widget.onBack != null)
                    PButton('시작 메뉴로', size: 11, padding: const EdgeInsets.fromLTRB(8, 3, 8, 3), onTap: widget.onBack)
                  else ...[
                    if (widget.onPc != null) ...[
                      PButton('PC 화면', size: 11, padding: const EdgeInsets.fromLTRB(8, 3, 8, 3), onTap: widget.onPc),
                      const SizedBox(width: 10),
                    ],
                    GestureDetector(onTap: widget.onSettings, child: const Icon(Icons.settings, color: PX.inkDim, size: 22)),
                  ],
                ]),
              ),
              _EggBar(onTap: eggs.length > 1 ? _pickEggSheet : null), // 눌러서 키울 알 바꾸기
              Expanded(child: DaFrame(key: _frameKey)),
            ]),
          ),
          if (_hatched != null) Positioned.fill(child: FrameCover(child: _HatchView(mon: _hatched!, onClose: () => setState(() => _hatched = null)))),
        ]),
      ),
    );
  }
}

String _region(Map<String, dynamic> e) => world.ready ? (world.biomes[(e['r'] as num?)?.toInt() ?? -1]?.name ?? '') : '';

class _EggRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final bool on; // 지금 키우는 알
  final VoidCallback? onTap;
  const _EggRow({required this.e, required this.on, this.onTap});
  @override
  Widget build(BuildContext context) {
    final got = (e['got'] as num).toInt(), need = (e['need'] as num).toInt();
    final k = (e['k'] as num).toInt();
    final t = got / need;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFF6DC) : PX.fillShade,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: on ? const Color(0xFFE0A63A) : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        EggArt(rank: k, size: 46, t: t),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              PText(eggRankName[k], size: 13, bold: true, color: eggRankColor[k]),
              const SizedBox(width: 6),
              Expanded(child: PText(_region(e).isEmpty ? '' : '${_region(e)}에서', size: 10, color: PX.inkDim, shadow: null, maxLines: 1)),
              if (on) const PText('키우는 중', size: 10, bold: true, color: Color(0xFFB8860B), shadow: null),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: t.clamp(0, 1), minHeight: 8, color: eggRankColor[k], backgroundColor: const Color(0xFFE6DCC6)),
            ),
            const SizedBox(height: 3),
            PText('$got / $need 문제', size: 10, color: PX.inkDim, shadow: null),
          ]),
        ),
      ]),
    ));
  }
}


/// 문제 위 맨 앞 알 진행 줄
class _EggBar extends StatelessWidget {
  final VoidCallback? onTap;
  const _EggBar({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final eggs = eggList();
    final e = currentEgg(eggs);
    return MouseRegion(
      cursor: eggs.length > 1 ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: eggs.length > 1 ? onTap : null,
      child: Container(
      height: 50,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      decoration: const BoxDecoration(color: Color(0xFFFFF6DC), border: Border(bottom: BorderSide(color: Color(0xFFE6DCC6)))),
      child: e == null
          ? const Row(children: [
              Icon(Icons.egg_outlined, size: 22, color: Color(0xFFADA38F)),
              SizedBox(width: 8),
              Expanded(child: PText('알이 없어요 · PC 배틀하기에서 관장·챔피언을 이기면 받아요', size: 11, color: PX.inkDim, shadow: null, maxLines: 1)),
            ])
          : Row(children: [
              EggArt(rank: (e['k'] as num).toInt(), size: 34, t: (e['got'] as num) / (e['need'] as num)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    PText(eggRankName[(e['k'] as num).toInt()], size: 11, bold: true, color: eggRankColor[(e['k'] as num).toInt()]),
                    const Spacer(),
                    PText('${e['got']} / ${e['need']}', size: 11, color: PX.inkDim, shadow: null),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                        value: ((e['got'] as num) / (e['need'] as num)).clamp(0, 1).toDouble(),
                        minHeight: 7,
                        color: eggRankColor[(e['k'] as num).toInt()],
                        backgroundColor: const Color(0xFFE6DCC6)),
                  ),
                ]),
              ),
              if (eggs.length > 1) ...[const SizedBox(width: 10), PText('알 바꾸기 ▾ (+${eggs.length - 1})', size: 11, bold: true, color: PX.blue, shadow: null)],
            ]),
    )));
  }
}

/// 부화 창
class _HatchView extends StatefulWidget {
  final Mon mon;
  final VoidCallback onClose;
  const _HatchView({required this.mon, required this.onClose});
  @override
  State<_HatchView> createState() => _HatchViewState();
}

/// 부화 창: Enter·Space로도 [확인] (11/24 준호님). 떠 있는 동안 문제 키(Z·X·C·Enter)는 쉼
class _HatchViewState extends State<_HatchView> {
  Mon get mon => widget.mon;
  VoidCallback get onClose => widget.onClose;

  bool _key(KeyEvent e) {
    if (e is! KeyDownEvent) return true;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.escape) {
      onClose();
    }
    return true; // 창이 떠 있으면 다른 키는 모두 막음
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onClose,
        child: ColoredBox(
          color: const Color(0x99000000),
          child: Center(
            child: PWindow(
              width: 280,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const PText('어라…?', size: 13, color: PX.inkDim, shadow: null),
                const SizedBox(height: 4),
                MonSprite(mon.sp, size: 110, shiny: mon.shiny),
                const SizedBox(height: 4),
                PText('알에서 ${josa(mon.species.name, '이', '가')} 태어났다!', size: 15, bold: true, color: PX.frame, align: TextAlign.center),
                const SizedBox(height: 4),
                PText(save.party.contains(mon) ? '파티에 들어갔다! (Lv 1)' : '박준호의 PC로 보내졌다! (Lv 1)', size: 11, color: PX.inkDim, shadow: null),
                const SizedBox(height: 10),
                PButton('확인', size: 13, onTap: onClose),
              ]),
            ),
          ),
        ),
      );
}
