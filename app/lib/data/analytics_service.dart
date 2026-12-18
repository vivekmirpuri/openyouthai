import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:universal_html/html.dart';

part 'analytics_service.g.dart';

class AnalyticsService {
  AnalyticsService(this._analytics);
  final FirebaseAnalytics _analytics;

  static const int _maxErrorLength = 100;

  Future<void> logAppOpen() {
    const eventName = 'youthai_app_open';
    final params = {
      'start': 'true',
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logSignUpStart({required String method}) {
    const eventName = 'youthai_sign_up_start';
    final params = {
      'method': method,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logSignUpCompleted({required String role}) {
    const eventName = 'youthai_sign_up';
    final params = {'method': role};
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(name: eventName, parameters: params);
  }

  // Awaited (unlike the other events) because every call site navigates away
  // immediately after — fire-and-forget here would race the Firestore mirror
  // call against the navigation and could get it aborted before it completes.
  Future<void> logSignUpConfirmed() async {
    const eventName = 'youthai_sign_up_confirmed';
    await Future.wait([
      _analytics.logEvent(name: eventName),
      _callLogAnalyticsEvent(eventName, {}),
    ]);
  }

  Future<void> logLogin({required String method}) {
    const eventName = 'youthai_login';
    final params = {'method': method};
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(name: eventName, parameters: params);
  }

  Future<void> logConversationStart({required String chatId}) {
    const eventName = 'youthai_conversation_start';
    final params = {
      'chat_id': chatId,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logChatResponseReceived({required String chatId, required int latencyMs}) {
    const eventName = 'youthai_chat_response_latency';
    final params = {
      'chat_id': chatId,
      'latency_ms': latencyMs,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logVocacionalMatchCompleted() {
    const eventName = 'youthai_vocacional_match_completed';
    _mirrorToFirestore(eventName, {});
    return _analytics.logEvent(name: eventName);
  }

  Future<void> logChatThumbsUp({required String chatId}) {
    const eventName = 'youthai_chat_thumbs_up';
    final params = {
      'chat_id': chatId,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logChatThumbsDown({required String chatId}) {
    const eventName = 'youthai_chat_thumbs_down';
    final params = {
      'chat_id': chatId,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logChatCopyConversation({required String chatId}) {
    const eventName = 'youthai_chat_copy_conversation';
    final params = {
      'chat_id': chatId,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  Future<void> logChatShareConversation({required String chatId}) {
    const eventName = 'youthai_chat_share_conversation';
    final params = {
      'chat_id': chatId,
    };
    _mirrorToFirestore(eventName, params);
    return _analytics.logEvent(
      name: eventName,
      parameters: params,
    );
  }

  // GA4 event parameter values are capped at 100 chars by the platform, so
  // the full copied text (potentially much longer) only goes to the
  // Firestore mirror, which has no such limit.
  Future<void> logChatCopyText({required String chatId, required String copiedText}) {
    const eventName = 'youthai_chat_copy_text';
    final truncatedText = copiedText.length > _maxErrorLength
        ? copiedText.substring(0, _maxErrorLength)
        : copiedText;
    final gaParams = {
      'chat_id': chatId,
      'text': truncatedText,
    };
    final firestoreParams = {
      'chat_id': chatId,
      'text': copiedText,
    };
    _mirrorToFirestore(eventName, firestoreParams);
    return _analytics.logEvent(
      name: eventName,
      parameters: gaParams,
    );
  }

  // GA4 event parameter values are capped at 100 chars by the platform, so
  // the full spoken text (potentially much longer) only goes to the
  // Firestore mirror, which has no such limit.
  Future<void> logChatAudioText({required String chatId, required String spokenText}) {
    const eventName = 'youthai_chat_audio_text';
    final truncatedText = spokenText.length > _maxErrorLength
        ? spokenText.substring(0, _maxErrorLength)
        : spokenText;
    final gaParams = {
      'chat_id': chatId,
      'text': truncatedText,
    };
    final firestoreParams = {
      'chat_id': chatId,
      'text': spokenText,
    };
    _mirrorToFirestore(eventName, firestoreParams);
    return _analytics.logEvent(
      name: eventName,
      parameters: gaParams,
    );
  }

  // GA4 event parameter values are capped at 100 chars by the platform, so
  // the full message/stack trace (potentially much longer) only goes to the
  // Firestore mirror, which has no such limit.
  Future<void> logAppError({
    required String source,
    required String error,
    String? errorType,
    String? stackTrace,
    String? context,
  }) {
    const eventName = 'youthai_app_error';
    final truncatedError = error.length > _maxErrorLength ? error.substring(0, _maxErrorLength) : error;
    final gaParams = {
      'source': source,
      'error': truncatedError,
      if (errorType != null) 'error_type': errorType,
    };
    final firestoreParams = {
      'source': source,
      'error': error,
      if (errorType != null) 'errorType': errorType,
      if (stackTrace != null) 'stackTrace': stackTrace,
      if (context != null) 'context': context,
    };
    _mirrorToFirestore(eventName, firestoreParams);
    return _analytics.logEvent(
      name: eventName,
      parameters: gaParams,
    );
  }

  /// Fire-and-forget mirror of the analytics event to Firestore (via a
  /// Cloud Function) so we can capture uid/email/device/geo context without
  /// ever sending PII to Google Analytics. Must never throw or block the
  /// caller.
  void _mirrorToFirestore(String eventName, Map<String, dynamic> params) {
    unawaited(_callLogAnalyticsEvent(eventName, params));
  }

  Future<void> _callLogAnalyticsEvent(String eventName, Map<String, dynamic> params) async {
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1').httpsCallable('logAnalyticsEvent').call({
        'eventName': eventName,
        'params': params,
        'clientTimestamp': DateTime.now().toIso8601String(),
        'device': _AnalyticsDeviceContext.device,
        'browser': _AnalyticsDeviceContext.browser,
        'deviceCategory': _AnalyticsDeviceContext.deviceCategory,
      });
    } catch (_) {
      // Analytics mirroring must never break the app; swallow silently.
    }
  }
}

/// Best-effort device/browser context used only to enrich the Firestore
/// analytics mirror (never sent to Google Analytics as PII).
class _AnalyticsDeviceContext {
  static String get deviceCategory => kIsWeb ? 'browser' : 'app';

  static String get device {
    if (kIsWeb) {
      return 'web';
    }
    return defaultTargetPlatform.name;
  }

  static String get browser {
    if (!kIsWeb) {
      return 'n/a';
    }
    final userAgent = window.navigator.userAgent;
    if (userAgent.contains('Firefox')) {
      return 'Firefox';
    }
    if (userAgent.contains('Edg')) {
      return 'Edge';
    }
    if (userAgent.contains('Chrome')) {
      return 'Chrome';
    }
    if (userAgent.contains('Safari')) {
      return 'Safari';
    }
    return 'Unknown';
  }
}

@Riverpod(keepAlive: true)
FirebaseAnalytics firebaseAnalytics(FirebaseAnalyticsRef ref) {
  return FirebaseAnalytics.instance;
}

@Riverpod(keepAlive: true)
AnalyticsService analyticsService(AnalyticsServiceRef ref) {
  return AnalyticsService(ref.watch(firebaseAnalyticsProvider));
}
