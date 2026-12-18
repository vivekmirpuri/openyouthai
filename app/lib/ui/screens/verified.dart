// lib/verified_landing_page.dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';

import '../../constants/colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../constants/strings.dart';
import '../../data/analytics_service.dart';
import '../../env/flavor.dart';
import '../components/custom_text.dart';

class VerifiedLandingPage extends StatefulWidget {
  const VerifiedLandingPage({Key? key, this.uid, this.verifiedParam}) : super(key: key);

  final String? uid;
  final String? verifiedParam;

  @override
  State<VerifiedLandingPage> createState() => _VerifiedLandingPageState();
}

class _VerifiedLandingPageState extends State<VerifiedLandingPage> {
  String _status = 'Comprobando verificación…';
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _handleFlow();
  }

  Future<void> _handleFlow() async {
    if (mounted) {
      setState(() {
        _busy = true;
        _error = null;
        _status = 'Comprobando verificación…';
      });
    }

    try {
      final auth = FirebaseAuth.instance;
      final current = await auth.authStateChanges().first;

      if (current == null) {
        // El backend (verifyEmailCallback) ya hizo la activación real antes de
        // redirigir aquí, así que confiamos en los query params cuando no hay
        // sesión de Firebase Auth activa en este navegador/dispositivo.
        if (widget.uid != null && widget.verifiedParam == 'true') {
          await AnalyticsService(FirebaseAnalytics.instance).logSignUpConfirmed();

          setState(() => _status = '¡Listo! Redirigiendo…');

          if (mounted) context.go('/login');
          return;
        }

        if (widget.uid != null && widget.verifiedParam == 'false') {
          setState(() {
            _busy = false;
            _error = 'Tu email aún no aparece como verificado. Pulsa para reintentar.';
          });
          return;
        }

        setState(() {
          _busy = false;
          //_error = 'No hay sesión iniciada. Inicia sesión para continuar.';
          _error = '¡Todo OK!. Ya puedes acceder a YoüthAI'; //Realmente el error es porque no hay sesión iniciada
        });
        return;
      }

      setState(() => _status = 'Actualizando estado…');

      // 1) Reload + refresco de token: actualiza claim email_verified
      await current.reload();
      await current.getIdToken(true);

      final user = auth.currentUser; // re-lee
      if (user != null && user.emailVerified) {
        setState(() => _status = 'Verificado ✔️. Enviando confirmaciones…');

        // 2) Llama a callable: marca Activo + envía emails (idempotente)
        final functions = FirebaseFunctions.instanceFor(region: 'us-central1');
        final callable = functions.httpsCallable(
          'onFirstEmailVerification',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
        );
        final result = await callable.call(); // <- usa call() explícito

        AnalyticsService(FirebaseAnalytics.instance).logSignUpConfirmed();

        setState(() => _status = '¡Listo! Redirigiendo…');

        // 3) Ir a Home
        if (mounted) context.go('/login');
      } else {
        setState(() {
          _busy = false;
          _error = 'Tu email aún no aparece como verificado. Pulsa para reintentar.';
        });
      }
    } on FirebaseFunctionsException catch (e) {
      setState(() {
        _busy = false;
        _error = 'CF error: ${e.code} - ${e.message ?? ''}';
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Error: ${e.runtimeType} - $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _busy
            ? Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.orange),
            const SizedBox(height: 16),
            Text(_status),
          ],
        )
            : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              _buildContent()
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    height: 40,
                    width: 100,
                    child: getFlavor().name == 'dev'
                        ? Image.asset('assets/dev/logo_youthai_header.png', height: 40)
                        : Image.asset('assets/prod/logo_youthai_header.png', height: 40),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CustomTextTitle(text: Strings.verifiedTitle),
                    SizedBox(height: 20),
                    CustomTextSubTitle(text: Strings.verifiedDescription),
                    SizedBox(height: 20),
                    SizedBox(
                      height: 60,
                      width: 60,
                      child: Image(image: AssetImage('assets/icon_check.png')),
                    ),
                    SizedBox(height: 24),
                    FilledButton(
                      onPressed: _handleFlow,
                      child: Text('Reintentar'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: Text('Iniciar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

}
