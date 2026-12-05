// Daily Anatomy 화면을 게임 안에 띄우기 + 신호 받기 (약속은 DATA.md)
// Daily Anatomy 사이트를 iframe으로 띄우고(?embed=poke), 문제를 풀 때마다 오는 신호(start·graded·shown·done·exit)를
// 게임이 받아 전투 한 턴·알 +1로 쓴다. 게임은 '전투 중이니 잠깐 멈춤'(lock)만 보낸다.
// iframe은 하나만 만들어 계속 씀 (모험 ↔ 산책을 오가도 Daily Anatomy를 다시 안 띄움)
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// 띄울 Daily Anatomy 주소. 같은 주소(junoshonen.github.io) 아래여야 신호를 주고받음
const String daUrl = String.fromEnvironment('DA_URL', defaultValue: '/Daily_anatomy_web/?embed=poke');

/// Daily Anatomy에서 온 신호 하나
class DaEvent {
  final String t; // start · graded · shown · done · exit · ready
  final Map<String, Object?> d;
  DaEvent(this.t, this.d);
  String get qid => (d['qid'] ?? '') as String;
  String get card => (d['card'] ?? '') as String;
  String get type => (d['type'] ?? '') as String; // ttang·cloze·mcq·short·rtype·jokbo
  String get name => (d['name'] ?? '') as String;
  bool get study => d['study'] == true; // 학습: 맞든 틀리든 한 턴
  bool get right => d['right'] == true;
  bool get timed => d['timed'] == true;
  bool get answered => d['answered'] == true;
}

class DaBridge {
  web.HTMLIFrameElement? _frame;
  final _listeners = <void Function(DaEvent)>[];
  bool _bound = false;
  bool _lockOn = false;
  String _lockText = '';

  /// 신호 받기 (화면마다 하나씩 붙였다 뗌)
  void listen(void Function(DaEvent) f) {
    _bind();
    _listeners.add(f);
  }

  void unlisten(void Function(DaEvent) f) => _listeners.remove(f);

  void _bind() {
    if (_bound) return;
    _bound = true;
    web.window.addEventListener(
        'message',
        ((web.MessageEvent e) {
          if (e.origin != web.window.location.origin) return;
          final d = e.data.dartify();
          if (d is! Map || d['src'] != 'da') return;
          final ev = DaEvent('${d['t']}', {for (final k in d.keys) '$k': d[k]});
          if (ev.t == 'ready') _sendLock(); // 새로 켜졌으면 지금 잠금 상태를 다시 알려 줌
          for (final f in List.of(_listeners)) {
            f(ev);
          }
        }).toJS);
  }

  /// 전투 중엔 Daily Anatomy에서 답을 못 고르게 (text = 풀기 화면에 띄울 말)
  void lock(bool on, [String text = '']) {
    if (on == _lockOn && text == _lockText) return;
    _lockOn = on;
    _lockText = text;
    _sendLock();
  }

  void _sendLock() {
    try {
      _frame?.contentWindow?.postMessage({'src': 'poke', 't': 'lock', 'on': _lockOn, 'text': _lockText}.jsify(), web.window.location.origin.toJS);
    } catch (e) {
      debugPrint('lock post $e');
    }
  }

  web.HTMLIFrameElement get frame {
    final f = _frame;
    if (f != null) return f;
    final n = web.document.createElement('iframe') as web.HTMLIFrameElement;
    n.src = daUrl;
    n.style
      ..border = '0'
      ..width = '100%'
      ..height = '100%';
    n.allow = 'clipboard-write';
    return _frame = n;
  }
}

final daBridge = DaBridge();

bool _registered = false;

/// Daily Anatomy 화면 (게임 칸 안에)
class DaFrame extends StatelessWidget {
  const DaFrame({super.key});
  @override
  Widget build(BuildContext context) {
    if (!_registered) {
      _registered = true;
      ui_web.platformViewRegistry.registerViewFactory('da-frame', (int id) => daBridge.frame);
    }
    return const HtmlElementView(viewType: 'da-frame');
  }
}
