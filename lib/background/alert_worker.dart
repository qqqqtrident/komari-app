import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../app/providers.dart';
import '../core/network/komari_client.dart';
import '../core/storage/secure_vault.dart';
import '../core/utils/formatters.dart';
import '../data/models/app_settings.dart';
import '../data/models/komari_models.dart';
import '../data/models/server_profile.dart';
import 'widget_sync.dart';

const kPeriodicAlertTaskUnique = 'com.komari.komariApp.monitorCheck';
const _kLegacyAndroidAlertTaskUnique = 'komari_periodic_monitor_check';
const kPeriodicAlertTaskName = 'komariMonitorCheck';
const _kAlertStatePrefsKey = 'komari_alert_dedup_v1';
const _kChannelId = 'komari_alerts';

final FlutterLocalNotificationsPlugin _notifications =
    FlutterLocalNotificationsPlugin();

/// home_widget interactivity callback: the detail widget's ↻ 刷新 button
/// sends komari://widget-refresh. Re-fetches the active server and re-syncs
/// the widgets through the same path (and credential handling) as the
/// periodic alert worker, without opening the app or notifying.
@pragma('vm:entry-point')
Future<void> komariWidgetInteractivityCallback(Uri? uri) async {
  if (uri?.host != 'widget-refresh') return;
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await KomariAlerts.runCheckOnce(notify: false);
  } catch (e) {
    debugPrint('Komari widget refresh error: $e');
  }
}

/// Top-level background entry point executed by Android WorkManager and iOS BGTaskScheduler.
@pragma('vm:entry-point')
void komariWorkmanagerDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await KomariAlerts.initNotifications();
      await KomariAlerts.runCheckOnce(notify: true);
      return true;
    } catch (e) {
      debugPrint('Komari background worker error: $e');
      return true;
    }
  });
}

/// Manages local alert notifications and periodic background server checks.
class KomariAlerts {
  KomariAlerts._();

  static bool _initialized = false;

  static bool get isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> initNotifications() async {
    if (_initialized || !isSupported) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );
    await _notifications.initialize(settings: settings);
    _initialized = true;
  }

  static Future<void> initWorkmanager() async {
    if (!isSupported) return;
    await Workmanager().initialize(komariWorkmanagerDispatcher);
  }

  static Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await initNotifications();
    if (Platform.isAndroid) {
      final androidImpl = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    }
    if (Platform.isIOS) {
      final iosImpl = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  static Future<void> applySchedule(AppSettings settings) async {
    if (!isSupported) return;
    if (Platform.isAndroid) {
      await Workmanager().cancelByUniqueName(_kLegacyAndroidAlertTaskUnique);
    }
    if (!settings.backgroundAlertsEnabled) {
      await Workmanager().cancelByUniqueName(kPeriodicAlertTaskUnique);
      return;
    }
    final mins = settings.alertIntervalMinutes.clamp(15, 720);
    await Workmanager().registerPeriodicTask(
      kPeriodicAlertTaskUnique,
      kPeriodicAlertTaskName,
      frequency: Duration(minutes: mins),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      initialDelay: Platform.isIOS
          ? Duration(minutes: mins)
          : const Duration(minutes: 1),
    );
  }

  /// Runs a single check against the active server, refreshes home widgets,
  /// and triggers deduplicated local notifications. Returns alert summary lines.
  static Future<List<String>> runCheckOnce({bool notify = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final rawSettings = prefs.getString(kSettingsPrefsKey);
    final settings = (rawSettings != null && rawSettings.isNotEmpty)
        ? AppSettings.fromJson(jsonDecode(rawSettings) as Map<String, dynamic>)
        : const AppSettings();

    final rawServers = prefs.getString(kServersPrefsKey);
    if (rawServers == null || rawServers.isEmpty) return const [];
    final list = (jsonDecode(rawServers) as List)
        .whereType<Map>()
        .map((e) => ServerProfile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    if (list.isEmpty) return const [];

    final activeId = prefs.getString(kActiveServerPrefsKey);
    final server = list.where((s) => s.id == activeId).firstOrNull ?? list.first;

    final client = KomariClient(profile: server, vault: SecureVault());
    final nodes = await client.getNodes();
    final statuses = await client.getNodesLatestStatus();

    await KomariWidgetSync.syncRaw(
      server: server,
      siteTitle: server.displayTitle,
      nodes: nodes,
      statuses: statuses,
      settings: settings,
    );

    final prevState = _loadDedupState(prefs);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cooldownMs = const Duration(hours: 2).inMilliseconds;
    final alerts = <String>[];

    final prevOffline = Set<String>.from(
      (prevState['offline'] as List?)?.map((e) => e.toString()) ?? const [],
    );
    final nextOffline = <String>{};
    final lastSent = Map<String, int>.from(
      ((prevState['lastSent'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k.toString(), (v as num).toInt()),
      ),
    );

    bool canSend(String key, {int? customCooldownMs}) {
      final prev = lastSent[key] ?? 0;
      if (nowMs - prev < (customCooldownMs ?? cooldownMs)) return false;
      lastSent[key] = nowMs;
      return true;
    }

    for (final n in nodes) {
      final st = statuses[n.uuid];
      final online = st?.online == true;
      final bundle = NodeBundle(info: n, status: st);

      if (!online) {
        nextOffline.add(n.uuid);
        if (settings.alertOnOffline && !prevOffline.contains(n.uuid)) {
          alerts.add('离线告警：${n.name} 当前已断开连接');
        }
      } else {
        if (settings.alertOnOffline && prevOffline.contains(n.uuid)) {
          alerts.add('恢复在线：${n.name} 已重新上线');
        }
        if (bundle.cpu >= settings.alertCpuThreshold &&
            canSend('cpu_${n.uuid}')) {
          alerts.add(
            '高 CPU：${n.name} 当前 ${bundle.cpu.toStringAsFixed(1)}% (≥ ${settings.alertCpuThreshold}%)',
          );
        }
        if (bundle.ramPct >= settings.alertRamThreshold &&
            canSend('ram_${n.uuid}')) {
          alerts.add(
            '高内存：${n.name} 当前 ${bundle.ramPct.toStringAsFixed(1)}% (≥ ${settings.alertRamThreshold}%)',
          );
        }
        if (n.trafficLimit > 0 &&
            bundle.trafficPct >= settings.alertTrafficThreshold &&
            canSend(
              'traffic_${n.uuid}',
              customCooldownMs: const Duration(hours: 12).inMilliseconds,
            )) {
          alerts.add(
            '流量预警：${n.name} 已用 ${bundle.trafficPct.toStringAsFixed(1)}% (${KomariFormatters.formatBytes(bundle.usedTraffic, decimals: 1)})',
          );
        }
      }

      if (settings.alertOnExpiry) {
        final days = bundle.expiryDays;
        if (days != null &&
            days <= settings.expiryWarningDays &&
            days >= 0 &&
            canSend(
              'exp_${n.uuid}',
              customCooldownMs: const Duration(hours: 24).inMilliseconds,
            )) {
          alerts.add('到期提醒：${n.name} ${days == 0 ? '今日到期' : '剩余 $days 天'}');
        }
      }
    }

    await prefs.setString(
      _kAlertStatePrefsKey,
      jsonEncode({
        'offline': nextOffline.toList(),
        'lastSent': lastSent,
      }),
    );

    if (notify && alerts.isNotEmpty && isSupported) {
      await initNotifications();
      final body = alerts.length == 1
          ? alerts.first
          : '${alerts.take(4).join('\n')}${alerts.length > 4 ? '\n等共 ${alerts.length} 条告警' : ''}';
      await _notifications.show(
        id: 1001,
        title: '${server.displayTitle} · 监控提醒 (${alerts.length})',
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _kChannelId,
            'Komari 监控告警',
            channelDescription: '节点离线、高负载、流量与临近到期提醒',
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(''),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    }

    return alerts;
  }

  static Map<String, dynamic> _loadDedupState(SharedPreferences prefs) {
    final raw = prefs.getString(_kAlertStatePrefsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }
}
