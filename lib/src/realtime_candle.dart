class RealtimeCandle {
  final int time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double? volume;

  const RealtimeCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume,
  });

  Map<String, Object?> toJson() => {
    'time': time,
    'open': open,
    'high': high,
    'low': low,
    'close': close,
    if (volume != null) 'volume': volume,
  };
}
