import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/theme/sao_theme.dart';
import 'background/alert_worker.dart';
import 'background/widget_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  if (KomariAlerts.isSupported) {
    try {
      await KomariAlerts.initNotifications();
      await KomariAlerts.initWorkmanager();
      // Widget ↻ 刷新 button (background interactivity callback).
      await HomeWidget.registerInteractivityCallback(
        komariWidgetInteractivityCallback,
      );
    } catch (e) {
      debugPrint('Background services init skipped: $e');
    }
  }

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const KomariApp(),
    ),
  );
}

class KomariApp extends ConsumerStatefulWidget {
  const KomariApp({super.key});

  @override
  ConsumerState<KomariApp> createState() => _KomariAppState();
}

class _KomariAppState extends ConsumerState<KomariApp>
    with WidgetsBindingObserver {
  late final GoRouter _router;
  StreamSubscription<Uri?>? _widgetClickSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createKomariRouter();
    _bindHomeWidgetDeepLinks();
  }

  void _bindHomeWidgetDeepLinks() {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    KomariWidgetSync.ensureInitialized();
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    _widgetClickSub = HomeWidget.widgetClicked.listen(_handleWidgetUri);
  }

  void _handleWidgetUri(Uri? uri) {
    if (uri == null) return;
    if (uri.host == 'node' && uri.pathSegments.isNotEmpty) {
      final uuid = uri.pathSegments.first;
      if (uuid.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _router.push('/node/$uuid');
        });
      }
    } else if (uri.host == 'overview') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _router.go('/overview');
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(clusterProvider.notifier);
    if (state == AppLifecycleState.resumed) {
      notifier.setAppForeground(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      notifier.setAppForeground(false);
    }
  }

  @override
  void dispose() {
    _widgetClickSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final activeSkin = ref.watch(resolvedSkinProvider);
    return MaterialApp.router(
      title: 'Komari Monitor',
      debugShowCheckedModeBanner: false,
      theme: SaoTheme.light(activeSkin),
      darkTheme: SaoTheme.dark(activeSkin),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 220),
      routerConfig: _router,
    );
  }
}
