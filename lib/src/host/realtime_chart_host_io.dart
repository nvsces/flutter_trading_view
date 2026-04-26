import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'realtime_chart_host.dart';

RealtimeChartHost createRealtimeChartHost({required String html}) =>
    _IoRealtimeChartHost(html: html);

class _IoRealtimeChartHost implements RealtimeChartHost {
  _IoRealtimeChartHost({required String html}) : _html = html {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(false)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel(
        'TvBridge',
        onMessageReceived: (msg) {
          final handler = _handler;
          if (handler == null) return;
          try {
            final decoded = jsonDecode(msg.message);
            if (decoded is Map<String, dynamic>) handler(decoded);
          } catch (_) {}
        },
      )
      ..loadHtmlString(_html, baseUrl: 'https://localhost/');
  }

  final String _html;
  late final WebViewController _controller;
  HostMessageHandler? _handler;

  @override
  Future<void> runJs(String script) async {
    await _controller.runJavaScript(script);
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
      child: WebViewWidget(
        controller: _controller,
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
          Factory<VerticalDragGestureRecognizer>(
            () => VerticalDragGestureRecognizer(),
          ),
          Factory<HorizontalDragGestureRecognizer>(
            () => HorizontalDragGestureRecognizer(),
          ),
          Factory<ScaleGestureRecognizer>(() => ScaleGestureRecognizer()),
        },
      ),
    );
  }

  @override
  void dispose() {}
}
