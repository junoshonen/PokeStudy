// PokéStudy 상점 (원작 프렌들리숍처럼): 사기·팔기, 주머니(볼·회복·배틀·진화·기술머신), 가진 돈·가방 개수, 점원 말
// 값은 tools/mon/items.py (4세대 값, 원작에서 안 파는 것은 PokéStudy 규칙 값). 팔면 반값 (원작)
import 'dart:math';

import 'package:flutter/material.dart';

import 'dex.dart';
import 'items.dart';
import 'px.dart';
import 'save.dart';

class ShopScene extends StatefulWidget {
  final VoidCallback onBack;
  const ShopScene({super.key, required this.onBack});
  @override
  State<ShopScene> createState() => _ShopSceneState();
}

class _ShopSceneState extends State<ShopScene> {
  bool _sell = false;
  String _pocket = 'ball';
  int _hover = 0;
  GameItem? _pick; // 개수 고르는 중
  int _n = 1;
  bool _confirm = false;
  String _msg = '어서 오세요!\n무엇을 도와드릴까요?';
  bool _ready = items.ready;

  @override
  void dispose() {
    _qc.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      items.load().then((_) => mounted ? setState(() => _ready = true) : null).catchError((e) {
        if (mounted) setState(() => _msg = '$e');
      });
    }
  }

  String _q = ''; // 기술머신 이름 찾기 (11/23, 기술머신 11/27)
  bool get _searchable => _pocket == 'tm';
  final Set<int> _types = {}; // 기술 타입 거르기 (체크한 타입만, 비면 전체 — 12/8 준호님)
  bool _typeOpen = false;
  final _qc = TextEditingController();
  List<GameItem> get _list {
    final q = _q.replaceAll(' ', '');
    final l = [
      for (final it in items.list)
        if (inPocket(it, _pocket) && (_sell ? save.count(it.id) > 0 : true) && (!_searchable || q.isEmpty || it.name.replaceAll(' ', '').contains(q)) &&
            (!_searchable || _types.isEmpty || (it.move != null && _types.contains(dex.moves[it.move]?.type)))) it
    ];
    // 번호 있는 기술머신·비전머신·궁극기는 그 순서 그대로, 그 뒤 나머지 모든 기술은 가나다순
    if (_pocket == 'tm') {
      final a = [for (final it in l) if (it.cat == 'tm') it];
      final b = [for (final it in l) if (it.cat != 'tm') it]..sort((x, y) => x.name.compareTo(y.name));
      return [...a, ...b];
    }
    return l;
  }

  int _price(GameItem it) => _sell ? it.price ~/ 2 : it.price;

  int get _maxN {
    final it = _pick;
    if (it == null) return 1;
    if (_sell) return max(1, save.count(it.id));
    if (it.cat == 'key' || it.keep) return 1; // 중요한 물건·비전머신은 하나만
    return max(1, min(99, save.money ~/ max(1, it.price)));
  }

  void _choose(GameItem it) {
    if (!_sell && (it.cat == 'key' || it.keep) && save.count(it.id) > 0) {
      setState(() => _msg = '${josa(it.name, '은', '는')} 이미 가지고 있어요!');
      return;
    }
    if (!_sell && save.money < it.price) {
      setState(() => _msg = '돈이 모자랍니다.');
      return;
    }
    if (_sell && it.price == 0) {
      setState(() => _msg = '그건 사들일 수 없습니다.');
      return;
    }
    setState(() {
      _pick = it;
      _n = 1;
      _confirm = false;
      _msg = _sell ? '${josa(it.name, '을', '를')} 몇 개 파시겠습니까?' : '${it.name} 말씀이시군요.\n몇 개 필요하세요?';
    });
  }

  void _askOk() {
    final it = _pick!;
    final total = _price(it) * _n;
    setState(() {
      _confirm = true;
      _msg = _sell ? '₩$total에 사들이겠습니다.\n괜찮으세요?' : '${it.name} ×$_n,\n합계 ₩$total입니다. 괜찮으세요?';
    });
  }

  void _done(bool yes) {
    final it = _pick!;
    final total = _price(it) * _n;
    setState(() {
      if (yes) {
        if (_sell) {
          save.addItem(it.id, -_n);
          save.money += total;
          _msg = '${josa(it.name, '을', '를')} 건네고\n₩$total을 받았다!';
        } else if (save.money >= total) {
          save.money -= total;
          save.addItem(it.id, _n);
          _msg = '감사합니다!';
        } else {
          _msg = '돈이 모자랍니다.';
        }
        save.changed();
      } else {
        _msg = '다른 것도 필요하세요?';
      }
      _pick = null;
      _confirm = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Stack(children: [
        const Positioned.fill(child: _ShopBg()),
        Center(child: PWindow(child: PText(_msg.startsWith('도구') ? _msg : '준비하고 있습니다…', size: 13))),
      ]);
    }
    final list = _list;
    final cur = _hover < list.length ? list[_hover] : null;
    return Stack(children: [
      const Positioned.fill(child: _ShopBg()),
      // 위: 제목 · 사기/팔기 · 가진 돈
      Positioned(
        left: 8,
        top: 6,
        child: Row(children: [
          const PText('프렌들리숍', size: 16, bold: true, color: Colors.white, shadow: Color(0xFF3A6E9E)),
          const SizedBox(width: 10),
          PButton('사기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), selected: !_sell, onTap: () => _mode(false)),
          const SizedBox(width: 4),
          PButton('팔기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), selected: _sell, onTap: () => _mode(true)),
          const SizedBox(width: 4),
          PButton('나가기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onBack),
        ]),
      ),
      Positioned(
        right: 8,
        top: 6,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const PText('가진 돈  ', size: 11, color: PX.inkDim),
            PText('₩${save.money}', size: 13, bold: true),
          ]),
        ),
      ),
      // 왼쪽: 주머니
      Positioned(
        left: 8,
        top: 36,
        width: 78,
        child: Column(children: [
          for (final (id, n) in pockets)
            Padding(
              padding: const EdgeInsets.only(bottom: 2), // 주머니 6개가 대화창 위에 다 들어가게 (11/23 중요한 물건)
              child: SizedBox(
                width: 78,
                child: PButton(n,
                    size: 10,
                    padding: const EdgeInsets.fromLTRB(6, 1, 6, 1),
                    selected: _pocket == id,
                    onTap: () => setState(() {
                          _pocket = id;
                          _hover = 0;
                          _pick = null;
                        })),
              ),
            ),
        ]),
      ),
      // 가운데: 물건 목록
      Positioned(
        left: 92,
        top: 36,
        right: 150,
        bottom: 70,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Column(children: [
            if (_searchable)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: SizedBox(
                  height: 20,
                  child: TextField(
                    controller: _qc,
                    style: const TextStyle(fontSize: 11),
                    decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4), hintText: '기술 이름으로 찾기 (번호도)', border: OutlineInputBorder()),
                    onChanged: (v) => setState(() {
                      _q = v.trim();
                      _hover = 0;
                    }),
                  ),
                ),
              ),
            if (_searchable) _typeBar(),
            Expanded(child: list.isEmpty
              ? Center(child: PText(_sell ? '팔 수 있는 것이 없다.' : '파는 물건이 없습니다.', size: 12, color: PX.inkDim))
              : ListView.builder(
                  itemCount: list.length,
                  itemExtent: 19,
                  itemBuilder: (_, i) {
                    final it = list[i];
                    final can = _sell || save.money >= it.price;
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        // 누르면 오른쪽에 설명(기술 정보), 한 번 더 누르거나 [사기]로 삼 (12/8 준호님)
                        onTap: _pick != null ? null : () => i == _hover ? _choose(it) : setState(() => _hover = i),
                        child: Container(
                          color: i == _hover ? const Color(0xFFFFF1C9) : Colors.transparent,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(children: [
                            SizedBox(width: 10, child: i == _hover ? const PCursor(size: 8) : null),
                            if (it.ball != null) ...[BallSprite(it.ball!, size: 13), const SizedBox(width: 4)],
                            Expanded(child: PText(it.name, size: 12, maxLines: 1, color: can ? PX.ink : PX.inkDim)),
                            if (_sell) PText('×${save.count(it.id)}  ', size: 10, color: PX.inkDim),
                            PText('₩${_price(it)}', size: 12, color: can ? PX.ink : PX.inkDim),
                          ]),
                        ),
                      ),
                    );
                  },
                )),
          ]),
        ),
      ),
      // 오른쪽: 고른 물건 설명 / 개수 고르기
      Positioned(
        right: 8,
        top: 36,
        width: 136,
        bottom: 70,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: _pick != null ? _qty() : _info(cur),
        ),
      ),
      // 아래: 점원 말
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: PMessage(
          _msg,
          key: ValueKey(_msg),
          showNext: false,
          trailing: _confirm
              ? PWindow(
                  padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
                  child: PMenu(items: const ['예', '아니오'], size: 13, gap: 4, onPick: (i) => _done(i == 0)),
                )
              : null,
        ),
      ),
    ]);
  }

  void _mode(bool sell) => setState(() {
        _sell = sell;
        _hover = 0;
        _pick = null;
        _confirm = false;
        _msg = sell ? '무엇을 파시겠습니까?' : '어서 오세요!\n무엇을 도와드릴까요?';
      });

  Widget _info(GameItem? it) {
    if (it == null) return const SizedBox();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        if (it.ball != null) ...[BallSprite(it.ball!, size: 22), const SizedBox(width: 6)],
        Expanded(child: PText(it.name, size: 12, bold: true, maxLines: 2)),
      ]),
      const SizedBox(height: 2),
      PText('가방에 ${save.count(it.id)}개', size: 10, color: PX.blue),
      const SizedBox(height: 4),
      // 기술머신·비전머신·궁극기: 기술 정보 (11/23 준호님)
      if (it.move != null && dex.moves[it.move] != null) ...[
        PText('${typeNameOf(dex.moves[it.move]!.type)} · ${clsName(dex.moves[it.move]!)}', size: 10, bold: true, color: typeInk(dex.moves[it.move]!.type)),
        PText('위력 ${dex.moves[it.move]!.power > 0 ? dex.moves[it.move]!.power : '-'} · 명중 ${dex.moves[it.move]!.acc > 0 ? dex.moves[it.move]!.acc : '-'} · PP ${dex.moves[it.move]!.pp}', size: 10),
        const SizedBox(height: 3),
        Expanded(child: SingleChildScrollView(child: PText('${dex.moves[it.move]!.desc}${it.keep ? '\n(써도 없어지지 않는다)' : ''}', size: 10, height: 1.4))),
      ] else
        Expanded(child: PText(it.desc, size: 10, height: 1.4)),
      const SizedBox(height: 3),
      SizedBox(width: double.infinity, child: PButton(_sell ? '팔기' : '사기', size: 11, padding: const EdgeInsets.fromLTRB(4, 2, 4, 2), onTap: () => _choose(it))),
    ]);
  }

  /// 기술 타입 거르기: [타입 ▾] 누르면 17개 체크 칸 (여러 개 고를 수 있음)
  Widget _typeBar() {
    final label = _types.isEmpty ? '타입: 전체' : '타입: ${[for (final t in _types.toList()..sort()) typeNameOf(t)].join('·')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _typeOpen = !_typeOpen),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: PText('$label ${_typeOpen ? '▴' : '▾'}', size: 11, bold: true, color: PX.blue, maxLines: 1),
            ),
          ),
        ),
        if (_types.isNotEmpty)
          GestureDetector(
            onTap: () => setState(() {
              _types.clear();
              _hover = 0;
            }),
            child: const MouseRegion(cursor: SystemMouseCursors.click, child: PText('모두 풀기', size: 10, color: PX.inkDim)),
          ),
      ]),
      if (_typeOpen)
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 2),
          child: Wrap(spacing: 3, runSpacing: 3, children: [
            for (var t = 1; t <= 17; t++)
              GestureDetector(
                onTap: () => setState(() {
                  _types.contains(t) ? _types.remove(t) : _types.add(t);
                  _hover = 0;
                }),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(3, 1, 5, 1),
                    decoration: BoxDecoration(
                      color: _types.contains(t) ? (typeColors[t] ?? Colors.grey) : Colors.white,
                      border: Border.all(color: typeColors[t] ?? Colors.grey),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(_types.contains(t) ? Icons.check_box : Icons.check_box_outline_blank, size: 11, color: _types.contains(t) ? Colors.white : typeInk(t)),
                      const SizedBox(width: 2),
                      PText(typeNameOf(t), size: 10, color: _types.contains(t) ? Colors.white : typeInk(t), shadow: null),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 2),
    ]);
  }

  Widget _qty() {
    final it = _pick!;
    final mx = _maxN;
    Widget step(String t, int d) => PButton(t,
        size: 12,
        padding: const EdgeInsets.fromLTRB(7, 2, 7, 2),
        onTap: _confirm ? null : () => setState(() => _n = (_n + d).clamp(1, mx)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // 이름은 한 줄 (두 줄이면 아래 [결정]이 대화창에 가려 못 누름 — 11/22 기술머신)
      PText(it.name, size: 11, bold: true, maxLines: 1),
      PText('가방에 ${save.count(it.id)}개', size: 10, color: PX.blue),
      const Spacer(),
      Center(child: PText('×$_n', size: 18, bold: true)),
      const SizedBox(height: 2),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [step('-', -1), const SizedBox(width: 6), step('+', 1)]),
      const SizedBox(height: 2),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [step('-10', -10), const SizedBox(width: 4), step('+10', 10)]),
      const SizedBox(height: 2),
      Center(child: PText('₩${_price(it) * _n}', size: 13, color: PX.frame)),
      const SizedBox(height: 2),
      Row(children: [
        Expanded(child: PButton('결정', size: 11, padding: const EdgeInsets.fromLTRB(4, 2, 4, 2), onTap: _confirm ? null : _askOk)),
        const SizedBox(width: 4),
        Expanded(
          child: PButton('그만두기',
              size: 11,
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
              onTap: () => setState(() {
                    _pick = null;
                    _confirm = false;
                    _msg = '다른 것도 필요하세요?';
                  })),
        ),
      ]),
    ]);
  }
}

class _ShopBg extends StatelessWidget {
  const _ShopBg();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF9CCBF0), Color(0xFFCFE6F7), Color(0xFFEFF6FB)],
          ),
        ),
      );
}
