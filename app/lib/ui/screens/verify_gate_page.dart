import 'package:app/data/auth_repository.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../constants/colors.dart';

/// Pantalla para las cuentas cuyo email aun no esta verificado: permite
/// reenviar el correo (el primero puede haber caducado) y reintentar.
class VerifyGatePage extends ConsumerStatefulWidget {
  const VerifyGatePage({Key? key}) : super(key: key);

  @override
  ConsumerState<VerifyGatePage> createState() => _VerifyGatePageState();
}

class _VerifyGatePageState extends ConsumerState<VerifyGatePage> {
  // Arranca ocupada hasta saber si hay sesión: así no se enseña "Verifica tu
  // correo" a quien ni siquiera ha entrado.
  bool _busy = true;
  String? _msg;

  /// Si Auth ya da el correo por verificado (Google, o el enlace ya se abrió
  /// en otro navegador) no hay nada que verificar: solo falta activar la
  /// cuenta. Pedir "verifica tu correo" ahí confunde (¿a qué correo?).
  bool get _verificado =>
      ref.read(authRepositoryProvider).currentUser?.emailVerified ?? false;

  String? get _correo => ref.read(authRepositoryProvider).currentUser?.email;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _comprobarSesion());
  }

  /// Al reabrir la app el navegador restaura la última URL, así que esta
  /// pantalla puede salir sin sesión (y "Reenviar" respondía 401). Se espera
  /// a que Auth rehidrate la sesión antes de decidir: currentUser es null
  /// durante un instante en frío aunque la sesión exista.
  Future<void> _comprobarSesion() async {
    final user = await ref.read(authRepositoryProvider).authStateChanges().first;
    if (!mounted) return;
    if (user == null) {
      context.go('/login');
      return;
    }
    if (user.emailVerified) {
      await _retry();
    } else {
      setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await action();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _msg = e.message ?? 'No se pudo completar. Inténtalo más tarde.');
    } catch (e) {
      if (mounted) setState(() => _msg = 'Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retry() => _run(() async {
    final active =
        await ref.read(authRepositoryProvider).activateIfEmailVerified();
    if (!mounted) return;
    if (active) {
      context.go('/login'); // el login enruta segun el estado de la cuenta
      return;
    }
    // activateIfEmailVerified devuelve false tanto si falta verificar como si
    // falló la activación (red, arranque en frío): se distingue aquí.
    setState(() => _msg = _verificado
        ? 'Tu correo ya está verificado, pero no hemos podido activar la cuenta. '
            'Revisa la conexión y vuelve a pulsar aquí.'
        : 'Tu email aún no aparece como verificado. '
            'Abre el enlace del correo y vuelve a pulsar aquí.');
  });

  Future<void> _resend() => _run(() async {
    await FirebaseFunctions.instanceFor(region: 'us-central1')
        .httpsCallable('resendVerificationEmail')
        .call();
    if (mounted) {
      setState(() => _msg = 'Te hemos reenviado el email de verificación. '
          'Revisa también spam y promociones.');
    }
  });

  Future<void> _exit() async {
    await ref.read(authRepositoryProvider).signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: _busy
                // Color explicito: el tema global pinta los indicadores en
                // transparente y la pantalla se veria en blanco mientras carga
                // (el callable puede tardar en arranque en frio).
                ? const CircularProgressIndicator(color: AppColors.orange)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _verificado
                            ? 'Terminando de activar tu cuenta'
                            : 'Verifica tu correo para continuar',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      // Decir a qué dirección se mandó: sin ella no se sabe
                      // qué buzón mirar ni con qué cuenta se ha entrado.
                      Text(
                        'Te hemos enviado un email con un enlace de activación'
                        '${_correo == null ? '' : ' a $_correo'}. '
                        'Si caducó o no te llegó, puedes pedir uno nuevo.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _retry,
                        child: const Text('Ya verifiqué, continuar'),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _resend,
                        child: const Text('Reenviar correo de verificación'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _exit,
                        child: const Text('Volver al inicio de sesión'),
                      ),
                      if (_msg != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12.0),
                          child: Text(_msg!, textAlign: TextAlign.center),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
