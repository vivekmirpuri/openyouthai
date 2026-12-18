import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/ui/screens/mi_perfil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProviderContainer conSesion(Stream<User?> sesion) {
    final c = ProviderContainer(overrides: [
      authStateChangesProvider.overrideWith((ref) => sesion),
    ]);
    addTearDown(c.dispose);
    c.listen(docUsuarioProvider, (_, __) {});
    return c;
  }

  test('sesión aún cargando: Mi perfil sigue cargando, no «sin sesión»',
      () async {
    final c = conSesion(StreamController<User?>().stream);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(docUsuarioProvider).isLoading, isTrue);
    expect(c.read(docUsuarioProvider).hasValue, isFalse);
  });

  test('sin sesión: el doc es null (Mi perfil manda a /login)', () async {
    final c = conSesion(Stream.value(null));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(docUsuarioProvider).hasValue, isTrue);
    expect(c.read(docUsuarioProvider).value, isNull);
  });
}
