import '../../data/models/app_settings.dart';
import '../../data/models/komari_models.dart';

/// The three Chinese carriers shown by the 4x2 dual-node latency widget.
enum WidgetCarrier {
  telecom('ct', '电信'),
  unicom('cu', '联通'),
  mobile('cm', '移动');

  const WidgetCarrier(this.key, this.label);

  /// Short key used in home-widget data (`cluster_n1_ct`, ...).
  final String key;
  final String label;
}

/// Classifies a Komari ping task by name into a carrier, or `null` when the
/// task is not a recognisable 电信/联通/移动 probe (e.g. a custom target).
///
/// Matches the Chinese carrier names plus common abbreviations used in task
/// names such as `福建电信`, `CT-GZ`, `CUCC`, `CMCC v6` or `China Mobile`.
/// Bare two-letter codes must appear as a separate token so names like
/// `direct` or `custom` do not false-positive.
WidgetCarrier? classifyCarrier(String taskName) {
  final lower = taskName.toLowerCase();
  if (lower.contains('电信') ||
      lower.contains('ctcc') ||
      lower.contains('telecom') ||
      lower.contains('chinanet') ||
      _hasToken(lower, 'ct')) {
    return WidgetCarrier.telecom;
  }
  if (lower.contains('联通') ||
      lower.contains('cucc') ||
      lower.contains('unicom') ||
      _hasToken(lower, 'cu')) {
    return WidgetCarrier.unicom;
  }
  if (lower.contains('移动') ||
      lower.contains('cmcc') ||
      lower.contains('mobile') ||
      _hasToken(lower, 'cm')) {
    return WidgetCarrier.mobile;
  }
  return null;
}

bool _hasToken(String lower, String token) =>
    RegExp('(^|[^a-z])$token([^a-z]|\$)').hasMatch(lower);

/// Picks the ping statistic for [carrier] out of a node's 1-hour ping
/// summary. When several tasks map to the same carrier (e.g. IPv4 + IPv6
/// probes), the one with the lowest packet loss wins, then lowest average.
PingStat? carrierPingStat(NodeStatus? status, WidgetCarrier carrier) {
  if (status == null || status.ping.isEmpty) return null;
  PingStat? best;
  for (final stat in status.ping.values) {
    if (classifyCarrier(stat.name) != carrier) continue;
    if (best == null ||
        stat.loss < best.loss ||
        (stat.loss == best.loss && stat.avg < best.avg)) {
      best = stat;
    }
  }
  return best;
}

/// The millisecond value of [stat] for [metric], or `null` when unknown.
/// `latest` falls back to the 1-hour average when the newest sample was
/// lost, matching the iOS widget's `_pingMilliseconds`.
int? latencyMetricMs(PingStat? stat, LatencyWidgetMetric metric) {
  if (stat == null) return null;
  final value = switch (metric) {
    LatencyWidgetMetric.latest => stat.latest >= 0 ? stat.latest : stat.avg,
    LatencyWidgetMetric.avg => stat.avg,
    LatencyWidgetMetric.tail => stat.tail.round(),
    LatencyWidgetMetric.max => stat.max,
  };
  return value > 0 ? value : null;
}

/// Compact widget text for one carrier cell, e.g. `128ms`, `128ms·2.0%`
/// (with [showLoss]) or `--` when there is no data.
String formatCarrierLatency(
  PingStat? stat,
  LatencyWidgetMetric metric, {
  required bool showLoss,
  required bool online,
}) {
  if (!online || stat == null) return '--';
  final ms = latencyMetricMs(stat, metric);
  if (ms == null) return '--';
  if (showLoss && stat.loss > 0) {
    return '${ms}ms·${stat.loss.toStringAsFixed(1)}%';
  }
  return '${ms}ms';
}

/// Resolves which two nodes the widget shows: the user's explicit picks
/// first (when they still exist on the site), then the first remaining
/// nodes in list order to fill empty slots. Returns 0-2 uuids.
List<String> resolveLatencyWidgetNodes({
  required List<String> allUuids,
  String? firstPick,
  String? secondPick,
}) {
  final chosen = <String>[];
  for (final pick in [firstPick, secondPick]) {
    if (pick != null && allUuids.contains(pick) && !chosen.contains(pick)) {
      chosen.add(pick);
    }
  }
  for (final uuid in allUuids) {
    if (chosen.length >= 2) break;
    if (!chosen.contains(uuid)) chosen.add(uuid);
  }
  return chosen.take(2).toList();
}
