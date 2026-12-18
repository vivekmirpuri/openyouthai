import 'package:app/constants/proyectos.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/registro_repository.dart';
import 'package:app/ui/components/left_description_panel.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:app/ui/components/selector_con_buscador.dart';
import 'package:app/ui/screens/registro.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Canarias tiene un centro; el resto, ninguno.
class _CentrosFalsos implements RegistroRepository {
  @override
  Future<List<OpcionLista>> centros(String comunidad) async => [
        if (comunidad == 'Canarias')
          (id: 'cifp-cruz-de-piedra', texto: 'CIFP Cruz de Piedra', detalle: 'Las Palmas'),
      ];

  @override
  Future<List<OpcionLista>> municipios(String proyecto, String comunidad) async =>
      const [];

  @override
  Future<List<String>> comunidades(String proyecto) async =>
      proyecto == impulsaCentros ? const ['Canarias'] : const [];

  @override
  Future<Map<String, String>> nombres(String proyecto, Iterable<String> ids) async =>
      {for (final id in ids) id: id};
}

/// Como lo monta routing.dart: una sola ruta (y página) para todos los pasos.
Future<GoRouter> _alta(WidgetTester tester, Registro r, String inicio) async {
  final router = GoRouter(initialLocation: inicio, routes: [
    GoRoute(
        path: '/registro/:paso',
        builder: (_, s) =>
            RegistroPage(paso: Paso.values.byName(s.pathParameters['paso']!))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      registroProvider.overrideWithValue(r),
      registroRepositoryProvider.overrideWithValue(_CentrosFalsos()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return router;
}

void main() {
  test('orientador/a: los pasos dependen del proyecto y no se entra a mitad',
      () {
    final r = Registro();
    expect(r.pendiente(Paso.nombre), Paso.rol);
    expect(r.pendiente(Paso.otraOrganizacion), Paso.rol);

    r
      ..rol = Strings.roleTeacher
      ..cuenta = 'microsoft.com'
      ..elegirProyecto(impulsaEmpleoJoven)
      ..elegirComunidad('Andalucía');
    expect(r.pasos.length, 6);
    expect(r.pasos[4], Paso.municipio);
    expect(r.pendiente(Paso.nombre), Paso.municipio);

    r.municipio = 'cordoba';
    expect(r.pendiente(Paso.nombre), isNull);

    // Cambiar de proyecto borra la comunidad y el territorio elegidos.
    r.elegirProyecto(impulsaCentros);
    expect((r.comunidad, r.municipio, r.pasos[4]), (null, null, Paso.centros));
    expect(r.pendiente(Paso.centros), Paso.comunidad);

    // Desde L1c con cuenta de Ayuda en Acción se salta O2.
    r.cuentaPrevia = true;
    expect(r.pasos, isNot(contains(Paso.acceso)));
  });

  test('joven: 9 pasos, sin J3 si ya hay cuenta y sin proyecto, provincia',
      () {
    final r = Registro()..rol = Strings.roleStudent;
    expect(r.pasos.length, 9);
    expect(r.pendiente(Paso.confirmaCorreo), Paso.fecha);

    r
      ..nacimiento = DateTime(2008, 3, 27)
      ..cuenta = 'password';
    expect(r.pendiente(Paso.confirmaCorreo), isNull);
    expect(r.pendiente(Paso.objetivo), Paso.proyecto);

    r
      ..elegirProyecto(sinProyecto)
      ..elegirComunidad('Andalucía');
    expect(r.pasos[5], Paso.provincia);
    expect(r.pendiente(Paso.nombre), Paso.provincia); // J7 y J8 opcionales
    r.provincia = 'Sevilla';
    expect(r.pendiente(Paso.nombre), isNull);
    expect(r.datos['provincia'], 'Sevilla');

    r.cuentaPrevia = true; // L1c con Google
    expect(r.pasos.length, 8);
    expect(r.pasos, isNot(contains(Paso.cuenta)));
  });

  test('lo respondido sobrevive a recargar (redirect de la PWA)', () {
    (Registro()
          ..rol = Strings.roleStudent
          ..cuenta = 'google.com'
          ..nacimiento = DateTime(2008, 3, 27)
          ..elegirProyecto(impulsaCentros)
          ..elegirComunidad('Andalucía')
          ..centros.add('ies-los-alcores'))
        .guardar();
    final r = Registro.leer();
    expect((r.rol, r.cuenta, r.nacimiento, r.comunidad),
        (Strings.roleStudent, 'google.com', DateTime(2008, 3, 27), 'Andalucía'));
    expect(r.centros, {'ies-los-alcores'});
    expect(r.pendiente(Paso.situacion), isNull);
  });

  testWidgets('volver y cambiar de comunidad vuelve a pedir sus centros',
      (tester) async {
    final r = Registro()
      ..rol = Strings.roleStudent
      ..cuenta = 'google.com'
      ..nacimiento = DateTime(2008, 3, 27)
      ..elegirProyecto(impulsaCentros)
      ..elegirComunidad('Aragón');
    await _alta(tester, r, '/registro/comunidad');
    await tester.ensureVisible(find.text('Continuar'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay centros disponibles'), findsOneWidget);

    await tester.tap(find.text('‹ Volver'));
    await tester.pumpAndSettle();
    r.elegirComunidad('Canarias');
    await tester.ensureVisible(find.text('Continuar'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay centros disponibles'), findsNothing,
        reason: 'la lista de Aragón se quedaba al cambiar de comunidad');
    expect(find.text('Busca y elige tu centro'), findsOneWidget);
  });

  testWidgets('J5a: solo las comunidades con centros de Impulsa Centros',
      (tester) async {
    final r = Registro()
      ..rol = Strings.roleStudent
      ..cuenta = 'google.com'
      ..nacimiento = DateTime(2008, 3, 27)
      ..elegirProyecto(impulsaCentros);
    await _alta(tester, r, '/registro/comunidad');
    expect(
        find.text(
            'Solo aparecen las comunidades donde está activo Impulsa Centros.'),
        findsOneWidget);
    await tester.tap(find.text('Elige una comunidad autónoma'));
    await tester.pumpAndSettle();
    expect(find.text('Canarias'), findsWidgets);
    expect(find.text('Aragón'), findsNothing);
  });

  testWidgets('J5c: sin proyecto aparecen todas las comunidades',
      (tester) async {
    final r = Registro()
      ..rol = Strings.roleStudent
      ..cuenta = 'google.com'
      ..nacimiento = DateTime(2008, 3, 27)
      ..elegirProyecto(sinProyecto);
    await _alta(tester, r, '/registro/comunidad');
    expect(find.text('Aparecen todas las comunidades autónomas.'), findsOneWidget);
    await tester.tap(find.text('Elige una comunidad autónoma'));
    await tester.pumpAndSettle();
    expect(find.text('Aragón'), findsWidgets,
        reason: 'con «ninguno» la lista salía vacía y no dejaba seguir');
  });

  testWidgets('«‹ Volver» conserva el nombre escrito sin «Continuar»',
      (tester) async {
    final r = Registro()
      ..rol = Strings.roleStudent
      ..cuenta = 'google.com'
      ..nacimiento = DateTime(2008, 3, 27)
      ..elegirProyecto(impulsaCentros)
      ..elegirComunidad('Canarias')
      ..centros.add('cifp-cruz-de-piedra');
    final router = await _alta(tester, r, '/registro/nombre');
    await tester.enterText(find.byType(TextField).first, 'Lucía');
    await tester.tap(find.text('‹ Volver'));
    await tester.pumpAndSettle();
    expect(r.nombre, 'Lucía');

    router.go('/registro/nombre');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Lucía'), findsOneWidget);
  });

  test('solo valen correos de Ayuda en Acción', () {
    expect(esCorreoAeA(' Persona.Ejemplo@AyudaEnAccion.org '), isTrue);
    expect(esCorreoAeA('marta@notayudaenaccion.org'), isFalse);
    expect(esCorreoAeA('marta@ayudaenaccion.org.evil.com'), isFalse);
    expect(esCorreoAeA(null), isFalse);
  });

  test('un fallo de Microsoft lleva a O2d salvo los que no son de la cuenta', () {
    expect(falloAjenoALaCuenta('popup-closed-by-user'), isFalse);
    expect(falloAjenoALaCuenta('invalid-credential'), isFalse);
    expect(falloAjenoALaCuenta('cancelled-popup-request'), isTrue);
    expect(falloAjenoALaCuenta('network-request-failed'), isTrue);
    expect(falloAjenoALaCuenta('account-exists-with-different-credential'), isTrue);
    // Un dominio sin autorizar o el proveedor apagado no son «Lo sentimos».
    expect(falloAjenoALaCuenta('unauthorized-domain'), isTrue);
    expect(falloAjenoALaCuenta('operation-not-allowed'), isTrue);
  });

  testWidgets('pulsar en el borde de la caja (Día) también enfoca el campo',
      (tester) async {
    final foco = FocusNode();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 72,
            child: EntradaTexto(
                controlador: TextEditingController(),
                foco: foco,
                marcador: ''),
          ),
        ),
      ),
    ));
    await tester.tapAt(
        tester.getTopLeft(find.byType(EntradaTexto)) + const Offset(4, 4));
    await tester.pump();
    expect(foco.hasFocus, isTrue);
  });

  testWidgets('el selector filtra sin tildes y se elige con flechas y Enter',
      (tester) async {
    final elegidos = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SelectorConBuscador(
          etiqueta: 'Municipio',
          tituloHoja: 'Elige tu municipio',
          marcador: 'Busca y elige tu municipio',
          marcadorBusqueda: 'Buscar municipio',
          ayuda: '',
          opciones: const [
            (id: 'cadiz', texto: 'Cádiz', detalle: null),
            (id: 'cordoba', texto: 'Córdoba', detalle: null),
            (id: 'sevilla', texto: 'Sevilla', detalle: null),
          ],
          seleccion: const {},
          onElegir: elegidos.add,
          resultados: (n) => '$n municipios',
          sinResultados: (busqueda) => 'Nada con «$busqueda»',
        ),
      ),
    ));
    await tester.tap(find.text('Busca y elige tu municipio'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'cordo');
    await tester.pump();
    expect(find.text('1 municipios'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(elegidos, ['cordoba']);
    // Elección única: la lista se cierra.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('escritorio: un clic de ratón en un centro lo marca y la lista '
      'sigue abierta', (tester) async {
    final elegidos = <String>{};
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SelectorConBuscador(
            etiqueta: 'Centros',
            tituloHoja: 'Elige tus centros',
            marcador: 'Busca y elige uno o varios centros',
            marcadorBusqueda: 'Buscar centro o localidad',
            ayuda: '',
            multiple: true,
            opciones: const [
              (id: 'al-andalus', texto: 'IES Al-Ándalus', detalle: 'Almería'),
              (id: 'los-alcores', texto: 'IES Los Alcores', detalle: null),
            ],
            seleccion: elegidos,
            onElegir: (id) => setState(() => elegidos.add(id)),
            resultados: (n) => '$n centros',
            sinResultados: (busqueda) => '',
            contador: (n) => '$n centros seleccionados',
          ),
        ),
      ),
    ));
    // Como un clic de verdad: entre pulsar y soltar se pinta un fotograma.
    Future<void> clic(Offset donde) async {
      final gesto =
          await tester.startGesture(donde, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 80));
      await gesto.up();
      await tester.pump();
    }

    await clic(tester.getCenter(find.text('Busca y elige uno o varios centros')));
    // Se escribe para filtrar, como pide la ayuda, y se pulsa el centro.
    await tester.enterText(find.byType(TextField), 'alcores');
    await tester.pump();
    await clic(tester.getCenter(find.text('IES Los Alcores')));
    expect(elegidos, {'los-alcores'});
    expect(find.byType(TextField), findsOneWidget, reason: 'sigue abierta');

    // Fuera del selector, se cierra.
    await clic(const Offset(790, 590));
    expect(find.byType(TextField), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
      'escritorio: ilustración fija de 720 como en el Figma; sin sitio, solo '
      'el formulario centrado', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (ancho, conIlustracion) in [
      (1100.0, false),
      (1440.0, true),
      (1920.0, true),
    ]) {
      tester.view.physicalSize = Size(ancho, 900);
      await tester.pumpWidget(const MaterialApp(
          home: PantallaLogin(titulo: 'Te damos la bienvenida')));
      final panel = find.byType(LeftDescriptionPanel);
      expect(panel, conIlustracion ? findsOneWidget : findsNothing);
      if (conIlustracion) expect(tester.getSize(panel).width, 720);
      // El formulario (400) queda centrado en el espacio que sobra.
      final izquierda = conIlustracion ? 720.0 : 0.0;
      expect(tester.getTopLeft(find.text('Te damos la bienvenida')).dx,
          izquierda + (ancho - izquierda - 400) / 2,
          reason: 'a $ancho px');
    }
  });

  testWidgets('en escritorio (Mac) los botones miden lo del Figma: 50 de alto',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: PantallaLogin(
            titulo: 'Te damos la bienvenida',
            acciones: [BotonLogin(texto: 'Iniciar sesión', onPressed: () {})])));
    // 14 + 16 × 1,361 + 14, sin la densidad compacta de escritorio (-8 y -8).
    expect(tester.getSize(find.byType(FilledButton)).height, closeTo(49.8, 0.5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
