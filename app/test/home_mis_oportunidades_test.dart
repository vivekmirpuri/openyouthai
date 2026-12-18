import 'package:app/ui/components/tarjeta_mis_oportunidades.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('HOME: la tarjeta «Mis oportunidades» abre la lista', (t) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: TarjetaMisOportunidades())),
      GoRoute(path: '/oportunidades', builder: (_, __) => const Text('LISTA')),
    ]);
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Tus oportunidades guardadas'), findsOneWidget);
    await t.tap(find.byType(TarjetaMisOportunidades));
    await t.pumpAndSettle();
    expect(find.text('LISTA'), findsOneWidget);
  });
}
