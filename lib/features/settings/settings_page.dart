import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../background/alert_worker.dart';
import '../../background/widget_sync.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/komari_models.dart';
import '../../shared/widgets/sao_widgets.dart';
import '../../shared/widgets/skin_picker_sheet.dart';
import '../sites/site_editor_sheet.dart';
import '../sites/site_switcher_sheet.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String _appVersion = '1.0.0';
  bool _checkingAlert = false;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _appVersion = '${info.version}+${info.buildNumber}');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final settings = ref.watch(settingsProvider);
    final servers = ref.watch(serversProvider);
    final active = servers.activeServer;
    final cluster = ref.watch(clusterProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        _SectionLabel('站点管理'),
        SaoCard(
          padding: EdgeInsets.zero,
          radius: 16,
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.dns_outlined, color: p.brand),
                title: Text(active?.displayTitle ?? '未选择站点'),
                subtitle: Text(
                  active != null
                      ? '${active.hostLabel} · 共 ${servers.servers.length} 个站点'
                      : '点击添加 Komari 服务器',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showSiteSwitcherSheet(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.add_circle_outline_rounded, color: p.textSecondary),
                title: const Text('添加新站点'),
                onTap: () => showSiteEditorSheet(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _SectionLabel('内置原生皮肤（6 套 · 浅/深色）'),
        SaoCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '当前生效皮肤',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  SaoBadge(
                    label: ref.watch(resolvedSkinProvider).displayName,
                    color: p.brand,
                    fontSize: 10.5,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('自动匹配服务端主题', style: TextStyle(fontSize: 13.5)),
                subtitle: Text(
                  cluster.publicInfo?.theme.isNotEmpty == true
                      ? '检测到服务端 theme: ${cluster.publicInfo!.theme}'
                      : '根据 /api/public 的 theme 字段自动切换皮肤',
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
                value: settings.autoMatchServerTheme,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(autoMatchServerTheme: v)),
              ),
              const SizedBox(height: 8),
              SkinPreviewGrid(
                brightness: Theme.of(context).brightness,
                selectedSkin: ref.watch(resolvedSkinProvider),
                onSelect: (skin) => ref.read(settingsProvider.notifier).update(
                      (s) => s.copyWith(
                        skin: skin,
                        autoMatchServerTheme: false,
                      ),
                    ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _SectionLabel('外观与显示'),
        SaoCard(
          padding: const EdgeInsets.all(14),
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '主题外观（SAO 清爽卡片风）',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SaoSegmentedPill<ThemeMode>(
                selected: settings.themeMode,
                items: const [
                  (value: ThemeMode.system, label: '跟随系统'),
                  (value: ThemeMode.light, label: '浅色'),
                  (value: ThemeMode.dark, label: '深色'),
                ],
                onChanged: (mode) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(themeMode: mode)),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('节点列表紧凑视图', style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  '适合同时浏览 20+ 台服务器',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                value: settings.compactCards,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(compactCards: v)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('在线查询节点厂商 / ASN', style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  '通过 ip.sb / ipinfo / ipwho / ipapi 反查公网 IP（30 天缓存）；关闭或访客模式下仅离线关键词识别',
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
                value: settings.enableIpGeoLookup,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(enableIpGeoLookup: v)),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('实时刷新间隔', style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  '切至后台自动暂停以节省电量与流量',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                trailing: DropdownButton<int>(
                  value: const [1, 2, 3, 5, 10, 15, 30]
                          .contains(settings.refreshSeconds)
                      ? settings.refreshSeconds
                      : 3,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final sec in const [1, 2, 3, 5, 10, 15, 30])
                      DropdownMenuItem(value: sec, child: Text('${sec}s')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(settingsProvider.notifier)
                          .update((s) => s.copyWith(refreshSeconds: v));
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('资产折算币种', style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  '登录后按实时汇率汇总服务器账单',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                trailing: DropdownButton<String>(
                  value: const ['CNY', 'USD', 'HKD', 'EUR', 'GBP', 'JPY', 'SGD']
                          .contains(settings.displayCurrency)
                      ? settings.displayCurrency
                      : 'CNY',
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final c in const ['CNY', 'USD', 'HKD', 'EUR', 'GBP', 'JPY', 'SGD'])
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(settingsProvider.notifier)
                          .update((s) => s.copyWith(displayCurrency: v));
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('临近到期提醒阈值', style: TextStyle(fontSize: 14)),
                trailing: DropdownButton<int>(
                  value: const [3, 7, 14, 30, 60]
                          .contains(settings.expiryWarningDays)
                      ? settings.expiryWarningDays
                      : 14,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final d in const [3, 7, 14, 30, 60])
                      DropdownMenuItem(value: d, child: Text('≤ $d 天')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(settingsProvider.notifier)
                          .update((s) => s.copyWith(expiryWarningDays: v));
                    }
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _SectionLabel(!kIsWeb && Platform.isIOS ? 'iOS 桌面小组件' : 'Android 桌面小组件'),
        SaoCard(
          padding: EdgeInsets.zero,
          radius: 16,
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.widgets_outlined, color: p.brand),
                title: const Text('单节点小组件目标'),
                subtitle: Text(
                  settings.pinnedWidgetNodeName ??
                      (cluster.nodes.isNotEmpty
                          ? '默认：${cluster.nodes.first.name}'
                          : '尚未绑定节点'),
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: cluster.nodes.isEmpty
                    ? null
                    : () => _pickWidgetNode(context, cluster.nodes),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.network_ping_rounded, size: 19, color: p.brand),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            '4×2 小组件显示内容',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SaoSegmentedPill<LatencyWidgetMode>(
                      selected: settings.latencyWidgetMode,
                      items: const [
                        (value: LatencyWidgetMode.dualLatency, label: '双节点三网延迟'),
                        (value: LatencyWidgetMode.overview, label: '集群总览'),
                      ],
                      onChanged: (mode) async {
                        await ref
                            .read(settingsProvider.notifier)
                            .update((s) => s.copyWith(latencyWidgetMode: mode));
                        await _syncWidgetsNow();
                      },
                    ),
                    if (settings.latencyWidgetMode ==
                        LatencyWidgetMode.dualLatency) ...[
                      const SizedBox(height: 6),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('第一行节点', style: TextStyle(fontSize: 13.5)),
                        subtitle: Text(
                          _latencyNodeLabel(1, settings, cluster.nodes),
                          style: TextStyle(fontSize: 12, color: p.textMuted),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: cluster.nodes.isEmpty
                            ? null
                            : () => _pickLatencyNode(context, 1, cluster.nodes),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('第二行节点', style: TextStyle(fontSize: 13.5)),
                        subtitle: Text(
                          _latencyNodeLabel(2, settings, cluster.nodes),
                          style: TextStyle(fontSize: 12, color: p.textMuted),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: cluster.nodes.isEmpty
                            ? null
                            : () => _pickLatencyNode(context, 2, cluster.nodes),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('延迟口径', style: TextStyle(fontSize: 13.5)),
                        subtitle: Text(
                          '基于近 1 小时 Ping 汇总；尾延迟最能暴露偶发尖峰',
                          style: TextStyle(fontSize: 11.5, color: p.textMuted),
                        ),
                        trailing: DropdownButton<LatencyWidgetMetric>(
                          value: settings.latencyWidgetMetric,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                              value: LatencyWidgetMetric.latest,
                              child: Text('最新'),
                            ),
                            DropdownMenuItem(
                              value: LatencyWidgetMetric.avg,
                              child: Text('1小时平均'),
                            ),
                            DropdownMenuItem(
                              value: LatencyWidgetMetric.tail,
                              child: Text('尾延迟'),
                            ),
                            DropdownMenuItem(
                              value: LatencyWidgetMetric.max,
                              child: Text('1小时最大'),
                            ),
                          ],
                          onChanged: (v) async {
                            if (v == null) return;
                            await ref
                                .read(settingsProvider.notifier)
                                .update(
                                  (s) => s.copyWith(latencyWidgetMetric: v),
                                );
                            await _syncWidgetsNow();
                          },
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '同时显示丢包率',
                          style: TextStyle(fontSize: 13.5),
                        ),
                        subtitle: Text(
                          '在延迟值后附带近 1 小时丢包百分比',
                          style: TextStyle(fontSize: 11.5, color: p.textMuted),
                        ),
                        value: settings.latencyWidgetShowLoss,
                        onChanged: (v) async {
                          await ref
                              .read(settingsProvider.notifier)
                              .update(
                                (s) => s.copyWith(latencyWidgetShowLoss: v),
                              );
                          await _syncWidgetsNow();
                        },
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '小组件数据在 App 前台时自动同步；开启下方后台巡检后，熄屏也会按巡检周期刷新。',
                        style: TextStyle(fontSize: 11, color: p.textMuted, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.sync_rounded, color: p.textSecondary),
                title: const Text('立即同步小组件数据'),
                subtitle: Text(
                  !kIsWeb && Platform.isIOS
                      ? '长按主屏幕空白处 → 点左上角「+」→ 搜索 Komari（提供集群总览与单节点两种）'
                      : '长按手机桌面 → 添加小组件 → 搜索 Komari（4×2 双节点三网延迟与 2×2 单节点两种）',
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
                onTap: () async {
                  if (active == null) return;
                  await KomariWidgetSync.syncClusterAndNode(
                    server: active,
                    cluster: cluster,
                    settings: settings,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已推送最新数据到桌面小组件')),
                    );
                  }
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _SectionLabel(
          !kIsWeb && Platform.isIOS ? '后台巡检告警（后台刷新）' : '后台巡检告警（WorkManager）',
        ),
        SaoCard(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('启用后台定时巡检', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '同步刷新小组件并推送本地告警通知',
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                value: settings.backgroundAlertsEnabled,
                onChanged: (enabled) async {
                  if (enabled) {
                    await KomariAlerts.requestPermission();
                  }
                  await ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(backgroundAlertsEnabled: enabled));
                  await KomariAlerts.applySchedule(ref.read(settingsProvider));
                },
              ),
              if (settings.backgroundAlertsEnabled) ...[
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('巡检周期', style: TextStyle(fontSize: 13.5)),
                  trailing: DropdownButton<int>(
                    value: const [15, 30, 60, 120]
                            .contains(settings.alertIntervalMinutes)
                        ? settings.alertIntervalMinutes
                        : 15,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('15 分钟（最短）')),
                      DropdownMenuItem(value: 30, child: Text('30 分钟')),
                      DropdownMenuItem(value: 60, child: Text('1 小时')),
                      DropdownMenuItem(value: 120, child: Text('2 小时')),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await ref
                          .read(settingsProvider.notifier)
                          .update((s) => s.copyWith(alertIntervalMinutes: v));
                      await KomariAlerts.applySchedule(ref.read(settingsProvider));
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('节点离线 / 恢复上线通知'),
                  value: settings.alertOnOffline,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(alertOnOffline: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('服务器临近到期提醒'),
                  value: settings.alertOnExpiry,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(alertOnExpiry: v)),
                ),
                _ThresholdRow(
                  label: 'CPU 告警阈值',
                  value: settings.alertCpuThreshold,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(alertCpuThreshold: v)),
                ),
                _ThresholdRow(
                  label: '内存告警阈值',
                  value: settings.alertRamThreshold,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(alertRamThreshold: v)),
                ),
                _ThresholdRow(
                  label: '流量告警阈值',
                  value: settings.alertTrafficThreshold,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(alertTrafficThreshold: v)),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      !kIsWeb && Platform.isIOS
                          ? '提示：iOS 后台刷新（BGAppRefreshTask）由系统根据电量与使用频率统一调度，低电量模式下可能延迟。如需秒级离线推送，建议同时配置 Komari 服务端通知渠道（Telegram / ntfy / Gotify）。'
                          : '提示：Android 限制 WorkManager 最短周期为 15 分钟且受厂商省电策略影响。如需秒级离线推送，建议同时配置 Komari 服务端通知渠道（Telegram / ntfy / Gotify）。',
                      style: TextStyle(fontSize: 11, color: p.textMuted, height: 1.35),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _checkingAlert
                    ? null
                    : () async {
                        setState(() => _checkingAlert = true);
                        try {
                          await KomariAlerts.requestPermission();
                          final found = await KomariAlerts.runCheckOnce(notify: true);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  found.isEmpty
                                      ? '巡检完成：所有节点状态正常，已同步小组件'
                                      : '巡检完成：发现 ${found.length} 条提醒（已发送通知）',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('巡检失败：$e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _checkingAlert = false);
                        }
                      },
                icon: _checkingAlert
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.notifications_none_rounded, size: 17),
                label: const Text('立即执行一次巡检'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _SectionLabel('缓存与关于'),
        SaoCard(
          padding: EdgeInsets.zero,
          radius: 16,
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.currency_exchange_rounded, color: p.textSecondary),
                title: const Text('刷新外汇汇率'),
                subtitle: Text('来源 api.frankfurter.dev（24h 缓存）', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                onTap: () async {
                  await ref.read(fxRatesProvider.notifier).refresh();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('汇率已更新')),
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.cleaning_services_outlined, color: p.textSecondary),
                title: const Text('清除本地快照缓存'),
                subtitle: Text('不影响已保存的站点与加密凭证', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                onTap: () async {
                  await ref.read(snapshotCacheProvider).clearAllSnapshots();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('本地快照缓存已清除')),
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.dns_outlined, color: p.textSecondary),
                title: const Text('清除厂商 IP 缓存'),
                subtitle: Text('清空已缓存的城市、厂商与 ASN（30 天缓存）', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                onTap: () async {
                  final count = await ref.read(nodeProviderServiceProvider).clearCache();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          count > 0 ? '已清除 $count 条厂商 IP 缓存' : '当前没有厂商 IP 缓存',
                        ),
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.info_outline_rounded, color: p.textSecondary),
                title: const Text('Komari Monitor Flutter'),
                subtitle: Text(
                  'APP v$_appVersion${cluster.serverVersion?.version.isNotEmpty == true ? ' · 服务端 v${cluster.serverVersion!.version}' : ''} · 服务端主题变更不影响 APP 接口',
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
                trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                onTap: () => launchUrl(
                  Uri.parse('https://github.com/komari-monitor/komari'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _syncWidgetsNow() async {
    final active = ref.read(activeServerProvider);
    if (active == null) return;
    await KomariWidgetSync.syncClusterAndNode(
      server: active,
      cluster: ref.read(clusterProvider),
      settings: ref.read(settingsProvider),
    );
  }

  String _latencyNodeLabel(int slot, AppSettings settings, List<NodeInfo> nodes) {
    final uuid = slot == 1
        ? settings.latencyWidgetNode1Uuid
        : settings.latencyWidgetNode2Uuid;
    final name = slot == 1
        ? settings.latencyWidgetNode1Name
        : settings.latencyWidgetNode2Name;
    if (uuid == null) {
      final auto = nodes.length >= slot ? nodes[slot - 1].name : null;
      return auto == null ? '自动（暂无节点）' : '自动：$auto';
    }
    final exists = nodes.any((n) => n.uuid == uuid);
    return exists ? (name ?? uuid) : '${name ?? uuid}（当前站点不存在，自动替代）';
  }

  void _pickLatencyNode(BuildContext context, int slot, List<NodeInfo> nodes) {
    final p = context.sao;
    final active = ref.read(activeServerProvider);
    final settings = ref.read(settingsProvider);
    final currentUuid = slot == 1
        ? settings.latencyWidgetNode1Uuid
        : settings.latencyWidgetNode2Uuid;
    final otherUuid = slot == 1
        ? settings.latencyWidgetNode2Uuid
        : settings.latencyWidgetNode1Uuid;
    showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          24 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              slot == 1 ? '选择 4×2 小组件第一行节点' : '选择 4×2 小组件第二行节点',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.auto_awesome_rounded, color: p.brand),
                    title: const Text('自动（站点前两个节点）'),
                    trailing: currentUuid == null
                        ? Icon(Icons.check_rounded, color: p.brand)
                        : null,
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ref.read(settingsProvider.notifier).update(
                            (s) => slot == 1
                                ? s.copyWith(
                                    latencyWidgetNode1Uuid: null,
                                    latencyWidgetNode1Name: null,
                                  )
                                : s.copyWith(
                                    latencyWidgetNode2Uuid: null,
                                    latencyWidgetNode2Name: null,
                                  ),
                          );
                      await _syncWidgetsNow();
                    },
                  ),
                  const Divider(height: 1),
                  for (final n in nodes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text(n.flagEmoji, style: const TextStyle(fontSize: 20)),
                      title: Text(n.name),
                      subtitle: n.uuid == otherUuid
                          ? Text(
                              '已选为${slot == 1 ? '第二' : '第一'}行',
                              style: TextStyle(fontSize: 11.5, color: p.textMuted),
                            )
                          : null,
                      enabled: n.uuid != otherUuid,
                      trailing: n.uuid == currentUuid
                          ? Icon(Icons.check_rounded, color: p.brand)
                          : null,
                      onTap: () async {
                        Navigator.pop(ctx);
                        await ref.read(settingsProvider.notifier).update(
                              (s) => slot == 1
                                  ? s.copyWith(
                                      latencyWidgetServerId: active?.id,
                                      latencyWidgetNode1Uuid: n.uuid,
                                      latencyWidgetNode1Name: n.name,
                                    )
                                  : s.copyWith(
                                      latencyWidgetServerId: active?.id,
                                      latencyWidgetNode2Uuid: n.uuid,
                                      latencyWidgetNode2Name: n.name,
                                    ),
                            );
                        await _syncWidgetsNow();
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _pickWidgetNode(BuildContext context, List<NodeInfo> nodes) {
    final p = context.sao;
    final active = ref.read(activeServerProvider);
    showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      useSafeArea: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          24 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '选择单节点桌面小组件目标',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: nodes.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final n = nodes[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(n.flagEmoji, style: const TextStyle(fontSize: 20)),
                    title: Text(n.name),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ref.read(settingsProvider.notifier).update(
                            (s) => s.copyWith(
                              pinnedWidgetServerId: active?.id,
                              pinnedWidgetNodeUuid: n.uuid,
                              pinnedWidgetNodeName: n.name,
                            ),
                          );
                      if (active != null) {
                        await KomariWidgetSync.syncClusterAndNode(
                          server: active,
                          cluster: ref.read(clusterProvider),
                          settings: ref.read(settingsProvider),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: context.sao.textSecondary,
        ),
      ),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textSecondary)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble().clamp(50, 100),
            min: 50,
            max: 100,
            divisions: 10,
            activeColor: p.brand,
            label: '$value%',
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '$value%',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textPrimary),
          ),
        ),
      ],
    );
  }
}
