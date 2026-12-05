// PokéStudy 전투 진행: 엔진(쇼다운) 기록 줄 → 한국어 대사·HP 움직임, 문제 하나 = 한 턴
// 순서: 문제 → (맞히면) 행동 고르기 → 턴 → 다음 문제 / (틀리면) 내 포켓몬은 머뭇거리고 상대만 행동
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'dex.dart';
import 'engine.dart';
import 'items.dart';
import 'px.dart' show josa, gameTextSpeed, textStepMs;
import 'save.dart';
import 'trainers.dart' show typeEff, loseMoney;
import 'world.dart';

/// 화면에 보여 줄 한 걸음 (대사 하나 + HP 바뀜 등)
/// 맞힌 시간에 따른 기술 세기 (문제 위 타이머 게이지와 같음, 11/19 준호님): 3초 안 강한 공격 · 12초 안 중간 · 그 뒤 약한 공격
double speedMul(int ms) => ms < 3000 ? 1.2 : ms < 12000 ? 1.0 : 0.8;

class Step {
  final String? text;
  final String? hpTag; // 'm0' / 'e0'
  final int? hp;
  final String? status;
  final String? switchTag; // 새로 나온 포켓몬
  final bool faint;
  final String? anim; // 움직임: hit(맞아서 깜빡) move(공격하며 앞으로) faint(쓰러짐) send(볼에서 나옴) throw shake caught out trainer shiny
  final String? animTag; // 움직일 포켓몬 (없으면 hpTag·switchTag)
  final Map<String, dynamic>? data; // 움직임에 필요한 것 (기술 타입·레벨업 능력치·진화 전후)
  const Step(
      {this.text, this.hpTag, this.hp, this.status, this.switchTag, this.faint = false, this.anim, this.animTag, this.data});
}

enum Phase { busy, question, menu, moves, bag, target, party, forceSwitch, learn, end }

class BattleCtl extends ChangeNotifier {
  final List<Mon> party; // 내 파티 (그대로 고쳐 씀)
  final List<Mon> foes;
  final bool wild;
  final String foeTrainer; // 트레이너 이름 (야생이면 '')
  final int prize; // 이기면 받는 상금 (트레이너)
  final String? foeImg; // 트레이너 그림 (content/game/img/tr/…)
  final List<(String, int)> gifts; // 이기면 받는 도구 (관장·챔피언)
  int lostMoney = 0; // 져서 잃은 돈
  late final Engine eng;

  Phase phase = Phase.busy;
  String text = '';
  bool waitClick = false; // 대사 다 나오면 눌러야 넘어감
  bool canAct = false; // 문제를 맞혀서 이번 턴 행동할 수 있음
  double mul = 1;
  int turn = 1;
  String myTag = 'm0', foeTag = 'e0';
  final Map<String, int> dispHp = {};
  final Map<String, String> dispSt = {};
  final Map<String, int> maxHp = {};
  final Set<int> joined = {0}; // 싸움에 나온 내 포켓몬 (경험치 나눔)
  String? result; // 'win' 'lose' 'run' 'caught'
  Mon? caughtMon;
  String? anim; // 지금 걸음의 움직임: 'throw' 'shake' 'caught' 'out' 'hit' 'move' …
  String? animTag; // 그 움직임을 하는 포켓몬 ('m0' 'e0')
  int animSeq = 0; // 걸음마다 1씩 (같은 움직임도 다시 시작)
  Map<String, dynamic>? animData;
  void Function()? onEnd;

  // 레벨업 때 새 기술 배우기
  ({Mon mon, int move})? learning;
  final List<String> _after = []; // 끝난 뒤 보여 줄 대사 (경험치·레벨업)

  // party는 이 전투에서만 쓰는 순서 (save.party를 바꾸지 않음 — PC 순서가 바뀌던 것, 11/19 준호님)
  BattleCtl({required List<Mon> party, required this.foes, this.wild = true, this.foeTrainer = '', this.prize = 0, this.foeImg, this.gifts = const []})
      : party = List.of(party) {
    final party_ = this.party;
    final lead = party_.indexWhere((m) => m.hp > 0);
    // 맨 앞이 쓰러져 있으면 살아 있는 포켓몬을 앞으로 (이 전투에서만)
    if (lead > 0) {
      final m = party_.removeAt(lead);
      party_.insert(0, m);
    }
    eng = Engine.create(party_, foes, p1name: save.name, p2name: foeTrainer.isEmpty ? '야생' : foeTrainer);
    for (var i = 0; i < party_.length; i++) {
      dispHp['m$i'] = party_[i].hp;
      maxHp['m$i'] = party_[i].maxHp;
      dispSt['m$i'] = party_[i].status;
    }
    for (var i = 0; i < foes.length; i++) {
      dispHp['e$i'] = foes[i].hp;
      maxHp['e$i'] = foes[i].maxHp;
      dispSt['e$i'] = foes[i].status;
      if (i == 0) save.seen.add(foes[i].sp); // 트레이너의 다음 포켓몬은 나올 때 등록
    }
    eng.log();
    final f = foes.first;
    _play([
      Step(
          text: wild ? '앗! 야생 ${josa(f.name, '이', '가')} 튀어나왔다!' : '${josa(foeTrainer, '이', '가')} 승부를 걸어왔다!',
          anim: wild ? 'intro' : 'trainer',
          animTag: 'e0'),
      if (!wild) Step(text: '${josa(foeTrainer, '은', '는')} ${josa(f.name, '을', '를')} 내보냈다!', anim: 'send', animTag: 'e0'),
      if (f.shiny) const Step(text: '반짝반짝 빛나고 있다!', anim: 'shiny', animTag: 'e0'),
      Step(text: '가랏! ${party_.first.name}!', anim: 'send', animTag: 'm0'),
    ], then: _newTurn);
  }

  Mon monOf(String tag) => tag.startsWith('m') ? party[int.parse(tag.substring(1))] : foes[int.parse(tag.substring(1))];
  Mon get me => monOf(myTag);
  Mon get foe => monOf(foeTag);

  String who(String tag) {
    final m = monOf(tag);
    if (tag.startsWith('m')) return m.name;
    return wild ? '야생 ${m.name}' : '상대 ${m.name}';
  }

  // ───────── 대사 재생 ─────────
  final List<Step> _q = [];
  void Function()? _then;
  Timer? _t;

  void _play(List<Step> steps, {void Function()? then}) {
    _q.addAll(steps);
    _then = then;
    phase = Phase.busy;
    canAct = false;
    _next();
  }

  /// 대사창 누르면 바로 다음
  void tap() {
    if (phase != Phase.busy && !waitClick) return;
    _t?.cancel();
    waitClick = false;
    _next();
  }

  /// 대사 하나의 결과(HP·상태·교체·대사)만 화면 값에 반영
  void _apply(Step s) {
    if (s.hpTag != null && s.hp != null) dispHp[s.hpTag!] = s.hp!;
    if (s.status != null && s.hpTag != null) dispSt[s.hpTag!] = s.status!;
    if (s.switchTag != null) {
      if (s.switchTag!.startsWith('m')) {
        myTag = s.switchTag!;
        joined.add(int.parse(myTag.substring(1)));
      } else {
        foeTag = s.switchTag!;
      }
    }
    if (s.text != null) text = s.text!;
  }

  void _next() {
    if (_gone) return;
    // 자동 사냥: 연출(대사·움직임·도감·레벨업 창·진화 화면)을 모두 건너뛰고 결과만 (11/19 준호님)
    if (autoOn && _q.isNotEmpty) {
      while (_q.isNotEmpty) {
        _apply(_q.removeAt(0));
      }
      anim = null;
      animTag = null;
      animData = null;
      waitClick = false;
      animSeq++;
    }
    if (_q.isEmpty) {
      final t = _then;
      _then = null;
      t?.call();
      notifyListeners();
      return;
    }
    final s = _q.removeAt(0);
    if (s.hpTag != null && s.hp != null) dispHp[s.hpTag!] = s.hp!;
    if (s.status != null && s.hpTag != null) dispSt[s.hpTag!] = s.status!;
    if (s.switchTag != null) {
      if (s.switchTag!.startsWith('m')) {
        myTag = s.switchTag!;
        joined.add(int.parse(myTag.substring(1)));
      } else {
        foeTag = s.switchTag!;
      }
    }
    if (s.text != null) text = s.text!;
    anim = s.anim;
    animTag = s.animTag ?? s.hpTag ?? s.switchTag;
    animData = s.data;
    animSeq++;
    notifyListeners();
    // 도감·레벨업 능력치 창은 눌러야 넘어감
    if (s.anim == 'dex' || s.anim == 'lvup1' || s.anim == 'lvup2') {
      waitClick = true;
      if (autoOn) _autoClick();
      return;
    }
    final ms = switch (s.anim) {
      'evo0' => 3400,
      'evo1' => 1800,
      _ => s.text != null ? textStepMs[gameTextSpeed] : (s.anim == 'hit' ? 600 : 320),
    };
    _t = Timer(Duration(milliseconds: ms), _next);
  }

  // ───────── 문제 → 턴 ─────────
  void _newTurn() {
    _sync();
    final st = eng.state();
    if (st['ended'] == true) return _finish(st['winner'] == save.name || st['winner'] == 'p1' ? 'win' : 'lose');
    final req = st['p1']['request'];
    // 내 포켓몬이 쓰러졌는데 엔진이 끝내지도 교체를 묻지도 않으면 멈춰 있던 것 (11/23 준호님) — 남은 포켓몬이 없으면 진 것으로 끝냄
    if (me.hp <= 0 && (req == null || req['forceSwitch'] == null)) {
      final alive = [for (var i = 0; i < party.length; i++) if (party[i].hp > 0 && 'm$i' != myTag) i];
      if (alive.isEmpty) return _finish('lose');
    }
    if ((req != null && req['forceSwitch'] != null) || me.hp <= 0) {
      phase = Phase.forceSwitch;
      text = '다음은 누구를 내보낼까?';
      notifyListeners();
      if (autoOn) _autoLater(_autoSwitch);
      return;
    }
    phase = Phase.question;
    text = '${josa(me.name, '은', '는')} 무엇을 할까?\n(왼쪽 문제를 맞혀야 움직일 수 있다!)';
    notifyListeners();
  }

  /// 왼쪽 문제를 풀었을 때
  /// bonus = 문제 유형 배수 (R-type 1.5 — 보기 15개라 더 어려움, 준호님 11/18)
  void answered(bool right, {int ms = 0, bool timed = false, double bonus = 1}) {
    if (phase != Phase.question) return;
    if (me.hp <= 0) return _newTurn(); // 쓰러진 채로 문제 차례가 되면 교체·끝내기부터
    if (right) {
      canAct = true;
      mul = (!timed ? 1 : speedMul(ms)) * bonus;
      phase = Phase.menu;
      text = '${josa(me.name, '은', '는')} 무엇을 할까?';
      notifyListeners();
      if (autoOn) _autoLater(_autoAct);
    } else {
      _turn('move 1', skip: 'wrong');
    }
  }

  // ───────── 자동 사냥 (설정 opts.auto, 전투 화면 아래 스위치): 아무 말 없이 가장 좋은 행동 ─────────
  bool get autoOn => save.opts['auto'] == true && !hold;
  bool hold = false; // 찾던 포켓몬·이로치가 나와 자동 사냥을 잠깐 멈춤 (학습 화면 창에서 고름, 11/23)

  /// 스위치를 켠 순간 이미 내 차례면 바로
  void autoChanged() {
    if (!autoOn) return;
    if (phase == Phase.menu && canAct) _autoLater(_autoAct);
    if (phase == Phase.forceSwitch) _autoLater(_autoSwitch);
    if (phase == Phase.learn) _autoLater(_autoLearn);
    if (waitClick) _autoClick();
  }
  Timer? _autoT, _clickT;

  /// 자동 사냥: 눌러야 넘어가는 창(도감·레벨업 능력치)도 잠깐 보여 주고 저절로 넘김
  void _autoClick() {
    _clickT?.cancel();
    _clickT = Timer(const Duration(milliseconds: 1600), () {
      if (autoOn && waitClick) tap();
    });
  }

  /// 자동 사냥: 새 기술 — 가장 약한 기술보다 세면 그걸 잊고 배움, 아니면 안 배움
  double _movePow(Mon m, int mv) {
    final x = dex.moves[mv];
    if (x == null) return 0;
    if (x.power <= 0) return 1;
    return x.power * (m.species.types.contains(x.type) ? 1.5 : 1) * (x.acc <= 0 ? 1 : x.acc / 100);
  }

  void _autoLearn() {
    final l = learning;
    if (!autoOn || phase != Phase.learn || l == null) return;
    var wk = 0;
    for (var k = 1; k < l.mon.moves.length; k++) {
      if (_movePow(l.mon, l.mon.moves[k][0]) < _movePow(l.mon, l.mon.moves[wk][0])) wk = k;
    }
    learnPick(_movePow(l.mon, l.move) > _movePow(l.mon, l.mon.moves[wk][0]) ? wk : null);
  }

  void _autoLater(void Function() f) {
    _autoT?.cancel();
    _autoT = Timer(Duration.zero, f); // 기다리지 않고 바로 (결과만 보여 줌)
  }

  /// 내 포켓몬 m이 지금 상대에게 쓸 기술 점수 (위력 × 상성 × 같은 타입 1.5 × 명중률). 효과 없음·PP 0은 -1
  double _moveScore(Mon m, int k) {
    final x = m.moves[k];
    if (x[1] <= 0) return -1;
    if (m == me && blockedMoves.contains(k)) return -1;
    final mv = dex.moves[x[0]];
    if (mv == null) return -1;
    if (mv.power <= 0) return 1; // 변화 기술: 공격 기술이 없을 때만
    final eff = typeEff(mv.type, foe.species.types);
    if (eff == 0) return -1;
    return mv.power * eff * (m.species.types.contains(mv.type) ? 1.5 : 1) * (mv.acc <= 0 ? 1 : mv.acc / 100);
  }

  double _bestOf(Mon m) {
    var b = -1.0;
    for (var k = 0; k < m.moves.length; k++) {
      b = max(b, _moveScore(m, k));
    }
    return b;
  }

  void _autoAct() {
    if (!autoOn || phase != Phase.menu || !canAct) return;
    _sync();
    // 기술에 묶인 턴(다이빙 둘째 턴 등)은 교체·도구 없이 그 기술만
    if (_struggle || _locked) return useMove(0);
    // 회복약: HP가 20% 아래이고 상대가 절반 넘게 남았을 때만, 상대 하나에 한 번 (11/23 준호님: 웬만하면 진득하게)
    final foeLeft = (dispHp[foeTag] ?? 1) / max(1, maxHp[foeTag] ?? 1);
    if (me.hp > 0 && me.hp < me.maxHp * .2 && foeLeft > .5 && _healFor != foeTag) {
      _healFor = foeTag;
      final need = me.maxHp - me.hp;
      final meds = [for (final it in items.list) if (it.cat == 'med' && it.hp != null && save.count(it.id) > 0) it]
        ..sort((a, b) => (a.hp == 0 ? 9999 : a.hp!).compareTo(b.hp == 0 ? 9999 : b.hp!));
      final pick = meds.where((it) => it.hp == 0 || it.hp! >= need * .6).firstOrNull ?? (meds.isEmpty ? null : meds.last);
      if (pick != null) return _applyItem(pick, int.parse(myTag.substring(1)));
    }
    // 배틀하기(트레이너) 자동 사냥: 새 상대마다 천적 고르기 (11/23 준호님) — 아래 야생용 교체 규칙은 안 씀
    if (!wild) {
      // 교체는 상대 타입이 나에게 효과가 굉장할 때만, 상대 하나에 한 번 (11/23 준호님: 웬만하면 진득하게)
      final meWeak = foe.species.types.any((t) => typeEff(t, me.species.types) >= 2);
      if (meWeak && _swFor != foeTag) {
        _swFor = foeTag;
        final pick = _counterPick(excludeCur: true);
        if (pick >= 0 && !foe.species.types.any((t) => typeEff(t, party[pick].species.types) >= 2)) return switchTo(pick);
      }
    } else
    // 조건 때문에 바꾼 뒤 새 상대가 나오면, 1번 포켓몬(이 전투 맨 앞)이 그 상대에게 괜찮을 때 다시 1번으로 (11/23 준호님)
    //   (11/23 다시: 지금 포켓몬이 새 상대에게 약점일 때만 — 괜히 바꾸지 않게)
    if (myTag != 'm0' && _homeFor != foeTag && _swFor != foeTag && foe.species.types.any((t) => typeEff(t, me.species.types) >= 2)) {
      _homeFor = foeTag;
      _swFor = foeTag;
      final h = party[0];
      final hThreat = foe.species.types.map((t) => typeEff(t, h.species.types)).reduce(max);
      if (h.hp > h.maxHp * .4 && hThreat < 2 && _bestOf(h) > 1) return switchTo(0);
    }
    // 상성 교체: 상대 타입 기술이 내 포켓몬에게 효과가 굉장하면, 그 상대를 잘 버티고 잘 때리는 포켓몬으로 (상대 하나에 한 번만, 11/19 준호님)
    if (wild && _swFor != foeTag) {
      final cur = int.parse(myTag.substring(1));
      double threat(Mon m) => foe.species.types.map((t) => typeEff(t, m.species.types)).reduce(max);
      if (threat(me) >= 2) {
        // 바로 천적 고르기로 교체 (11/23 준호님)
        final p = _counterPick(excludeCur: true);
        if (p >= 0 && p != cur && threat(party[p]) < 2) {
          _swFor = foeTag;
          return switchTo(p);
        }
        var bi = -1, bs = -1.0;
        for (var i = 0; i < party.length; i++) {
          if (i == cur || party[i].hp <= 0 || party[i].hp < party[i].maxHp * .4) continue;
          final t = threat(party[i]);
          if (t >= 1) continue;
          final s = _bestOf(party[i]) / (t + .25);
          if (s > bs) {
            bs = s;
            bi = i;
          }
        }
        if (bi >= 0 && _bestOf(party[bi]) >= _bestOf(me) * .5) {
          _swFor = foeTag;
          return switchTo(bi);
        }
      }
    }
    var best = -1, sc = -1.0;
    for (var k = 0; k < me.moves.length; k++) {
      final s = _moveScore(me, k);
      if (s > sc) {
        sc = s;
        best = k;
      }
    }
    // 쓸 기술이 하나도 안 통하면(효과 없음·PP 없음) 더 나은 포켓몬으로 교체 — 이것도 상대 하나에 한 번 (11/23: 교체만 하고 안 싸우던 것)
    if (sc <= 1 && _swFor != foeTag) {
      _swFor = foeTag;
      final cur = int.parse(myTag.substring(1));
      var bi = -1, bs = sc;
      for (var i = 0; i < party.length; i++) {
        if (i == cur || party[i].hp <= 0) continue;
        final s = _bestOf(party[i]);
        if (s > bs + 1) {
          bs = s;
          bi = i;
        }
      }
      if (bi >= 0) return switchTo(bi);
    }
    if (best < 0) best = 0;
    useMove(best);
  }

  /// 배틀하기 천적 고르기: ① 내 타입이 상대 타입에 효과가 굉장한 포켓몬 ② 없으면 그런 기술(PP 남음)을 가진 포켓몬 ③ 없으면 레벨이 가장 높은 포켓몬.
  /// 같은 단계에 여럿이면 지금 나와 있는 포켓몬 → 레벨 높은 순. 쓰러진 포켓몬은 뺌
  int _counterPick({bool excludeCur = false}) {
    final ft = foe.species.types;
    final alive = [for (var i = 0; i < party.length; i++) if (party[i].hp > 0 && !(excludeCur && 'm$i' == myTag)) i];
    if (alive.isEmpty) return -1;
    // 상대 타입이 나에게 효과가 굉장한 포켓몬은 뒤로 (11/23 준호님: 그러면 바로 교체)
    bool weak(int i) => ft.any((t) => typeEff(t, party[i].species.types) >= 2);
    final cur = int.parse(myTag.substring(1));
    int best(List<int> l) {
      if (l.contains(cur) && !excludeCur && !weak(cur)) return cur;
      l.sort((a, b) => weak(a) != weak(b) ? (weak(a) ? 1 : -1) : party[b].lv - party[a].lv);
      return l.first;
    }
    // 상대보다 10레벨 이상 낮은 포켓몬은 천적이어도 안 씀 (11/23 준호님). 모두 그렇다면 레벨 가장 높은 포켓몬
    final ok = [for (final i in alive) if (party[i].lv > foe.lv - 10) i];
    if (ok.isEmpty) {
      final l = List.of(alive)..sort((a, b) => party[b].lv - party[a].lv);
      return l.first;
    }
    final byType = [for (final i in ok) if (party[i].species.types.any((t) => typeEff(t, ft) >= 2)) i];
    if (byType.isNotEmpty) return best(byType);
    bool hasMove(Mon m) => m.moves.any((x) {
          final mv = dex.moves[x[0]];
          return x[1] > 0 && mv != null && mv.power > 0 && typeEff(mv.type, ft) >= 2;
        });
    final byMove = [for (final i in ok) if (hasMove(party[i])) i];
    if (byMove.isNotEmpty) return best(byMove);
    final l = List.of(alive)..sort((a, b) => party[b].lv - party[a].lv);
    return l.first; // ③ 레벨 가장 높은 포켓몬
  }

  String? _swFor; // 상성 교체를 이미 한 상대
  String? _weakFor; // 약점이라 바꿔 본 상대
  String? _healFor; // 회복약을 쓴 상대
  String? _homeFor; // 1번으로 되돌리기를 이미 살펴본 상대

  void _autoSwitch() {
    if (!autoOn || phase != Phase.forceSwitch) return;
    if (!wild) {
      final p = _counterPick(excludeCur: true);
      if (p >= 0) {
        _swFor = foeTag;
        return switchTo(p);
      }
    }
    var bi = -1, bs = -2.0;
    for (var i = 0; i < party.length; i++) {
      if (party[i].hp <= 0 || 'm$i' == myTag) continue;
      final s = _bestOf(party[i]) + party[i].hp / max(1, party[i].maxHp);
      if (s > bs) {
        bs = s;
        bi = i;
      }
    }
    if (bi >= 0) {
      switchTo(bi);
    } else {
      _finish('lose'); // 더 낼 포켓몬이 없는데 엔진이 기다리면 (멈추지 않게)
    }
  }

  /// 메뉴: 0 싸운다 1 가방 2 포켓몬 3 도망간다
  /// 지금 교체할 수 없는 까닭 (되면 null)
  String? get _noSwitch {
    try {
      final act = (eng.state()['p1']['request']?['active'] as List?)?.firstOrNull;
      if (_locked) return '${josa(me.name, '은', '는')} 기술을 쓰는 중이라\n지금은 교체할 수 없다!';
      if (act?['trapped'] == true) return '${josa(me.name, '은', '는')} 붙잡혀 있어서\n지금은 교체할 수 없다!';
    } catch (_) {}
    return null;
  }

  void command(int i) {
    if (i == 3) return run();
    if (!canAct) return;
    if (i == 2) {
      final why = _noSwitch;
      if (why != null) {
        text = why;
        notifyListeners();
        return;
      }
    }
    phase = i == 0 ? Phase.moves : i == 1 ? Phase.bag : Phase.party;
    notifyListeners();
  }

  void back() {
    if (phase == Phase.target) {
      pendingItem = null;
      phase = Phase.bag;
      notifyListeners();
      return;
    }
    if (phase == Phase.moves || phase == Phase.bag || phase == Phase.party) {
      phase = Phase.menu;
      text = '${josa(me.name, '은', '는')} 무엇을 할까?';
      notifyListeners();
    }
  }

  /// 지금 쓸 수 없는 기술 (엔진: 사슬묶기·도발·트집 등으로 막힘, PP 0) — 고르면 엔진이 받지 않아 아무 일도 안 일어났음 (11/19)
  Set<int> get blockedMoves {
    try {
      final req = eng.state()['p1']['request'];
      final ms = ((req?['active'] as List?)?.first?['moves'] as List?) ?? const [];
      if (ms.length == 1) return {}; // 발버둥·기술에 묶인 턴: 아무 칸이나 → 그 기술 (useMove)
      return {
        for (var i = 0; i < ms.length; i++)
          if (ms[i]['disabled'] == true || (ms[i]['pp'] ?? 1) <= 0) i
      };
    } catch (_) {
      return {};
    }
  }

  bool get _struggle {
    try {
      final ms = (eng.state()['p1']['request']?['active'] as List?)?.first?['moves'] as List?;
      return ms != null && ms.length == 1 && ms.first['id'] == 'struggle';
    } catch (_) {
      return false;
    }
  }

  /// 기술에 묶인 턴: 다이빙·구멍파기·공중날기·솔라빔 둘째 턴, 역린·구르기 등 — 엔진은 기술 하나('move 1')만 받음.
  /// 예전엔 그 기술의 원래 칸 번호를 보내 엔진이 안 받아 멈췄음 (11/24 친구: 자동 사냥 중 다이빙 쓰면 멈춤)
  bool get _locked {
    try {
      final ms = (eng.state()['p1']['request']?['active'] as List?)?.first?['moves'] as List?;
      return ms != null && ms.length == 1 && me.moves.length > 1;
    } catch (_) {
      return false;
    }
  }

  void useMove(int k) {
    if (_struggle || _locked) return _turn('move 1', mul: mul);
    final mv = me.moves[k];
    if (mv[1] <= 0 && me.moves.any((x) => x[1] > 0)) {
      text = '기술의 남은 포인트가 없다!';
      notifyListeners();
      return;
    }
    if (blockedMoves.contains(k)) {
      text = '${josa(me.name, '은', '는')} 지금 ${josa(dex.moves[mv[0]]?.name ?? '그 기술', '을', '를')} 쓸 수 없다!\n(사슬묶기·도발 등으로 막혔다)';
      notifyListeners();
      return;
    }
    _turn('move ${k + 1}', mul: mul);
  }

  void switchTo(int partyIdx) {
    final m = party[partyIdx];
    if (m.hp <= 0 || 'm$partyIdx' == myTag) return;
    final slot = _slotOf('m$partyIdx');
    if (phase == Phase.forceSwitch) {
      // 상대도 같이 쓰러졌으면 상대 교체도 함께 (안 그러면 엔진이 기다리기만 해서 멈춤)
      final p2 = eng.state()['p2']['request'];
      final lines = eng.choose('switch $slot', p2 != null && p2['forceSwitch'] != null ? _foeChoice() : '');
      _play(_toSteps(lines), then: _newTurn);
      return;
    }
    // 기술에 묶인 턴·묶기 기술에 걸리면 교체 못 함 — 메뉴로 돌아가 까닭을 보여 줌 (11/24: 고르기 화면에 그대로 있어 '안 눌린다'로 보였음)
    final why = _noSwitch;
    if (why != null && autoOn) {
      // 자동 사냥: 교체 대신 가장 센 기술
      var bk = 0, bs = -1.0;
      for (var k = 0; k < me.moves.length; k++) {
        if (blockedMoves.contains(k)) continue;
        final sc = _moveScore(me, k);
        if (sc > bs) {
          bs = sc;
          bk = k;
        }
      }
      return useMove(bk);
    }
    if (why != null) {
      phase = Phase.menu;
      text = why;
      notifyListeners();
      return;
    }
    if (slot <= 0) return;
    _turn('switch $slot');
  }

  /// 엔진 쪽 현재 순서에서 몇 번째인지 (1부터)
  int _slotOf(String tag) {
    final mons = eng.state()['p1']['mons'] as List;
    return mons.indexWhere((x) => x['name'] == tag) + 1;
  }

  /// 야생이 안 쓰는 기술: 자폭·대폭발·추억의선물·멸망의노래·치유소원·초승달춤·길동무
  static const _noWild = {'selfdestruct', 'explosion', 'memento', 'perishsong', 'healingwish', 'lunardance', 'destinybond'};

  String _foeChoice() {
    final st = eng.state()['p2'];
    final req = st['request'];
    if (req == null) return '';
    if (req['forceSwitch'] != null) {
      final mons = st['mons'] as List;
      final k = mons.indexWhere((x) => x['hp'] > 0 && x['active'] != true);
      return k < 0 ? 'pass' : 'switch ${k + 1}';
    }
    final act = (req['active'] as List?)?.first;
    final ms = (act?['moves'] as List? ?? []);
    final ok = [for (var i = 0; i < ms.length; i++) if ((ms[i]['pp'] ?? 0) > 0 && ms[i]['disabled'] != true) i];
    if (ok.isEmpty) return 'move 1';
    if (wild) {
      // 야생은 스스로 쓰러지거나 함께 쓰러뜨리는 기술은 안 씀 — 잡을 수가 없어서 (12/1 준호님: 라티오스 추억의선물·세레비 멸망의노래·아그놈 대폭발)
      final safe = [for (final i in ok) if (!_noWild.contains(ms[i]['id'])) i];
      final pick = safe.isNotEmpty ? safe : ok;
      return 'move ${pick[Random().nextInt(pick.length)] + 1}';
    }
    // 트레이너: 내 포켓몬에게 가장 잘 듣는 기술을 주로 (10번에 3번은 아무거나)
    final r = Random();
    if (r.nextInt(10) < 3) return 'move ${ok[r.nextInt(ok.length)] + 1}';
    final user = foe.species.types, def = me.species.types;
    var best = ok.first;
    var bestScore = -1.0;
    for (final i in ok) {
      final mv = dex.moves[dex.moveByEn[ms[i]['id']] ?? -1];
      double sc;
      if (mv == null || mv.power <= 0) {
        sc = 25 + r.nextDouble() * 20; // 변화 기술
      } else {
        sc = mv.power * typeEff(mv.type, def) * (user.contains(mv.type) ? 1.5 : 1) * (mv.acc <= 0 ? 1 : mv.acc / 100);
      }
      sc *= .9 + r.nextDouble() * .2;
      if (sc > bestScore) {
        bestScore = sc;
        best = i;
      }
    }
    return 'move ${best + 1}';
  }

  void _turn(String mine, {String? skip, double mul = 1}) {
    canAct = false;
    final List<String> lines;
    try {
      lines = eng.choose(mine, _foeChoice(), skip: skip, mul: mul);
    } catch (e) {
      // 엔진이 받지 않으면 멈추지 말고 메뉴로 (11/24)
      debugPrint('choose $mine $e');
      canAct = true;
      phase = Phase.menu;
      text = '${josa(me.name, '은', '는')} 무엇을 할까?';
      notifyListeners();
      return;
    }
    turn++;
    _play(_toSteps(lines), then: _afterTurn);
  }

  void _afterTurn() {
    _sync();
    // 상대가 쓰러지고 다음 포켓몬이 있으면 (트레이너)
    final st = eng.state();
    final r2 = st['p2']['request'];
    if (st['ended'] != true && r2 != null && r2['forceSwitch'] != null && st['p1']['request']?['forceSwitch'] == null) {
      final lines = eng.choose('', _foeChoice());
      _play(_toSteps(lines), then: _newTurn);
      return;
    }
    _newTurn();
  }

  /// 엔진 상태 → 내 포켓몬 (HP·PP·상태)
  void _sync() {
    final st = eng.state();
    for (final side in ['p1', 'p2']) {
      for (final x in (st[side]['mons'] as List)) {
        final tag = x['name'] as String;
        final m = monOf(tag);
        m.hp = x['hp'];
        m.status = x['status'] ?? '';
        final mv = x['moves'] as List;
        for (var k = 0; k < m.moves.length && k < mv.length; k++) {
          m.moves[k][1] = mv[k]['pp'];
        }
      }
    }
  }

  // ───────── 가방 (도구를 쓰면 그 턴은 끝, 상대만 행동 — 원작) ─────────
  String? pendingItem; // 쓸 포켓몬을 고르는 중인 도구

  void useItem(String id) {
    final it = items[id];
    if (it == null || save.count(id) <= 0) return;
    // 최근에 쓴 도구 → 전투 메뉴 옆 [바로 쓰기] 칸 (11/24 친구: 볼 바로바로 던지고 싶음)
    if (it.cat != 'evo' && it.cat != 'tm' && it.cat != 'tmx' && save.opts['lastItem'] != id) {
      save.opts['lastItem'] = id;
      save.changed();
    }
    if (it.cat == 'ball') {
      if (!wild) {
        phase = Phase.menu;
        text = '안 돼! 남의 포켓몬은 잡을 수 없다!';
        notifyListeners();
        return;
      }
      return throwBall(id);
    }
    if (it.cat == 'battle') return _applyItem(it, int.parse(myTag.substring(1)));
    if (it.cat == 'evo' || it.cat == 'tm' || it.cat == 'tmx') {
      text = '지금은 쓸 수 없다!';
      notifyListeners();
      return;
    }
    pendingItem = id;
    phase = Phase.target;
    text = '${josa(it.name, '을', '를')} 누구에게 쓸까?';
    notifyListeners();
  }

  /// 포켓몬 고르기에서 고름
  void pickTarget(int partyIdx) {
    final it = items[pendingItem ?? ''];
    pendingItem = null;
    if (it == null) return back();
    _applyItem(it, partyIdx);
  }

  void _applyItem(GameItem it, int partyIdx) {
    _sync();
    final m = party[partyIdx];
    final tag = 'm$partyIdx';
    final slot = _slotOf(tag) - 1;
    final dead = m.hp <= 0;
    final lines = <String>[];
    final extra = <Step>[];
    var ok = false;
    switch (it.cat) {
      case 'med':
      case 'status':
        if (dead) break;
        if (it.hp != null && m.hp < m.maxHp) {
          final to = it.hp == 0 ? m.maxHp : min(m.maxHp, m.hp + it.hp!);
          lines.addAll(eng.setHp('p1', slot, to));
          ok = true;
        }
        final c = it.cure;
        if (c != null && m.status.isNotEmpty && (c == 'all' || c == m.status || (c == 'psn' && m.status == 'tox'))) {
          lines.addAll(eng.cure('p1', slot));
          extra.add(Step(hpTag: tag, status: '', text: '${josa(m.name, '은', '는')} 상태 이상이 나았다!'));
          ok = true;
        }
      case 'revive':
        if (!dead) break;
        final hp = max(1, m.maxHp * (it.revive ?? 50) ~/ 100);
        lines.addAll(eng.revive('p1', slot, hp));
        extra.add(Step(text: '${josa(m.name, '은', '는')} 기운을 되찾았다!'));
        ok = true;
      case 'pp':
        if (dead) break;
        final low = [for (var k = 0; k < m.moves.length; k++) if (m.moves[k][1] < (dex.moves[m.moves[k][0]]?.pp ?? 0)) k];
        if (low.isEmpty) break;
        // 하나만 채우는 것은 가장 많이 쓴 기술에
        var k = -1;
        if (it.one) {
          low.sort((a, b) => m.moves[a][1].compareTo(m.moves[b][1]));
          k = low.first;
        }
        lines.addAll(eng.addPp('p1', slot, k, it.pp ?? 0));
        extra.add(Step(text: '${m.name}의 PP가 회복되었다!'));
        ok = true;
      case 'battle':
        lines.addAll(eng.boost('p1', slot, it.stat ?? 'atk', 1));
        if (it.stat == 'crit') extra.add(Step(text: '${josa(m.name, '은', '는')} 힘이 넘쳐흐르고 있다!'));
        if (it.stat == 'mist') extra.add(Step(text: '흰 안개에 둘러싸였다!'));
        ok = true;
    }
    if (!ok) {
      phase = Phase.target == phase ? Phase.bag : phase;
      text = '써도 효과가 없을 것 같다.';
      notifyListeners();
      return;
    }
    save.addItem(it.id, -1);
    _play([
      Step(text: '${josa(save.name, '은', '는')} ${josa(it.name, '을', '를')} 사용했다!'),
      ..._toSteps(lines),
      ...extra,
    ], then: () => _turn('move 1', skip: 'item'));
  }

  String throwing = 'poke'; // 방금 던진 볼 (그림)

  // ───────── 볼 ─────────
  void throwBall(String id) {
    if (save.count(id) <= 0) return;
    save.addItem(id, -1);
    final ball = items[id]?.ball ?? 'poke';
    throwing = ball;
    _sync();
    final f = foe;
    final n = catchShakes(
        foe: f,
        hp: f.hp,
        maxHp: f.maxHp,
        status: f.status,
        ball: ball,
        turn: turn,
        caughtBefore: save.caught.contains(f.sp));
    final steps = <Step>[
      Step(text: '${josa(save.name, '은', '는')} ${josa(items[id]?.name ?? '볼', '을', '를')} 던졌다!', anim: 'throw'),
      for (var k = 0; k < min(n, 3); k++) Step(text: k == 0 ? '흔들…' : k == 1 ? '흔들… 흔들…' : '흔들… 흔들… 흔들…', anim: 'shake'),
    ];
    if (n >= 4) {
      steps.add(Step(text: '신난다! ${josa(f.name, '을', '를')} 잡았다!', anim: 'caught'));
      f.ball = ball;
      if (ball == 'heal') {
        f.hp = f.maxHp; // 힐볼: 잡은 포켓몬 회복
        f.status = '';
      }
      _play(steps, then: () => _caught(f));
    } else {
      steps.add(Step(
          text: const ['안 돼! 포켓몬이 볼에서 나와 버렸다!', '아앗! 잡았다고 생각했는데!', '아깝다! 조금만 더 하면 잡을 수 있었는데!', '으아~! 거의 잡았는데!'][min(n, 3)],
          anim: 'out'));
      _play(steps, then: () => _turn('move 1', skip: 'ball'));
    }
  }

  void _caught(Mon f) {
    caughtMon = f;
    f.caughtAt = DateTime.now().millisecondsSinceEpoch;
    final isNew = !save.caught.contains(f.sp); // 처음 잡은 포켓몬이면 도감 화면 (원작처럼)
    save.caught.add(f.sp);
    save.stats['catch'] = (save.stats['catch'] ?? 0) + 1;
    final toBox = save.party.length >= 6;
    if (toBox) {
      save.box.add(f);
    } else {
      save.party.add(f);
    }
    _play([
      if (isNew) Step(text: '${josa(f.name, '의', '의')} 자료가\n포켓몬 도감에 새로 등록되었다!'),
      if (isNew) Step(text: '${f.species.name}의 도감 정보', anim: 'dex', animTag: foeTag),
      if (toBox) Step(text: '${josa(f.name, '은', '는')} 박준호의 PC로 보내졌다!'),
    ], then: () => _finish('caught'));
  }

  // ───────── 끝 ─────────
  void run() {
    if (phase == Phase.busy || phase == Phase.end) return;
    if (!wild) {
      text = '안 돼! 승부 중에 상대에게 등을 보일 수 없다!';
      notifyListeners();
      return;
    }
    _play([const Step(text: '무사히 도망쳤다!')], then: () => _finish('run'));
  }

  void _finish(String r) {
    _sync();
    result = r;
    // 잡아도 경험치 (11/24 준호님 — 5세대부터 원작도 그렇게)
    if (r == 'win' || r == 'caught') {
      _gainExp();
      return;
    }
    if (r == 'lose') {
      save.stats['lose'] = (save.stats['lose'] ?? 0) + 1;
      if (!wild) {
        lostMoney = loseMoney(party, save.money);
        save.money -= lostMoney;
      }
      _play([
        Step(text: '${josa(save.name, '은', '는')} 싸울 수 있는 포켓몬이 없다!'),
        if (!wild && lostMoney > 0) Step(text: '${josa(save.name, '은', '는')} 상대에게 ₩$lostMoney을 지불했다…'),
        Step(text: '${save.name}의 눈앞이 캄캄해졌다…'),
      ], then: _done);
      return;
    }
    _done();
  }

  void _done() {
    phase = Phase.end;
    eng.dispose();
    save.changed();
    notifyListeners();
    onEnd?.call();
  }

  /// 이긴 뒤: 싸움에 나온(살아 있는) 포켓몬에게 경험치·노력치 → 레벨업·새 기술·진화
  void _gainExp() {
    final steps = <Step>[];
    final pending = <({Mon mon, int move})>[];
    final evolves = <({Mon mon, int to})>[];
    final who = [for (final i in joined) if (party[i].hp > 0) party[i]];
    // 친밀도: 함께 싸워 이기면 +1 (원작의 '같이 걷기' 대신)
    for (final m in who) {
      m.happy = min(255, m.happy + 1);
    }
    // 학습장치(켜 두면): 싸우지 않은 파티 포켓몬도 절반 (11/23 준호님)
    final rest = expShareOn ? [for (var i = 0; i < party.length; i++) if (!joined.contains(i) && party[i].hp > 0) party[i]] : <Mon>[];
    for (final f in foes) {
      for (final m in [...who, ...rest]) {
        final g = who.contains(m) ? expGain(f, trainer: !wild, share: who.length) : max(1, expGain(f, trainer: !wild, share: 1) ~/ 2);
        addEv(m, f.species);
        final before = m.stats;
        final lu = addExp(m, g);
        steps.add(Step(text: '${josa(m.name, '은', '는')} $g 경험치를 얻었다!'));
        if (lu.to > lu.from) {
          final after = m.stats;
          steps.add(Step(text: '${m.name}의 레벨이 ${lu.to}${_ro(lu.to)} 올랐다!'));
          // 원작: 오른 만큼 → 누르면 지금 능력치
          steps.add(Step(text: '${m.name}의 레벨이 ${lu.to}${_ro(lu.to)} 올랐다!', anim: 'lvup1', data: {'b': before, 'a': after}));
          steps.add(Step(text: '${m.name}의 레벨이 ${lu.to}${_ro(lu.to)} 올랐다!', anim: 'lvup2', data: {'b': before, 'a': after}));
          for (final mv in lu.newMoves) {
            if (m.moves.length < 4) {
              m.moves.add([mv, dex.moves[mv]?.pp ?? 10]);
              steps.add(Step(text: '${josa(m.name, '은', '는')} ${josa(dex.moves[mv]?.name ?? '', '을', '를')} 배웠다!'));
            } else {
              pending.add((mon: m, move: mv));
            }
          }
          final to = evolveTo(m);
          if (to != null) evolves.add((mon: m, to: to));
        }
      }
    }
    if (!wild) {
      steps.insert(0, Step(text: '${josa(foeTrainer, '과', '와')}의 승부에서 이겼다!', anim: 'trainer', animTag: 'e0'));
      save.money += prize;
      steps.add(Step(text: '${josa(save.name, '은', '는')} 상금으로 ₩$prize을 손에 넣었다!'));
      for (final (id, n) in gifts) {
        save.addItem(id, n);
        final nm = items[id]?.name ?? id;
        steps.add(Step(text: '${josa(save.name, '은', '는')} ${josa(nm, '을', '를')} ${n > 1 ? '$n개 ' : ''}받았다!'));
      }
    }
    save.stats['win'] = (save.stats['win'] ?? 0) + 1;
    _play(steps, then: () => _learnNext(pending, evolves));
  }

  List<({Mon mon, int move})> _pendingLearn = [];
  List<({Mon mon, int to})> _pendingEvo = [];

  void _learnNext(List<({Mon mon, int move})> pending, List<({Mon mon, int to})> evolves) {
    _pendingLearn = pending;
    _pendingEvo = evolves;
    if (_pendingLearn.isEmpty) return _evolveNext();
    learning = _pendingLearn.removeAt(0);
    final l = learning!;
    phase = Phase.learn;
    text = '${josa(l.mon.name, '은', '는')} ${josa(dex.moves[l.move]?.name ?? '', '을', '를')} 배우고 싶다…\n어떤 기술을 잊게 할까?';
    notifyListeners();
    if (autoOn) _autoLater(_autoLearn);
  }

  /// k = 잊을 기술 칸 (null = 배우지 않음)
  void learnPick(int? k) {
    final l = learning;
    if (l == null) return;
    learning = null;
    final name = dex.moves[l.move]?.name ?? '';
    final steps = <Step>[];
    if (k == null) {
      steps.add(Step(text: '${josa(l.mon.name, '은', '는')} 결국 ${josa(name, '을', '를')} 배우지 않았다!'));
    } else {
      final old = dex.moves[l.mon.moves[k][0]]?.name ?? '';
      l.mon.moves[k] = [l.move, dex.moves[l.move]?.pp ?? 10];
      steps.add(Step(text: '1, 2의… 짠! ${josa(l.mon.name, '은', '는')} ${josa(old, '을', '를')} 깨끗이 잊었다!'));
      steps.add(Step(text: '그리고 ${josa(l.mon.name, '은', '는')} 새로 ${josa(name, '을', '를')} 배웠다!'));
    }
    _play(steps, then: () => _learnNext(_pendingLearn, _pendingEvo));
  }

  void _evolveNext() {
    if (_pendingEvo.isEmpty) return _done();
    final e = _pendingEvo.removeAt(0);
    final before = e.mon.name;
    final fromSp = e.mon.sp;
    _play([
      Step(text: '어라…!? ${josa(before, '의', '의')} 모습이…!', anim: 'evo0', data: {'from': fromSp, 'to': e.to, 'sh': e.mon.shiny}),
    ], then: () {
      final extra = evolve(e.mon, e.to);
      save.seen.add(e.to);
      save.caught.add(e.to);
      _play([
        Step(
            text: '축하합니다! ${josa(before, '은', '는')} ${josa(e.mon.species.name, '으로', '로')} 진화했습니다!',
            anim: 'evo1',
            data: {'from': fromSp, 'to': e.to, 'sh': e.mon.shiny}),
        if (extra != null) Step(text: '어라? 빈 몬스터볼 안에\n${josa(extra.species.name, '이', '가')} 생겼다!'),
      ],
          then: _evolveNext);
    });
  }

  bool _gone = false;
  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners(); // 나간 뒤에 남은 타이머가 불러도 멈추지 않게
  }

  @override
  void dispose() {
    _gone = true;
    _autoT?.cancel();
    _clickT?.cancel();
    _t?.cancel();
    super.dispose();
  }

  // ───────── 기록 줄 → 대사 ─────────
  static const _statKo = {
    'atk': '공격',
    'def': '방어',
    'spa': '특수공격',
    'spd': '특수방어',
    'spe': '스피드',
    'accuracy': '명중률',
    'evasion': '회피율'
  };

  String _tagOf(String ident) {
    // "p1a: m0" → m0
    final i = ident.indexOf(': ');
    return i < 0 ? ident : ident.substring(i + 2).trim();
  }

  int? _hpOf(String h) {
    if (h.startsWith('0')) return 0;
    final m = RegExp(r'^(\d+)/').firstMatch(h);
    return m == null ? null : int.parse(m.group(1)!);
  }

  String? _stOf(String h) {
    if (h.contains('fnt')) return '';
    final p = h.split(' ');
    return p.length > 1 ? p[1] : '';
  }

  String _moveKo(String en) {
    final id = dex.moveByEn[Dex.sdId(en)];
    return id == null ? en : (dex.moves[id]?.name ?? en);
  }

  List<Step> _toSteps(List<String> lines) {
    final out = <Step>[];
    var skipNext = false;
    for (var k = 0; k < lines.length; k++) {
      final line = lines[k];
      if (skipNext) {
        skipNext = false;
        continue;
      }
      final p = line.split('|');
      if (p.length < 2) continue;
      final cmd = p[1];
      String a(int i) => i < p.length ? p[i] : '';
      final from = p.where((x) => x.startsWith('[from]')).map((x) => x.substring(6).trim()).firstOrNull ?? '';
      switch (cmd) {
        case 'split':
          // 다음 줄(정확한 값)만 쓰고 그다음(공개용) 줄은 건너뜀
          final sec = k + 1 < lines.length ? lines[k + 1] : '';
          out.addAll(_toSteps([sec]));
          k++;
          skipNext = true;
        case 'move':
          final mvId = dex.moveByEn[Dex.sdId(a(3))];
          final mv = mvId == null ? null : dex.moves[mvId];
          out.add(Step(
              text: '${who(_tagOf(a(2)))}의 ${_moveKo(a(3))}!',
              anim: 'move',
              animTag: _tagOf(a(2)),
              data: {'type': mv?.type ?? 1, 'cls': mv?.cls ?? 'P'}));
        case '-damage':
          final t = _tagOf(a(2));
          final hp = _hpOf(a(3));
          String? txt;
          if (from == 'psn' || from == 'tox') txt = '${josa(who(t), '은', '는')} 독의 데미지를 입고 있다!';
          if (from == 'brn') txt = '${josa(who(t), '은', '는')} 화상의 데미지를 입고 있다!';
          if (from == 'confusion') txt = '영문도 모르고 자신을 공격했다!';
          if (from == 'Recoil' || from.contains('recoil')) txt = '${josa(who(t), '은', '는')} 반동으로 데미지를 입었다!';
          if (from.contains('Sandstorm')) txt = '모래바람이 ${josa(who(t), '을', '를')} 덮쳤다!';
          if (from.contains('Hail')) txt = '싸라기눈이 ${josa(who(t), '을', '를')} 덮쳤다!';
          if (from.contains('Leech Seed')) txt = '씨뿌리기가 ${who(t)}의 체력을 빼앗는다!';
          final resid = from == 'psn' || from == 'tox' || from == 'brn';
          out.add(Step(
              hpTag: t,
              hp: hp,
              status: _stOf(a(3)),
              text: txt,
              anim: resid ? 'st' : 'hit',
              data: resid ? {'st': from == 'tox' ? 'psn' : from} : null));
        case '-heal':
          final t = _tagOf(a(2));
          out.add(Step(hpTag: t, hp: _hpOf(a(3)), text: '${who(t)}의 체력이 회복되었다!'));
        case '-sethp':
          final t = _tagOf(a(2));
          out.add(Step(hpTag: t, hp: _hpOf(a(3))));
        case '-supereffective':
          out.add(const Step(text: '효과가 굉장했다!'));
        case '-resisted':
          out.add(const Step(text: '효과가 별로인 듯하다…'));
        case '-immune':
          out.add(Step(text: '${who(_tagOf(a(2)))}에게는 효과가 없는 것 같다…'));
        case '-crit':
          out.add(const Step(text: '급소에 맞았다!'));
        case '-miss':
          out.add(Step(text: a(3).isEmpty ? '${who(_tagOf(a(2)))}의 공격은 빗나갔다!' : '${who(_tagOf(a(3)))}에게는 맞지 않았다!'));
        case '-fail':
        case '-notarget':
          out.add(const Step(text: '그러나 실패했다!'));
        case 'faint':
          final t = _tagOf(a(2));
          out.add(Step(hpTag: t, hp: 0, faint: true, anim: 'faint', text: '${josa(who(t), '은', '는')} 쓰러졌다!'));
        case '-status':
          final t = _tagOf(a(2));
          final s = a(3);
          final msg = switch (s) {
            'par' => '마비되어 기술이 나오기 어려워졌다!',
            'brn' => '화상을 입었다!',
            'psn' => '독에 걸렸다!',
            'tox' => '맹독을 입었다!',
            'slp' => '잠들어 버렸다!',
            'frz' => '얼어붙었다!',
            _ => '상태가 바뀌었다!',
          };
          out.add(Step(hpTag: t, status: s, text: '${josa(who(t), '은', '는')} $msg', anim: 'st', data: {'st': s == 'tox' ? 'psn' : s}));
        case '-curestatus':
          final t = _tagOf(a(2));
          final msg = switch (a(3)) {
            'slp' => '눈을 떴다!',
            'frz' => '얼음 상태가 나았다!',
            'par' => '마비가 풀렸다!',
            'brn' => '화상이 나았다!',
            _ => '독이 빠졌다!',
          };
          out.add(Step(hpTag: t, status: '', text: '${josa(who(t), '은', '는')} $msg'));
        case 'cant':
          final t = _tagOf(a(2));
          final msg = switch (a(3)) {
            'par' => '몸이 저려서 움직일 수 없다!',
            'slp' => '쿨쿨 잠들어 있다.',
            'frz' => '얼어 버려서 움직일 수 없다!',
            'flinch' => '풀이 죽어서 기술을 쓸 수 없다!',
            'recharge' => '공격의 반동으로 움직일 수 없다!',
            _ => '움직일 수 없다!',
          };
          final cs = a(3);
          out.add(Step(
              text: '${josa(who(t), '은', '는')} $msg',
              anim: (cs == 'par' || cs == 'slp' || cs == 'frz') ? 'st' : null,
              animTag: t,
              data: {'st': cs}));
        case '-boost':
        case '-unboost':
          final t = _tagOf(a(2));
          final n = int.tryParse(a(4)) ?? 1;
          final st = _statKo[a(3)] ?? a(3);
          final up = cmd == '-boost';
          final how = n <= 0
              ? (up ? '더 이상 올라가지 않는다!' : '더 이상 떨어지지 않는다!')
              : n == 1
                  ? (up ? '올라갔다!' : '떨어졌다!')
                  : n == 2
                      ? (up ? '크게 올라갔다!' : '크게 떨어졌다!')
                      : (up ? '매우 크게 올라갔다!' : '매우 크게 떨어졌다!');
          out.add(Step(text: '${who(t)}의 ${josa(st, '이', '가')} $how', anim: n <= 0 ? null : (up ? 'up' : 'down'), animTag: t));
        case '-start':
          final t = _tagOf(a(2));
          if (a(3).contains('confusion')) out.add(Step(text: '${josa(who(t), '은', '는')} 혼란에 빠졌다!'));
          if (a(3).contains('Leech Seed')) out.add(Step(text: '${who(t)}에게 씨앗을 심었다!'));
          if (a(3).contains('Substitute')) out.add(Step(text: '${who(t)}의 대타가 나타났다!'));
        case '-end':
          final t = _tagOf(a(2));
          if (a(3).contains('confusion')) out.add(Step(text: '${josa(who(t), '은', '는')} 혼란이 풀렸다!'));
        case '-activate':
          final t = _tagOf(a(2));
          if (a(3).contains('confusion')) out.add(Step(text: '${josa(who(t), '은', '는')} 혼란에 빠져 있다!'));
          if (a(3).contains('Protect')) out.add(Step(text: '${josa(who(t), '은', '는')} 공격으로부터 몸을 지켰다!'));
        case '-singleturn':
          final t = _tagOf(a(2));
          if (a(3).contains('Protect')) out.add(Step(text: '${josa(who(t), '은', '는')} 방어 태세에 들어갔다!'));
        case '-weather':
          final w = a(2);
          final msg = switch (w) {
            'RainDance' => '비가 내리기 시작했다!',
            'SunnyDay' => '햇살이 강해졌다!',
            'Sandstorm' => '모래바람이 불기 시작했다!',
            'Hail' => '싸라기눈이 내리기 시작했다!',
            'none' => '날씨가 원래대로 돌아왔다.',
            _ => null,
          };
          if (msg != null && !line.contains('[upkeep]')) out.add(Step(text: msg));
        case '-ohko':
          out.add(const Step(text: '일격필살!'));
        case '-hitcount':
          out.add(Step(text: '${a(3)}번 맞았다!'));
        case '-prepare':
          out.add(Step(text: '${josa(who(_tagOf(a(2))), '은', '는')} 힘을 모으고 있다!'));
        case '-skip':
          final t = _tagOf(a(2));
          if (a(3) == 'wrong') out.add(Step(text: '${josa(who(t), '은', '는')} 머뭇거리고 있다!'));
        case 'switch':
        case 'drag':
          final t = _tagOf(a(2));
          final hp = _hpOf(a(4));
          if (t.startsWith('m')) {
            out.add(Step(switchTag: t, hpTag: t, hp: hp, anim: 'send', text: '가랏! ${monOf(t).name}!'));
          } else {
            out.add(Step(
                switchTag: t,
                hpTag: t,
                hp: hp,
                anim: 'send',
                text: wild ? null : '${josa(foeTrainer, '은', '는')} ${josa(monOf(t).name, '을', '를')} 내보냈다!'));
            save.seen.add(monOf(t).sp);
          }
        default:
          break;
      }
    }
    return out;
  }
}


/// 숫자 뒤 '(으)로' (읽는 소리 끝 받침: 0영·3삼·6육·10십·100백 → 으로, 나머지·ㄹ받침(1일·7칠·8팔) → 로)
String _ro(int n) {
  if (n % 10 == 0) return '으로';
  return const {3, 6}.contains(n % 10) ? '으로' : '로';
}
