import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'candle_interval.dart';
import 'candle_load_request.dart';
import 'chart_theme.dart';
import 'host/realtime_chart_host.dart';
import 'host/realtime_chart_host_factory.dart' as host_factory;
import 'realtime_candle.dart';
import 'realtime_chart_controller.dart';
import 'realtime_chart_html.dart';

typedef CandleLoader =
    Future<List<RealtimeCandle>> Function(CandleLoadRequest request);

class RealtimeTradingChart extends StatefulWidget {
  const RealtimeTradingChart({
    super.key,
    required this.controller,
    required this.onLoadCandles,
    required this.symbol,
    required this.interval,
    this.intervals = const [
      CandleInterval.oneMinute,
      CandleInterval.fiveMinutes,
      CandleInterval.thirtyMinutes,
      CandleInterval.oneHour,
      CandleInterval.fourHours,
    ],
    this.onIntervalChanged,
    this.historyPageSize = 200,
    this.theme = ChartTheme.dark,
    this.upColor = '#26a69a',
    this.downColor = '#ef5350',
    this.width = double.infinity,
    this.height = 400,
    this.historyTriggerThreshold = 10,
  });

  final RealtimeChartController controller;
  final CandleLoader onLoadCandles;
  final String symbol;
  final CandleInterval interval;
  final List<CandleInterval> intervals;
  final ValueChanged<CandleInterval>? onIntervalChanged;
  final int historyPageSize;
  final ChartTheme theme;
  final String upColor;
  final String downColor;
  final double width;
  final double height;
  final int historyTriggerThreshold;

  @override
  State<RealtimeTradingChart> createState() => _RealtimeTradingChartState();
}

class _RealtimeTradingChartState extends State<RealtimeTradingChart> {
  late RealtimeChartHost _host;
  StreamSubscription<RealtimeChartCommand>? _cmdSub;
  bool _ready = false;
  int _reloadToken = 0;

  @override
  void initState() {
    super.initState();
    _createHost();
  }

  void _createHost() {
    final html = RealtimeChartHtml.build(
      interval: widget.interval,
      dark: widget.theme == ChartTheme.dark,
      upColor: widget.upColor,
      downColor: widget.downColor,
      historyTriggerThreshold: widget.historyTriggerThreshold,
    );
    _host = host_factory.createRealtimeChartHost(html: html);
    _host.setMessageHandler(_onMessage);
    _cmdSub?.cancel();
    _cmdSub = widget.controller.stream.listen(_onCommand);
  }

  @override
  void didUpdateWidget(covariant RealtimeTradingChart old) {
    super.didUpdateWidget(old);

    final themeChanged = old.theme != widget.theme;
    if (themeChanged) {
      _cmdSub?.cancel();
      _host.dispose();
      _ready = false;
      setState(_createHost);
      return;
    }

    if (old.controller != widget.controller) {
      _cmdSub?.cancel();
      _cmdSub = widget.controller.stream.listen(_onCommand);
    }

    final intervalChanged = old.interval != widget.interval;
    final symbolChanged = old.symbol != widget.symbol;
    if (intervalChanged || symbolChanged) {
      _reloadChart();
    }
  }

  Future<void> _reloadChart() async {
    final token = ++_reloadToken;
    await _host.runJs(
      'window.tv && (window.tv.reset(), window.tv.setIntervalSec(${widget.interval.seconds}));',
    );
    final bars = await widget.onLoadCandles(
      CandleLoadRequest(
        interval: widget.interval,
        limit: widget.historyPageSize,
      ),
    );
    if (!mounted || token != _reloadToken) return;
    await _host.runJs(
      'window.tv && window.tv.setInitial(${jsonEncode(bars.map((b) => b.toJson()).toList())});',
    );
  }

  void _onMessage(Map<String, dynamic> msg) {
    final type = msg['type'];
    switch (type) {
      case 'ready':
        _ready = true;
        break;
      case 'loadInitial':
        _ready = true;
        _loadInitial();
        break;
      case 'loadHistory':
        final oldest = msg['oldestTime'];
        if (oldest is num) _loadHistory(oldest.toInt());
        break;
    }
  }

  Future<void> _loadInitial() async {
    final token = _reloadToken;
    final bars = await widget.onLoadCandles(
      CandleLoadRequest(
        interval: widget.interval,
        limit: widget.historyPageSize,
      ),
    );
    if (!mounted || token != _reloadToken) return;
    await _host.runJs(
      'window.tv && window.tv.setInitial(${jsonEncode(bars.map((b) => b.toJson()).toList())});',
    );
  }

  Future<void> _loadHistory(int oldestTime) async {
    final token = _reloadToken;
    final bars = await widget.onLoadCandles(
      CandleLoadRequest(
        interval: widget.interval,
        limit: widget.historyPageSize,
        beforeTimeSec: oldestTime,
      ),
    );
    if (!mounted || token != _reloadToken) return;
    await _host.runJs(
      'window.tv && window.tv.prependHistory(${jsonEncode(bars.map((b) => b.toJson()).toList())});',
    );
  }

  Future<void> _onCommand(RealtimeChartCommand cmd) async {
    if (!_ready) return;
    if (cmd.isTick) {
      final t = cmd.tick!;
      await _host.runJs(
        'window.tv && window.tv.pushTick({p:${t.price},t:${t.timeMs}});',
      );
    } else if (cmd.isCandle) {
      await _host.runJs(
        'window.tv && window.tv.pushCandle(${jsonEncode(cmd.candle!.toJson())});',
      );
    }
  }

  @override
  void dispose() {
    _cmdSub?.cancel();
    _host.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.theme == ChartTheme.dark;
    return Container(
      color: isDark ? Colors.black : Colors.white,
      width: widget.width,
      height: widget.height,
      child: Column(
        children: [
          _IntervalBar(
            intervals: widget.intervals,
            current: widget.interval,
            symbol: widget.symbol,
            dark: isDark,
            onChanged: widget.onIntervalChanged,
          ),
          Expanded(
            child: _host.build(
              width: widget.width,
              height: widget.height - 44,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntervalBar extends StatelessWidget {
  const _IntervalBar({
    required this.intervals,
    required this.current,
    required this.symbol,
    required this.dark,
    required this.onChanged,
  });

  final List<CandleInterval> intervals;
  final CandleInterval current;
  final String symbol;
  final bool dark;
  final ValueChanged<CandleInterval>? onChanged;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : Colors.black87;
    final mutedFg = dark ? Colors.white70 : Colors.black54;
    final activeBg = dark ? const Color(0xFF2A2E39) : const Color(0xFFEEF0F3);

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          const SizedBox(width: 4),
          ...intervals.map((i) {
            final selected = i == current;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              child: Material(
                color: selected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: selected ? null : () => onChanged?.call(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      i.id,
                      style: TextStyle(
                        color: selected ? fg : mutedFg,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '$symbol · ${current.id}',
              style: TextStyle(color: mutedFg, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
