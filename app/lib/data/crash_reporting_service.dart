import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'analytics_service.dart';

part 'crash_reporting_service.g.dart';

class CrashReportingService {
  CrashReportingService(this._analyticsService);
  final AnalyticsService _analyticsService;

  Future<void> recordFatal(Object error, StackTrace stack) async {
    if (kIsWeb) {
      await _analyticsService.logAppError(source: 'fatal', error: error.toString());
      return;
    }
    await FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  }

  Future<void> recordNonFatal(Object error, StackTrace stack, {String? reason}) async {
    if (kIsWeb) {
      await _analyticsService.logAppError(source: 'non_fatal', error: error.toString());
      return;
    }
    await FirebaseCrashlytics.instance.recordError(error, stack, reason: reason, fatal: false);
  }

  Future<void> setCollectionEnabled() async {
    if (!kIsWeb) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    }
  }
}

@Riverpod(keepAlive: true)
CrashReportingService crashReportingService(CrashReportingServiceRef ref) {
  return CrashReportingService(ref.watch(analyticsServiceProvider));
}
