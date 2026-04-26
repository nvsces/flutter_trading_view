class CandleInterval {
  final String id;
  final int seconds;

  const CandleInterval._(this.id, this.seconds);

  const CandleInterval.custom({required this.id, required this.seconds});

  static const tenSeconds = CandleInterval._('10s', 10);
  static const oneMinute = CandleInterval._('1m', 60);
  static const threeMinutes = CandleInterval._('3m', 180);
  static const fiveMinutes = CandleInterval._('5m', 300);
  static const fifteenMinutes = CandleInterval._('15m', 900);
  static const thirtyMinutes = CandleInterval._('30m', 1800);
  static const oneHour = CandleInterval._('1h', 3600);
  static const fourHours = CandleInterval._('4h', 14400);
  static const oneDay = CandleInterval._('1d', 86400);

  int bucketStart(int timeSec) => timeSec - (timeSec % seconds);

  @override
  String toString() => id;
}
