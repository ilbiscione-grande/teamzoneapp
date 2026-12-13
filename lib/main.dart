import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/core/observability/app_observability.dart';
import 'package:teamzone_app/src/core/observability/firebase_crash_reporter.dart';
import 'package:teamzone_app/src/core/observability/web_error_reporter.dart';
import 'package:teamzone_app/src/core/platform/orientation.dart';
import 'package:teamzone_app/src/core/push/push_services.dart';
import 'package:teamzone_app/src/core/routing/app_url_strategy.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A phone is portrait only: turning it never rotates the app. A tablet
  // (shortest side from 600 px) turns freely, lying or standing, as Live
  // has layouts for both (2026-12-13). A view that needs landscape on a
  // phone sets its own orientations and restores these after.
  await SystemChrome.setPreferredOrientations(
    isTablet() ? DeviceOrientation.values : phoneOrientations,
  );
  configureAppUrlStrategy();
  const environment = AppEnvironment.fromDefines();
  final observability = AppObservability(
    environment: environment.name,
    release: '0.1.0+1',
  );
  var crashReporter = FirebaseCrashReporter.disabled;
  try {
    crashReporter = await FirebaseCrashReporter.initialize(environment);
    if (kDebugMode && const bool.fromEnvironment('CRASHLYTICS_TEST_ON_START')) {
      await crashReporter.recordSanitized(
        operation: 'crashlytics.audit_probe',
        error: const FormatException('redacted'),
        fatal: false,
      );
    }
  } catch (error) {
    observability.failure(operation: 'firebase.initialize', error: error);
  }
  // Answerable callups arrive as data messages; the app draws them, also
  // when it is closed (push_services.dart).
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty) {
    FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
  }
  final webReporter = WebErrorReporter.forEnvironment(
    environment,
    release: observability.release,
  );
  // Crashes (fatal) carry their stack reduced to code locations; handled
  // failures carry none (PAR-OPS-05, 2026-10-13).
  void report(
    String operation,
    Object error, {
    required bool fatal,
    StackTrace? stack,
  }) {
    observability.failure(operation: operation, error: error);
    unawaited(
      crashReporter.recordSanitized(
        operation: operation,
        error: error,
        fatal: fatal,
        stack: stack,
      ),
    );
    webReporter.record(
      operation: operation,
      error: error,
      fatal: fatal,
      stack: stack,
    );
  }

  // Handled failures (fallbacks, neutral messages) are reported non-fatal.
  AppErrors.install(
    (operation, error) => report(operation, error, fatal: false),
  );
  FlutterError.onError = (details) => report(
    'flutter.framework',
    details.exception,
    fatal: true,
    stack: details.stack,
  );
  await runZonedGuarded(
    () async {
      final services = await SupabaseBootstrap.initialize(environment);
      runApp(
        TeamZoneApp(
          environment: environment,
          services: services,
          supportSite: kIsWeb && isSupportSiteHost(Uri.base.host),
        ),
      );
    },
    (error, stack) => report('flutter.async', error, fatal: true, stack: stack),
  );
}
