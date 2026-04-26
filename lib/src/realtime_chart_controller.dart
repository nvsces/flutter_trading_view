import 'dart:async';

import 'realtime_candle.dart';

class RealtimeTick {
  final double price;
  final int timeMs;
  const RealtimeTick({required this.price, required this.timeMs});
}

enum RealtimeChartCommandKind { tick, candle }

class RealtimeChartCommand {
  final RealtimeChartCommandKind kind;
  final RealtimeTick? tick;
  final RealtimeCandle? candle;

  const RealtimeChartCommand._(this.kind, {this.tick, this.candle});

  factory RealtimeChartCommand.tick(RealtimeTick tick) =>
      RealtimeChartCommand._(RealtimeChartCommandKind.tick, tick: tick);

  factory RealtimeChartCommand.candle(RealtimeCandle candle) =>
      RealtimeChartCommand._(RealtimeChartCommandKind.candle, candle: candle);

  bool get isTick => kind == RealtimeChartCommandKind.tick;
  bool get isCandle => kind == RealtimeChartCommandKind.candle;
}

class RealtimeChartController {
  final _controller = StreamController<RealtimeChartCommand>.broadcast();

  Stream<RealtimeChartCommand> get stream => _controller.stream;

  void pushTick({required double price, required int timeMs}) {
    _controller.add(
      RealtimeChartCommand.tick(RealtimeTick(price: price, timeMs: timeMs)),
    );
  }

  void pushCandle(RealtimeCandle candle) {
    _controller.add(RealtimeChartCommand.candle(candle));
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}
