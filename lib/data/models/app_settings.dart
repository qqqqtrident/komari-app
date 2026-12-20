import 'package:material_ui/material_ui.dart';

import '../../app/theme/sao_theme.dart';

/// What the 4x2 home-screen widget shows.
enum LatencyWidgetMode {
  /// Two chosen nodes, one row each, with 电信/联通/移动 latency.
  dualLatency,

  /// Legacy cluster overview (online count, avg CPU, total speed).
  overview;

  static LatencyWidgetMode fromString(String? v) =>
      v == 'overview' ? LatencyWidgetMode.overview : LatencyWidgetMode.dualLatency;
}

/// Which 1-hour ping statistic the dual-node latency widget displays.
enum LatencyWidgetMetric {
  latest,
  avg,
  tail,
  max;

  static LatencyWidgetMetric fromString(String? v) => switch (v) {
    'avg' => LatencyWidgetMetric.avg,
    'tail' => LatencyWidgetMetric.tail,
    'max' => LatencyWidgetMetric.max,
    _ => LatencyWidgetMetric.latest,
  };
}

/// User preferences persisted in `SharedPreferences`.
class AppSettings {
  const AppSettings({
    this.skin = AppSkin.saoAurora,
    this.autoMatchServerTheme = true,
    this.themeMode = ThemeMode.system,
    this.refreshSeconds = 3,
    this.compactCards = false,
    this.enableIpGeoLookup = true,
    this.displayCurrency = 'CNY',
    this.expiryWarningDays = 14,
    this.backgroundAlertsEnabled = false,
    this.alertIntervalMinutes = 15,
    this.alertOnOffline = true,
    this.alertOnExpiry = true,
    this.alertCpuThreshold = 90,
    this.alertRamThreshold = 90,
    this.alertTrafficThreshold = 85,
    this.pinnedWidgetServerId,
    this.pinnedWidgetNodeUuid,
    this.pinnedWidgetNodeName,
    this.latencyWidgetMode = LatencyWidgetMode.dualLatency,
    this.latencyWidgetMetric = LatencyWidgetMetric.latest,
    this.latencyWidgetShowLoss = false,
    this.latencyWidgetServerId,
    this.latencyWidgetNode1Uuid,
    this.latencyWidgetNode1Name,
    this.latencyWidgetNode2Uuid,
    this.latencyWidgetNode2Name,
  });

  /// Manually chosen built-in native skin (also used as fallback when auto-match
  /// encounters an unknown custom server theme).
  final AppSkin skin;

  /// When true, inspects `/api/public` `theme` and automatically switches to
  /// the closest matching built-in native skin.
  final bool autoMatchServerTheme;

  final ThemeMode themeMode;
  final int refreshSeconds;
  final bool compactCards;

  /// When true, looks up public node IPs (visible in admin sessions) against
  /// public HTTPS IP Geo APIs to resolve city, provider organization and ASN.
  final bool enableIpGeoLookup;

  final String displayCurrency;
  final int expiryWarningDays;

  // Background WorkManager alert settings
  final bool backgroundAlertsEnabled;
  final int alertIntervalMinutes;
  final bool alertOnOffline;
  final bool alertOnExpiry;
  final int alertCpuThreshold;
  final int alertRamThreshold;
  final int alertTrafficThreshold;

  // Android home-screen single-node widget binding
  final String? pinnedWidgetServerId;
  final String? pinnedWidgetNodeUuid;
  final String? pinnedWidgetNodeName;

  // 4x2 dual-node three-carrier latency widget. A null node uuid means
  // "auto": fill the slot with the first nodes of the active site.
  final LatencyWidgetMode latencyWidgetMode;
  final LatencyWidgetMetric latencyWidgetMetric;
  final bool latencyWidgetShowLoss;
  final String? latencyWidgetServerId;
  final String? latencyWidgetNode1Uuid;
  final String? latencyWidgetNode1Name;
  final String? latencyWidgetNode2Uuid;
  final String? latencyWidgetNode2Name;

  static const Object _unset = Object();

  AppSettings copyWith({
    AppSkin? skin,
    bool? autoMatchServerTheme,
    ThemeMode? themeMode,
    int? refreshSeconds,
    bool? compactCards,
    bool? enableIpGeoLookup,
    String? displayCurrency,
    int? expiryWarningDays,
    bool? backgroundAlertsEnabled,
    int? alertIntervalMinutes,
    bool? alertOnOffline,
    bool? alertOnExpiry,
    int? alertCpuThreshold,
    int? alertRamThreshold,
    int? alertTrafficThreshold,
    String? pinnedWidgetServerId,
    String? pinnedWidgetNodeUuid,
    String? pinnedWidgetNodeName,
    LatencyWidgetMode? latencyWidgetMode,
    LatencyWidgetMetric? latencyWidgetMetric,
    bool? latencyWidgetShowLoss,
    Object? latencyWidgetServerId = _unset,
    Object? latencyWidgetNode1Uuid = _unset,
    Object? latencyWidgetNode1Name = _unset,
    Object? latencyWidgetNode2Uuid = _unset,
    Object? latencyWidgetNode2Name = _unset,
  }) {
    return AppSettings(
      skin: skin ?? this.skin,
      autoMatchServerTheme: autoMatchServerTheme ?? this.autoMatchServerTheme,
      themeMode: themeMode ?? this.themeMode,
      refreshSeconds: refreshSeconds ?? this.refreshSeconds,
      compactCards: compactCards ?? this.compactCards,
      enableIpGeoLookup: enableIpGeoLookup ?? this.enableIpGeoLookup,
      displayCurrency: displayCurrency ?? this.displayCurrency,
      expiryWarningDays: expiryWarningDays ?? this.expiryWarningDays,
      backgroundAlertsEnabled:
          backgroundAlertsEnabled ?? this.backgroundAlertsEnabled,
      alertIntervalMinutes: alertIntervalMinutes ?? this.alertIntervalMinutes,
      alertOnOffline: alertOnOffline ?? this.alertOnOffline,
      alertOnExpiry: alertOnExpiry ?? this.alertOnExpiry,
      alertCpuThreshold: alertCpuThreshold ?? this.alertCpuThreshold,
      alertRamThreshold: alertRamThreshold ?? this.alertRamThreshold,
      alertTrafficThreshold:
          alertTrafficThreshold ?? this.alertTrafficThreshold,
      pinnedWidgetServerId: pinnedWidgetServerId ?? this.pinnedWidgetServerId,
      pinnedWidgetNodeUuid: pinnedWidgetNodeUuid ?? this.pinnedWidgetNodeUuid,
      pinnedWidgetNodeName: pinnedWidgetNodeName ?? this.pinnedWidgetNodeName,
      latencyWidgetMode: latencyWidgetMode ?? this.latencyWidgetMode,
      latencyWidgetMetric: latencyWidgetMetric ?? this.latencyWidgetMetric,
      latencyWidgetShowLoss:
          latencyWidgetShowLoss ?? this.latencyWidgetShowLoss,
      latencyWidgetServerId: identical(latencyWidgetServerId, _unset)
          ? this.latencyWidgetServerId
          : latencyWidgetServerId as String?,
      latencyWidgetNode1Uuid: identical(latencyWidgetNode1Uuid, _unset)
          ? this.latencyWidgetNode1Uuid
          : latencyWidgetNode1Uuid as String?,
      latencyWidgetNode1Name: identical(latencyWidgetNode1Name, _unset)
          ? this.latencyWidgetNode1Name
          : latencyWidgetNode1Name as String?,
      latencyWidgetNode2Uuid: identical(latencyWidgetNode2Uuid, _unset)
          ? this.latencyWidgetNode2Uuid
          : latencyWidgetNode2Uuid as String?,
      latencyWidgetNode2Name: identical(latencyWidgetNode2Name, _unset)
          ? this.latencyWidgetNode2Name
          : latencyWidgetNode2Name as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'skin': skin.name,
    'autoMatchServerTheme': autoMatchServerTheme,
    'themeMode': themeMode.name,
    'refreshSeconds': refreshSeconds,
    'compactCards': compactCards,
    'enableIpGeoLookup': enableIpGeoLookup,
    'displayCurrency': displayCurrency,
    'expiryWarningDays': expiryWarningDays,
    'backgroundAlertsEnabled': backgroundAlertsEnabled,
    'alertIntervalMinutes': alertIntervalMinutes,
    'alertOnOffline': alertOnOffline,
    'alertOnExpiry': alertOnExpiry,
    'alertCpuThreshold': alertCpuThreshold,
    'alertRamThreshold': alertRamThreshold,
    'alertTrafficThreshold': alertTrafficThreshold,
    'pinnedWidgetServerId': ?pinnedWidgetServerId,
    'pinnedWidgetNodeUuid': ?pinnedWidgetNodeUuid,
    'pinnedWidgetNodeName': ?pinnedWidgetNodeName,
    'latencyWidgetMode': latencyWidgetMode.name,
    'latencyWidgetMetric': latencyWidgetMetric.name,
    'latencyWidgetShowLoss': latencyWidgetShowLoss,
    'latencyWidgetServerId': ?latencyWidgetServerId,
    'latencyWidgetNode1Uuid': ?latencyWidgetNode1Uuid,
    'latencyWidgetNode1Name': ?latencyWidgetNode1Name,
    'latencyWidgetNode2Uuid': ?latencyWidgetNode2Uuid,
    'latencyWidgetNode2Name': ?latencyWidgetNode2Name,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final mode = switch (json['themeMode']?.toString()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return AppSettings(
      skin: AppSkin.fromString(json['skin']?.toString()),
      autoMatchServerTheme: json['autoMatchServerTheme'] != false,
      themeMode: mode,
      refreshSeconds: (json['refreshSeconds'] as num?)?.toInt().clamp(1, 60) ?? 3,
      compactCards: json['compactCards'] == true,
      enableIpGeoLookup: json['enableIpGeoLookup'] != false,
      displayCurrency: (json['displayCurrency'] ?? 'CNY').toString(),
      expiryWarningDays:
          (json['expiryWarningDays'] as num?)?.toInt().clamp(1, 90) ?? 14,
      backgroundAlertsEnabled: json['backgroundAlertsEnabled'] == true,
      alertIntervalMinutes:
          (json['alertIntervalMinutes'] as num?)?.toInt().clamp(15, 720) ?? 15,
      alertOnOffline: json['alertOnOffline'] != false,
      alertOnExpiry: json['alertOnExpiry'] != false,
      alertCpuThreshold:
          (json['alertCpuThreshold'] as num?)?.toInt().clamp(50, 100) ?? 90,
      alertRamThreshold:
          (json['alertRamThreshold'] as num?)?.toInt().clamp(50, 100) ?? 90,
      alertTrafficThreshold:
          (json['alertTrafficThreshold'] as num?)?.toInt().clamp(50, 100) ?? 85,
      pinnedWidgetServerId: json['pinnedWidgetServerId']?.toString(),
      pinnedWidgetNodeUuid: json['pinnedWidgetNodeUuid']?.toString(),
      pinnedWidgetNodeName: json['pinnedWidgetNodeName']?.toString(),
      latencyWidgetMode:
          LatencyWidgetMode.fromString(json['latencyWidgetMode']?.toString()),
      latencyWidgetMetric: LatencyWidgetMetric.fromString(
        json['latencyWidgetMetric']?.toString(),
      ),
      latencyWidgetShowLoss: json['latencyWidgetShowLoss'] == true,
      latencyWidgetServerId: json['latencyWidgetServerId']?.toString(),
      latencyWidgetNode1Uuid: json['latencyWidgetNode1Uuid']?.toString(),
      latencyWidgetNode1Name: json['latencyWidgetNode1Name']?.toString(),
      latencyWidgetNode2Uuid: json['latencyWidgetNode2Uuid']?.toString(),
      latencyWidgetNode2Name: json['latencyWidgetNode2Name']?.toString(),
    );
  }
}
