import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_trading_view/flutter_trading_view.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flutter_trading_view example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const RealtimeChartDemoPage(),
    );
  }
}

class RealtimeChartDemoPage extends StatefulWidget {
  const RealtimeChartDemoPage({super.key});

  @override
  State<RealtimeChartDemoPage> createState() => _RealtimeChartDemoPageState();
}

class _RealtimeChartDemoPageState extends State<RealtimeChartDemoPage> {
  static const _intervals = [
    CandleInterval.tenSeconds,
    CandleInterval.oneMinute,
    CandleInterval.fiveMinutes,
  ];

  final _controller = RealtimeChartController();
  final _rng = Random();
  final _symbol = 'BTCUSDT';

  CandleInterval _interval = CandleInterval.tenSeconds;
  Timer? _tickTimer;
  Timer? _clockTimer;
  double _price = 77500;
  double _prevPrice = 77500;
  int _nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  int _newCandlesSinceStart = 0;
  int _lastBucket = 0;

  @override
  void initState() {
    super.initState();
    _lastBucket = _interval.bucketStart(_nowSec);

    _tickTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _prevPrice = _price;
      _price += (_rng.nextDouble() - 0.5) * 60;

      final ts = DateTime.now().millisecondsSinceEpoch;
      _controller.pushTick(price: _price, timeMs: ts);

      final bucket = _interval.bucketStart(ts ~/ 1000);
      if (bucket != _lastBucket) {
        _lastBucket = bucket;
        _newCandlesSinceStart += 1;
      }

      if (mounted) setState(() {});
    });

    _clockTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      setState(() {
        _nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      });
    });
  }

  Future<List<RealtimeCandle>> _loadCandles(CandleLoadRequest req) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final endSec =
        req.beforeTimeSec ?? (nowSec - (nowSec % req.interval.seconds));
    final rng = Random(endSec ^ req.interval.seconds);
    var price = 77500 + (rng.nextDouble() - 0.5) * 1500;
    final bars = <RealtimeCandle>[];
    for (var i = req.limit; i > 0; i--) {
      final t = endSec - i * req.interval.seconds;
      final open = price;
      final close = open + (rng.nextDouble() - 0.5) * 80;
      final high = max(open, close) + rng.nextDouble() * 40;
      final low = min(open, close) - rng.nextDouble() * 40;
      final vol = 500 + rng.nextDouble() * 4000;
      bars.add(
        RealtimeCandle(
          time: t,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: vol,
        ),
      );
      price = close;
    }
    return bars;
  }

  void _onIntervalChanged(CandleInterval i) {
    setState(() {
      _interval = i;
      _lastBucket = i.bucketStart(_nowSec);
      _newCandlesSinceStart = 0;
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _clockTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final secondsLeft = _interval.seconds - (_nowSec % _interval.seconds);
    final priceUp = _price >= _prevPrice;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatsBar(
                price: _price,
                priceUp: priceUp,
                secondsLeft: secondsLeft,
                interval: _interval,
                newCandles: _newCandlesSinceStart,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: RealtimeTradingChart(
                  controller: _controller,
                  onLoadCandles: _loadCandles,
                  symbol: _symbol,
                  interval: _interval,
                  intervals: _intervals,
                  onIntervalChanged: _onIntervalChanged,
                  historyPageSize: 200,
                  width: size.width - 16,
                  height: size.height - 32 - 80,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsBar extends StatelessWidget {
  const _StatsBar({
    required this.price,
    required this.priceUp,
    required this.secondsLeft,
    required this.interval,
    required this.newCandles,
  });

  final double price;
  final bool priceUp;
  final int secondsLeft;
  final CandleInterval interval;
  final int newCandles;

  @override
  Widget build(BuildContext context) {
    final priceColor = priceUp ? const Color(0xFF26A69A) : const Color(0xFFEF5350);
    final progress = 1 - (secondsLeft / interval.seconds);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131722),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                price.toStringAsFixed(2),
                style: TextStyle(
                  color: priceColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                priceUp ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                color: priceColor,
              ),
              const Spacer(),
              Text(
                'new candles: $newCandles',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: const Color(0xFF2A2E39),
                    valueColor: const AlwaysStoppedAnimation(
                      Color(0xFF2962FF),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 64,
                child: Text(
                  'next: ${secondsLeft}s',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
