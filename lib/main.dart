import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:sizer/sizer.dart';
import 'core/utils/app_logger.dart';
import 'core/utils/connectivity_service.dart';
import 'core/background/background_task_manager.dart';
import 'core/notifications/notification_service.dart';
import 'core/services/deep_link_service.dart';
import 'core/services/purchase_service.dart';
import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StartupApp());
}

/// Render a Flutter frame before running platform-service initialization.
class _StartupApp extends StatefulWidget {
  const _StartupApp();

  @override
  State<_StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<_StartupApp> {
  bool _ready = false;
  bool _failed = false;
  String _step = 'Preparing Vibelytics';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  Future<void> _start() async {
    try {
      await _initializeServices((step) {
        if (mounted) setState(() => _step = step);
      });
      if (mounted) setState(() => _ready = true);
    } catch (error, stackTrace) {
      debugPrint('[STARTUP] FATAL: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar'), Locale('fr')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: Sizer(
          builder: (context, orientation, deviceType) {
            return const VibelyticsApp();
          },
        ),
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Vibelytics', style: TextStyle(fontSize: 28)),
                  const SizedBox(height: 24),
                  if (!_failed) const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    _failed
                        ? 'Unable to start the app. Please close and reopen it.'
                        : _step,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _startupStep(
  String name,
  Future<void> Function() action, {
  bool requiredForStartup = false,
}) async {
  final stopwatch = Stopwatch()..start();
  debugPrint('[STARTUP] START: $name');
  try {
    await action();
    debugPrint('[STARTUP] RETURNED: $name (${stopwatch.elapsedMilliseconds}ms)');
  } catch (error, stackTrace) {
    debugPrint('[STARTUP] FAILED: $name: $error');
    debugPrintStack(stackTrace: stackTrace);
    if (requiredForStartup) rethrow;
  } finally {
    stopwatch.stop();
  }
}

Future<void> _initializeServices(ValueChanged<String> onStep) async {
  Future<void> step(String name, Future<void> Function() action,
      {bool requiredForStartup = false}) async {
    onStep(name);
    await _startupStep(name, action, requiredForStartup: requiredForStartup);
  }

  await step('EasyLocalization', () => EasyLocalization.ensureInitialized(),
      requiredForStartup: true);
  await step('SystemChrome', () => SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]));
  if (Platform.isAndroid) {
    await step('DisplayMode', _setHighRefreshRate);
  }
  await step('ConnectivityService', () => ConnectivityService.instance.initialize());
  await step('DeepLinkService', () => DeepLinkService.instance.initialize());
  await step('NotificationService', () => NotificationService.instance.initializePlugin());
  await step('BackgroundTaskManager', () => BackgroundTaskManager.instance.initialize());
  await step('PurchaseService', () => PurchaseService.instance.initialize());
  debugPrint('[STARTUP] Initialization sequence finished');
}

Future<void> _setHighRefreshRate() async {
  try {
    await FlutterDisplayMode.setHighRefreshRate();
    AppLogger.d('High refresh rate enabled');
  } catch (e) {
    AppLogger.w('Could not set high refresh rate: $e');
  }
}
