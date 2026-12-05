// 전투 밖에서 가방 쓰기 (모험·배틀 사이 화면): 상처약·상태 치료·기력의조각·PP 회복을 파티 포켓몬에게 — 턴 없음 (원작처럼)
import 'dart:math';

import 'package:flutter/material.dart';

import 'battle_ui.dart' show HpBar;
import 'dex.dart';
import 'items.dart';
import 'px.dart';
import 'save.dart';

class FieldBag extends StatefulWidget {
  final VoidCallback onClose;
  const FieldBag({super.key, required this.onClose});
  @override
  State<FieldBag> createState() => _FieldBagState();
}

class _FieldBagState extends State<FieldBag> {
  GameItem? _it;
  String _msg = '무엇을 쓸까?';

  List<GameItem> get _list => [
        for (final it in items.list)
          if (inPocket(it, 'med') && save.count(it.id) > 0) it
      ];

  /// 쓰면 무엇이 바뀌는지 (못 쓰면 null)
  String? _use(GameItem it, Mon m, {bool dry = false}) {
    final dead = m.hp <= 0;
    switch (it.cat) {
      case 'med':
      case 'status':
        if (dead) return null;
        String? r;
        if (it.hp != null && m.hp < m.maxHp) {
          final to = it.hp == 0 ? m.maxHp : min(m.maxHp, m.hp + it.hp!);
          if (!dry) m.hp = to;
          r = '${m.name}의 체력이 회복되었다!';
        }
        final c = it.cure;
        if (c != null && m.status.isNotEmpty && (c == 'all' || c == m.status || (c == 'psn' && m.status == 'tox'))) {
          if (!dry) m.status = '';
          r ??= '${josa(m.name, '은', '는')} 상태 이상이 나았다!';
        }
        return r;
      case 'revive':
        if (!dead) return null;
        if (!dry) {
          m.hp = max(1, m.maxHp * (it.revive ?? 50) ~/ 100);
          m.status = '';
        }
        return '${josa(m.name, '은', '는')} 기운을 되찾았다!';
      case 'pp':
        if (dead) return null;
        final low = [for (var k = 0; k < m.moves.length; k++) if (m.moves[k][1] < (dex.moves[m.moves[k][0]]?.pp ?? 0)) k];
        if (low.isEmpty) return null;
        if (!dry) {
          final ks = it.one ? (low..sort((a, b) => m.moves[a][1].compareTo(m.moves[b][1]))).take(1) : low;
          for (final k in ks) {
            final mx = dex.moves[m.moves[k][0]]?.pp ?? 0;
            m.moves[k][1] = it.pp == 0 ? mx : min(mx, m.moves[k][1] + (it.pp ?? 10));
          }
        }
        return '${m.name}의 PP가 회복되었다!';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Container(
      color: const Color(0xEEF3F6FA),
      padding: const EdgeInsets.all(8),
      child: Column(children: [
        Row(children: [
          const PText('가방', size: 15, bold: true),
          const SizedBox(width: 8),
          Expanded(child: PText(_msg, size: 11, color: PX.inkDim, maxLines: 2)),
          PButton('닫기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onClose),
        ]),
        const SizedBox(height: 6),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // 도구
            SizedBox(
              width: 190,
              child: PWindow(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                child: list.isEmpty
                    ? const Center(child: PText('쓸 수 있는 도구가 없다.\n프렌들리숍에서 살 수 있다.', size: 11, color: PX.inkDim, align: TextAlign.center))
                    : ListView(children: [
                        for (final it in list)
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _it = it;
                                _msg = '${josa(it.name, '을', '를')} 누구에게 쓸까?';
                              }),
                              child: Container(
                                color: _it == it ? const Color(0xFFFFF1C9) : Colors.transparent,
                                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                                child: Row(children: [
                                  if (it.ball != null) ...[BallSprite(it.ball!, size: 12), const SizedBox(width: 4)],
                                  Expanded(child: PText(it.name, size: 11, maxLines: 1)),
                                  PText('×${save.count(it.id)}', size: 10, color: PX.inkDim),
                                ]),
                              ),
                            ),
                          ),
                      ]),
              ),
            ),
            const SizedBox(width: 6),
            // 파티
            Expanded(
              child: PWindow(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                child: Column(children: [
                  for (final m in save.party)
                    Expanded(
                      child: MouseRegion(
                        cursor: _it == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _it == null
                              ? null
                              : () {
                                  final it = _it!;
                                  final r = _use(it, m);
                                  setState(() {
                                    if (r == null) {
                                      _msg = '써도 효과가 없을 것 같다.';
                                    } else {
                                      save.addItem(it.id, -1);
                                      save.changed();
                                      _msg = r;
                                      if (save.count(it.id) <= 0) _it = null;
                                    }
                                  });
                                },
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 1),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: _it != null && _use(_it!, m, dry: true) != null ? const Color(0xFFEAF6EE) : const Color(0xFFF4F8FB),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(children: [
                              SizedBox(width: 28, child: MonSprite(m.sp, size: 28, shiny: m.shiny, dim: m.hp <= 0)),
                              const SizedBox(width: 4),
                              Expanded(child: PText('${m.name}  Lv.${m.lv}', size: 11, maxLines: 1)),
                              if (m.status.isNotEmpty) PText('${m.status} ', size: 9, color: PX.frame),
                              HpBar(hp: m.hp, max: m.maxHp, width: 70),
                              const SizedBox(width: 4),
                              SizedBox(width: 50, child: PText('${m.hp}/${m.maxHp}', size: 10, align: TextAlign.right)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
