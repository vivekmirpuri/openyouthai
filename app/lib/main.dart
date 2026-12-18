import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:app/constants/colors.dart';
import 'package:app/constants/local_config.dart';
import 'package:app/ui/components/install_banner.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as provider;
import 'env/emuladores.dart';
import 'env/flavor.dart';
import 'firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import './functionality/state.dart';
import './functionality/routing.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import "package:universal_html/html.dart";
import 'data/analytics_service.dart';

// Instantiated directly (not via Riverpod) because these handlers run before
// ProviderScope exists — same pattern used in verified.dart.
final _analyticsService = AnalyticsService(FirebaseAnalytics.instance);

Future<void> runMainApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  var options = getFlavor().name == 'prod'
      ? DefaultFirebaseOptions.currentPlatform
      : DefaultFirebaseOptionsDev.currentPlatform;
  // PWA instalada: authDomain same-origin para que signInWithRedirect complete
  // la sesión en Safari/Chrome (con dominio cross-origin el storage queda
  // particionado y el login con Google vuelve sin sesión). En navegador normal
  // se mantiene el authDomain por defecto (flujo popup).
  if (kIsWeb && window.matchMedia('(display-mode: standalone)').matches) {
    options = options.copyWith(authDomain: window.location.host);
  }
  if (usarEmuladores) {
    options = opcionesEmuladores(options);
    await prepararEmuladores();
  }
  await Firebase.initializeApp(options: options);
  if (usarEmuladores) await conectarEmuladores();

  _analyticsService.logAppOpen();

  if (!kIsWeb) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
  }

  FlutterError.onError = (FlutterErrorDetails details) {
    if (!kIsWeb) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    } else {
      FlutterError.presentError(details);
      _analyticsService.logAppError(
        source: 'flutter',
        error: details.exceptionAsString(),
        errorType: details.exception.runtimeType.toString(),
        stackTrace: details.stack?.toString(),
        context: details.library ?? details.context?.toString(),
      );
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    if (!kIsWeb) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    } else {
      _analyticsService.logAppError(
        source: 'platform',
        error: error.toString(),
        errorType: error.runtimeType.toString(),
        stackTrace: stack.toString(),
      );
    }
    return true;
  };

  setUrlStrategy(PathUrlStrategy());

  final remoteConfig = FirebaseRemoteConfig.instance;
  await remoteConfig.setConfigSettings(
    RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(seconds: 10),
    ),
  );
  // Remote Config nunca debe bloquear el arranque: si el fetch falla
  // (throttling del SDK tras varios fetch seguidos, red, timeout) seguimos con
  // los últimos valores activados o los defaults. Antes la excepción
  // abortaba runMainApp antes de runApp → pantalla blanca.
  try {
    await remoteConfig.fetchAndActivate();
  } catch (e, stack) {
    _analyticsService.logAppError(
      source: 'remote_config',
      error: e.toString(),
      errorType: e.runtimeType.toString(),
      stackTrace: stack.toString(),
    );
  }

  runApp(
    ProviderScope(
      child: provider.MultiProvider(
        providers: [
          provider.ChangeNotifierProvider<AppState>(create: (_) => AppState()),
        ],
        child: MyApp(
            remoteConfig: remoteConfig
        ),
      ),
    ),
  );
}

void main() {
  runZonedGuarded(() async {
    await runMainApp();
  }, (error, stack) {
    if (!kIsWeb) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    } else {
      _analyticsService.logAppError(
        source: 'zone',
        error: error.toString(),
        errorType: error.runtimeType.toString(),
        stackTrace: stack.toString(),
      );
    }
  });
}

class MyApp extends StatelessWidget {
  MyApp({super.key, required this.remoteConfig});

  final FirebaseRemoteConfig remoteConfig;

  @override
  Widget build(BuildContext context) {
    final minVersion = remoteConfig.getString('min_version');
    final forceUpdate = remoteConfig.getBool('force_update');
    if (forceUpdate && _shouldUpdate(LocalConfig.currentVersion, minVersion)) {
      // Una recarga por min_version y pestaña: con Cache-Control no-cache en
      // index.html/flutter_bootstrap.js/main.dart.js (y sin SW de caché desde
      // Flutter 3.47), la recarga siempre trae el build nuevo. El guard evita
      // un bucle infinito si min_version se publica antes de que el deploy
      // correspondiente esté servido.
      final reloadKey = 'yai_reloaded_for_$minVersion';
      if (window.sessionStorage[reloadKey] != '1') {
        window.sessionStorage[reloadKey] = '1';
        _refreshBrowser();
      }
    }

    return provider.ChangeNotifierProvider<ThemeNotifier>(
      create: (_) => ThemeNotifier(),
      builder: (context, child) {
        return MaterialApp.router(
          title: 'YoüthAI',
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          builder: (context, child) =>
              InstallBanner(child: child ?? const SizedBox.shrink()),
          theme: ThemeData(
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              color: Colors.transparent,
            ),
            colorScheme: ColorScheme.fromSeed(
              brightness: provider.Provider.of<ThemeNotifier>(context).brightness,
              seedColor: const Color.fromARGB(255, 171, 222, 244),
            ),
            fontFamily: 'Rubik',
            textTheme: const TextTheme(
              displayLarge: TextStyle(fontWeight: FontWeight.w600),
              displayMedium: TextStyle(fontWeight: FontWeight.w400),
              displaySmall: TextStyle(fontWeight: FontWeight.w600),
              headlineLarge: TextStyle(fontWeight: FontWeight.w600),
              headlineMedium: TextStyle(fontWeight: FontWeight.w400),
              headlineSmall: TextStyle(fontWeight: FontWeight.w600),
              titleLarge: TextStyle(fontWeight: FontWeight.w600),
              titleMedium: TextStyle(fontWeight: FontWeight.w400),
              titleSmall: TextStyle(fontWeight: FontWeight.w400),
              bodyLarge: TextStyle(fontWeight: FontWeight.w400),
              bodyMedium: TextStyle(fontWeight: FontWeight.w400),
              bodySmall: TextStyle(fontWeight: FontWeight.w400),
              labelLarge: TextStyle(fontWeight: FontWeight.w400),
              labelMedium: TextStyle(fontWeight: FontWeight.w400),
              labelSmall: TextStyle(fontWeight: FontWeight.w400),
            ),
          ),
          locale: const Locale('es', 'ES'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [
            Locale('es'),
          ],
        );
      },
    );
  }

  bool _shouldUpdate(String current, String minimum) {
    if (minimum.trim().isEmpty) return false;
    final currentParts = current.split('.').map(int.tryParse).toList();
    final minimumParts = minimum.split('.').map(int.tryParse).toList();
    for (int i = 0; i < minimumParts.length; i++) {
      final min = minimumParts[i] ?? 0;
      final cur = i < currentParts.length ? (currentParts[i] ?? 0) : 0;
      if (cur < min) return true; // La versión actual es menor que la mínima
      if (cur > min) return false; // La versión actual es mayor
    }
    return false; // Son iguales
  }
  void _refreshBrowser() async {
    window.location.reload();
  }
}
