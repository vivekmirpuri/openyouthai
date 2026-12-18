import 'package:app/data/auth_repository.dart';
import 'package:app/ui/screens/verify_gate_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// La pantalla "Verifica tu correo" salía a quien Auth ya daba por verificado
/// (Google) y no decía a qué correo se había mandado el enlace.
class _Auth implements AuthRepository {
  _Auth({required this.verificado, required this.activa, this.conSesion = true});
  final bool verificado;
  final bool activa;
  final bool conSesion;
  int activaciones = 0;

  @override
  User? get currentUser => conSesion ? _U(verificado) : null;

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);

  @override
  Future<bool> activateIfEmailVerified() async {
    activaciones++;
    return activa;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _U implements User {
  _U(this._verificado);
  final bool _verificado;

  @override
  bool get emailVerified => _verificado;

  @override
  String? get email => 'lucia@correo.es';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _app(_Auth auth) => ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
      child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: '/gate', routes: [
          GoRoute(path: '/gate', builder: (_, __) => const VerifyGatePage()),
          GoRoute(path: '/login', builder: (_, __) => const Text('LOGIN')),
        ]),
      ),
    );

void main() {
  testWidgets('sin verificar: dice a qué correo se mandó el enlace', (tester) async {
    final auth = _Auth(verificado: false, activa: false);
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();

    expect(find.text('Verifica tu correo para continuar'), findsOneWidget);
    expect(find.textContaining('a lucia@correo.es'), findsOneWidget);
    expect(auth.activaciones, 0, reason: 'no se intenta activar sin verificar');

    await tester.tap(find.text('Ya verifiqué, continuar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('aún no aparece como verificado'), findsOneWidget);
  });

  testWidgets('ya verificado (Google): se activa solo y sigue', (tester) async {
    final auth = _Auth(verificado: true, activa: true);
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();

    expect(auth.activaciones, 1);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('verificado pero la activación falla: no le pide verificar', (tester) async {
    final auth = _Auth(verificado: true, activa: false);
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();

    expect(find.text('Terminando de activar tu cuenta'), findsOneWidget);
    expect(find.textContaining('ya está verificado, pero no hemos podido activar'), findsOneWidget);
    expect(find.textContaining('aún no aparece como verificado'), findsNothing);
  });

  testWidgets('sin sesión (URL restaurada al reabrir): va al login', (tester) async {
    final auth = _Auth(verificado: false, activa: false, conSesion: false);
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('Verifica tu correo para continuar'), findsNothing);
  });
}
