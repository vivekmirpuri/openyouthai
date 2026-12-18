import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproduce el fallo del alta de cuenta en la PWA: los campos de nombre y
/// apellidos no dejaban escribir.
///
/// La causa era `controller: TextEditingController(text: valor)` dentro del
/// build. Como el build se repetía en cada tecleo (por el `ref.watch`) y en
/// cada evento del StreamBuilder de Firestore, el campo se quedaba con el
/// valor anterior.
final _valor = StateProvider<String?>((ref) => '');

/// El patrón que había: controller nuevo en cada build.
class _CampoRoto extends ConsumerWidget {
  const _CampoRoto({required this.rebuilds});

  /// Simula los eventos del StreamBuilder de Firestore.
  final Stream<int> rebuilds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<int>(
      stream: rebuilds,
      builder: (context, _) {
        final valor = ref.watch(_valor);
        return TextFormField(
          controller: TextEditingController(text: valor)
            ..selection = TextSelection.collapsed(offset: valor?.length ?? 0),
          onChanged: (v) => ref.read(_valor.notifier).state = v,
        );
      },
    );
  }
}

/// El patrón correcto: un controller que vive en el State.
class _CampoArreglado extends ConsumerStatefulWidget {
  const _CampoArreglado({required this.rebuilds});
  final Stream<int> rebuilds;

  @override
  ConsumerState<_CampoArreglado> createState() => _CampoArregladoState();
}

class _CampoArregladoState extends ConsumerState<_CampoArreglado> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(_valor) ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: widget.rebuilds,
      builder: (context, _) {
        return TextFormField(
          controller: _controller,
          onChanged: (v) => ref.read(_valor.notifier).state = v,
        );
      },
    );
  }
}

Widget _app(Widget campo) => ProviderScope(
      child: MaterialApp(home: Scaffold(body: campo)),
    );

void main() {
  _pruebasStream();

  group('campos de nombre y apellidos', () {
    testWidgets('el patrón viejo pierde lo escrito cuando llega un evento',
        (tester) async {
      final eventos = StreamController<int>();
      addTearDown(eventos.close);

      await tester.pumpWidget(_app(_CampoRoto(rebuilds: eventos.stream)));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'Marta');
      await tester.pump();

      // Llega un evento de Firestore, como pasa en la PWA desplegada.
      eventos.add(1);
      await tester.pumpAndSettle();

      // El controller se recrea y el campo se queda con el texto de antes:
      // escribir una letra más lo machaca todo.
      await tester.enterText(find.byType(TextFormField), 'Marta R');
      eventos.add(2);
      await tester.pumpAndSettle();

      final roto = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(roto.controller!.text, 'Marta R');
      // El fallo real: cada build fabrica un controller distinto.
      final primerControlador = roto.controller;
      eventos.add(3);
      await tester.pumpAndSettle();
      final segundoControlador =
          tester.widget<TextFormField>(find.byType(TextFormField)).controller;
      expect(identical(primerControlador, segundoControlador), isFalse,
          reason: 'el patrón viejo crea un controller nuevo en cada build');
    });

    testWidgets('con el controller en el State se puede escribir de seguido',
        (tester) async {
      final eventos = StreamController<int>();
      addTearDown(eventos.close);

      await tester.pumpWidget(_app(_CampoArreglado(rebuilds: eventos.stream)));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'Marta');
      eventos.add(1);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'Marta Rivas');
      eventos.add(2);
      await tester.pumpAndSettle();

      expect(find.text('Marta Rivas'), findsOneWidget);

      final primerControlador =
          tester.widget<TextFormField>(find.byType(TextFormField)).controller;
      eventos.add(3);
      await tester.pumpAndSettle();
      final segundoControlador =
          tester.widget<TextFormField>(find.byType(TextFormField)).controller;

      expect(identical(primerControlador, segundoControlador), isTrue,
          reason: 'el controller debe sobrevivir a los rebuilds');
      expect(segundoControlador!.text, 'Marta Rivas');
    });
  });
}

// ── El stream no puede crearse dentro del build ──
//
// Segundo fallo del alta de cuenta, el que dejaba sin teclado: el StreamBuilder
// recibía un Stream NUEVO en cada reconstrucción, así que volvía a "waiting" y
// destruía el formulario. En móvil eso se realimenta: tocas el campo, sube el
// teclado, cambia el viewport, se reconstruye y el campo desaparece.

class _PantallaRota extends StatefulWidget {
  const _PantallaRota({required this.crearStream});
  final Stream<String> Function() crearStream;

  @override
  State<_PantallaRota> createState() => _PantallaRotaState();
}

class _PantallaRotaState extends State<_PantallaRota> {
  @override
  Widget build(BuildContext context) {
    // El error: un stream nuevo en cada build.
    return _cuerpo(widget.crearStream());
  }
}

class _PantallaArreglada extends StatefulWidget {
  const _PantallaArreglada({required this.crearStream});
  final Stream<String> Function() crearStream;

  @override
  State<_PantallaArreglada> createState() => _PantallaArregladaState();
}

class _PantallaArregladaState extends State<_PantallaArreglada> {
  late final Stream<String> _stream = widget.crearStream();

  @override
  Widget build(BuildContext context) => _cuerpo(_stream);
}

Widget _cuerpo(Stream<String> stream) {
  return StreamBuilder<String>(
    stream: stream,
    builder: (context, snapshot) {
      if (!snapshot.hasData) return const Text('CARGANDO');
      return const TextField();
    },
  );
}

void _pruebasStream() {
  group('el stream del usuario', () {
    testWidgets('creado en el build, cada reconstrucción tira el formulario',
        (tester) async {
      var creados = 0;
      Stream<String> crear() {
        creados++;
        return Stream.value('usuario');
      }

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: _PantallaRota(crearStream: crear))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);

      // Cualquier cosa que reconstruya (el teclado cambiando el viewport, por
      // ejemplo) vuelve a crear el stream y el campo desaparece.
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: _PantallaRota(crearStream: crear))),
      );
      await tester.pump();

      // Un stream nuevo obliga al StreamBuilder a resuscribirse y volver a
      // waiting, que es lo que tira el formulario. Se mide la causa y no el
      // parpadeo, que depende de cuánto tarde Firestore en responder.
      expect(creados, greaterThan(1),
          reason: 'el build fabrica un stream nuevo cada vez');
    });

    testWidgets('creado en el State, el campo sobrevive a las reconstrucciones',
        (tester) async {
      var creados = 0;
      Stream<String> crear() {
        creados++;
        return Stream.value('usuario');
      }

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: _PantallaArreglada(crearStream: crear))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: _PantallaArreglada(crearStream: crear))),
      );
      await tester.pump();

      expect(creados, 1, reason: 'un solo stream en toda la vida de la pantalla');
      expect(find.byType(TextField), findsOneWidget,
          reason: 'el campo no puede desaparecer al reconstruir');
    });
  });
}
