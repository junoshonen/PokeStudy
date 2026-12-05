// PokéStudy 세이브 (구글 계정 하나에 하나: users/{uid}/game/save). 미리보기는 저장 안 함(메모리만)
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'dex.dart';
import 'items.dart' show itemIdOf;
import 'link.dart';
import 'px.dart' show gameTextSpeed;

class GameSave extends ChangeNotifier {
  bool loaded = false;
  bool exists = false;
  String name = '';
  String gender = 'm';
  List<Mon> party = [];
  List<Mon> box = [];
  int money = 3000; // 원작 처음 돈
  Map<String, int> items = {'poke-ball': 5, 'potion': 3}; // 가방 (도구 id → 개수)
  Set<int> seen = {}, caught = {};
  Map<String, int> stats = {}; // 플레이 이력: q(푼 문제) r(맞힘) win lose catch …
  Map<String, dynamic> opts = {}; // 설정
  String? lastSet; // 마지막에 고른 학습·퀴즈
  int startedAt = 0;

  DocumentReference<Map<String, dynamic>>? get _doc => link.user == null
      ? null
      : FirebaseFirestore.instance.collection('users').doc(link.user!.uid).collection('game').doc('save');

  Future<void> load() async {
    loaded = false;
    exists = false;
    final d = _doc;
    if (gameOnline && d != null) {
      try {
        final s = await d.get();
        if (s.exists) _from(s.data()!);
      } catch (e) {
        debugPrint('game save load $e');
      }
    }
    loaded = true;
    notifyListeners();
  }

  void _from(Map<String, dynamic> j) {
    exists = true;
    name = j['name'] ?? '';
    gender = j['gender'] ?? 'm';
    party = [for (final m in (j['party'] as List? ?? [])) Mon.fromJson(Map<String, dynamic>.from(m))];
    box = [for (final m in (j['box'] as List? ?? [])) Mon.fromJson(Map<String, dynamic>.from(m))];
    money = j['money'] ?? 3000;
    items = {};
    (j['items'] as Map? ?? {}).forEach((k, v) {
      final id = itemIdOf('$k'); // 예전 짧은 이름(poke) → poke-ball
      items[id] = (items[id] ?? 0) + (v as num).toInt();
    });
    items.removeWhere((k, v) => v <= 0);
    seen = Set<int>.from(j['seen'] ?? []);
    caught = Set<int>.from(j['caught'] ?? []);
    stats = Map<String, int>.from(j['stats'] ?? {});
    opts = Map<String, dynamic>.from(j['opts'] ?? {});
    lastSet = j['lastSet'];
    gameTextSpeed = (opts['spd'] as num?)?.toInt() ?? 2;
    startedAt = j['startedAt'] ?? 0;
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'name': name,
        'gender': gender,
        'party': [for (final m in party) m.toJson()],
        'box': [for (final m in box) m.toJson()],
        'money': money,
        'items': items,
        'seen': seen.toList(),
        'caught': caught.toList(),
        'stats': stats,
        'opts': opts,
        if (lastSet != null) 'lastSet': lastSet,
        'startedAt': startedAt,
        'at': FieldValue.serverTimestamp(),
      };

  Timer? _t;

  /// 바뀌면 3초 모아서 서버에 씀
  void changed() {
    exists = true;
    notifyListeners();
    if (!gameOnline || _doc == null) return;
    _t?.cancel();
    _t = Timer(const Duration(seconds: 3), flush);
  }

  /// 지금 바로 서버에 씀. 성공하면 true
  Future<bool> flush() async {
    _t?.cancel();
    _t = null;
    final d = _doc;
    if (!gameOnline || d == null || !exists) return false;
    try {
      await d.set(toJson());
      savedAt = DateTime.now();
      lastError = null;
      return true;
    } on FirebaseException catch (e) {
      debugPrint('game save write $e');
      lastError = e.code;
      return false;
    } catch (e) {
      debugPrint('game save write $e');
      lastError = '$e';
      return false;
    }
  }

  DateTime? savedAt; // 마지막으로 서버에 쓴 때
  String? lastError; // 저장 실패 까닭 (permission-denied = 서버 규칙)

  /// 새로 시작 (이름·성별·스타팅)
  void startNew(String n, String g, Mon starter) {
    name = n;
    gender = g;
    party = [starter];
    box = [];
    money = 3000;
    items = {'poke-ball': 5, 'potion': 3};
    seen = {starter.sp};
    caught = {starter.sp};
    stats = {};
    startedAt = DateTime.now().millisecondsSinceEpoch;
    changed();
  }

  int count(String id) => items[id] ?? 0;
  void addItem(String id, int n) {
    items[id] = count(id) + n;
    if (items[id]! <= 0) items.remove(id);
  }

  /// 시작 메뉴로 오면 무료로 전부 회복 (포켓몬센터 대신, 준호님 11/18)
  void healAll() {
    for (final m in [...party, ...box]) {
      m.hp = m.maxHp;
      m.status = '';
      for (final mv in m.moves) {
        mv[1] = dex.moves[mv[0]]?.pp ?? mv[1];
      }
    }
    changed();
  }
}

final save = GameSave();
