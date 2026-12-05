// PokéStudy 박준호의 PC (원작 PC 박스 + 관리): 왼쪽 데리고 다니는 포켓몬(6) · 오른쪽 박스(30칸 × 여러 박스)
// 포켓몬을 누르면: 포켓몬 정보(3쪽: 기본·능력치(개체값·노력치)·기술) · 맡기기/데려가기 · 맨 앞으로 · 도구 쓰기(진화의 돌·연결의 끈·포핀·기술머신)
//                  · 기술 순서 · 이름 바꾸기 · 놓아주기
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'battle_ui.dart' show EvoFx, HpBar;
import 'dex.dart';
import 'items.dart';
import 'px.dart';
import 'save.dart';
import 'world.dart' show evolve, evoTimeOk;

const _perBox = 30;

class PcScene extends StatefulWidget {
  final VoidCallback onBack;
  const PcScene({super.key, required this.onBack});
  @override
  State<PcScene> createState() => _PcSceneState();
}

enum _Mode { browse, action, info, items, forget, rename, release, evolve, relearn }

class _PcSceneState extends State<PcScene> {
  int _box = 0;
  Mon? _sel; // 고른 포켓몬
  _Mode _mode = _Mode.browse;
  String _msg = '박준호의 PC에 접속했다.\n포켓몬을 골라 주십시오.';
  int _page = 0; // 정보 쪽 (0 기본 · 1 능력치 · 2 기술)
  int? _swapA; // 기술 순서: 먼저 고른 칸
  GameItem? _tm; // 가르칠 기술머신 (잊을 기술 고르는 중)
  int? _teachMove; // 기술 떠올리기로 배울 기술 (잊을 기술 고르는 중)
  ({int from, int to})? _evo;
  bool _evoDone = false;
  final _name = TextEditingController();
  bool _ready = items.ready;

  @override
  void initState() {
    super.initState();
    if (!_ready) items.load().then((_) => mounted ? setState(() => _ready = true) : null).catchError((_) {});
  }

  @override
  void dispose() {
    _edgeT?.cancel();
    _name.dispose();
    _iqc.dispose();
    super.dispose();
  }

  int get _boxes => max(8, (_maxPos() + 1) ~/ _perBox + 2);
  bool _inParty(Mon m) => save.party.contains(m);

  // ───────── 박스 칸 (Mon.bp, 빈칸 있음) ─────────
  int _maxPos() => save.box.fold<int>(-1, (a, m) => max(a, m.bp ?? -1));

  /// 칸 번호가 없거나 겹치는 포켓몬에게 빈칸을 줌 (예전 세이브·새로 잡은 포켓몬)
  void _fixPos() {
    final used = <int>{};
    final need = <Mon>[];
    for (final m in save.box) {
      if (m.bp == null || m.bp! < 0 || used.contains(m.bp)) {
        need.add(m);
      } else {
        used.add(m.bp!);
      }
    }
    var k = 0;
    for (final m in need) {
      while (used.contains(k)) {
        k++;
      }
      m.bp = k;
      used.add(k);
    }
  }

  Mon? _at(int pos) => save.box.where((m) => m.bp == pos).firstOrNull;

  int _freePos() {
    _fixPos();
    final used = {for (final m in save.box) m.bp};
    var k = 0;
    while (used.contains(k)) {
      k++;
    }
    return k;
  }

  // ───────── 끌어 옮기기 (11/19 준호님) ─────────
  /// 박스 칸 pos에 m을 놓음 (그 칸에 다른 포켓몬이 있으면 서로 자리 바꿈)
  void _dropToBox(Mon m, int pos) {
    final other = _at(pos);
    if (other == m) return;
    if (_inParty(m)) {
      if (other == null && save.party.length <= 1) return _say('데리고 다니는 포켓몬이\n한 마리는 있어야 한다!');
      final i = save.party.indexOf(m);
      save.party.removeAt(i);
      if (other != null) {
        save.box.remove(other);
        other.bp = null;
        save.party.insert(i, other);
      }
      m.bp = pos;
      save.box.add(m);
      _say(other == null ? '${josa(m.name, '을', '를')} 박스에 맡겼다.' : '${josa(m.name, '과', '와')} ${josa(other.name, '을', '를')} 바꿨다.');
    } else {
      final from = m.bp;
      if (other != null) other.bp = from;
      m.bp = pos;
      _say('${josa(m.name, '을', '를')} 옮겼다.');
    }
    save.changed();
    setState(() {
      _sel = null;
      _mode = _Mode.browse;
    });
  }

  /// 파티 i번째 자리(i ≥ 파티 수면 맨 뒤)에 m을 놓음
  void _dropToParty(Mon m, int i) {
    if (_inParty(m)) {
      final from = save.party.indexOf(m);
      final to = min(i, save.party.length - 1);
      if (from == to) return;
      save.party.removeAt(from);
      save.party.insert(to, m);
      _say('${josa(m.name, '의', '의')} 순서를 바꿨다.');
    } else {
      if (i < save.party.length) {
        // 그 자리 포켓몬과 바꿈
        final other = save.party[i];
        other.bp = m.bp;
        save.box.remove(m);
        m.bp = null;
        save.party[i] = m;
        save.box.add(other);
        _say('${josa(m.name, '과', '와')} ${josa(other.name, '을', '를')} 바꿨다.');
      } else {
        if (save.party.length >= 6) return _say('데리고 다닐 수 있는 포켓몬은\n6마리까지다!');
        save.box.remove(m);
        m.bp = null;
        save.party.add(m);
        _say('${josa(m.name, '을', '를')} 데리고 가기로 했다.');
      }
    }
    save.changed();
    setState(() {
      _sel = null;
      _mode = _Mode.browse;
    });
  }

  Timer? _edgeT; // 끌고 화살표에 머물면 옆 박스로
  void _edge(int d) {
    _edgeT?.cancel();
    _edgeT = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (mounted) setState(() => _box = (_box + d + _boxes) % _boxes);
    });
  }

  void _edgeOff() {
    _edgeT?.cancel();
    _edgeT = null;
  }

  void _say(String t) => setState(() => _msg = t);

  void _pick(Mon m) => setState(() {
        _sel = m;
        _mode = _Mode.action;
        _msg = '${josa(m.name, '을', '를')} 어떻게 할까?';
      });

  void _cancel() => setState(() {
        _mode = _Mode.browse;
        _sel = null;
        _swapA = null;
        _tm = null;
        _msg = '포켓몬을 골라 주십시오.';
      });

  List<String> get _actions {
    final m = _sel!;
    final party = _inParty(m);
    return [
      '포켓몬 정보',
      party ? '박스에 맡기기' : '데리고 가기',
      if (party && save.party.first != m) '맨 앞으로',
      '도구 쓰기',
      '기술 떠올리기',
      '기술 순서',
      '이름 바꾸기',
      '놓아주기',
      '그만두기',
    ];
  }

  void _act(String a) {
    final m = _sel!;
    switch (a) {
      case '포켓몬 정보':
        setState(() {
          _mode = _Mode.info;
          _page = 0;
          _swapA = null;
        });
      case '박스에 맡기기':
        if (save.party.length <= 1) return _say('데리고 다니는 포켓몬이\n한 마리는 있어야 한다!');
        save.party.remove(m);
        m.bp = _freePos();
        save.box.add(m);
        save.changed();
        _cancel();
        _say('${josa(m.name, '을', '를')} 박스에 맡겼다.');
      case '데리고 가기':
        if (save.party.length >= 6) return _say('데리고 다닐 수 있는 포켓몬은\n6마리까지다!');
        save.box.remove(m);
        m.bp = null;
        save.party.add(m);
        save.changed();
        _cancel();
        _say('${josa(m.name, '을', '를')} 데리고 가기로 했다.');
      case '맨 앞으로':
        save.party.remove(m);
        save.party.insert(0, m);
        save.changed();
        _cancel();
        _say('${josa(m.name, '이', '가')} 맨 앞에 섰다!');
      case '도구 쓰기':
        setState(() {
          _mode = _Mode.items;
          _msg = '${m.name}에게 무엇을 쓸까?';
        });
      case '기술 떠올리기':
        if (_relearnable(m).isEmpty) return _say('${josa(m.name, '이', '가')} 떠올릴 수 있는 기술이 없다.');
        setState(() {
          _mode = _Mode.relearn;
          _msg = '${josa(m.name, '에게', '에게')} 어떤 기술을 떠올리게 할까?';
        });
      case '기술 순서':
        setState(() {
          _mode = _Mode.info;
          _page = 2;
          _swapA = null;
        });
      case '이름 바꾸기':
        _name.text = m.nick ?? '';
        setState(() {
          _mode = _Mode.rename;
          _msg = '${m.species.name}의 이름은?';
        });
      case '놓아주기':
        if (_inParty(m) && save.party.length <= 1) return _say('마지막 포켓몬은 놓아줄 수 없다!');
        setState(() {
          _mode = _Mode.release;
          _msg = '정말 ${josa(m.name, '을', '를')} 놓아주시겠습니까?';
        });
      default:
        _cancel();
    }
  }

  // ───────── 도구 (진화의 돌·연결의 끈·포핀·기술머신) ─────────
  List<GameItem> get _usable => [
        for (final it in items.list)
          if ((it.cat == 'evo' || it.cat == 'happy' || it.cat == 'tm' || it.cat == 'tmx') && save.count(it.id) > 0) it
      ];

  // 가방 이름 찾기 (기술머신이 많아서, 11/27 준호님) — 띄어쓰기 무시, 쓸 수 있는 것 먼저
  String _iq = '';
  final _iqc = TextEditingController();
  List<GameItem> get _shown {
    final q = _iq.replaceAll(' ', '');
    final l = [for (final it in _usable) if (q.isEmpty || it.name.replaceAll(' ', '').contains(q)) it];
    final can = [for (final it in l) if (_canUse(it)) it];
    return [...can, for (final it in l) if (!can.contains(it)) it];
  }

  void _useItem(GameItem it) {
    final m = _sel!;
    // 포핀: 친밀도 +N (11/24 친구 의견). 친밀도 진화 기준을 넘으면 바로 진화 (원작은 다음 레벨업 때 — PokéStudy 규칙)
    if (it.cat == 'happy') {
      if (m.happy >= 255) return _say('${josa(m.name, '은', '는')} 이미 더할 나위 없이\n친해져 있다!');
      save.addItem(it.id, -1);
      m.happy = min(255, m.happy + (it.happy ?? 30));
      save.changed();
      final to = m.species.evo.where((e) => e['how'] == 'happy' && evoTimeOk(e['to'] as int)).map((e) => e['to'] as int).firstOrNull;
      if (to != null && m.happy >= 160) return _startEvo(m, to);
      return _say('${josa(m.name, '은', '는')} ${josa(it.name, '을', '를')} 맛있게 먹었다!\n${_happyText(m.happy)}');
    }
    if (it.cat == 'evo') {
      final to = (items.evoOf[m.sp] ?? const []).where((e) => e.$2 == it.id).map((e) => e.$1).firstOrNull;
      if (to == null) return _say('써도 효과가 없을 것 같다.');
      save.addItem(it.id, -1);
      return _startEvo(m, to);
    }
    // 기술머신
    final n = int.parse(it.id.substring(2));
    final mv = it.move ?? 0;
    final mvName = dex.moves[mv]?.name ?? '';
    if (!(items.tmOf[m.sp] ?? const []).contains(n)) return _say('${josa(m.name, '은', '는')} ${josa(mvName, '을', '를')}\n배울 수 없다!');
    if (m.moves.any((x) => x[0] == mv)) return _say('${josa(m.name, '은', '는')} 이미\n${josa(mvName, '을', '를')} 알고 있다!');
    if (m.moves.length < 4) {
      m.moves.add([mv, dex.moves[mv]?.pp ?? 10]);
      if (!it.keep) save.addItem(it.id, -1);
      save.changed();
      setState(() => _mode = _Mode.action);
      return _say('${josa(m.name, '은', '는')}\n${josa(mvName, '을', '를')} 배웠다!');
    }
    setState(() {
      _tm = it;
      _mode = _Mode.forget;
      _msg = '${josa(m.name, '은', '는')} ${josa(mvName, '을', '를')} 배우고 싶다…\n어떤 기술을 잊게 할까?';
    });
  }

  void _startEvo(Mon m, int to) {
    final from = m.sp;
    setState(() {
      _evo = (from: from, to: to);
      _evoDone = false;
      _mode = _Mode.evolve;
      _msg = '어라…!? ${josa(m.name, '의', '의')} 모습이…!';
    });
    Future.delayed(const Duration(milliseconds: 3300), () {
      if (!mounted) return;
      final before = m.name;
      final extra = evolve(m, to);
      save.seen.add(to);
      save.caught.add(to);
      save.changed();
      setState(() {
        _evoDone = true;
        _msg = '축하합니다! ${josa(before, '은', '는')}\n${josa(m.species.name, '으로', '로')} 진화했습니다!${extra != null ? '\n${josa(extra.species.name, '이', '가')} 새로 생겼다!' : ''}';
      });
    });
  }

  String _happyText(int h) => h >= 160 ? '아주 친해졌다!' : h >= 120 ? '꽤 친해졌다.' : h >= 70 ? '조금 친해졌다.' : '아직 서먹하다.';

  // ───────── 기술 떠올리기 (원작 기술 떠올리기 아저씨: 지금 레벨까지 레벨업으로 배울 수 있던 기술) ─────────
  List<int> _relearnable(Mon m) {
    final out = <int>[];
    for (final l in m.species.learn) {
      if (l[0] <= m.lv && !m.moves.any((x) => x[0] == l[1]) && !out.contains(l[1]) && dex.moves[l[1]] != null) out.add(l[1]);
    }
    return out;
  }

  void _relearn(int mv) {
    final m = _sel!;
    final mvName = dex.moves[mv]?.name ?? '';
    if (m.moves.length < 4) {
      m.moves.add([mv, dex.moves[mv]?.pp ?? 10]);
      save.changed();
      setState(() => _mode = _Mode.action);
      return _say('${josa(m.name, '은', '는')}\n${josa(mvName, '을', '를')} 떠올렸다!');
    }
    setState(() {
      _teachMove = mv;
      _mode = _Mode.forget;
      _msg = '${josa(m.name, '은', '는')} ${josa(mvName, '을', '를')} 떠올리고 싶다…\n어떤 기술을 잊게 할까?';
    });
  }

  void _forget(int? k) {
    final m = _sel!, it = _tm;
    final mv = it?.move ?? _teachMove ?? 0;
    final mvName = dex.moves[mv]?.name ?? '';
    setState(() {
      _tm = null;
      _teachMove = null;
      _mode = _Mode.action;
    });
    if (k == null) return _say('${josa(m.name, '은', '는')} 결국\n${josa(mvName, '을', '를')} 배우지 않았다!');
    final old = dex.moves[m.moves[k][0]]?.name ?? '';
    m.moves[k] = [mv, dex.moves[mv]?.pp ?? 10];
    if (it != null && !it.keep) save.addItem(it.id, -1);
    save.changed();
    _say('1, 2의… 짠! ${josa(old, '을', '를')} 깨끗이 잊고\n${josa(mvName, '을', '를')} 배웠다!');
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(child: _PcBg()),
      Positioned(
        left: 8,
        top: 6,
        child: Row(children: [
          const PText('박준호의 PC', size: 16, bold: true, color: Colors.white, shadow: Color(0xFF3A6E9E)),
          const SizedBox(width: 10),
          PButton('나가기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onBack),
        ]),
      ),
      // 왼쪽: 데리고 다니는 포켓몬
      Positioned(left: 8, top: 32, width: 150, bottom: 66, child: _partyCol()),
      // 오른쪽: 박스
      Positioned(left: 164, top: 32, right: 8, bottom: 66, child: _boxGrid()),
      // 아래 대사창 + 메뉴
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: PMessage(_msg, key: ValueKey(_msg), showNext: false, trailing: _trailing()),
      ),
      if (_mode == _Mode.info && _sel != null) Positioned.fill(bottom: 0, child: _info(_sel!)),
      if (_mode == _Mode.items) Positioned(right: 8, top: 32, width: 230, bottom: 66, child: _itemList()),
      if (_mode == _Mode.forget) Positioned(right: 8, top: 60, width: 200, child: _forgetList()),
      if (_mode == _Mode.relearn) Positioned(right: 8, top: 32, width: 260, bottom: 66, child: _relearnList()),
      if (_mode == _Mode.evolve && _evo != null)
        Positioned.fill(
          bottom: 64,
          child: GestureDetector(
            onTap: _evoDone
                ? () => setState(() {
                      _evo = null;
                      _mode = _Mode.action;
                      _msg = '${josa(_sel!.name, '을', '를')} 어떻게 할까?';
                    })
                : null,
            child: EvoFx(
              key: ValueKey('pcevo$_evoDone'),
              data: {'from': _evo!.from, 'to': _evo!.to, 'sh': _sel?.shiny == true},
              done: _evoDone,
            ),
          ),
        ),
    ]);
  }

  Widget? _trailing() {
    switch (_mode) {
      case _Mode.action:
        final acts = _actions;
        // 3줄 × 3칸 (대사창 높이 안에 '그만두기'까지 다 들어가게 — 11/19 준호님)
        return PWindow(
          padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
          child: Center(
            child: PMenu(key: ValueKey('act${_sel?.uid}${acts.length}'), items: acts, size: 11, gap: 2, columns: 3, colGap: 8, onPick: (i) => _act(acts[i])),
          ),
        );
      case _Mode.release:
        return PWindow(
          padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
          child: PMenu(
            items: const ['예', '아니오'],
            size: 13,
            gap: 4,
            onPick: (i) {
              final m = _sel!;
              if (i == 0) {
                save.party.remove(m);
                save.box.remove(m);
                save.changed();
                _cancel();
                _say('${josa(m.name, '을', '를')} 놓아주었다.\n잘 가, ${m.name}!');
              } else {
                _pick(m);
              }
            },
          ),
        );
      case _Mode.rename:
        return PWindow(
          width: 200,
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _name,
                autofocus: true,
                maxLength: 10,
                style: const TextStyle(fontFamily: 'Galmuri11', fontSize: 13),
                decoration: const InputDecoration(counterText: '', isDense: true, hintText: '비우면 원래 이름'),
                onSubmitted: (_) => _rename(),
              ),
            ),
            const SizedBox(width: 4),
            PButton('결정', size: 11, padding: const EdgeInsets.fromLTRB(6, 2, 6, 2), onTap: _rename),
          ]),
        );
      default:
        return null;
    }
  }

  void _rename() {
    final m = _sel!;
    final t = _name.text.trim();
    m.nick = t.isEmpty || t == m.species.name ? null : t;
    save.changed();
    setState(() => _mode = _Mode.action);
    _say('이제부터 ${josa(m.name, '이라고', '라고')} 부르자!');
  }

  // ───────── 데리고 다니는 포켓몬 ─────────
  Widget _partyCol() => PWindow(
        padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const PText('데리고 다니는 포켓몬', size: 10, color: PX.inkDim),
          const SizedBox(height: 2),
          for (var i = 0; i < 6; i++)
            Expanded(
              child: _target(
                onDrop: (m) => _dropToParty(m, i),
                child: i < save.party.length ? _slot(save.party[i], wide: true) : _empty(),
              ),
            ),
        ]),
      );

  Widget _empty() => Container(
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(color: const Color(0xFFEAF0F5), borderRadius: BorderRadius.circular(4)),
      );

  /// 끌어 놓는 칸 (위에 오면 금색 테두리)
  Widget _target({required void Function(Mon) onDrop, required Widget child}) => DragTarget<Mon>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (d) {
          _edgeOff();
          onDrop(d.data);
        },
        builder: (context, cand, _) => cand.isEmpty
            ? child
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(border: Border.all(color: PX.gold, width: 2), borderRadius: BorderRadius.circular(4)),
                child: child,
              ),
      );

  Widget _slot(Mon m, {bool wide = false}) {
    final sel = _sel == m;
    final body = Container(
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: sel ? const Color(0xFFFFF1C9) : const Color(0xFFF4F8FB),
        border: Border.all(color: sel ? PX.gold : const Color(0xFFC9D6E2), width: sel ? 2 : 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: wide
          ? Row(children: [
              const SizedBox(width: 1),
              // 그림은 늘 정사각형 (찌부러지지 않게)
              AspectRatio(aspectRatio: 1, child: FittedBox(child: MonSprite(m.sp, size: 40, shiny: m.shiny))),
              const SizedBox(width: 2),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [PText(m.name, size: 10, bold: true), GenderMark(m.gender, size: 9)]),
                      ),
                    ),
                    const SizedBox(width: 3),
                    PText('Lv.${m.lv}', size: 9),
                  ]),
                  HpBar(hp: m.hp, max: m.maxHp, width: 70),
                ]),
              ),
            ])
          : Center(child: AspectRatio(aspectRatio: 1, child: FittedBox(child: MonSprite(m.sp, size: 40, shiny: m.shiny)))),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Draggable<Mon>(
        data: m,
        onDragEnd: (_) => _edgeOff(),
        feedback: Material(color: Colors.transparent, child: MonSprite(m.sp, size: 56, shiny: m.shiny)),
        childWhenDragging: Opacity(opacity: .35, child: body),
        child: GestureDetector(onTap: () => _pick(m), child: body),
      ),
    );
  }

  // ───────── 박스 ─────────
  Widget _arrow(int d) => DragTarget<Mon>(
        onWillAcceptWithDetails: (_) {
          _edge(d);
          return false;
        },
        onLeave: (_) => _edgeOff(),
        builder: (context, cand, rej) => PButton('',
            icon: Icon(d < 0 ? Icons.chevron_left : Icons.chevron_right, size: 14, color: PX.ink),
            size: 10,
            selected: rej.isNotEmpty,
            padding: const EdgeInsets.fromLTRB(2, 0, 0, 0),
            onTap: () => setState(() => _box = (_box + d + _boxes) % _boxes)),
      );

  Widget _boxGrid() {
    _fixPos();
    final start = _box * _perBox;
    return PWindow(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
      child: Column(children: [
        Row(children: [
          _arrow(-1),
          Expanded(child: Center(child: PText('박스 ${_box + 1}', size: 12, bold: true))),
          _arrow(1),
        ]),
        const SizedBox(height: 3),
        Expanded(
          child: LayoutBuilder(builder: (context, b) {
            final cw = b.maxWidth / 6, ch = b.maxHeight / 5;
            return Wrap(children: [
              for (var k = 0; k < _perBox; k++)
                SizedBox(
                  width: cw,
                  height: ch,
                  child: Builder(builder: (_) {
                    final m = _at(start + k);
                    return _target(onDrop: (x) => _dropToBox(x, start + k), child: m != null ? _slot(m) : _empty());
                  }),
                ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _relearnList() {
    final m = _sel!;
    final list = _relearnable(m);
    return PWindow(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: PText('기술 떠올리기', size: 11, bold: true)),
          PButton('닫기', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: () => _pick(m)),
        ]),
        const SizedBox(height: 3),
        Expanded(
          child: ListView(children: [
            for (final mv in list)
              Builder(builder: (_) {
                final x = dex.moves[mv]!;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _relearn(mv),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 3),
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                      decoration: BoxDecoration(color: const Color(0xFFF4F8FB), border: Border.all(color: const Color(0xFFC9D6E2)), borderRadius: BorderRadius.circular(4)),
                      child: Row(children: [
                        TypeTag(x.type, dex.typeName[x.type] ?? '', w: 34),
                        const SizedBox(width: 4),
                        Expanded(child: PText(x.name, size: 11, bold: true, maxLines: 1, color: typeInk(x.type))),
                        PText(x.cls == 'P' ? '물리' : x.cls == 'S' ? '특수' : '변화', size: 9, color: PX.inkDim),
                        const SizedBox(width: 4),
                        PText('위력 ${x.power <= 1 ? '-' : x.power}', size: 9),
                        const SizedBox(width: 4),
                        PText('PP ${x.pp}', size: 9),
                      ]),
                    ),
                  ),
                );
              }),
          ]),
        ),
      ]),
    );
  }

  // ───────── 도구 고르기 ─────────
  Widget _itemList() {
    final all = _usable;
    final list = _shown;
    return PWindow(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: PText('가방 (진화·기술머신)', size: 11, bold: true)),
          PButton('닫기', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: () => setState(() => _mode = _Mode.action)),
        ]),
        const SizedBox(height: 3),
        if (all.length > 6)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: SizedBox(
              height: 22,
              child: TextField(
                controller: _iqc,
                style: const TextStyle(fontSize: 11),
                decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 5), hintText: '기술·도구 이름으로 찾기', border: OutlineInputBorder()),
                onChanged: (v) => setState(() => _iq = v.trim()),
              ),
            ),
          ),
        Expanded(
          child: list.isEmpty
              ? Center(child: PText(all.isEmpty ? '쓸 수 있는 도구가 없다.\n프렌들리숍에서 살 수 있다.' : '찾는 도구가 없다.', size: 11, color: PX.inkDim, align: TextAlign.center))
              : ListView(children: [
                  for (final it in list)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => _useItem(it),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [
                            Expanded(child: PText(it.name, size: 11, maxLines: 1, color: _canUse(it) ? PX.ink : PX.inkDim)),
                            PText('×${save.count(it.id)}', size: 10, color: PX.inkDim),
                          ]),
                        ),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }

  bool _canUse(GameItem it) {
    final m = _sel;
    if (m == null) return false;
    if (it.cat == 'evo') return (items.evoOf[m.sp] ?? const []).any((e) => e.$2 == it.id);
    if (it.cat == 'happy') return m.happy < 255; // 포핀 (11/24: 예전엔 기술머신처럼 번호를 읽다가 오류 → 회색 화면)
    final n = int.tryParse(it.id.substring(2));
    return n != null && (items.tmOf[m.sp] ?? const []).contains(n);
  }

  Widget _forgetList() {
    final m = _sel!;
    return PWindow(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
      child: PMenu(
        items: [for (final x in m.moves) dex.moves[x[0]]?.name ?? '?', '배우지 않는다'],
        size: 12,
        gap: 3,
        onPick: (i) => _forget(i < m.moves.length ? i : null),
      ),
    );
  }

  // ───────── 포켓몬 정보 (원작 3쪽) ─────────
  Widget _info(Mon m) {
    final s = m.species;
    return Container(
      color: const Color(0xFFE8EEF4),
      padding: const EdgeInsets.all(6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 왼쪽: 그림·이름
        SizedBox(
          width: 150,
          child: PWindow(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                PText('No.${m.sp.toString().padLeft(4, '0')}', size: 10, color: PX.inkDim),
                const Spacer(),
                if (m.shiny) const Icon(Icons.auto_awesome, size: 12, color: PX.gold),
              ]),
              Expanded(child: Center(child: MonSprite(m.sp, size: 100, shiny: m.shiny))),
              Row(children: [
                Flexible(child: PText(m.name, size: 14, bold: true, maxLines: 1)),
                GenderMark(m.gender, size: 12),
              ]),
              if (m.nick != null) PText(s.name, size: 10, color: PX.inkDim),
              PText('Lv.${m.lv}', size: 12),
              const SizedBox(height: 3),
              Row(children: [for (final t in s.types) ...[TypeTag(t, dex.typeName[t] ?? ''), const SizedBox(width: 3)]]),
            ]),
          ),
        ),
        const SizedBox(width: 6),
        // 오른쪽: 쪽
        Expanded(
          child: PWindow(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                for (final (i, n) in const [(0, '기본'), (1, '능력치'), (2, '기술')])
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: PButton(n,
                        size: 11,
                        padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
                        selected: _page == i,
                        onTap: () => setState(() {
                              _page = i;
                              _swapA = null;
                            })),
                  ),
                const Spacer(),
                PButton('닫기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: () => _pick(m)),
              ]),
              const SizedBox(height: 6),
              Expanded(child: [_pageBasic, _pageStats, _pageMoves][_page](m)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _row(String k, String v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 74, child: PText(k, size: 11, color: PX.inkDim)),
          Expanded(child: PText(v, size: 11, color: color ?? PX.ink, maxLines: 3, height: 1.3)),
        ]),
      );

  Widget _pageBasic(Mon m) {
    final s = m.species;
    final ab = dex.abilities[m.ability];
    final nat = dex.natures.where((n) => n.id == m.nature).firstOrNull;
    final next = m.lv >= 100 ? 0 : dex.expAt(s.growth, m.lv + 1) - m.exp;
    final at = DateTime.fromMillisecondsSinceEpoch(m.caughtAt);
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _row('분류', s.genus),
        _row('성격', '${nat?.n ?? ''} 성격'),
        _row('특성', ab?.n ?? '-'),
        if (ab != null && ab.d.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 74), child: PText(ab.d, size: 10, color: PX.inkDim, height: 1.3)),
        _row('HP', '${m.hp} / ${m.maxHp}'),
        _row('경험치', '${m.exp}  (다음 레벨까지 $next)'),
        _row('친밀도', _happyText(m.happy)),
        _row('만난 곳', '${at.year}년 ${at.month}월 ${at.day}일 · ${ballNameKo(m.ball)}'),
      ]),
    );
  }

  Widget _pageStats(Mon m) {
    const names = ['HP', '공격', '방어', '특수공격', '특수방어', '스피드'];
    final st = m.stats;
    final nat = dex.natures.where((n) => n.id == m.nature).firstOrNull;
    Color colOf(int k) {
      if (nat == null || nat.up == nat.dn || k == 0) return PX.ink;
      if (nat.up == k + 1) return const Color(0xFFD9483B); // 성격으로 오름 (원작: 빨강)
      if (nat.dn == k + 1) return PX.blue; // 내림 (파랑)
      return PX.ink;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [
        SizedBox(width: 74),
        SizedBox(width: 50, child: PText('능력치', size: 10, color: PX.inkDim)),
        SizedBox(width: 50, child: PText('개체값', size: 10, color: PX.inkDim)),
        SizedBox(width: 50, child: PText('노력치', size: 10, color: PX.inkDim)),
        Expanded(child: SizedBox()),
      ]),
      for (var k = 0; k < 6; k++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 74, child: PText(names[k], size: 11, color: colOf(k))),
            SizedBox(width: 50, child: PText('${st[k]}', size: 12, bold: true, color: colOf(k))),
            SizedBox(width: 50, child: PText('${m.iv[k]}', size: 11, color: m.iv[k] == 31 ? PX.gold : PX.ink)),
            SizedBox(width: 50, child: PText('${m.ev[k]}', size: 11)),
            Expanded(
              child: Container(
                height: 5,
                alignment: Alignment.centerLeft,
                color: const Color(0xFFDDE5EC),
                child: FractionallySizedBox(widthFactor: (st[k] / 200).clamp(0.02, 1.0), child: Container(color: const Color(0xFF7BB8E8))),
              ),
            ),
          ]),
        ),
      const SizedBox(height: 4),
      PText('노력치 합계 ${m.ev.fold<int>(0, (a, b) => a + b)} / 510  ·  개체값 31 = 최고', size: 10, color: PX.inkDim),
    ]);
  }

  Widget _pageMoves(Mon m) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PText(_swapA == null ? '기술을 두 개 차례로 누르면 순서를 바꾼다.' : '어느 기술과 바꿀까?', size: 10, color: PX.inkDim),
        const SizedBox(height: 4),
        for (var k = 0; k < m.moves.length; k++) _moveRow(m, k),
      ]);

  Widget _moveRow(Mon m, int k) {
    final mv = dex.moves[m.moves[k][0]];
    final sel = _swapA == k;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() {
          if (_swapA == null) {
            _swapA = k;
          } else {
            final a = _swapA!;
            final t = m.moves[a];
            m.moves[a] = m.moves[k];
            m.moves[k] = t;
            _swapA = null;
            save.changed();
          }
        }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFFFFF1C9) : const Color(0xFFF4F8FB),
            border: Border.all(color: sel ? PX.gold : const Color(0xFFC9D6E2), width: sel ? 2 : 1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(children: [
            TypeTag(mv?.type ?? 1, dex.typeName[mv?.type ?? 1] ?? ''),
            const SizedBox(width: 6),
            Expanded(child: PText(mv?.name ?? '?', size: 12, bold: true)),
            PText(mv?.cls == 'P' ? '물리' : mv?.cls == 'S' ? '특수' : '변화', size: 10, color: PX.inkDim),
            const SizedBox(width: 8),
            PText('위력 ${mv == null || mv.power <= 0 ? '-' : mv.power}', size: 10),
            const SizedBox(width: 8),
            PText('명중 ${mv == null || mv.acc <= 0 ? '-' : mv.acc}', size: 10),
            const SizedBox(width: 8),
            PText('PP ${m.moves[k][1]}/${mv?.pp ?? 0}', size: 10),
          ]),
        ),
      ),
    );
  }
}

String ballNameKo(String b) => items[itemIdOf(b)]?.name ?? '몬스터볼';

class _PcBg extends StatelessWidget {
  const _PcBg();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8FC2E8), Color(0xFFBFDDF2), Color(0xFFE3F0F9)],
          ),
        ),
      );
}
