import 'candle_interval.dart';

class CandleLoadRequest {
  final CandleInterval interval;
  final int limit;
  final int? beforeTimeSec;

  const CandleLoadRequest({
    required this.interval,
    required this.limit,
    this.beforeTimeSec,
  });

  bool get isInitial => beforeTimeSec == null;
}
