import 'package:flutter/widgets.dart';

typedef HostMessageHandler = void Function(Map<String, dynamic> message);

abstract class RealtimeChartHost {
  Future<void> runJs(String script);
  void setMessageHandler(HostMessageHandler handler);
  Widget build({required double width, required double height});
  void dispose();
}

typedef RealtimeChartHostBuilder =
    RealtimeChartHost Function({required String html});
