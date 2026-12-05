// PokéStudy ↔ 포켓몬 쇼다운 전투 엔진(content/game/psb.js, tools/game/psb_glue.js)
// 게임은 웹 전용이라 JS를 바로 부름
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'dex.dart';
import 'px.dart' show gameContent;

Completer<void>? _loading;

/// 엔진(약 6MB) 불러오기 — 처음 모험할 때 한 번
Future<void> loadEngine() {
  if (globalContext.has('PSB')) return Future.value();
  if (_loading != null) return _loading!.future;
  final c = _loading = Completer<void>();
  final s = web.document.createElement('script') as web.HTMLScriptElement;
  s.src = gameContent('game/psb.js');
  s.onload = ((web.Event _) => c.complete()).toJS;
  s.onerror = ((web.Event _) {
    _loading = null;
    c.completeError('전투 엔진을 불러오지 못했습니다');
  }).toJS;
  web.document.head!.append(s);
  return c.future;
}

JSObject get _psb => globalContext['PSB'] as JSObject;

String _call(String m, List<Object?> args) {
  final r = _psb.callMethodVarArgs(m.toJS, [
    for (final a in args)
      a == null
          ? false.toJS
          : a is String
              ? a.toJS
              : a is int
                  ? a.toJS
                  : a is double
                      ? a.toJS
                      : a is bool
                          ? a.toJS
                          : (a.toString()).toJS
  ]);
  if (r == null) return '';
  if (r.isA<JSString>()) return (r as JSString).toDart;
  if (r.isA<JSNumber>()) return '${(r as JSNumber).toDartInt}';
  return '';
}

/// 쇼다운 세트 (내 포켓몬 → 엔진). name = 우리 쪽 번호('m0'…)로 넣어서 나중에 짝을 찾음
Map<String, dynamic> toSet(Mon m, String tag) {
  final s = m.species;
  final st = ['hp', 'atk', 'def', 'spa', 'spd', 'spe'];
  final nat = dex.natures.where((n) => n.id == m.nature).firstOrNull;
  return {
    'name': tag,
    'species': Dex.sdSpecies(s.en),
    'level': m.lv,
    'gender': m.gender == 'm' ? 'M' : m.gender == 'f' ? 'F' : 'N',
    'shiny': m.shiny,
    'ability': dex.abilities[m.ability]?.en ?? '',
    'nature': nat?.en ?? 'Hardy',
    'moves': [for (final mv in m.moves) dex.moves[mv[0]]?.en ?? 'Tackle'],
    'ivs': {for (var k = 0; k < 6; k++) st[k]: m.iv[k]},
    'evs': {for (var k = 0; k < 6; k++) st[k]: m.ev[k]},
    'item': '',
  };
}

class Engine {
  final int id;
  Engine._(this.id);

  /// 전투 시작. p1 = 내 파티, p2 = 상대 (HP·PP·상태 이어받음)
  static Engine create(List<Mon> p1, List<Mon> p2, {String p1name = '나', String p2name = '상대'}) {
    final r = DateTime.now().microsecondsSinceEpoch;
    final json = jsonEncode({
      'seed': [r & 0xFFFF, (r >> 16) & 0xFFFF, (r >> 8) & 0xFFFF, (r >> 24) & 0xFFFF],
      'p1': [for (var i = 0; i < p1.length; i++) toSet(p1[i], 'm$i')],
      'p2': [for (var i = 0; i < p2.length; i++) toSet(p2[i], 'e$i')],
      'p1name': p1name,
      'p2name': p2name,
      'pp': {
        'p1': [for (final m in p1) [for (final mv in m.moves) mv[1]]],
        'p2': [for (final m in p2) [for (final mv in m.moves) mv[1]]],
      },
      'hp': {'p1': [for (final m in p1) m.hp], 'p2': [for (final m in p2) m.hp]},
      'st': {'p1': [for (final m in p1) m.status], 'p2': [for (final m in p2) m.status]},
    });
    return Engine._(int.parse(_call('create', [json])));
  }

  List<String> _lines(String s) => s.isEmpty ? [] : List<String>.from(jsonDecode(s));

  List<String> log() => _lines(_call('log', [id]));

  /// 한 턴. skip = 내 포켓몬이 행동 못 하는 이유('wrong' 문제 틀림 · 'ball' · 'item'), mul = 내 데미지 배수
  List<String> choose(String c1, String c2, {String? skip, double mul = 1}) =>
      _lines(_call('choose', [id, c1, c2, skip, mul]));

  Map<String, dynamic> state() => jsonDecode(_call('state', [id]));

  List<String> setHp(String side, int slot, int hp) => _lines(_call('setHp', [id, side, slot, hp]));
  List<String> cure(String side, int slot) => _lines(_call('cureStatus', [id, side, slot]));
  List<String> revive(String side, int slot, int hp) => _lines(_call('revive', [id, side, slot, hp]));
  List<String> boost(String side, int slot, String stat, int n) => _lines(_call('boost', [id, side, slot, stat, n]));
  List<String> addPp(String side, int slot, int k, int amount) => _lines(_call('addPp', [id, side, slot, k, amount]));
  void dispose() => _call('destroy', [id]);
}
