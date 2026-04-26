import 'candle_interval.dart';

const String _lightweightChartsCdnUrl =
    'https://unpkg.com/lightweight-charts@4.2.1/dist/lightweight-charts.standalone.production.js';

class RealtimeChartHtml {
  static String build({
    required CandleInterval interval,
    required bool dark,
    required String upColor,
    required String downColor,
    required int historyTriggerThreshold,
  }) {
    final bg = dark ? '#000000' : '#ffffff';
    final text = dark ? '#d1d4dc' : '#131722';
    final grid = dark ? '#1e222d' : '#e1e3eb';

    return '''
<!DOCTYPE html>
<html style="height:100%;">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  html, body { height: 100%; margin: 0; padding: 0; background: $bg; }
  body { overflow: hidden; }
  #container { width: 100%; height: 100%; }
</style>
</head>
<body>
<div id="container"></div>
<script src="$_lightweightChartsCdnUrl"></script>
<script>
(function() {
  var intervalSec = ${interval.seconds};
  var historyThreshold = $historyTriggerThreshold;
  var isLoadingHistory = false;
  var hasRequestedInitial = false;

  function send(payload) {
    try {
      if (window.TvBridge && typeof window.TvBridge.postMessage === 'function') {
        window.TvBridge.postMessage(JSON.stringify(payload));
        return;
      }
    } catch (_) {}
    try {
      if (window.parent && window.parent !== window) {
        window.parent.postMessage(JSON.stringify(payload), '*');
      }
    } catch (_) {}
  }

  function bucket(ts) { return ts - (ts % intervalSec); }

  var container = document.getElementById('container');
  var chart = LightweightCharts.createChart(container, {
    layout: { textColor: '$text', background: { type: 'solid', color: '$bg' } },
    grid: {
      vertLines: { color: '$grid', style: 0, visible: true },
      horzLines: { color: '$grid', style: 0, visible: true }
    },
    crosshair: { mode: 0 },
    timeScale: {
      timeVisible: true,
      secondsVisible: false,
      rightOffset: 8,
      barSpacing: 8,
      minBarSpacing: 2,
      borderVisible: false,
    },
    rightPriceScale: {
      autoScale: true,
      alignLabels: true,
      borderVisible: false,
      scaleMargins: { top: 0.05, bottom: 0.2 },
    },
    handleScroll: { mouseWheel: true, pressedMouseMove: true, horzTouchDrag: true, vertTouchDrag: true },
    handleScale: { axisPressedMouseMove: true, mouseWheel: true, pinch: true },
  });

  var series = chart.addCandlestickSeries({
    upColor: '$upColor',
    downColor: '$downColor',
    borderVisible: false,
    wickUpColor: '$upColor',
    wickDownColor: '$downColor',
    priceLineVisible: true,
    priceLineStyle: 2,
    priceLineWidth: 1,
    lastValueVisible: true,
  });

  var volumeSeries = chart.addHistogramSeries({
    priceScaleId: 'volume',
    priceFormat: { type: 'volume' },
    lastValueVisible: false,
    priceLineVisible: false,
  });
  chart.priceScale('volume').applyOptions({
    scaleMargins: { top: 0.8, bottom: 0 },
    visible: false,
  });

  var candles = [];
  var volumes = [];
  var byTime = Object.create(null);
  var currentBar = null;

  function volColor(bar) {
    return bar.close >= bar.open
      ? 'rgba(38, 166, 154, 0.5)'
      : 'rgba(239, 83, 80, 0.5)';
  }

  function rebuildVolumes() {
    volumes = [];
    for (var i = 0; i < candles.length; i++) {
      var c = candles[i];
      if (c.volume != null) {
        volumes.push({ time: c.time, value: c.volume, color: volColor(c) });
      }
    }
    volumeSeries.setData(volumes);
  }

  function applyAll() {
    series.setData(candles);
    rebuildVolumes();
  }

  function setInitial(bars) {
    candles = bars.slice().sort(function(a, b) { return a.time - b.time; });
    byTime = Object.create(null);
    for (var i = 0; i < candles.length; i++) byTime[candles[i].time] = candles[i];
    currentBar = candles.length ? candles[candles.length - 1] : null;
    applyAll();
    isLoadingHistory = false;
  }

  function prependHistory(bars) {
    if (!bars || !bars.length) { isLoadingHistory = false; return; }
    var logical = chart.timeScale().getVisibleLogicalRange();
    var incoming = bars.slice().sort(function(a, b) { return a.time - b.time; });
    var merged = [];
    for (var i = 0; i < incoming.length; i++) {
      if (byTime[incoming[i].time] == null) {
        merged.push(incoming[i]);
        byTime[incoming[i].time] = incoming[i];
      }
    }
    candles = merged.concat(candles);
    applyAll();
    if (logical) {
      chart.timeScale().setVisibleLogicalRange({
        from: logical.from + merged.length,
        to: logical.to + merged.length,
      });
    }
    isLoadingHistory = false;
  }

  function upsertCandle(bar) {
    var existing = byTime[bar.time];
    if (existing) {
      existing.open = bar.open;
      existing.high = bar.high;
      existing.low = bar.low;
      existing.close = bar.close;
      if (bar.volume != null) existing.volume = bar.volume;
    } else {
      byTime[bar.time] = bar;
      candles.push(bar);
    }
    currentBar = candles[candles.length - 1];
    series.update(bar);
    if (currentBar.volume != null) {
      volumeSeries.update({
        time: currentBar.time,
        value: currentBar.volume,
        color: volColor(currentBar),
      });
    }
  }

  function pushTick(tick) {
    var tSec = tick.t > 1e12 ? Math.floor(tick.t / 1000) : Math.floor(tick.t);
    var t = bucket(tSec);
    var p = tick.p;
    if (!currentBar || t > currentBar.time) {
      var open = currentBar ? currentBar.close : p;
      var bar = { time: t, open: open, high: Math.max(open, p), low: Math.min(open, p), close: p };
      upsertCandle(bar);
      return;
    }
    if (t < currentBar.time) return;
    currentBar.high = Math.max(currentBar.high, p);
    currentBar.low = Math.min(currentBar.low, p);
    currentBar.close = p;
    series.update(currentBar);
  }

  function setIntervalSec(sec) {
    intervalSec = sec;
  }

  function resetAll() {
    candles = [];
    volumes = [];
    byTime = Object.create(null);
    currentBar = null;
    series.setData([]);
    volumeSeries.setData([]);
    isLoadingHistory = false;
    hasRequestedInitial = false;
  }

  chart.timeScale().subscribeVisibleLogicalRangeChange(function(range) {
    if (!range) return;
    if (isLoadingHistory) return;
    if (!candles.length) return;
    if (range.from < historyThreshold) {
      isLoadingHistory = true;
      send({ type: 'loadHistory', oldestTime: candles[0].time });
    }
  });

  window.addEventListener('resize', function() {
    chart.applyOptions({ width: container.clientWidth, height: container.clientHeight });
  });

  window.tv = {
    setInitial: setInitial,
    prependHistory: prependHistory,
    pushTick: pushTick,
    pushCandle: upsertCandle,
    setIntervalSec: setIntervalSec,
    reset: resetAll,
    requestInitialOnce: function() {
      if (hasRequestedInitial) return;
      hasRequestedInitial = true;
      send({ type: 'loadInitial' });
    },
  };

  window.addEventListener('message', function(event) {
    var data = event.data;
    if (typeof data !== 'string') return;
    try {
      var msg = JSON.parse(data);
      if (msg && msg.type === 'eval' && typeof msg.script === 'string') {
        (0, eval)(msg.script);
      }
    } catch (_) {}
  });

  send({ type: 'ready' });
  window.tv.requestInitialOnce();
})();
</script>
</body>
</html>
''';
  }
}
