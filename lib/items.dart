// PokéStudy 도구 (content/mon/items.json ← tools/mon/items.py): 볼·회복·상태·기력·PP·배틀 도구·진화의 돌·기술머신
import 'dart:convert';

import 'fs.dart' as fs;
import 'px.dart' show gameContent;
import 'save.dart';

class GameItem {
  final String id, name, cat, desc; // cat: ball med status revive pp battle evo happy(포핀) tm key(학습장치)
  final int price;
  final String? ball, cure, stat;
  final int? hp, revive, pp, move, happy; // happy = 친밀도 올리는 양
  final bool one;
  final bool keep; // 비전머신: 써도 안 없어짐
  GameItem(Map<String, dynamic> j)
      : id = j['id'],
        name = j['n'],
        cat = j['c'],
        desc = j['d'] ?? '',
        price = j['p'] ?? 0,
        ball = j['ball'],
        cure = j['cure'],
        stat = j['stat'] ?? (j['crit'] == 1 ? 'crit' : j['mist'] == 1 ? 'mist' : null),
        hp = j['hp'],
        revive = j['revive'],
        pp = j['pp'],
        move = j['move'],
        happy = j['happy'],
        one = j['one'] == 1,
        keep = j['keep'] == 1;
}

/// 상점·가방의 칸 (원작 가방 주머니 순서)
/// 학습장치를 켰는지 (가지고 있고 설정에서 끄지 않음)
bool get expShareOn => save.count('exp-share') > 0 && save.opts['expShare'] != false;

const pockets = [
  ('ball', '볼'),
  ('med', '회복'),
  ('battle', '배틀'),
  ('evo', '진화'),
  ('tm', '기술머신'), // 12/8 준호님: '모든 기술'을 기술머신 하나로 합침
  ('key', '중요한 물건'),
];

/// 그 주머니에 들어가는 분류
bool inPocket(GameItem it, String p) => switch (p) {
      'med' => it.cat == 'med' || it.cat == 'status' || it.cat == 'revive' || it.cat == 'pp',
      'evo' => it.cat == 'evo' || it.cat == 'happy', // 포핀(친밀도)은 진화 주머니에
      'tm' => it.cat == 'tm' || it.cat == 'tmx', // 기술머신 + 모든 기술 (12/8)
      _ => it.cat == p,
    };

class Items {
  final List<GameItem> list = [];
  final Map<String, GameItem> byId = {};
  final Map<int, List<int>> tmOf = {}; // 포켓몬 → 배울 수 있는 기술머신 번호
  final Map<int, List<(int, String)>> evoOf = {}; // 포켓몬 → (진화 후, 도구)
  bool ready = false;

  Future<void> load() async {
    if (ready) return;
    final t = await fs.fetchText(gameContent('mon/items.json'));
    if (t == null) throw '도구 자료를 불러오지 못했습니다';
    final j = jsonDecode(t) as Map<String, dynamic>;
    for (final x in j['items'] as List) {
      final it = GameItem(Map<String, dynamic>.from(x));
      list.add(it);
      byId[it.id] = it;
    }
    (j['tm'] as Map).forEach((k, v) => tmOf[int.parse(k)] = List<int>.from(v));
    (j['evo'] as Map).forEach((k, v) => evoOf[int.parse(k)] = [for (final e in v) (e[0] as int, e[1] as String)]);
    ready = true;
  }

  GameItem? operator [](String id) => byId[id];
}

final items = Items();

/// 예전 세이브의 짧은 볼 이름 → 도구 id
String itemIdOf(String k) => switch (k) {
      'poke' || 'great' || 'ultra' || 'net' || 'dusk' || 'quick' || 'timer' || 'repeat' || 'nest' || 'master' || 'heal' => '$k-ball',
      _ => k,
    };
