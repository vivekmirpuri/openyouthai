import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Cuenta cuántas veces se monta, que es lo que dispara el `openSlider()` del
/// shell real. Si sube al navegar, la barra lateral se reabriría sola.
class _ShellEspia extends StatefulWidget {
  const _ShellEspia({required this.child});
  final Widget child;

  static int montajes = 0;

  @override
  State<_ShellEspia> createState() => _ShellEspiaState();
}

class _ShellEspiaState extends State<_ShellEspia> {
  @override
  void initState() {
    super.initState();
    _ShellEspia.montajes++;
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [const Text('BARRA'), Expanded(child: widget.child)],
      );
}

/// Misma forma que en routing.dart: un ShellRoute con la lista y, colgando de
/// ella, los buscadores y el formulario.
GoRouter _router() {
  return GoRouter(
    initialLocation: '/oportunidades',
    routes: [
      ShellRoute(
        builder: (context, state, child) => _ShellEspia(child: child),
        routes: [
          GoRoute(
            path: '/oportunidades',
            builder: (context, state) => Scaffold(
              body: Text('LISTA ${state.uri.queryParameters['tab'] ?? 'activas'}'),
            ),
            routes: [
              GoRoute(
                path: 'empleo',
                builder: (context, state) => const Scaffold(body: Text('EMPLEO')),
              ),
              GoRoute(
                path: 'nueva',
                builder: (context, state) => const Scaffold(body: Text('NUEVA')),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

void main() {
  setUp(() => _ShellEspia.montajes = 0);

  testWidgets('la barra se monta una sola vez al entrar al módulo', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: _router()));
    await tester.pumpAndSettle();

    expect(find.text('BARRA'), findsOneWidget);
    expect(find.text('LISTA activas'), findsOneWidget);
    expect(_ShellEspia.montajes, 1);
  });

  testWidgets('cambiar de pestaña no vuelve a montar la barra', (tester) async {
    final router = _router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/oportunidades?tab=descartadas');
    await tester.pumpAndSettle();

    expect(find.text('LISTA descartadas'), findsOneWidget);
    expect(_ShellEspia.montajes, 1, reason: 'la barra no debe reabrirse al filtrar');
  });

  testWidgets('entrar al buscador y volver mantiene la misma barra', (tester) async {
    final router = _router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    router.push('/oportunidades/empleo');
    await tester.pumpAndSettle();
    expect(find.text('EMPLEO'), findsOneWidget);
    expect(_ShellEspia.montajes, 1);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('LISTA activas'), findsOneWidget);
    expect(_ShellEspia.montajes, 1, reason: 'volver tampoco la remonta');
  });

  testWidgets('recorrer las tres pantallas monta la barra una vez', (tester) async {
    final router = _router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    for (final destino in ['/oportunidades/empleo', '/oportunidades/nueva']) {
      router.push(destino);
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
    }

    expect(_ShellEspia.montajes, 1);
    expect(find.text('BARRA'), findsOneWidget);
  });
}
