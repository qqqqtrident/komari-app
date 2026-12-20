import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../app/providers.dart';
import '../core/utils/formatters.dart';
import '../core/utils/widget_latency.dart';
import '../data/models/app_settings.dart';
import '../data/models/komari_models.dart';
import '../data/models/server_profile.dart';

/// Bridges live Komari telemetry into Android AppWidgets and iOS WidgetKit
/// via `home_widget`.
class KomariWidgetSync {
  KomariWidgetSync._();

  static const iosAppGroupId = 'group.com.komari.komariApp';
  static const clusterAndroidName = 'ClusterOverviewWidgetProvider';
  static const nodeAndroidName = 'NodeStatusWidgetProvider';
  static const detailAndroidName = 'NodeDetailWidgetProvider';
  static const clusterIosKind = 'ClusterOverviewWidget';
  static const nodeIosKind = 'NodeStatusWidget';

  static bool _iosGroupConfigured = false;

  static bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> ensureInitialized() async {
    if (kIsWeb || !Platform.isIOS || _iosGroupConfigured) return;
    await HomeWidget.setAppGroupId(iosAppGroupId);
    _iosGroupConfigured = true;
  }

  static Future<void> syncClusterAndNode({
    required ServerProfile server,
    required ClusterState cluster,
    required AppSettings settings,
  }) async {
    await syncRaw(
      server: server,
      siteTitle: cluster.publicInfo?.sitename.isNotEmpty == true
          ? cluster.publicInfo!.sitename
          : server.displayTitle,
      nodes: cluster.nodes,
      statuses: cluster.statuses,
      settings: settings,
    );
  }

  static Future<void> syncRaw({
    required ServerProfile server,
    required String siteTitle,
    required List<NodeInfo> nodes,
    required Map<String, NodeStatus> statuses,
    required AppSettings settings,
  }) async {
    if (!_isMobilePlatform) return;
    await ensureInitialized();

    final bundles = [
      for (final n in nodes) NodeBundle(info: n, status: statuses[n.uuid]),
    ];
    final online = bundles.where((b) => b.isOnline).toList();
    final onlineCount = online.length;
    final totalCount = bundles.length;
    final offlineCount = (totalCount - onlineCount).clamp(0, totalCount);
    final avgCpu = online.isEmpty
        ? 0.0
        : online.map((b) => b.cpu).reduce((a, b) => a + b) / online.length;
    final netUp = online.fold<int>(0, (acc, b) => acc + (b.status?.netOut ?? 0));
    final netDown = online.fold<int>(0, (acc, b) => acc + (b.status?.netIn ?? 0));
    final expiringCount = bundles
        .where((b) {
          final d = b.expiryDays;
          return d != null && d <= settings.expiryWarningDays && d >= -30;
        })
        .length;
    final updatedStr = DateFormat('HH:mm').format(DateTime.now());

    // Cluster overview widget keys
    await Future.wait([
      HomeWidget.saveWidgetData<String>('cluster_title', siteTitle),
      HomeWidget.saveWidgetData<String>(
        'cluster_online',
        '$onlineCount / $totalCount 在线',
      ),
      HomeWidget.saveWidgetData<int>('cluster_offline_count', offlineCount),
      HomeWidget.saveWidgetData<String>(
        'cluster_cpu',
        '${avgCpu.toStringAsFixed(1)}%',
      ),
      HomeWidget.saveWidgetData<int>('cluster_cpu_int', avgCpu.round().clamp(0, 100)),
      HomeWidget.saveWidgetData<String>(
        'cluster_speed',
        '↑ ${KomariFormatters.formatCompactSpeed(netUp)}  ↓ ${KomariFormatters.formatCompactSpeed(netDown)}',
      ),
      HomeWidget.saveWidgetData<String>(
        'cluster_expiry',
        expiringCount > 0 ? '$expiringCount 台临期' : '状态健康',
      ),
      HomeWidget.saveWidgetData<String>('cluster_updated', '更新 $updatedStr'),
    ]);

    // 4x2 dual-node three-carrier latency keys (电信/联通/移动 per node).
    // Data comes from the 1-hour ping summary embedded in each node's
    // latest status; no extra request is needed.
    final latencyPicksMatchServer = settings.latencyWidgetServerId == null ||
        settings.latencyWidgetServerId == server.id;
    final latencyUuids = resolveLatencyWidgetNodes(
      allUuids: [for (final b in bundles) b.info.uuid],
      firstPick: latencyPicksMatchServer
          ? settings.latencyWidgetNode1Uuid
          : null,
      secondPick: latencyPicksMatchServer
          ? settings.latencyWidgetNode2Uuid
          : null,
    );
    final metricLabel = switch (settings.latencyWidgetMetric) {
      LatencyWidgetMetric.latest => '最新延迟',
      LatencyWidgetMetric.avg => '1小时平均',
      LatencyWidgetMetric.tail => '1小时尾延迟',
      LatencyWidgetMetric.max => '1小时最大',
    };
    var anyCarrierData = false;
    final latencyWrites = <Future<void>>[
      HomeWidget.saveWidgetData<String>(
        'cluster_mode',
        settings.latencyWidgetMode.name,
      ),
    ];
    for (var slot = 0; slot < 2; slot++) {
      final prefix = 'cluster_n${slot + 1}';
      final bundle = slot < latencyUuids.length
          ? bundles.where((b) => b.info.uuid == latencyUuids[slot]).firstOrNull
          : null;
      latencyWrites.addAll([
        HomeWidget.saveWidgetData<String>(
          '${prefix}_name',
          bundle == null
              ? '暂无第二节点'
              : '${bundle.info.flagEmoji} ${bundle.info.name}',
        ),
        HomeWidget.saveWidgetData<bool>(
          '${prefix}_online',
          bundle?.isOnline ?? false,
        ),
      ]);
      // iOS-shaped LatencySample JSON ([{name, ms, loss}]) so both
      // platforms share one data structure for the latency rows.
      final pingJson = <Map<String, Object>>[];
      for (final carrier in WidgetCarrier.values) {
        final stat = carrierPingStat(bundle?.status, carrier);
        pingJson.add({
          'name': stat?.name ?? carrier.label,
          'ms': (bundle?.isOnline ?? false)
              ? (latencyMetricMs(stat, settings.latencyWidgetMetric) ?? -1)
              : -1,
          'loss': ((stat?.loss ?? 0) * 10).round() / 10,
        });
        if (stat != null) anyCarrierData = true;
        latencyWrites.addAll([
          HomeWidget.saveWidgetData<String>(
            '${prefix}_${carrier.key}',
            formatCarrierLatency(
              stat,
              settings.latencyWidgetMetric,
              showLoss: settings.latencyWidgetShowLoss,
              online: bundle?.isOnline ?? false,
            ),
          ),
          HomeWidget.saveWidgetData<int>(
            '${prefix}_${carrier.key}_ms',
            (bundle?.isOnline ?? false)
                ? (latencyMetricMs(stat, settings.latencyWidgetMetric) ?? -1)
                : -1,
          ),
          // Loss in tenths of a percent (SharedPreferences has no double).
          HomeWidget.saveWidgetData<int>(
            '${prefix}_${carrier.key}_loss_x10',
            ((stat?.loss ?? 0) * 10).round(),
          ),
        ]);
      }
      latencyWrites.add(
        HomeWidget.saveWidgetData<String>(
          '${prefix}_ping_json',
          jsonEncode(pingJson),
        ),
      );
    }
    latencyWrites.add(
      HomeWidget.saveWidgetData<String>(
        'cluster_latency_hint',
        bundles.isEmpty
            ? '等待同步'
            : anyCarrierData
                ? '三网延迟 · $metricLabel'
                : '未配置三网 Ping 任务',
      ),
    );
    await Future.wait(latencyWrites);

    // Single-node widget keys (use pinned node when matching active server, else first node)
    NodeBundle? target;
    if (settings.pinnedWidgetNodeUuid != null &&
        (settings.pinnedWidgetServerId == null ||
            settings.pinnedWidgetServerId == server.id)) {
      target = bundles
          .where((b) => b.info.uuid == settings.pinnedWidgetNodeUuid)
          .firstOrNull;
    }
    target ??= bundles.isNotEmpty ? bundles.first : null;

    if (target != null) {
      final st = target.status;
      final cpuPct = target.isOnline ? target.cpu : 0.0;
      final ramPct = target.isOnline ? target.ramPct : 0.0;
      await Future.wait([
        HomeWidget.saveWidgetData<String>('node_uuid', target.info.uuid),
        HomeWidget.saveWidgetData<String>(
          'node_name',
          '${target.info.flagEmoji} ${target.info.name}',
        ),
        HomeWidget.saveWidgetData<String>(
          'node_status',
          target.isOnline ? '在线' : '离线',
        ),
        HomeWidget.saveWidgetData<bool>('node_online', target.isOnline),
        HomeWidget.saveWidgetData<String>(
          'node_cpu_text',
          target.isOnline ? '${cpuPct.toStringAsFixed(0)}%' : '--',
        ),
        HomeWidget.saveWidgetData<int>('node_cpu_int', cpuPct.round().clamp(0, 100)),
        HomeWidget.saveWidgetData<String>(
          'node_ram_text',
          target.isOnline ? '${ramPct.toStringAsFixed(0)}%' : '--',
        ),
        HomeWidget.saveWidgetData<int>('node_ram_int', ramPct.round().clamp(0, 100)),
        HomeWidget.saveWidgetData<String>(
          'node_speed',
          target.isOnline
              ? '↑ ${KomariFormatters.formatCompactSpeed(st?.netOut)} · ↓ ${KomariFormatters.formatCompactSpeed(st?.netIn)}'
              : '节点当前离线',
        ),
        HomeWidget.saveWidgetData<String>('node_updated', updatedStr),
      ]);
    }

    // Single-node 4x2 detail widget: sync every node's payload so the
    // widget's switch button can cycle nodes locally without the app.
    await Future.wait([
      HomeWidget.saveWidgetData<String>(
        'detail_nodes_json',
        jsonEncode([
          for (final b in bundles.take(24))
            detailNodeJson(b, metric: settings.latencyWidgetMetric),
        ]),
      ),
      HomeWidget.saveWidgetData<String>('detail_updated', updatedStr),
    ]);

    await Future.wait([
      HomeWidget.updateWidget(
        androidName: clusterAndroidName,
        iOSName: clusterIosKind,
      ),
      HomeWidget.updateWidget(
        androidName: nodeAndroidName,
        iOSName: nodeIosKind,
      ),
      HomeWidget.updateWidget(androidName: detailAndroidName),
    ]);
  }
}
