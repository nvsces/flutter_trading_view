import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'realtime_chart_host.dart';

RealtimeChartHost createRealtimeChartHost({required String html}) =>
    _WebRealtimeChartHost(html: html);

int _idCounter = 0;

class _WebRealtimeChartHost implements RealtimeChartHost {
  _WebRealtimeChartHost({required String html}) : _html = html {
    _viewType = 'realtime-trading-chart-${_idCounter++}';
    _iframe = web.HTMLIFrameElement()
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allowFullscreen = true
      ..setAttribute(
        'sandbox',
        'allow-scripts allow-same-origin allow-popups allow-forms',
      )
      ..setAttribute('srcdoc', _html);

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int _) => _iframe,
    );

    _messageListener = (web.Event event) {
      final messageEvent = event as web.MessageEvent;
      if (messageEvent.source != _iframe.contentWindow) return;
      final handler = _handler;
      if (handler == null) return;
      final data = messageEvent.data;
      if (data == null) return;
      final raw = (data as JSAny?).dartify();
      if (raw is! String) return;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) handler(decoded);
      } catch (_) {}
    }.toJS;
    web.window.addEventListener('message', _messageListener);
  }

  final String _html;
  late final String _viewType;
  late final web.HTMLIFrameElement _iframe;
  late final web.EventListener _messageListener;
  HostMessageHandler? _handler;

  @override
  Future<void> runJs(String script) async {
    final contentWindow = _iframe.contentWindow;
    if (contentWindow == null) return;
    final payload = jsonEncode({'type': 'eval', 'script': script});
    contentWindow.postMessage(payload.toJS, '*'.toJS);
  }

  @override
  void setMessageHandler(HostMessageHandler handler) {
    _handler = handler;
  }

  @override
  Widget build({required double width, required double height}) {
    return SizedBox(
      width: width,
      height: height,
      child: HtmlElementView(viewType: _viewType),
    );
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _messageListener);
  }
}
