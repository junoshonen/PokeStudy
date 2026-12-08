// PokéStudy 도감 (1~5세대 649마리) — 스타팅 화면과 같은 구성: 왼쪽 자세히 · 위 거르기 · 가운데 칸
// 못 본 포켓몬 = ?, 본 포켓몬 = 그림자, 잡은 포켓몬 = 그림·설명 다 보임
import 'package:flutter/material.dart';

import 'dex.dart';
import 'link.dart';
import 'px.dart';
import 'save.dart';
import 'scenes.dart' show Hover, DotsPainter;

class PokedexScene extends StatefulWidget {
  final VoidCallback onBack;
  const PokedexScene({super.key, required this.onBack});
  @override
  State<PokedexScene> createState() => _PokedexSceneState();
}

class _PokedexSceneState extends State<PokedexScene> {
  int _cur = 0;
  int? _gen, _type;
  int _caught = 0; // 0 전체 1 잡음 2 봄 3 못 봄
  int _sort = 0; // 0 번호 1 이름
  String? _open;
  final _scroll = ScrollController();

  // 미리보기는 기록이 없어서 모두 본 것·잡은 것처럼 보여 줌
  bool get _demoAll => link.demo || !gameOnline;
  bool seen(int id) => _demoAll || save.seen.contains(id) || save.caught.contains(id);
  bool caught(int id) => _demoAll || save.caught.contains(id);

  List<int> get _list {
    final l = dex.mons.keys.where((id) {
      final s = dex.sp(id);
      if (_gen != null && s.gen != _gen) return false;
      if (_type != null && (!seen(id) || !s.types.contains(_type))) return false;
      if (_caught == 1 && !caught(id)) return false;
      if (_caught == 2 && !(seen(id) && !caught(id))) return false;
      if (_caught == 3 && seen(id)) return false;
      return true;
    }).toList()
      ..sort();
    if (_sort == 1) {
      l.sort((a, b) => (seen(a) ? dex.sp(a).name : '힣').compareTo(seen(b) ? dex.sp(b).name : '힣'));
    }
    return l;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final id = list.isEmpty ? 1 : list[_cur.clamp(0, list.length - 1)];
    final nSeen = dex.mons.keys.where(seen).length, nCaught = dex.mons.keys.where(caught).length;
    return Stack(children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFEFF4F8))),
      Positioned(left: 4, top: 4, width: 160, bottom: 4, child: _detail(id)),
      Positioned(left: 168, right: 4, top: 4, height: 26, child: _filterBar()),
      Positioned(
        left: 168,
        right: 4,
        top: 32,
        height: 18,
        child: Row(children: [
          PText('본 포켓몬 $nSeen', size: 11, color: PX.blue),
          const SizedBox(width: 12),
          PText('잡은 포켓몬 $nCaught', size: 11, color: PX.frame),
          const SizedBox(width: 12),
          PText('/ ${dex.mons.length}', size: 11, color: PX.inkDim),
          const Spacer(),
          if (_demoAll) const PText('(미리보기)', size: 9, color: PX.inkDim),
        ]),
      ),
      Positioned(left: 168, right: 4, top: 52, bottom: 4, child: _grid(list)),
      Positioned(right: 8, bottom: 8, child: PButton('돌아가기', size: 12, onTap: widget.onBack)),
      if (_open != null) Positioned(left: 168, right: 4, top: 30, child: _filterMenu()),
    ]);
  }

  Widget _detail(int id) {
    final s = dex.sp(id);
    final see = seen(id), got = caught(id);
    return PWindow(
      frame: const Color(0xFF8FA3B8),
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PText('No.${id.toString().padLeft(4, '0')}', size: 14, bold: true, color: PX.inkDim),
          const Spacer(),
          if (got) const PText('●', size: 9, color: PX.frame, shadow: null),
        ]),
        SizedBox(
          height: 92,
          child: Center(
            child: see
                ? MonSprite(id, size: 92) // 만나면 그림 그대로 (원작 도감, 11/23 준호님 — 예전엔 못 잡으면 그림자)
                : const PText('?', size: 40, color: PX.inkShadow, shadow: null),
          ),
        ),
        PText(see ? s.name : '???', size: 16, bold: true),
        PText(got ? s.genus : '', size: 10, color: PX.inkDim),
        const SizedBox(height: 3),
        if (got)
          Row(children: [
            for (final t in s.types) ...[TypeTag(t, dex.typeName[t] ?? ''), const SizedBox(width: 3)],
          ]),
        const SizedBox(height: 4),
        if (got) ...[
          PText('키 ${s.height.toStringAsFixed(1)}m   몸무게 ${s.weight.toStringAsFixed(1)}kg', size: 9, color: PX.blue),
          const SizedBox(height: 4),
          Expanded(child: PText(s.flavor, size: 10, height: 1.35)),
        ] else
          Expanded(child: PText(see ? '잡으면 자세한 내용이 표시됩니다.' : '아직 만나지 못했습니다.', size: 10, color: PX.inkDim)),
      ]),
    );
  }

  static const _filters = ['세대', '타입', '포획', '정렬'];

  String _label(String f) => switch (f) {
        '세대' => _gen == null ? '세대' : '$_gen세대',
        '타입' => _type == null ? '타입' : (dex.typeName[_type] ?? '타입'),
        '포획' => const ['포획', '잡은 것', '본 것', '못 본 것'][_caught],
        _ => _sort == 0 ? '번호순' : '이름순',
      };

  Widget _filterBar() => PWindow(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
        child: Row(children: [
          for (final f in _filters)
            Expanded(
              child: Hover(
                onTap: () => setState(() => _open = _open == f ? null : f),
                builder: (h) => Center(
                  child: PText(_label(f), size: 12, color: _open == f || h ? PX.gold : PX.ink),
                ),
              ),
            ),
        ]),
      );

  Widget _filterMenu() {
    final f = _open!;
    late List<String> items;
    late void Function(int) pick;
    switch (f) {
      case '세대':
        items = ['전체', '1세대', '2세대', '3세대', '4세대', '5세대'];
        pick = (i) => _gen = i == 0 ? null : i;
      case '타입':
        final ts = List.generate(17, (i) => i + 1);
        items = ['전체', for (final t in ts) dex.typeName[t] ?? ''];
        pick = (i) => _type = i == 0 ? null : ts[i - 1];
      case '포획':
        items = ['전체', '잡은 것', '본 것(못 잡음)', '못 본 것'];
        pick = (i) => _caught = i;
      default:
        items = ['번호순', '이름순'];
        pick = (i) => _sort = i;
    }
    final idx = _filters.indexOf(f);
    return Align(
      alignment: Alignment(-1 + idx * 2 / 3, -1),
      child: PWindow(
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        child: f == '타입'
            ? PMenu(items: items, size: 11, gap: 1, columns: 3, colGap: 10, onPick: (i) => _apply(pick, i))
            : PMenu(items: items, size: 12, gap: 3, onPick: (i) => _apply(pick, i)),
      ),
    );
  }

  void _apply(void Function(int) pick, int i) => setState(() {
        pick(i);
        _cur = 0;
        _open = null;
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });

  Widget _grid(List<int> list) => PWindow(
        frame: const Color(0xFF8FA3B8),
        fill: const Color(0xFFF7F9FB),
        padding: const EdgeInsets.fromLTRB(4, 4, 2, 4),
        child: CustomPaint(
          painter: DotsPainter(),
          child: list.isEmpty
              ? const Center(child: PText('없습니다', size: 12, color: PX.inkDim))
              : GridView.builder(
                  controller: _scroll,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 34, mainAxisExtent: 38),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final id = list[i];
                    final see = seen(id), got = caught(id);
                    return Hover(
                      onEnter: () => setState(() => _cur = i),
                      onTap: () => setState(() => _cur = i),
                      builder: (h) => Container(
                        decoration: BoxDecoration(
                          border: i == _cur ? Border.all(color: PX.frame, width: 1.5) : null,
                          color: i == _cur ? const Color(0x22E0533F) : null,
                        ),
                        child: Stack(children: [
                          Positioned(
                            left: 2,
                            top: 0,
                            child: PText('$id', size: 6, color: PX.inkDim, shadow: null),
                          ),
                          Positioned.fill(
                            top: 6,
                            child: Center(
                              child: see
                                  ? MonSprite(id, size: 30)
                                  : const PText('?', size: 12, color: PX.inkShadow, shadow: null),
                            ),
                          ),
                          if (got)
                            const Positioned(right: 2, top: 0, child: PText('●', size: 5, color: PX.frame, shadow: null)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      );
}
