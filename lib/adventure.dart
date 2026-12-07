// PokéStudy 모험하기: 학습·퀴즈 고르기 → 지역(PokéRogue 바이옴)마다 야생 포켓몬을 차례로 만남
import 'dart:math';
// 10번째마다 보스(드문 포켓몬), 이기면 다음 지역 고르기. 전멸하면 시작 메뉴로(잃는 것 없음)
// 화면: 왼쪽 = Daily Anatomy 문제 풀기 화면 그대로(PlayScreen, 시작 팝업도 앱 그대로) · 오른쪽 = 전투(480×270 판)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import 'battle.dart';
import 'battle_ui.dart';
import 'da_frame.dart';
import 'dex.dart';
import 'eggs.dart';
import 'engine.dart';
import 'fieldbag.dart';
import 'items.dart';
import 'link.dart';
import 'px.dart';
import 'save.dart';
import 'scenery.dart';
import 'trainers.dart';
import 'world.dart';

enum _Stage { pick, loading, map, battle, between, route, error }

class AdventureScene extends StatefulWidget {
  final void Function(String note) onExit; // 메뉴로 돌아갈 때 보여 줄 말
  final bool trainer; // true = 배틀하기(랜덤 트레이너), false = 모험하기(야생)
  const AdventureScene({super.key, required this.onExit, this.trainer = false});
  @override
  State<AdventureScene> createState() => _AdventureSceneState();
}

class _AdventureSceneState extends State<AdventureScene> {
  _Stage _stage = _Stage.pick;
  bool _legends = false; // 해금한 전설 창 (배틀하기 처음 화면)
  bool _study = false; // 지금 푸는 것이 학습인지 (Daily Anatomy 신호에서)
  Biome? _biome;
  int _wave = 0;
  int _wins = 0; // 배틀하기: 이번에 이긴 수
  Trainer? _lastTrainer;
  bool _bag = false; // 전투 사이 가방 열림
  String _bg = 'TOWN'; // 전투 배경 (지역)
  static const _trainerBgs = ['TOWN', 'PLAINS', 'GRASS', 'MEADOW', 'METROPOLIS', 'BEACH', 'FOREST', 'MOUNTAIN', 'DOJO'];
  BattleCtl? _ctl;
  String _msg = '';
  List<Biome> _routes = [];
  String? _err;
  final _frameKey = GlobalKey(); // Daily Anatomy 화면은 한 번 띄우면 계속 (다시 안 띄움)
  final _qWatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    daBridge.listen(_onDa);
    _syncLock();
    // 지난번에 게임 화면을 숨긴 채 나갔으면 새로 들어올 땐 보이게 (지역 고르기 등은 화면을 봐야 함) — 자동 사냥도 예전대로
    if (save.opts['gameHidden'] == true) {
      save.opts.remove('gameHidden');
      if (save.opts.containsKey('autoBeforeHide')) save.opts['auto'] = save.opts['autoBeforeHide'] == true;
      save.opts.remove('autoBeforeHide');
    }
  }

  /// Daily Anatomy에서 온 신호 (DATA.md)
  void _onDa(DaEvent e) {
    if (!mounted) return;
    switch (e.t) {
      case 'start':
        _study = e.study;
        _begin(e.qid);
      case 'graded':
        _study = e.study;
        _graded(e.qid, e.card, e.right, e.timed, e.study, e.type);
      case 'shown':
        _qDone = e.answered;
        _qWatch
          ..reset()
          ..start();
    }
  }

  /// 전투 중이거나 창이 떠 있으면 Daily Anatomy에서 답을 못 고르게
  void _syncLock() {
    final c = _ctl;
    final on = c == null || c.phase != Phase.question || _alert != null;
    daBridge.lock(on, c == null ? (_stage == _Stage.pick ? '' : '전투를 준비하고 있다…') : '전투가 진행 중이다! 끝나면 다음 문제로 넘어간다');
  }

  @override
  void dispose() {
    // 화면을 정리하는 중에 바로 알리면(다른 화면 setState) 그 뒤로 화면이 다시 그려지지 않아 게임이 멈췄음 → 정리 끝난 뒤에
    Future(save.changed);
    daBridge.unlisten(_onDa);
    daBridge.lock(false);
    _nextT?.cancel();
    _toastT?.cancel();
    _ctl?.dispose();
    super.dispose();
  }

  /// Daily Anatomy에서 학습·퀴즈를 풀기 시작하면 → 모험 시작 (이미 모험 중이면 그대로)
  Future<void> _begin(String qid) async {
    save.lastSet = qid;
    if (_stage != _Stage.pick) return;
    setState(() => _stage = _Stage.loading);
    try {
      await Future.wait([world.load(), loadEngine(), items.load()]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.error;
        _err = '$e';
      });
      return;
    }
    if (!mounted) return; // 준비 중에 나갔으면 (멈춤 방지)
    // 모험하기: 지도에서 가 본 지역 중 고르고 시작 (11/19 준호님). 배틀하기는 바로
    final last = (save.opts['region'] as num?)?.toInt();
    _biome = (!widget.trainer && last != null ? world.biomes[last] : null) ?? world.biomes[0];
    _wave = 0;
    _wins = 0;
    if (!widget.trainer) {
      setState(() => _stage = _Stage.map);
      _syncLock();
      return;
    }
    _encounter();
  }

  int get _avgLv {
    final alive = save.party.where((m) => m.hp > 0).toList();
    final l = alive.isEmpty ? save.party : alive;
    return (l.map((m) => m.lv).reduce((a, b) => a + b) / l.length).round();
  }

  void _encounter() {
    if (!mounted) return;
    _wave++;
    _bg = widget.trainer ? _trainerBgs[DateTime.now().microsecond % _trainerBgs.length] : _biome!.key;
    if (widget.trainer) {
      BattleCtl? made;
      for (var k = 0; k < 5 && made == null; k++) {
        final t = randomTrainer(save.party, streak: _wins);
        _lastTrainer = t;
        try {
          made = BattleCtl(party: save.party, foes: t.mons, wild: false, foeTrainer: t.name, prize: t.prize, foeImg: '${t.cls.img}', gifts: t.gifts);
        } catch (e) {
          debugPrint('trainer battle $e');
        }
      }
      if (made == null) return;
      final lt = _lastTrainer;
      if (lt != null && lt.special) _toast('${lt.cls.name == '챔피언' ? '👑' : '🏅'} ${josa(lt.name, '이', '가')} 나타났다!', sub: _wins > 0 ? '$_wins연승 중' : null, img: '${lt.cls.img}');
      _swapCtl(made);
      final c = made;
      c.addListener(_onBattle);
      c.onEnd = _onEnd;
      setState(() => _stage = _Stage.battle);
      _syncLock();
      return;
    }
    final boss = _wave % 10 == 0;
    // 해금한 전설이 있으면 가끔 그 전설 (아니면 지역 야생)
    // 엔진이 못 만드는 포켓몬이 나오면 다시 뽑음 (11/24: 예전엔 그대로 멈춰 지도·회색 화면)
    Mon? foe;
    BattleCtl? made;
    var isLegend = false;
    for (var k = 0; k < 5 && made == null; k++) {
      final lg = legendEncounter(save.opts, save.caught, _avgLv);
      isLegend = lg != null;
      foe = lg ?? world.wild(_biome!, _avgLv, boss: boss);
      try {
        made = BattleCtl(party: save.party, foes: [foe]);
      } catch (e) {
        debugPrint('wild battle $e');
      }
    }
    if (made == null || foe == null) return;
    // 게임 화면을 숨겨 두었을 때 가운데에 가벼운 알림 (11/27 준호님)
    if (isLegend) {
      _toast('🌟 전설의 포켓몬이 나타났다!', mon: foe, sub: '${foe.species.name}  Lv.${foe.lv}');
    } else if (foe.shiny || _wanted.contains(foe.sp)) {
      // 이로치·찾던 포켓몬은 아래 _WantAlert 창(가운데, 직접 잡기/자동 사냥 계속)이 뜸 — 숨겨도 보임
    } else if (boss) {
      _toast('⚔️ ${_biome!.name}의 주인이 나타났다!', mon: foe, sub: '${foe.species.name}  Lv.${foe.lv}');
    }
    _swapCtl(made);
    final c = made;
    // 자동 사냥 중 찾던 포켓몬(save.opts.want)이나 이로치면 멈추고 학습 화면에 묻기 (11/23 준호님)
    _alert = null;
    if (save.opts['auto'] == true && (_wanted.contains(foe.sp) || foe.shiny)) {
      c.hold = true;
      _alert = foe;
    }
    c.addListener(_onBattle);
    c.onEnd = _onEnd;
    setState(() => _stage = _Stage.battle);
    _syncLock();
  }

  Phase? _lastPhase;
  void _onBattle() {
    final ph = _ctl!.phase;
    if (ph != _lastPhase) {
      if (ph == Phase.question) {
        _qWatch
          ..reset()
          ..start();
      }
      _lastPhase = ph;
      _syncLock(); // 문제 화면 잠금 풀기·잠그기
    }
  }

  bool _qDone = false; // 지금 화면의 문제를 이미 풀었음 (다음 문제로 넘기기 전 — 게이지 안 보임)
  void _graded(String qid, String cardId, bool right, bool timed, bool study, String type) {
    final c = _ctl;
    if (c == null || c.phase != Phase.question) return;
    _qDone = true;
    save.stats['q'] = (save.stats['q'] ?? 0) + 1;
    if (right) save.stats['r'] = (save.stats['r'] ?? 0) + 1;
    // 기록은 Daily Anatomy가 저장함. 학습은 배우는 과정이라 맞든 틀리든 한 문제 = 내 한 턴 (준호님 11/18)
    c.answered(study || right, ms: _qWatch.elapsedMilliseconds, timed: timed && !study, bonus: type == 'rtype' ? 1.5 : 1);
  }

  String get _home => widget.trainer ? '배틀' : '모험';

  // 이기거나 잡거나 도망친 뒤에는 고르는 창 없이 대사만 잠깐 보이고 다음 전투로 (준호님 11/18 — 그만두기는 아래 버튼으로)
  Timer? _nextT;
  Mon? _legend; // 방금 해금한 전설 (도감 창)
  void _goNext() {
    _nextT?.cancel();
    final auto = save.opts['auto'] == true;
    // 전설 해금 창은 눌러서 닫거나 6초 · 자동 사냥은 결과만 잠깐 · 보통 1.4초 · 보스를 깨도 기다리지 않음 (11/26 준호님)
    final ms = _legend != null ? 6000 : _msg.contains('알을 받았다') ? 2600 : auto ? (_msg.contains('캄캄') ? 3500 : 0) : 1400; // 전멸 문구는 3.5초 보여 줌 (11/23) // 자동 사냥: 사이 화면 없이 바로 다음
    _nextT = Timer(Duration(milliseconds: ms), () {
      if (!mounted || _stage != _Stage.between) return;
      _legend = null;
      _encounter();
    });
  }

  /// 새 전투로 바꿈 — 예전 전투는 화면이 새 것으로 바뀐 뒤에 정리 (먼저 버리면 그 사이 화면이 깨짐)
  void _swapCtl(BattleCtl c) {
    final old = _ctl;
    _ctl = c;
    if (old != null && old != c) {
      old.removeListener(_onBattle);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  void _closeLegend() {
    _nextT?.cancel();
    setState(() => _legend = null);
    if (_stage == _Stage.between) _encounter();
  }

  // 자동 사냥: 보스 뒤 길 고르기도 저절로 (아무 길이나)
  void _autoRoute() {
    if (save.opts['auto'] != true || _stage != _Stage.route || _routes.isEmpty) return;
    _nextT?.cancel();
    _nextT = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted || _stage != _Stage.route || save.opts['auto'] != true) return;
      _biome = _routes[Random().nextInt(_routes.length)];
      _visit(_biome!);
      save.changed();
      _wave = 0;
      _encounter();
    });
  }

  // ───────── 지도: 가 본 지역 (save.opts.visited) ─────────
  Set<int> get _visited => {
        0,
        if (save.opts['region'] is num) (save.opts['region'] as num).toInt(),
        for (final x in (save.opts['visited'] as List? ?? const [])) (x as num).toInt(),
      };

  void _visit(Biome b) {
    save.opts['region'] = b.id;
    final v = _visited..add(b.id);
    save.opts['visited'] = v.toList()..sort();
  }

  // 지도는 켜고 끄는 창 (하던 전투·진행은 그대로). 다른 지역을 눌렀을 때만 그 지역으로 (11/19 준호님)
  bool _mapOpen = false;
  bool _wantOpen = false; // 찾는 포켓몬 고르기 창
  Mon? _alert; // 나타난 찾던 포켓몬 (학습 화면 위 창)
  List<int> get _wanted => [for (final x in (save.opts['want'] as List? ?? const [])) (x as num).toInt()];

  void _alertPick(bool keepAuto) {
    final c = _ctl;
    setState(() {
      _alert = null;
      if (!keepAuto) {
        save.opts['auto'] = false;
        save.changed();
        if (_hidden) _setHidden(false, keepAuto: true); // 직접 싸우려면 게임 화면이 보여야 함
      }
    });
    if (c != null) {
      c.hold = false;
      c.autoChanged();
    }
    _syncLock();
  }
  void _openMap() => setState(() => _mapOpen = !_mapOpen);

  void _pickRegion(Biome b) {
    final wasMap = _stage == _Stage.map;
    setState(() => _mapOpen = false);
    if (!wasMap && b.id == _biome?.id) return; // 지금 지역 = 그냥 닫기
    _nextT?.cancel();
    _biome = b;
    _visit(b);
    save.changed();
    _wave = 0;
    _encounter();
  }

  void _quit() {
    final c = _ctl;
    // 트레이너와 싸우는 도중에 그만두면 진 것과 같음 (원작: 승부에서 도망칠 수 없음)
    if (widget.trainer && _stage == _Stage.battle && c != null && c.result == null) {
      final lost = loseMoney(save.party, save.money);
      save.money -= lost;
      save.changed();
      widget.onExit('${josa(save.name, '은', '는')} 승부를 포기했다…${lost > 0 ? '\n상대에게 ₩$lost을 건넸다…' : ''}');
      return;
    }
    save.changed();
    widget.onExit('${josa(save.name, '은', '는')} $_home에서 돌아왔다!\n포켓몬들이 모두 건강해졌다!');
  }

  void _onEnd() {
    final r = _ctl!.result;
    if (r == 'lose') {
      // 자동 사냥 중 전멸 = 모두 회복하고 그 모드를 처음부터 바로 다시 (11/19 준호님)
      if (save.opts['auto'] == true) {
        final lost = _ctl!.lostMoney;
        save.healAll();
        save.changed();
        _biome = world.biomes[0];
        if (!widget.trainer) save.opts.remove('region');
        _wave = 0;
        _wins = 0;
        setState(() {
          _msg = widget.trainer
              ? '${save.name}의 눈앞이 캄캄해졌다…${lost > 0 ? '\n상대에게 ₩$lost을 지불했다…' : ''}\n포켓몬들이 모두 건강해졌다! 0연승부터 다시!'
              : '${save.name}의 눈앞이 캄캄해졌다…\n포켓몬들이 모두 건강해졌다! 처음부터 다시 간다!';
          _stage = _Stage.between;
          _goNext();
        });
        _syncLock();
        return;
      }
      save.changed();
      widget.onExit('${josa(save.name, '은', '는')} 서둘러 포켓몬센터로 돌아왔다…\n포켓몬들이 모두 건강해졌다!');
      return;
    }
    if (widget.trainer) {
      _wins++;
      save.stats['tw'] = (save.stats['tw'] ?? 0) + 1;
      // 관장·챔피언을 이기면 전설 해금 점수
      var legendMsg = '';
      final t = _lastTrainer;
      // 관장을 이기면 알, 챔피언을 이기면 엄청 희귀한 알 (11/24 준호님)
      var eggMsg = '';
      if (t != null && t.special) {
        final e = giveEgg(null, rank: t.cls.name == '챔피언' ? 3 : 0);
        if (e != null) eggMsg = '${eggRankName[(e['k'] as num).toInt()]}을 받았다! (산책하기에서 공부하면 깨어난다)';
      }
      if (t != null && t.special) {
        final got = addLegendPoints(save.opts, save.stats, t.cls.name == '챔피언' ? 3 : 1);
        if (got.isNotEmpty) {
          legendMsg = '전설의 포켓몬 ${josa(dex.sp(got.first).name, '의', '의')} 기척이 느껴진다…!\n모험하기에서 만날 수 있을지도 모른다.';
          _legend = Mon.create(got.first, 50, shiny: false); // 그림·도감 설명 보여 주기 (11/19 준호님)
        }
        _toast('🎉 ${josa(t.name, '을', '를')} 이겼다!', sub: eggMsg.isEmpty ? null : eggMsg.split(' (').first, img: '${t.cls.img}');
        if (got.isNotEmpty) _toast('🔓 전설의 포켓몬 해금!', mon: _legend, sub: '${dex.sp(got.first).name} — 모험하기에서 만날 수 있다');
        save.changed();
        save.flush(); // 전설 포인트는 바로 저장
      }
      setState(() {
        _msg = legendMsg.isNotEmpty ? legendMsg : '$_wins연승 중이다!\n다음 상대를 찾고 있다…';
        if (eggMsg.isNotEmpty) _msg = '$eggMsg\n$_msg';
        _stage = _Stage.between;
        _goNext();
      });
      _syncLock();
      return;
    }
    // 도망친 전투는 세지 않음 (도망만 해서 보스까지 가지 못하게, 준호님 11/18)
    if (r == 'run' && !widget.trainer && _wave > 0) _wave--;
    final cleared = _wave % 10 == 0 && (r == 'win' || r == 'caught'); // 보스를 잡아도 깬 것 (11/23 준호님: 평원 깼는데 안 열림)
    // 11/24 준호님: 모험 보스는 알을 안 줌 — 알은 배틀하기에서 관장(알)·챔피언(엄청 희귀한 알)을 이기면
    setState(() {
      if (cleared) {
        // 지역은 옮기지 않음 — 이어진 지역이 지도에 열리고, 같은 지역에서 계속 (11/19 준호님: 옮기고 싶을 때만 지도로)
        final had = _visited;
        final neu = [for (final b in world.biomes.values) if (b.hasMons && !had.contains(b.id) && _biome!.links.any((l) => l[0] == b.id)) b];
        final v = had..addAll(neu.map((b) => b.id));
        save.opts['visited'] = v.toList()..sort();
        save.changed();
        final head = '${_biome!.name}의 주인을 ${r == 'caught' ? '잡았다' : '쓰러뜨렸다'}!';
        _msg = neu.isEmpty ? head : '$head\n새 지역이 지도에 열렸다: ${neu.map((b) => b.name).join(', ')}';
        if (neu.isNotEmpty) _toast('🗺 새 지역이 열렸다!', sub: neu.map((b) => b.name).join(', '));
        _stage = _Stage.between;
        _goNext();
      } else {
        _msg = switch (r) {
          'caught' => '${josa(_ctl!.caughtMon?.name ?? '', '을', '를')} 잡았다!',
          'run' => '무사히 도망쳤다!',
          _ => '승부에서 이겼다!',
        };
        _stage = _Stage.between;
        _goNext();
      }
    });
    _syncLock();
  }

  String get _place => widget.trainer
      ? (_stage == _Stage.battle && _ctl != null ? 'VS ${_ctl!.foeTrainer} · $_wins연승' : '배틀 · $_wins연승')
      : '${_biome?.name ?? ''} - $_wave';

  @override
  Widget build(BuildContext context) {
    // 가운데 희미한 선을 끌어 공부·게임 칸 너비를 바꿈 (11/19 준호님, 기기마다 save.opts.split — 왼쪽 비율)
    // 끝까지(게임 칸이 아주 작게) 끌고 놓으면 게임 화면 숨김 — 문제만 보며 풀고 게임은 자동 사냥으로 계속 (11/24 준호님)
    return LayoutBuilder(builder: (context, box) {
    final hidden = _hidden;
    final split = ((save.opts['split'] as num?)?.toDouble() ?? .5).clamp(.3, .9);
    final lw = hidden ? box.maxWidth - _Splitter.hiddenWidth : box.maxWidth * split;
    // 찾던 포켓몬·이로치 창은 화면 전체를 덮음 — 두 버튼 말고는 아무 데도 안 눌림 (11/24 준호님)
    return Stack(children: [Positioned.fill(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 왼쪽: Daily Anatomy 문제 풀기 화면 그대로, 살짝 줄여서 베이지 바탕 안에 창처럼 (화면 전체가 게임처럼 보이게)
      SizedBox(
        width: lw,
        child: Container(
          color: GameStage.outside,
          padding: const EdgeInsets.fromLTRB(22, 6, 10, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // 문제 위 타이머 게이지 (빨리 맞힐수록 센 공격, 11/19 준호님)
          SizedBox(
            height: 30,
            child: Row(children: [
              Expanded(child: _ctl == null ? const SizedBox() : _SpeedGauge(ctl: _ctl!, watch: _qWatch, study: _study, done: () => _qDone)),
              const SizedBox(width: 10),
              const _SaveNow(), // 푸는 중에도 바로 저장 (11/23 준호님)
            ]),
          ),
          const SizedBox(height: 4),
          Expanded(child: Stack(children: [Positioned.fill(child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD9CDB4), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 18, offset: Offset(0, 6))],
            ),
            // Daily Anatomy 사이트를 그대로 띄움 (공부·기록은 Daily Anatomy가, 게임은 신호만 받음 — DATA.md)
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: DaFrame(key: _frameKey)),
          )),
          ])),
          ]),
        ),
      ),
      _Splitter(
        hidden: hidden,
        onShow: () => _setHidden(false),
        onDrag: (dx) {
          if (hidden) {
            if (dx < -1) _setHidden(false);
            return;
          }
          setState(() => save.opts['split'] = ((lw + dx) / box.maxWidth).clamp(.3, .9));
        },
        onEnd: () {
          // 게임 칸을 끝까지 줄였으면 숨김 (다시 보이면 예전 너비 .75)
          if (!hidden && ((save.opts['split'] as num?)?.toDouble() ?? .5) >= .86) {
            save.opts['split'] = .75;
            _setHidden(true);
          }
          save.changed();
        },
        onReset: () => setState(() {
          save.opts.remove('split');
          if (hidden) _setHidden(false);
          save.changed();
        }),
      ),
      // 오른쪽: 전투 (숨겨도 화면 밖에서 그대로 돌아감 — 자동 사냥으로 진행)
      _gamePane(hidden, Column(children: [
          Expanded(child: GameStage(
              child: Stack(children: [
            Positioned.fill(child: _rightView()),
            if (_wantOpen)
              Positioned.fill(child: _WantPanel(onClose: () => setState(() => _wantOpen = false))),
            if (_mapOpen && _stage != _Stage.map)
              Positioned.fill(
                child: _RegionMap(
                  visited: _visited,
                  current: _biome?.id ?? 0,
                  onPick: _pickRegion,
                  onClose: () => setState(() => _mapOpen = false),
                ),
              ),
          ]))),
          Container(
            color: GameStage.outside,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              Expanded(child: PText(_place, size: 12, color: PX.inkDim, shadow: null)),
              if (widget.trainer) ...[
                PText('전설 포인트 ${save.stats['lp'] ?? 0}/3 · 해금 ${unlockedLegends(save.opts).length}', size: 12, color: const Color(0xFFB8860B), shadow: null),
                const SizedBox(width: 12),
              ],
              // 지도 버튼은 모험 중 늘 같은 자리 (깜빡이지 않게)
              if (!widget.trainer) ...[
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      if (_stage != _Stage.map && _stage != _Stage.loading) _openMap();
                    },
                    child: PText(_mapOpen ? '🗺 지도 닫기' : '🗺 지도', size: 13, bold: true, color: _stage == _Stage.map ? PX.inkDim : PX.blue, shadow: null),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              if (!widget.trainer) ...[
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => setState(() => _wantOpen = !_wantOpen),
                    child: PText('🔍 찾는 포켓몬${_wanted.isEmpty ? '' : ' ${_wanted.length}'}', size: 13, bold: true, color: PX.blue, shadow: null),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              _AutoSwitch(onChanged: () {
                _ctl?.autoChanged();
                setState(() {});
                _autoRoute();
              }),
              const SizedBox(width: 10),
              TextButton(
                onPressed: _quit,
                child: PText('$_home 그만두기', size: 12, color: PX.frame, shadow: null),
              ),
            ]),
          ),
        ])),
    ])),
      if (_toasts.isNotEmpty && _alert == null) Positioned.fill(child: IgnorePointer(child: _HiddenToast(key: ValueKey(_toastN), t: _toasts.first))),
      if (_alert != null) Positioned.fill(child: FrameCover(child: _WantAlert(mon: _alert!, onPick: _alertPick))),
    ]);
    });
  }

  /// 게임 화면 숨김 (기기마다 아님 — 세이브 opts, 11/24)
  bool get _hidden => save.opts['gameHidden'] == true;

  // ───────── 숨겨 둔 동안 큰 일(관장·챔피언·이로치·전설·해금·새 지역)은 가운데에 잠깐 알림 (11/27 준호님) ─────────
  final List<_ToastData> _toasts = [];
  int _toastN = 0;
  Timer? _toastT;
  void _toast(String head, {String? sub, Mon? mon, String? img}) {
    if (!_hidden || !mounted) return;
    _toasts.add(_ToastData(head, sub, mon, img));
    if (_toasts.length == 1) _showToast();
  }

  void _showToast() {
    _toastT?.cancel();
    if (_toasts.isEmpty) return;
    setState(() => _toastN++);
    _toastT = Timer(const Duration(milliseconds: 2800), () {
      if (!mounted) return;
      setState(() => _toasts.removeAt(0));
      _showToast();
    });
  }

  /// 숨기면 자동 사냥을 켜서 게임이 저절로 진행 (숨기기 전 자동 사냥 상태는 기억했다가 다시 보일 때 되돌림)
  void _setHidden(bool on, {bool keepAuto = false}) {
    setState(() {
      if (on) {
        save.opts['gameHidden'] = true;
        save.opts['autoBeforeHide'] = save.opts['auto'] == true;
        save.opts['auto'] = true;
      } else {
        _toasts.clear();
        _toastT?.cancel();
        save.opts.remove('gameHidden');
        if (!keepAuto && save.opts.containsKey('autoBeforeHide')) save.opts['auto'] = save.opts['autoBeforeHide'] == true;
        save.opts.remove('autoBeforeHide');
      }
      save.changed();
    });
    _ctl?.autoChanged();
    _autoRoute();
  }

  /// 오른쪽 게임 칸: 숨기면 화면 밖에서 그리지 않고 그대로 돌아감 (상태 유지)
  Widget _gamePane(bool hidden, Widget child) => hidden
      ? SizedBox(
          width: 0,
          child: OverflowBox(
            minWidth: 480,
            maxWidth: 480,
            alignment: Alignment.centerLeft,
            child: Offstage(child: child),
          ),
        )
      : Expanded(child: child);

  Widget _rightView() {
    switch (_stage) {
      case _Stage.pick:
        return Stack(children: [
          const Positioned.fill(child: FieldBg()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: PMessage(
              widget.trainer
                  ? '왼쪽 Daily Anatomy에서 학습·퀴즈를 골라 풀기 시작하면 배틀이 시작된다!\n문제 하나 = 전투 한 턴!'
                  : '왼쪽 Daily Anatomy에서 학습·퀴즈를 골라 풀기 시작하면 모험을 떠난다!\n문제 하나를 풀 때마다 전투가 한 턴 진행된다.',
              trailing: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.trainer) ...[PButton('해금한 전설', size: 12, onTap: () => setState(() => _legends = true)), const SizedBox(width: 4)],
                    PButton('돌아가기', size: 12, onTap: () => widget.onExit('')),
                  ]),
                ),
              ),
            ),
          ),
          if (_legends) Positioned.fill(child: _LegendBoard(onClose: () => setState(() => _legends = false))),
        ]);
      case _Stage.loading:
        return Stack(children: [
          const Positioned.fill(child: FieldBg()),
          Center(child: PWindow(child: PText('$_home을 준비하고 있다…', size: 14))),
        ]);
      case _Stage.error:
        return Stack(children: [
          const Positioned.fill(child: FieldBg()),
          Center(
            child: PWindow(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                PText(_err ?? '문제가 발생했습니다', size: 13),
                const SizedBox(height: 8),
                PButton('돌아가기', onTap: () => widget.onExit('')),
              ]),
            ),
          ),
        ]);
      case _Stage.battle:
        final sp = widget.trainer && _lastTrainer?.special == true ? _lastTrainer!.cls.name : null;
        final c = _ctl;
        if (c == null) return BattleBg(_bg);
        return BattleView(ctl: c, place: _place, bg: _bg, badge: sp);
      case _Stage.map:
        return _RegionMap(visited: _visited, current: _biome?.id ?? 0, onPick: _pickRegion);
      // 전투 사이(이김·잡음·도망·보스): 지도 대신 그 자리 풍경 + 대사 (11/24 준호님: 보스 깰 때마다 지도 뜨지 않게 — 지도는 원할 때 🗺 버튼으로)
      case _Stage.between:
      case _Stage.route:
        final lead = save.party.first;
        return Stack(children: [
          Positioned.fill(child: BattleBg(_bg)),
          Positioned(
            right: 6,
            top: 4,
            child: PText(_place, size: 15, bold: true, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
          ),
          Positioned(left: 40, bottom: 70, child: MonSprite(lead.sp, size: 110, shiny: lead.shiny)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: PMessage(
              _msg,
              key: ValueKey(_msg),
              trailing: _stage != _Stage.route
                  ? null
                  : PWindow(
                padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
                child: PMenu(
                        items: [for (final b in _routes) b.name],
                        size: _routes.length > 2 ? 11 : 13,
                        gap: _routes.length > 2 ? 0 : 3,
                        onPick: (i) {
                          _biome = _routes[i];
                          _visit(_biome!);
                          save.changed();
                          _wave = 0;
                          _encounter();
                        },
                      ),
              ),
            ),
          ),
          Positioned(
            right: 6,
            top: 26,
            child: PWindow(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final m in save.party)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 62, child: PText(m.name, size: 9, maxLines: 1)),
                      PText('Lv.${m.lv} ', size: 9),
                      HpBar(hp: m.hp, max: m.maxHp, width: 50),
                    ]),
                  ),
              ]),
            ),
          ),
          // 전투 사이 가방 (상처약 등, 턴 없음)
          if (_bag) Positioned.fill(child: FieldBag(onClose: () => setState(() => _bag = false))),
          if (_legend != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closeLegend,
                child: DexEntry(mon: _legend!, head: '전설의 포켓몬 해금!', tag: '모험하기에서 만날 수 있다'),
              ),
            ),
        ]);
    }
  }
}

/// 해금한 전설의 포켓몬 (배틀하기에서 관장 1점 · 챔피언 3점, 3점마다 하나)
class _LegendBoard extends StatefulWidget {
  final VoidCallback onClose;
  const _LegendBoard({required this.onClose});
  @override
  State<_LegendBoard> createState() => _LegendBoardState();
}

class _LegendBoardState extends State<_LegendBoard> {
  Mon? _show;
  @override
  Widget build(BuildContext context) {
    final ids = unlockedLegends(save.opts);
    if (_show != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _show = null),
        child: DexEntry(mon: _show!, head: '해금한 전설의 포켓몬', tag: save.caught.contains(_show!.sp) ? '잡았다!' : '모험하기에서 만날 수 있다'),
      );
    }
    return Container(
      color: const Color(0xCC2E3A4E),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: PWindow(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const PText('해금한 전설의 포켓몬', size: 13, bold: true, color: PX.frame),
            const SizedBox(width: 10),
            PText('전설 포인트 ${save.stats['lp'] ?? 0}/3 (관장 1점 · 챔피언 3점)', size: 11, color: const Color(0xFFB8860B)),
            const Spacer(),
            PButton('닫기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onClose),
          ]),
          const SizedBox(height: 6),
          Expanded(
            child: ids.isEmpty
                ? const Center(
                    child: PText('아직 해금한 전설의 포켓몬이 없다.\n배틀하기에서 관장·챔피언을 이겨 포인트 3점을 모으자!', size: 12, color: PX.inkDim, align: TextAlign.center))
                : SingleChildScrollView(
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final id in ids)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => setState(() => _show = Mon.create(id, 50, shiny: false)),
                            child: Container(
                              width: 86,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4F8FB),
                                border: Border.all(color: save.caught.contains(id) ? PX.gold : const Color(0xFFC9D6E2), width: 1.5),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Column(children: [
                                MonSprite(id, size: 56),
                                PText(dex.sp(id).name, size: 10, bold: true, maxLines: 1),
                                PText(save.caught.contains(id) ? '잡았다' : '아직 못 잡음', size: 9, color: save.caught.contains(id) ? PX.gold : PX.inkDim),
                              ]),
                            ),
                          ),
                        ),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// 자동 사냥 스위치 (전투 화면 아래 줄). 켜면 문제를 맞힐 때마다 AI가 알아서 싸움 — 다른 표시 없음 (준호님 11/18)
class _AutoSwitch extends StatelessWidget {
  final VoidCallback onChanged;
  const _AutoSwitch({required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final on = save.opts['auto'] == true;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          save.opts['auto'] = !on;
          save.changed();
          onChanged();
        },
        // 눈에 잘 띄게: 테두리 있는 칸 + 굵은 글씨 (11/19 준호님 — 안 보였음)
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFE3F6EA) : Colors.white,
            border: Border.all(color: on ? const Color(0xFF2FB36B) : PX.frame, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
          PText(on ? '자동 사냥 켜짐' : '자동 사냥', size: 14, bold: true, color: on ? const Color(0xFF1E8A50) : PX.ink, shadow: null),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 34,
            height: 18,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: on ? const Color(0xFF2FB36B) : const Color(0xFFCFC6B6),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Container(width: 14, height: 14, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
          ),
        ]),
        ),
      ),
    );
  }
}


/// 문제 위 타이머 게이지: 0~3초 '강한 공격!' · 3~12초 '중간 공격' · 그 뒤 '약한 공격' (battle.speedMul과 같은 기준)
class _SpeedGauge extends StatefulWidget {
  final BattleCtl ctl;
  final Stopwatch watch;
  final bool study;
  final bool Function() done;
  const _SpeedGauge({required this.ctl, required this.watch, required this.study, required this.done});
  @override
  State<_SpeedGauge> createState() => _SpeedGaugeState();
}

class _SpeedGaugeState extends State<_SpeedGauge> with SingleTickerProviderStateMixin {
  late final Ticker _tk = createTicker((_) {
    if (mounted) setState(() {});
  });
  @override
  void initState() {
    super.initState();
    _tk.start();
  }

  @override
  void dispose() {
    _tk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.ctl.phase == Phase.question;
    final on = q && !widget.study && !widget.done();
    if (!on) {
      return Align(
        alignment: Alignment.centerLeft,
        child: PText(
            widget.study
                ? '학습: 한 문제를 넘길 때마다 한 턴'
                : !q
                    ? '전투가 진행 중이다…'
                    : '다음 문제로 넘어가면 시간을 잰다',
            size: 12,
            color: PX.inkDim,
            shadow: null),
      );
    }
    final ms = widget.watch.elapsedMilliseconds;
    final (label, col, frac) = ms < 3000
        ? ('지금 맞히면 강한 공격! ×1.2', const Color(0xFFE5533D), 1 - ms / 3000)
        : ms < 12000
            ? ('지금 맞히면 중간 공격 ×1.0', const Color(0xFFE8A93A), 1 - (ms - 3000) / 9000)
            : ('지금 맞히면 약한 공격 ×0.8', const Color(0xFF8A94A6), 0.0);
    return Row(children: [
      SizedBox(width: 210, child: PText(label, size: 13, bold: true, color: col, shadow: null)),
      Expanded(
        child: Container(
          height: 12,
          decoration: BoxDecoration(color: const Color(0xFFE6DFCF), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFCFC3A8))),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: frac.clamp(0.0, 1.0).toDouble(),
            heightFactor: 1,
            child: Container(decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(6))),
          ),
        ),
      ),
    ]);
  }
}


/// 공부·게임 사이 희미한 세로선 (끌어서 너비 조절, 두 번 누르면 반반)
class _Splitter extends StatefulWidget {
  final void Function(double dx) onDrag;
  final VoidCallback onEnd, onReset;
  final bool hidden; // 게임 화면을 숨겼으면 오른쪽 끝에 [게임 보기] 띠
  final VoidCallback? onShow;
  static const hiddenWidth = 30.0;
  const _Splitter({required this.onDrag, required this.onEnd, required this.onReset, this.hidden = false, this.onShow});
  @override
  State<_Splitter> createState() => _SplitterState();
}

class _SplitterState extends State<_Splitter> {
  bool _hot = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: widget.hidden ? SystemMouseCursors.click : SystemMouseCursors.resizeColumn,
        onEnter: (_) { if (mounted) setState(() => _hot = true); },
        onExit: (_) { if (mounted) setState(() => _hot = false); },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => setState(() => _hot = true),
          onHorizontalDragUpdate: (d) => widget.onDrag(d.delta.dx),
          onHorizontalDragEnd: (_) {
            setState(() => _hot = false);
            widget.onEnd();
          },
          onDoubleTap: widget.onReset,
          onTap: widget.hidden ? widget.onShow : null,
          child: widget.hidden
              ? Tooltip(
                  message: '게임 화면 보기 (숨긴 동안 자동 사냥으로 진행 중)',
                  child: Container(
                    width: _Splitter.hiddenWidth,
                    color: _hot ? const Color(0xFFEDE3CC) : GameStage.outside,
                    alignment: Alignment.center,
                    child: const RotatedBox(
                      quarterTurns: 1,
                      child: PText('◀ 게임 보기 · 자동 진행 중', size: 11, bold: true, color: PX.blue, shadow: null),
                    ),
                  ),
                )
              : Container(
            width: 12,
            color: GameStage.outside,
            alignment: Alignment.center,
            child: Container(
              width: _hot ? 3 : 1.5,
              margin: const EdgeInsets.symmetric(vertical: 40),
              decoration: BoxDecoration(
                color: _hot ? PX.blue.withValues(alpha: .7) : const Color(0x33000000),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      );
}


/// 모험 지도: 가 본 지역은 그 지역 풍경·이름·흔한 포켓몬, 안 가 본 곳은 ??? (보스를 이겨 새 지역에 가면 열림)
class _RegionMap extends StatefulWidget {
  final Set<int> visited;
  final int current;
  final void Function(Biome) onPick;
  final VoidCallback? onClose; // 모험 중에 연 지도 (닫으면 하던 그대로)
  const _RegionMap({required this.visited, required this.current, required this.onPick, this.onClose});
  @override
  State<_RegionMap> createState() => _RegionMapState();
}

class _RegionMapState extends State<_RegionMap> {
  Biome? _info; // '출현' 목록을 연 지역 (11/20 준호님)
  Biome? _sel; // 누른 지역 (11/23: 길로 이어진 지도 — 누르면 아래 버튼으로 가기·출현)

  @override
  Widget build(BuildContext context) {
    final all = [for (final b in world.biomes.values) if (b.hasMons) b];
    final open = all.where((b) => widget.visited.contains(b.id)).length;
    final sel = _sel;
    final cur = world.biomes[widget.current];
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      Positioned(
        left: 6,
        right: 6,
        top: 4,
        height: 20,
        child: Row(children: [
          if (sel == null) ...[
            PText(widget.onClose != null ? '갈 지역을 누른다' : '어디로 모험을 떠날까?', size: 13, bold: true, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
            const Spacer(),
            PText('가 본 지역 $open / ${all.length}', size: 10, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
          ] else ...[
            PText(sel.name, size: 13, bold: true, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
            const SizedBox(width: 6),
            PText('Lv ${world.lvRange(sel)[0]}~${world.lvRange(sel)[1]}', size: 10, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
            const Spacer(),
            PButton('출현 포켓몬', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: () => setState(() => _info = sel)),
            const SizedBox(width: 4),
            PButton(sel.id == widget.current && widget.onClose != null ? '지금 여기' : '여기로 가기',
                size: 10,
                padding: const EdgeInsets.fromLTRB(6, 1, 6, 1),
                selected: true,
                onTap: sel.id == widget.current && widget.onClose != null ? null : () => widget.onPick(sel)),
          ],
          if (widget.onClose != null) ...[const SizedBox(width: 4), PButton('닫기', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: widget.onClose)],
        ]),
      ),
      Positioned(
        left: 6,
        right: 6,
        top: 26,
        bottom: 4,
        child: PWindow(
          padding: const EdgeInsets.all(3),
          child: LayoutBuilder(builder: (c, box) => _graph(all, box.maxWidth, box.maxHeight, cur)),
        ),
      ),
      if (_info != null)
        Positioned(
          left: 6,
          right: 6,
          top: 26,
          bottom: 4,
          child: _SpawnList(biome: _info!, onClose: () => setState(() => _info = null)),
        ),
    ]);
  }

  static const _nw = 58.0, _nh = 21.0;

  /// 이어진 지역 (양쪽 방향)
  bool _linked(Biome a, Biome b) => a.links.any((l) => l[0] == b.id) || b.links.any((l) => l[0] == a.id);

  Widget _graph(List<Biome> all, double w, double h, Biome? cur) {
    // 마을에서 걸음 수(=레벨 단계)마다 한 줄 (왼쪽 → 오른쪽), 줄 안 순서는 앞 줄의 이어진 지역 가까이 (무게중심)
    final cols = <int, List<Biome>>{};
    for (final b in all) {
      (cols[world.depthOf(b)] ??= []).add(b);
    }
    final ds = cols.keys.toList()..sort();
    final pos = <int, Offset>{};
    final nCol = ds.length;
    for (var ci = 0; ci < nCol; ci++) {
      final col = cols[ds[ci]]!;
      if (ci > 0) {
        double key(Biome b) {
          final ys = [for (final p in cols[ds[ci - 1]]!) if (_linked(p, b) && pos[p.id] != null) pos[p.id]!.dy];
          return ys.isEmpty ? 1e9 + b.id : ys.reduce((a, c) => a + c) / ys.length + b.id * 1e-3;
        }
        col.sort((a, b) => key(a).compareTo(key(b)));
      } else {
        col.sort((a, b) => a.id - b.id);
      }
      final x = nCol == 1 ? w / 2 : _nw / 2 + ci * (w - _nw) / (nCol - 1);
      final gap = (h - col.length * _nh) / (col.length + 1);
      for (var i = 0; i < col.length; i++) {
        pos[col[i].id] = Offset(x, gap * (i + 1) + _nh * i + _nh / 2);
      }
    }
    final edges = <(Offset, Offset, bool)>[];
    final seen = <String>{};
    for (final b in all) {
      for (final l in b.links) {
        final t = world.biomes[l[0]];
        if (t == null || !pos.containsKey(t.id) || !pos.containsKey(b.id)) continue;
        final k = b.id < t.id ? '${b.id}-${t.id}' : '${t.id}-${b.id}';
        if (!seen.add(k)) continue;
        if (!widget.visited.contains(b.id) && !widget.visited.contains(t.id)) continue; // 둘 다 안 열린 곳 사이 길은 안 그림 (지저분해서)
        edges.add((pos[b.id]!, pos[t.id]!, widget.visited.contains(b.id) && widget.visited.contains(t.id)));
      }
    }
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: CustomPaint(painter: _RoadPainter(edges))),
      // 가 본 지역 + 거기서 바로 이어진 지역(???)만 보임 — 더 먼 곳은 가면서 드러남
      for (final b in all)
        if (widget.visited.contains(b.id) || all.any((v) => widget.visited.contains(v.id) && _linked(v, b)))
          Positioned(left: pos[b.id]!.dx - _nw / 2, top: pos[b.id]!.dy - _nh / 2, child: _node(b)),
    ]);
  }

  Widget _node(Biome b) {
    final ok = widget.visited.contains(b.id);
    final cur = b.id == widget.current;
    final sel = _sel?.id == b.id;
    final r = world.lvRange(b);
    final box = Container(
      width: _nw,
      height: _nh,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: !ok ? const Color(0xFFD5D9E0) : (cur ? const Color(0xFFFFF1C9) : PX.fill),
        border: Border.all(color: sel ? PX.blue : (cur ? PX.gold : (ok ? PX.frame : const Color(0xFFA3ABB8))), width: sel || cur ? 2 : 1.2),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (!ok) const Padding(padding: EdgeInsets.only(right: 1), child: Icon(Icons.lock, size: 7, color: Color(0xFF7D8694))),
          Flexible(child: PText(ok ? b.name : '???', size: 7, bold: true, color: ok ? PX.ink : const Color(0xFF7D8694), shadow: null, maxLines: 1)),
        ]),
        PText('Lv ${r[0]}~${r[1]}', size: 6, color: ok ? PX.inkDim : const Color(0xFF8A93A0), shadow: null),
      ]),
    );
    if (!ok) return box;
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(onTap: () => setState(() => _sel = sel ? null : b), child: box));
  }
}

/// 지역 사이 길: 가 본 지역끼리는 진한 선, 아직 안 열린 곳으로는 흐린 점선
class _RoadPainter extends CustomPainter {
  final List<(Offset, Offset, bool)> edges;
  _RoadPainter(this.edges);
  @override
  void paint(Canvas c, Size s) {
    final on = Paint()
      ..color = const Color(0xFFB8875A)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final off = Paint()
      ..color = const Color(0xFFB4BAC4)
      ..strokeWidth = 1.2;
    for (final (a, b, open) in edges) {
      if (open) {
        c.drawLine(a, b, on);
        continue;
      }
      final d = b - a, len = d.distance;
      final u = d / len;
      for (var t = 0.0; t < len; t += 6) {
        c.drawLine(a + u * t, a + u * min(t + 3, len), off);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter o) => true;
}

/// 지역 출현 목록 (희귀도별, 못 만난 건 그림자 · 잡은 건 볼 표시)
class _SpawnList extends StatelessWidget {
  final Biome biome;
  final VoidCallback onClose;
  const _SpawnList({required this.biome, required this.onClose});
  static const _names = ['흔함', '조금 드묾', '드묾', '아주 드묾', '매우 드묾', '보스', '보스 · 드묾', '보스 · 아주 드묾', '보스 · 매우 드묾'];

  String _pct(double p) {
    final v = p * 100;
    if (v >= 10) return '${v.round()}%';
    if (v >= 1) return '${v.toStringAsFixed(1)}%';
    return '${v.toStringAsFixed(2)}%';
  }

  @override
  Widget build(BuildContext context) {
    final r = world.lvRange(biome);
    final odds = world.tierOdds(biome);
    final rows = <Widget>[];
    var legend = false;
    for (var t = 0; t < biome.pool.length && t < 9; t++) {
      final lv = t >= 5 ? r[1] + 3 : r[1];
      final ids = <int>[];
      for (final sp in biome.pool[t]) {
        final s = dex.sp(sp);
        if (s.tier == 'L' || s.tier == 'M') {
          legend = true;
          continue;
        }
        final f = world.formFor(sp, lv);
        if (!ids.contains(f)) ids.add(f);
      }
      if (ids.isEmpty || odds[t] <= 0) continue;
      final each = odds[t] / biome.pool[t].length;
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Row(children: [
          PText(_names[t], size: 11, bold: true, color: t >= 5 ? PX.frame : PX.ink),
          const SizedBox(width: 6),
          PText(t >= 5 ? '(10번째마다) 한 마리당 약 ${_pct(each)}' : '한 마리당 약 ${_pct(each)}', size: 9, color: PX.inkDim, shadow: null),
        ]),
      ));
      rows.add(Wrap(spacing: 4, runSpacing: 4, children: [for (final id in ids) _mon(id)]));
    }
    return PWindow(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PText('${biome.name} 출현 포켓몬', size: 13, bold: true, color: PX.frame),
          const SizedBox(width: 8),
          PText('Lv ${r[0]}~${r[1]} · 보스 Lv ${r[1]}~${r[1] + 3}', size: 10, color: PX.inkDim, shadow: null),
          const Spacer(),
          PButton('닫기', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: onClose),
        ]),
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ...rows,
              if (legend)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: PText('전설·환상은 관장·챔피언을 이겨 해금한 것만 따로 나온다.', size: 9, color: PX.inkDim, shadow: null),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _mon(int id) {
    final caught = save.caught.contains(id);
    final seen = caught || save.seen.contains(id);
    return Container(
      width: 62,
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 3),
      decoration: BoxDecoration(color: PX.fillShade, borderRadius: BorderRadius.circular(4)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(children: [
          MonSprite(id, size: 44, dim: !seen),
          if (caught) const Positioned(right: 0, top: 0, child: BallSprite('poke', size: 12)),
        ]),
        PText(seen ? dex.sp(id).name : '???', size: 8, color: PX.ink, shadow: null, maxLines: 1),
      ]),
    );
  }
}


/// 자동 사냥 중 찾던 포켓몬(또는 이로치)이 나왔을 때 학습 화면 위 창 (11/23 준호님)
class _WantAlert extends StatelessWidget {
  final Mon mon;
  final void Function(bool keepAuto) onPick;
  const _WantAlert({required this.mon, required this.onPick});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {}, // 바깥을 눌러도 아무 일 없음
        child: Container(
        color: const Color(0x88000000),
        alignment: Alignment.center,
        child: Container(
          width: 360,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE0A63A), width: 3)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(mon.shiny ? '✨ 이로치가 나타났다!' : '🔍 찾던 포켓몬이 나타났다!', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFFB8860B))),
            const SizedBox(height: 6),
            MonSprite(mon.sp, size: 110, shiny: mon.shiny),
            Text('${mon.species.name}  Lv.${mon.lv}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('자동 사냥을 멈춰 두었어요. 어떻게 할까요?', style: TextStyle(fontSize: 13, color: Color(0xFF7A7068))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => onPick(false),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE0A63A), padding: const EdgeInsets.symmetric(vertical: 12)),
                  child: const Text('직접 잡기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onPick(true),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                  child: const Text('자동 사냥 계속', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ]),
        ),
      ));
}

/// 열린(해금한) 지역 중 그 포켓몬이 나오는 곳 — (지역, 가장 흔한 희귀도 단계). 출현 목록(_SpawnList)과 같은 방식으로 셈 (11/24 친구 의견)
List<(Biome, int)> _whereFound(int id) {
  final open = {
    0,
    if (save.opts['region'] is num) (save.opts['region'] as num).toInt(),
    for (final x in (save.opts['visited'] as List? ?? const [])) (x as num).toInt(),
  };
  final out = <(Biome, int)>[];
  for (final b in world.biomes.values) {
    if (!open.contains(b.id) || !b.hasMons) continue;
    final r = world.lvRange(b);
    final odds = world.tierOdds(b);
    for (var t = 0; t < b.pool.length && t < 9; t++) {
      if (odds[t] <= 0) continue;
      final lv = t >= 5 ? r[1] + 3 : r[1];
      if (b.pool[t].any((sp) => dex.sp(sp).tier != 'L' && dex.sp(sp).tier != 'M' && (sp == id || world.formFor(sp, lv) == id))) {
        out.add((b, t));
        break;
      }
    }
  }
  out.sort((a, b) => a.$2.compareTo(b.$2));
  return out;
}

/// 찾는 포켓몬 고르기 (이름 검색 + 체크, save.opts.want) + 열린 지역 중 나오는 곳
class _WantPanel extends StatefulWidget {
  final VoidCallback onClose;
  const _WantPanel({required this.onClose});
  @override
  State<_WantPanel> createState() => _WantPanelState();
}

class _WantPanelState extends State<_WantPanel> {
  String _q = '';

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }
  List<int> get _want => [for (final x in (save.opts['want'] as List? ?? const [])) (x as num).toInt()];

  void _toggle(int id) {
    final w = _want;
    w.contains(id) ? w.remove(id) : w.add(id);
    save.opts['want'] = w;
    save.changed();
    setState(() {});
  }

  /// 이름 + 열린 지역 중 나오는 곳 (없으면 '열린 지역엔 없음')
  Widget _where(int id) {
    final w = _whereFound(id);
    final place = w.isEmpty ? '열린 지역엔 없음' : w.map((e) => e.$2 >= 5 ? '${e.$1.name}(보스)' : e.$1.name).join(' · ');
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      PText(dex.sp(id).name, size: 9, bold: true, shadow: null, maxLines: 1),
      PText(place, size: 8, color: w.isEmpty ? PX.inkDim : PX.blue, shadow: null, maxLines: 2),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final want = _want;
    final q = _q.replaceAll(' ', '');
    final ids = q.isEmpty
        ? want
        : [for (final id in (dex.mons.keys.toList()..sort())) if (dex.sp(id).name.replaceAll(' ', '').contains(q)) id].take(60).toList();
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      Positioned(
        left: 6,
        right: 6,
        top: 4,
        height: 20,
        child: Row(children: [
          const PText('찾는 포켓몬', size: 13, bold: true, color: Colors.white, shadow: Color(0xFF5E7FA0)),
          const SizedBox(width: 6),
          PText('${want.length}마리 · 자동 사냥 중 나오면 알려 줌 · 파란 글씨 = 열린 지역 중 나오는 곳', size: 9, color: Colors.white, shadow: const Color(0xFF5E7FA0)),
          const Spacer(),
          PButton('닫기', size: 10, padding: const EdgeInsets.fromLTRB(6, 1, 6, 1), onTap: widget.onClose),
        ]),
      ),
      Positioned(
        left: 6,
        right: 6,
        top: 26,
        bottom: 4,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 22,
              child: TextField(
                autofocus: true,
                style: const TextStyle(fontSize: 11),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  hintText: '이름으로 찾기 (예: 미뇽)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _q = v.trim()),
              ),
            ),
            const SizedBox(height: 4),
            if (ids.isEmpty)
              Expanded(child: Center(child: PText(q.isEmpty ? '위에 이름을 쳐서 찾고, 눌러서 체크하세요.' : '그런 이름이 없어요.', size: 10, color: PX.inkDim, shadow: null)))
            else
              Expanded(
                child: GridView.count(
                  crossAxisCount: 3,
                  childAspectRatio: 2.6,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  children: [
                    for (final id in ids)
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => _toggle(id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: want.contains(id) ? const Color(0xFFFFF1C9) : PX.fillShade,
                              border: Border.all(color: want.contains(id) ? PX.gold : Colors.transparent, width: 1.5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(children: [
                              Icon(want.contains(id) ? Icons.check_box : Icons.check_box_outline_blank, size: 11, color: want.contains(id) ? const Color(0xFFB8860B) : PX.inkDim),
                              MonSprite(id, size: 22),
                              Expanded(child: _where(id)),
                            ]),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ]),
        ),
      ),
    ]);
  }
}


/// 문제 푸는 화면 위 [저장]: 지금 바로 서버에 세이브 (원작 레포트)
class _SaveNow extends StatefulWidget {
  const _SaveNow();
  @override
  State<_SaveNow> createState() => _SaveNowState();
}

class _SaveNowState extends State<_SaveNow> {
  String? _msg;
  bool _busy = false;

  Future<void> _go() async {
    if (_busy) return;
    if (!gameOnline || link.demo) {
      setState(() => _msg = '체험 중엔 저장 안 됨');
      return;
    }
    setState(() {
      _busy = true;
      _msg = '저장 중…';
    });
    final ok = await save.flush();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = ok ? '저장했다!' : '저장 실패 (${save.lastError ?? '인터넷 확인'})';
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_busy) setState(() => _msg = null);
    });
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (_msg != null) Padding(padding: const EdgeInsets.only(right: 6), child: PText(_msg!, size: 11, color: PX.inkDim, shadow: null)),
        PIconButton(Icons.save, tip: '지금 저장', onTap: _go),
        const SizedBox(width: 4),
        MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(onTap: _go, child: const PText('저장', size: 12, bold: true, shadow: null))),
      ]);
}



class _ToastData {
  final String head;
  final String? sub, img;
  final Mon? mon;
  _ToastData(this.head, this.sub, this.mon, this.img);
}

/// 게임을 숨겨 두었을 때 화면 가운데 가벼운 알림 — 누를 것 없음, 2.8초 뒤 저절로 사라짐 (11/27 준호님)
class _HiddenToast extends StatefulWidget {
  final _ToastData t;
  const _HiddenToast({super.key, required this.t});
  @override
  State<_HiddenToast> createState() => _HiddenToastState();
}

class _HiddenToastState extends State<_HiddenToast> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..forward();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) {
        final v = _a.value;
        // 0.25초 나타남 · 머묾 · 끝 0.4초 사라짐
        final o = v < .09 ? v / .09 : v > .86 ? (1 - v) / .14 : 1.0;
        final sc = v < .09 ? .85 + .15 * (v / .09) : 1.0;
        return Opacity(opacity: o.clamp(0.0, 1.0), child: Transform.scale(scale: sc, child: child));
      },
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.fromLTRB(18, 12, 20, 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .96),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE0A63A), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (t.mon != null) ...[MonSprite(t.mon!.sp, size: 64, shiny: t.mon!.shiny), const SizedBox(width: 10)]
            else if (t.img != null) ...[
              SizedBox(width: 56, height: 64, child: Image.network(gameContent('game/img/tr/${t.img}.png'), fit: BoxFit.contain, filterQuality: FilterQuality.none, errorBuilder: (_, __, ___) => const SizedBox())),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.head, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFFB8860B))),
                if (t.sub != null) ...[
                  const SizedBox(height: 3),
                  Text(t.sub!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF5A5048))),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
