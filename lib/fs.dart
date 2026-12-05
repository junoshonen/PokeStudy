// 사이트 파일 받기 (게임은 웹 전용)
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<String?> fetchText(String url) async {
  try {
    final r = await web.window.fetch(url.toJS, web.RequestInit(cache: 'no-store')).toDart;
    if (!r.ok) return null;
    return (await r.text().toDart).toDart;
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> fetchBytes(String url) async {
  try {
    final r = await web.window.fetch(url.toJS, web.RequestInit(cache: 'no-store')).toDart;
    if (!r.ok) return null;
    return (await r.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
