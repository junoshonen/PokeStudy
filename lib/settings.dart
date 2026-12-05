// PokéStudy 설정: 게임 설정(대사 속도·전투 효과) · 플레이 이력 · 계정
import 'package:flutter/material.dart';

import 'dex.dart';
import 'link.dart';
import 'px.dart';
import 'save.dart';

class SettingsScene extends StatefulWidget {
  final VoidCallback onBack;
  const SettingsScene({super.key, required this.onBack});
  @override
  State<SettingsScene> createState() => _SettingsSceneState();
}

class _SettingsSceneState extends State<SettingsScene> {
  int _tab = 0;

  void _set(String k, Object v) {
    setState(() => save.opts[k] = v);
    if (k == 'spd') gameTextSpeed = v as int;
    save.changed();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF9CCBF0), Color(0xFFCFE6F7), Color(0xFFEFF6FB)],
            ),
          ),
        ),
      ),
      Positioned(
        left: 8,
        top: 6,
        child: Row(children: [
          const PText('설정', size: 16, bold: true, color: Colors.white, shadow: Color(0xFF3A6E9E)),
          const SizedBox(width: 10),
          PButton('나가기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onBack),
        ]),
      ),
      Positioned(
        left: 8,
        top: 36,
        width: 96,
        child: Column(children: [
          for (final (i, n) in const [(0, '게임 설정'), (1, '플레이 이력'), (2, '계정')])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: SizedBox(
                width: 96,
                child: PButton(n, size: 11, padding: const EdgeInsets.fromLTRB(6, 3, 6, 3), selected: _tab == i, onTap: () => setState(() => _tab = i)),
              ),
            ),
        ]),
      ),
      Positioned(
        left: 110,
        top: 36,
        right: 8,
        bottom: 8,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: [_game, _history, _account][_tab](),
        ),
      ),
    ]);
  }

  Widget _choice(String label, String key, List<String> opts, int cur, {String? note}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(width: 90, child: PText(label, size: 12, bold: true)),
            for (var i = 0; i < opts.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: PButton(opts[i], size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), selected: cur == i, onTap: () => _set(key, key == 'fx' || key == 'expShare' ? i == 0 : i)),
              ),
          ]),
          if (note != null) Padding(padding: const EdgeInsets.only(left: 90, top: 2), child: PText(note, size: 9, color: PX.inkDim)),
        ]),
      );

  Widget _game() => SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _choice('대사 속도', 'spd', const ['느리게', '보통', '빠르게'], gameTextSpeed),
          _choice('전투 효과', 'fx', const ['켜기', '끄기'], save.opts['fx'] == false ? 1 : 0, note: '기술·상태 이상·능력 변화 효과'),
          if (save.count('exp-share') > 0)
            _choice('학습장치', 'expShare', const ['켜기', '끄기'], save.opts['expShare'] == false ? 1 : 0, note: '켜면 싸우지 않은 파티 포켓몬도 경험치를 절반 받는다'),
          const SizedBox(height: 6),
          const PText('대사창을 누르면 언제든 바로 넘어갑니다.', size: 10, color: PX.inkDim),
        ]),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          SizedBox(width: 130, child: PText(k, size: 11, color: PX.inkDim)),
          Expanded(child: PText(v, size: 12)),
        ]),
      );

  Widget _history() {
    final st = save.stats;
    int n(String k) => st[k] ?? 0;
    final q = n('q'), r = n('r');
    final start = save.startedAt == 0 ? null : DateTime.fromMillisecondsSinceEpoch(save.startedAt);
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _row('트레이너', save.name),
        if (start != null) _row('모험을 시작한 날', '${start.year}년 ${start.month}월 ${start.day}일'),
        _row('가진 돈', '₩${save.money}'),
        const SizedBox(height: 4),
        _row('푼 문제', '$q문제'),
        _row('맞힌 문제', '$r문제${q > 0 ? '  (정답률 ${(r * 100 / q).round()}%)' : ''}'),
        const SizedBox(height: 4),
        _row('포켓몬 도감', '본 포켓몬 ${save.seen.length} · 잡은 포켓몬 ${save.caught.length} / ${dex.mons.length}'),
        _row('잡은 횟수', '${n('catch')}번'),
        _row('해금한 전설', '${((save.opts['legends'] as List?) ?? const []).length}마리 (관장·챔피언을 이기면 해금)'),
        _row('데리고 있는 포켓몬', '${save.party.length + save.box.length}마리 (파티 ${save.party.length} · 박스 ${save.box.length})'),
        const SizedBox(height: 4),
        _row('승부에서 이김', '${n('win')}번 (트레이너 ${n('tw')}번)'),
        _row('승부에서 짐', '${n('lose')}번'),
      ]),
    );
  }

  Widget _account() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _row('계정', link.demo ? '체험 중 (저장되지 않습니다)' : (link.user?.email ?? '-')),
        _row('세이브', '구글 계정 하나에 하나 · 자동 저장'),
        const SizedBox(height: 10),
        if (link.loaded)
          PButton(link.demo ? '체험 끝내기' : '로그아웃', size: 12, onTap: () async {
            await save.flush();
            await link.signOut();
            widget.onBack();
          }),
      ]);
}
