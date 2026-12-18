import 'package:app/constants/proyectos.dart';
import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// "OS09 · SEGUIMIENTO DE PARTICIPANTES — Lista" con las pestañas OS12
/// (Desactivados/as) y OS13 (Rechazados/as), la confirmación OS11 y sus
/// versiones móviles (MO09–MO13). Los ve todo el equipo y cualquiera valida.
class ParticipantesPage extends ConsumerStatefulWidget {
  const ParticipantesPage({super.key, this.tab = 'activos'});

  /// 'activos' | 'desactivados' | 'rechazados'.
  final String tab;

  @override
  ConsumerState<ParticipantesPage> createState() => _ParticipantesPageState();
}

/// Las tres pestañas (OS09, OS12, OS13): su URL y sus textos.
typedef _Pestana = ({
  EstadoVinculacion estado,
  String tab,
  String titulo,
  String singular,
  String plural,
  String columna,
  String nota,
});

const List<_Pestana> _pestanas = [
  (
    estado: EstadoVinculacion.activa,
    tab: 'activos',
    titulo: 'Activos/as',
    singular: 'participante activo/a',
    plural: 'participantes activos/as',
    columna: 'Ve sus oportunidades',
    nota:
        '«Las comparte con el equipo»: el/la participante ha dado permiso al equipo de orientación para ver también las oportunidades que crea. Las que le envía el equipo se ven siempre.',
  ),
  (
    estado: EstadoVinculacion.desactivada,
    tab: 'desactivados',
    titulo: 'Desactivados/as',
    singular: 'participante desactivado/a',
    plural: 'participantes desactivados/as',
    columna: 'Desactivado/a',
    nota:
        'Participantes que han dejado el proyecto. Conservan sus oportunidades, pero no aparecen al compartir y el equipo no ve su actividad. Al volver a activarlos/as pasan a «Activos/as».',
  ),
  (
    estado: EstadoVinculacion.rechazada,
    tab: 'rechazados',
    titulo: 'Rechazados/as',
    singular: 'participante rechazado/a',
    plural: 'participantes rechazados/as',
    columna: 'Rechazado/a',
    nota:
        'Jóvenes que se registraron en tu proyecto y centro pero no forman parte de él. Si se rechazó por error, puedes aceptarlo/a y pasará a «Activos/as».',
  ),
];

/// Rangos del filtro «Edad».
const _edades = [
  ('todas', 'todas', 0, 999),
  ('menos18', 'menos de 18', 0, 17),
  ('18a21', '18 a 21', 18, 21),
  ('22a25', '22 a 25', 22, 25),
  ('26a30', '26 a 30', 26, 30),
  ('mas30', 'más de 30', 31, 999),
];

const _ordenes = [
  ('actividad', 'actividad reciente'),
  ('nombre', 'nombre (A-Z)'),
  ('registro', 'fecha de registro'),
];

/// Lo que se ve en la pestaña, ya filtrado y ordenado. Fuera del widget para
/// probarlo sin montar la pantalla.
List<Participante> filtrarParticipantes(
  List<Participante> todos, {
  required EstadoVinculacion estado,
  String busqueda = '',
  String edad = 'todas',
  String centro = '',
  String situacion = '',
  String objetivo = '',
  String orden = 'actividad',
  DateTime? hoy,
}) {
  final q = sinTildes(busqueda);
  final rango =
      _edades.firstWhere((e) => e.$1 == edad, orElse: () => _edades.first);
  final ahora = hoy ?? DateTime.now();
  final lista = [
    for (final p in todos)
      if (p.estado == estado &&
          (q.isEmpty ||
              sinTildes(p.nombreCompleto).contains(q) ||
              sinTildes(p.email).contains(q)) &&
          (edad == 'todas' ||
              (p.edad(ahora) != null &&
                  p.edad(ahora)! >= rango.$3 &&
                  p.edad(ahora)! <= rango.$4)) &&
          (centro.isEmpty || p.ambitoNombre == centro) &&
          (situacion.isEmpty || p.situacion == situacion) &&
          (objetivo.isEmpty || p.objetivo == objetivo))
        p,
  ];
  final porFecha = estado == EstadoVinculacion.activa
      ? (Participante p) => p.ultimaActividad ?? p.estadoEl ?? DateTime(0)
      : (Participante p) => p.estadoEl ?? DateTime(0);
  switch (orden) {
    case 'nombre':
      lista.sort((a, b) =>
          sinTildes(a.nombreCompleto).compareTo(sinTildes(b.nombreCompleto)));
    case 'registro':
      lista.sort((a, b) => (b.registradoEl ?? DateTime(0))
          .compareTo(a.registradoEl ?? DateTime(0)));
    default:
      lista.sort((a, b) => porFecha(b).compareTo(porFecha(a)));
  }
  return lista;
}

class _ParticipantesPageState extends ConsumerState<ParticipantesPage> {
  static const double _contentWidth = 1148;
  static const int _porTanda = 20;

  final _busqueda = TextEditingController();
  final _scroll = ScrollController();
  int _limite = _porTanda;
  String _edad = 'todas';
  String _centro = '';
  String _situacion = '';
  String _objetivo = '';
  String _orden = 'actividad';

  _Pestana get _pestana => _pestanas.firstWhere((p) => p.tab == widget.tab,
      orElse: () => _pestanas.first);
  EstadoVinculacion get _estado => _pestana.estado;

  @override
  void initState() {
    super.initState();
    _busqueda.addListener(() => setState(() => _limite = _porTanda));
  }

  @override
  void didUpdateWidget(covariant ParticipantesPage anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.tab != widget.tab) _limite = _porTanda;
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(participantesProvider);
    final todos = async.valueOrNull ?? const <Participante>[];
    final movil = MediaQuery.sizeOf(context).width < 900;
    int cuantos(EstadoVinculacion e) =>
        todos.where((p) => p.estado == e).length;
    final pendientes = todos
        .where((p) => p.estado == EstadoVinculacion.pendiente)
        .toList()
      // La que más lleva esperando primero (OS09), por la fecha de la
      // solicitud: un cambio de centro conserva su registro antiguo.
      ..sort((a, b) => (a.estadoEl ?? a.registradoEl ?? DateTime(0))
          .compareTo(b.estadoEl ?? b.registradoEl ?? DateTime(0)));
    final visibles = filtrarParticipantes(
      todos,
      estado: _estado,
      busqueda: _busqueda.text,
      edad: _edad,
      centro: _centro,
      situacion: _situacion,
      objetivo: _objetivo,
      orden: _orden,
    );
    final conFiltros = _busqueda.text.trim().isNotEmpty ||
        _edad != 'todas' ||
        _centro.isNotEmpty ||
        _situacion.isNotEmpty ||
        _objetivo.isNotEmpty;
    final mostrados = visibles.take(_limite).toList();
    final hayMas = mostrados.length < visibles.length;
    final porCentro =
        ref.watch(ambitoOrientadorProvider).valueOrNull?.proyecto ==
            impulsaCentros;
    final centros = {
      for (final p in todos)
        if (p.ambitoNombre.isNotEmpty) p.ambitoNombre
    }.toList()
      ..sort();

    if (hayMas) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _scroll.hasClients &&
            _scroll.position.extentAfter < 400) {
          setState(() => _limite += _porTanda);
        }
      });
    }

    return Scaffold(
      backgroundColor: movil ? Colors.transparent : AppColors.backgroundChat,
      body: LayoutBuilder(builder: (context, constraints) {
        final estrecho = constraints.maxWidth < 760;
        final lado = margenCentrado(
            constraints.maxWidth, _contentWidth, estrecho ? 20 : 24);
        final hueco = estrecho ? 16.0 : 18.0;

        final filtros = [
          _Filtro(
            etiqueta: 'Edad',
            valor: _edad,
            opciones: [for (final e in _edades) (e.$1, e.$2)],
            onCambiar: (v) => setState(() => _edad = v),
            movil: estrecho,
          ),
          if (porCentro)
            _Filtro(
              etiqueta: 'Centro',
              valor: _centro,
              opciones: [('', 'todos'), for (final c in centros) (c, c)],
              onCambiar: (v) => setState(() => _centro = v),
              movil: estrecho,
            ),
          _Filtro(
            etiqueta: 'Situación actual',
            valor: _situacion,
            opciones: [
              ('', 'todas'),
              for (final s in opcionesSituacion) (s, s)
            ],
            onCambiar: (v) => setState(() => _situacion = v),
            movil: estrecho,
          ),
          _Filtro(
            etiqueta: 'Qué quiere conseguir',
            valor: _objetivo,
            opciones: [('', 'todos'), for (final o in opcionesObjetivo) (o, o)],
            onCambiar: (v) => setState(() => _objetivo = v),
            movil: estrecho,
          ),
        ];
        final orden = _Filtro(
          etiqueta: 'Orden',
          valor: _orden,
          opciones: _ordenes,
          onCambiar: (v) => setState(() => _orden = v),
          movil: estrecho,
        );

        return NotificationListener<ScrollUpdateNotification>(
          onNotification: (aviso) {
            if (hayMas && aviso.metrics.extentAfter < 400) {
              setState(() => _limite += _porTanda);
            }
            return false;
          },
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(lado, estrecho ? 12 : 28, lado, 40),
            children: [
              Text('Seguimiento de participantes',
                  style: TextStyle(
                      fontSize: estrecho ? 28 : 32,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black)),
              const SizedBox(height: 6),
              // Align: en un ListView el SizedBox solo no limita el ancho.
              const Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 700,
                  child: Text(
                    'Jóvenes vinculados/as a tu proyecto y centro/territorio. Los ve todo el equipo de orientación. Valida las nuevas vinculaciones y consulta sus oportunidades y en qué estado están.',
                    style:
                        TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
                  ),
                ),
              ),
              SizedBox(height: hueco),
              Pestanas(
                movil: estrecho,
                pestanas: [
                  for (final p in _pestanas)
                    (
                      '${p.titulo} (${cuantos(p.estado)})',
                      p.estado == _estado,
                      () => context.go(p.estado == EstadoVinculacion.activa
                          ? '/participantes'
                          : '/participantes?tab=${p.tab}'),
                    ),
                ],
              ),
              SizedBox(height: hueco),
              if (_estado == EstadoVinculacion.activa &&
                  pendientes.isNotEmpty) ...[
                _Pendientes(
                  pendientes: pendientes,
                  movil: estrecho,
                  onValidar: (p) => _cambiar(p, EstadoVinculacion.activa,
                      '${p.nombreCompleto} ya está en Activos/as'),
                  onRechazar: (p) => _cambiar(p, EstadoVinculacion.rechazada,
                      '${p.nombreCompleto} está en Rechazados/as'),
                ),
                SizedBox(height: hueco),
              ],
              if (estrecho) ...[
                _Buscador(controlador: _busqueda, movil: true),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [...filtros, orden]),
                const SizedBox(height: 12),
                Text(
                  '${visibles.length} ${visibles.length == 1 ? _pestana.singular : _pestana.plural}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.jobTextMuted),
                ),
              ] else ...[
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                        child: _Buscador(controlador: _busqueda, movil: false)),
                    orden,
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(spacing: 10, runSpacing: 10, children: filtros),
              ],
              SizedBox(height: hueco),
              if (async.hasError && !async.hasValue)
                _Vacio(
                  texto: 'No se han podido cargar los participantes.',
                  accion: 'Reintentar',
                  onAccion: () => ref.invalidate(participantesProvider),
                )
              else if (async.isLoading && !async.hasValue)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.jobAccent)),
                )
              else if (visibles.isEmpty)
                _Vacio(
                  texto: conFiltros
                      ? 'No hay participantes con estos filtros.'
                      : 'Todavía no hay ${_pestana.plural}.',
                  accion: conFiltros ? 'Limpiar filtros' : null,
                  onAccion: _limpiarFiltros,
                )
              else if (estrecho)
                for (final p in mostrados) ...[
                  _TarjetaParticipante(
                    participante: p,
                    estado: _estado,
                    cuando: '${_pestana.columna} el ${_cuandoYQuien(p, ref.watch(ambitoOrientadorProvider).valueOrNull?.uid)}',
                    onFicha: () => context.push('/participantes/${p.uid}'),
                    onDesactivar: () => _desactivar(p),
                    onActivar: () => _cambiar(p, EstadoVinculacion.activa,
                        '${p.nombreCompleto} ya está en Activos/as'),
                  ),
                  const SizedBox(height: 12),
                ]
              else
                _Tabla(
                  participantes: mostrados,
                  estado: _estado,
                  columna: _pestana.columna,
                  porCentro: porCentro,
                  miUid: ref.watch(ambitoOrientadorProvider).valueOrNull?.uid,
                  onFicha: (p) => context.push('/participantes/${p.uid}'),
                  onDesactivar: _desactivar,
                  onActivar: (p) => _cambiar(p, EstadoVinculacion.activa,
                      '${p.nombreCompleto} ya está en Activos/as'),
                ),
              const SizedBox(height: 12),
              Text(
                _pestana.nota,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.jobTextMuted),
              ),
              if (hayMas) ...[
                const SizedBox(height: 12),
                CargandoMas('Cargando más participantes…', movil: estrecho),
              ],
            ],
          ),
        );
      }),
    );
  }

  void _limpiarFiltros() {
    _busqueda.clear();
    setState(() {
      _edad = 'todas';
      _centro = _situacion = _objetivo = '';
    });
  }

  Future<void> _cambiar(
      Participante p, EstadoVinculacion estado, String hecho) async {
    final yo = ref.read(ambitoOrientadorProvider).valueOrNull;
    if (yo == null) return;
    try {
      await ref
          .read(orientacionRepositoryProvider)
          .cambiarEstado(p, estado, yo);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(hecho), persist: false));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('No se ha podido guardar el cambio. Inténtalo de nuevo.')));
    }
  }

  Future<void> _desactivar(Participante p) async {
    final ok = await confirmarDesactivar(context, p);
    if (ok == true) {
      await _cambiar(p, EstadoVinculacion.desactivada,
          '${p.nombreCompleto} está en Desactivados/as');
    }
  }
}

/// OS11 / MO11: «¿Desactivar a Diego Martínez?».
Future<bool?> confirmarDesactivar(BuildContext context, Participante p) {
  // MO11: en móvil, hoja inferior con los botones a todo el ancho.
  final movil = MediaQuery.sizeOf(context).width < 760;
  // En el Text y no en el estilo del botón: así conserva la fuente del tema.
  final texto =
      TextStyle(fontSize: movil ? 13 : 14, fontWeight: FontWeight.w600);
  final relleno = movil
      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
      : const EdgeInsets.symmetric(horizontal: 22, vertical: 12);
  Widget cancelar(BuildContext context) => OutlinedButton(
        onPressed: () => Navigator.pop(context, false),
        style: OutlinedButton.styleFrom(
          padding: relleno,
          minimumSize: Size.zero,
          side: const BorderSide(color: AppColors.jobBorder),
          shape: const StadiumBorder(),
          foregroundColor: AppColors.jobSharedText,
        ),
        child: Text('Cancelar', style: texto),
      );
  Widget desactivar(BuildContext context) => FilledButton(
        onPressed: () => Navigator.pop(context, true),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.jobError,
          padding: relleno,
          minimumSize: Size.zero,
          shape: const StadiumBorder(),
        ),
        child: Text('Desactivar', style: texto),
      );
  Widget contenido(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: movil ? 14 : 16,
        children: [
          Row(
            spacing: movil ? 10 : 12,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                    color: AppColors.jobErrorBg, shape: BoxShape.circle),
                child: const Icon(Icons.person_remove_outlined,
                    size: 20, color: AppColors.jobError),
              ),
              Expanded(
                child: Text('¿Desactivar a ${p.nombreCorto}?',
                    style: TextStyle(
                        fontSize: movil ? 19 : 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black)),
              ),
            ],
          ),
          const Text(
            'Deja de estar vinculado/a al proyecto para todo el equipo de orientación. Puedes volver a activarlo/a cuando quieras desde la pestaña «Desactivados/as».',
            style: TextStyle(fontSize: 14, color: AppColors.jobSharedText),
          ),
          Container(
            padding: movil
                ? const EdgeInsets.all(12)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final linea in [
                  'No aparecerá al compartir oportunidades.',
                  'El equipo de orientación dejará de ver sus oportunidades y sus estados.',
                  '${p.nombre} conserva todas sus oportunidades, también las que le envió el equipo.',
                ])
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      const Icon(Icons.check,
                          size: 14, color: AppColors.jobSharedText),
                      Expanded(
                        child: Text(linea,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.jobSharedText)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (movil) ...[
            desactivar(context),
            cancelar(context),
          ] else
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [cancelar(context), desactivar(context)],
            ),
        ],
      );

  if (movil) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                    color: AppColors.jobToastDetail,
                    borderRadius: BorderRadius.circular(3)),
              ),
              contenido(context),
            ],
          ),
        ),
      ),
    );
  }
  return showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: contenido(context),
        ),
      ),
    ),
  );
}

/// Pestaña sin nadie que mostrar, con la acción que lo arregla si la hay.
class _Vacio extends StatelessWidget {
  const _Vacio({required this.texto, this.accion, required this.onAccion});
  final String texto;
  final String? accion;
  final VoidCallback onAccion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        spacing: 12,
        children: [
          Text(texto,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 14, color: AppColors.jobTextMuted)),
          if (accion != null) BotonContorno(texto: accion!, onTap: onAccion),
        ],
      ),
    );
  }
}

/// Buscador en píldora: 38 px, radio 20 y texto de 13 en escritorio (OS09);
/// 43 px, radio 22 y 14 en móvil (MO09).
class _Buscador extends StatelessWidget {
  const _Buscador({required this.controlador, required this.movil});
  final TextEditingController controlador;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final letra = movil ? 14.0 : 13.0;
    final alto = movil ? 43.0 : 38.0;
    OutlineInputBorder borde(Color color, [double ancho = 1]) =>
        OutlineInputBorder(
            borderRadius: BorderRadius.circular(movil ? 22 : 20),
            borderSide: BorderSide(color: color, width: ancho));
    return TextField(
      controller: controlador,
      style: TextStyle(fontSize: letra, height: 1.2, color: AppColors.black),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Buscar por nombre, apellidos o correo',
        hintStyle: TextStyle(
            fontSize: letra, height: 1.2, color: AppColors.jobTextMuted),
        prefixIcon:
            const Icon(Icons.search, size: 18, color: AppColors.jobTextMuted),
        // Sin esto el icono impone el mínimo de 48 px de Material.
        prefixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 0),
        contentPadding: EdgeInsets.symmetric(
            horizontal: 12, vertical: (alto - letra * 1.2) / 2),
        filled: true,
        fillColor: Colors.white,
        border: borde(AppColors.jobBorderMuted),
        enabledBorder: borde(AppColors.jobBorderMuted),
        focusedBorder: borde(AppColors.jobAccent, 1.5),
      ),
    );
  }
}

/// «Edad: todas ⌄» y el resto de filtros en píldora: seminegrita en
/// escritorio (OS09), normal y más pequeña en móvil (MO09).
class _Filtro extends StatelessWidget {
  const _Filtro({
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.onCambiar,
    required this.movil,
  });

  final String etiqueta;
  final String valor;
  final List<(String, String)> opciones;
  final ValueChanged<String> onCambiar;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final activo = valor != opciones.first.$1;
    return Desplegable<String>(
      valor: valor,
      opciones: opciones,
      onChanged: onCambiar,
      radio: movil ? 18 : 20,
      anchoMenu: 240,
      builder: (context, abierto, texto) => Container(
        padding: movil
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.fromLTRB(14, 9, 12, 9),
        decoration: BoxDecoration(
          color: activo ? AppColors.jobAccentSoft : Colors.white,
          border: Border.all(
              color: abierto || activo
                  ? AppColors.jobAccent
                  : AppColors.jobBorderMuted),
          borderRadius: BorderRadius.circular(movil ? 18 : 20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: movil ? 6 : 8,
          children: [
            Text('$etiqueta: $texto',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: movil ? FontWeight.w400 : FontWeight.w600,
                    color: movil ? AppColors.jobTextMuted : AppColors.jobSharedText)),
            Icon(abierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 14,
                color: movil ? AppColors.jobTextMuted : AppColors.jobSharedText),
          ],
        ),
      ),
    );
  }
}

/// «N solicitudes pendientes de validar» (OS09): color de
/// información, como pide la nota del 23 oct.
class _Pendientes extends StatelessWidget {
  const _Pendientes({
    required this.pendientes,
    required this.movil,
    required this.onValidar,
    required this.onRechazar,
  });

  final List<Participante> pendientes;
  final bool movil;
  final ValueChanged<Participante> onValidar;
  final ValueChanged<Participante> onRechazar;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final n = pendientes.length;
    return Container(
      padding: EdgeInsets.all(movil ? 14 : 18),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        border: Border.all(color: AppColors.jobSaved),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              const Icon(Icons.person_add_alt_outlined,
                  size: 20, color: AppColors.jobAccent),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                        n == 1
                            ? '1 solicitud pendiente de validar'
                            : '$n solicitudes pendientes de validar',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black)),
                    const Text(
                      'Se han registrado o han cambiado a tu proyecto y centro. Cualquier persona del equipo puede validarlos/as; hasta entonces no aparecerán al compartir ni se verán sus oportunidades.',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.jobTextStrong),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (final p in pendientes)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.grayExtraLight),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Builder(builder: (context) {
                final edad = p.edad(hoy);
                // Llegó cambiando de centro o municipio desde Mi perfil (OS09
                // · 2 y 3): etiqueta y fecha del cambio en lugar del registro.
                final antes = p.ambitoAnterior;
                final lugar =
                    p.proyecto == 'impulsa_centros' ? 'centro' : 'municipio';
                final datos = [
                  if (p.ambitoNombre.isNotEmpty) p.ambitoNombre,
                  if (edad != null) '$edad años',
                  if (antes != null && p.estadoEl != null)
                    'Cambió de $lugar el ${fechaCorta(p.estadoEl)}'
                        '${antes.isEmpty ? '' : ' (antes en $antes)'}'
                  else if (p.registradoEl != null)
                    'Se registró el ${fechaCorta(p.registradoEl)}',
                ].join(' · ');
                final nombre = Text(
                    movil
                        ? p.nombreCompleto
                        : '${p.nombreCompleto} · ${p.email}',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black));
                final avatar = CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.jobAccentSoft,
                  child: Text(p.iniciales,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.jobAccentDark)),
                );
                final textos = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    if (antes == null)
                      nombre
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          nombre,
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.blueLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('Cambio de $lugar',
                                style: const TextStyle(
                                    fontSize: 12,
                                    height: 18 / 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.jobSaved)),
                          ),
                        ],
                      ),
                    if (movil)
                      Text(p.email,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.jobTextMuted)),
                    Text(datos,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.jobTextMuted)),
                  ],
                );
                final rechazar = _BotonAccion(
                    texto: 'Rechazar',
                    icono: Icons.close,
                    relleno: false,
                    expandido: movil,
                    onTap: () => onRechazar(p));
                final validar = _BotonAccion(
                    texto: 'Validar',
                    icono: Icons.check,
                    expandido: movil,
                    onTap: () => onValidar(p));
                if (movil) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [avatar, Expanded(child: textos)],
                      ),
                      Row(spacing: 8, children: [
                        Expanded(child: rechazar),
                        Expanded(child: validar),
                      ]),
                    ],
                  );
                }
                return Row(
                  spacing: 12,
                  children: [
                    avatar,
                    Expanded(child: textos),
                    rechazar,
                    validar,
                  ],
                );
              }),
            ),
        ],
      ),
    );
  }
}

/// Validar / Volver a activar / Aceptar (relleno) y Rechazar (contorno).
class _BotonAccion extends StatelessWidget {
  const _BotonAccion({
    required this.texto,
    required this.icono,
    required this.onTap,
    this.relleno = true,
    this.expandido = false,
  });

  final String texto;
  final IconData icono;
  final VoidCallback onTap;
  final bool relleno;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    final color = relleno ? Colors.white : AppColors.black;
    return Material(
      color: relleno ? AppColors.jobAccent : Colors.white,
      shape: StadiumBorder(
          side: relleno
              ? BorderSide.none
              : const BorderSide(color: AppColors.jobBorder)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              Icon(icono, size: 16, color: color),
              Text(texto,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Las comparte con el equipo» / «Solo las que envía el equipo».
class _VeOportunidades extends StatelessWidget {
  const _VeOportunidades(this.todas);
  final bool todas;

  @override
  Widget build(BuildContext context) {
    final color = todas ? AppColors.jobSaved : AppColors.jobTextStrong;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration: BoxDecoration(
        color: todas ? AppColors.blueLight : AppColors.jobSurface,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(
              todas ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 14,
              color: color),
          Flexible(
            child: Text(
                todas
                    ? 'Las comparte con el equipo'
                    : 'Solo las que envía el equipo',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ),
        ],
      ),
    );
  }
}

/// "9 · 1 solicitada" / "3 · ninguna solicitada".
String _resumenOportunidades(Participante p) {
  final s = p.solicitadasVisibles;
  return '${p.oportunidadesVisibles} · ${s == 0 ? 'ninguna solicitada' : '$s ${s == 1 ? 'solicitada' : 'solicitadas'}'}';
}

/// "16 sep 2026 · por ti" / "11 sep 2026 · por Ana Souto".
String _cuandoYQuien(Participante p, String? miUid) {
  final quien = p.estadoPor == null
      ? ''
      : (p.estadoPor == miUid ? 'por ti' : 'por ${p.estadoPorNombre}');
  return [fechaCorta(p.estadoEl, conAnio: true), quien]
      .where((x) => x.isNotEmpty)
      .join(' · ');
}

/// La tabla de escritorio (OS09, OS12, OS13).
class _Tabla extends StatelessWidget {
  const _Tabla({
    required this.participantes,
    required this.estado,
    required this.columna,
    required this.porCentro,
    required this.miUid,
    required this.onFicha,
    required this.onDesactivar,
    required this.onActivar,
  });

  final List<Participante> participantes;
  final EstadoVinculacion estado;

  /// Cabecera de la penúltima columna, según la pestaña.
  final String columna;

  /// La columna «Centro» solo en Impulsa Centros.
  final bool porCentro;
  final String? miUid;
  final ValueChanged<Participante> onFicha;
  final ValueChanged<Participante> onDesactivar;
  final ValueChanged<Participante> onActivar;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    const cabecera = TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.jobTextStrong);
    const celda = TextStyle(fontSize: 13, color: AppColors.black);
    final activos = estado == EstadoVinculacion.activa;
    final rechazados = estado == EstadoVinculacion.rechazada;

    // Anchos de las celdas del Figma (OS09; OS12 y OS13), en proporción.
    final (participante, centro, edad, oportunidades, columnaAncho, acciones) =
        activos ? (280, 150, 56, 160, 250, 150) : (280, 150, 56, 150, 200, 200);

    Widget fila(List<(int, Widget)> celdas, {bool esCabecera = false}) =>
        Container(
          // Las celdas del Figma no llegan al borde derecho de la tabla.
          padding: EdgeInsets.fromLTRB(16, 12, activos ? 36 : 46, 12),
          decoration: BoxDecoration(
            color: esCabecera ? const Color(0xFFF7F8F9) : Colors.white,
            border: const Border(
                bottom: BorderSide(color: AppColors.grayExtraLight)),
          ),
          child: Row(
            children: [
              // Cada celda empieza donde en el Figma; el margen derecho evita
              // que un texto largo toque la columna siguiente.
              for (final (i, (flex, hijo)) in celdas.indexed)
                Expanded(
                    flex: flex,
                    child: i == celdas.length - 1
                        ? hijo
                        : Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: hijo)),
            ],
          ),
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          fila(esCabecera: true, [
            (participante, const Text('Participante', style: cabecera)),
            if (porCentro) (centro, const Text('Centro', style: cabecera)),
            (edad, const Text('Edad', style: cabecera)),
            (
              oportunidades,
              Text(rechazados ? 'Se registró' : 'Oportunidades',
                  style: cabecera)
            ),
            (columnaAncho, Text(columna, style: cabecera)),
            (acciones, const SizedBox.shrink()),
          ]),
          for (final p in participantes)
            fila([
              (
                participante,
                Row(spacing: 10, children: [
                  AvatarIniciales(p.iniciales),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.nombreCorto,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black)),
                        Text(p.email,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.jobTextMuted)),
                      ],
                    ),
                  ),
                ])
              ),
              if (porCentro) (centro, Text(p.ambitoNombre, style: celda)),
              (edad, Text('${p.edad(hoy) ?? '—'}', style: celda)),
              (
                oportunidades,
                Text(
                    rechazados
                        ? fechaCorta(p.registradoEl, conAnio: true)
                        : _resumenOportunidades(p),
                    style: celda)
              ),
              (
                columnaAncho,
                activos
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: _VeOportunidades(p.equipoVeOportunidades))
                    : Text(_cuandoYQuien(p, miUid), style: celda)
              ),
              (
                acciones,
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: activos
                      ? [
                          _BotonFicha(onTap: () => onFicha(p)),
                          _MenuMas(onDesactivar: () => onDesactivar(p)),
                        ]
                      : [
                          _BotonAccion(
                              texto:
                                  rechazados ? 'Aceptar' : 'Volver a activar',
                              icono: Icons.check,
                              onTap: () => onActivar(p)),
                        ],
                ),
              ),
            ]),
        ],
      ),
    );
  }
}

class _BotonFicha extends StatelessWidget {
  const _BotonFicha({required this.onTap, this.expandido = false});
  final VoidCallback onTap;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.jobSurface,
      borderRadius: BorderRadius.circular(expandido ? 99 : 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(expandido ? 99 : 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: const [
              Text('Ver ficha',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobTextStrong)),
              Icon(Icons.chevron_right,
                  size: 16, color: AppColors.jobTextStrong),
            ],
          ),
        ),
      ),
    );
  }
}

/// «⋯» con «Desactivar participante» (nota del 23 oct: el icono de
/// desactivar pasa a un menú).
class _MenuMas extends StatelessWidget {
  const _MenuMas({required this.onDesactivar, this.circulo = false});
  final VoidCallback onDesactivar;
  final bool circulo;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      color: Colors.white,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (_) => onDesactivar(),
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'desactivar',
          child: Text('Desactivar participante',
              style: TextStyle(fontSize: 14, color: AppColors.jobError)),
        ),
      ],
      child: Container(
        width: circulo ? 38 : 32,
        height: circulo ? 38 : 32,
        decoration: BoxDecoration(
          color: AppColors.jobSurface,
          shape: circulo ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circulo ? null : BorderRadius.circular(8),
        ),
        child: const Icon(Icons.more_horiz,
            size: 18, color: AppColors.jobTextStrong),
      ),
    );
  }
}

/// Tarjeta móvil (MO09, MO12, MO13).
class _TarjetaParticipante extends StatelessWidget {
  const _TarjetaParticipante({
    required this.participante,
    required this.estado,
    required this.cuando,
    required this.onFicha,
    required this.onDesactivar,
    required this.onActivar,
  });

  final Participante participante;
  final EstadoVinculacion estado;

  /// «Desactivado/a el …» o «Rechazado/a el …»; en Activos/as no se pinta.
  final String cuando;
  final VoidCallback onFicha;
  final VoidCallback onDesactivar;
  final VoidCallback onActivar;

  @override
  Widget build(BuildContext context) {
    final p = participante;
    final edad = p.edad(DateTime.now());
    final s = p.solicitadasVisibles;
    final n = p.oportunidadesVisibles;
    final datos = [
      if (p.ambitoNombre.isNotEmpty) p.ambitoNombre,
      if (edad != null) '$edad años',
      if (estado != EstadoVinculacion.rechazada) ...[
        '$n ${n == 1 ? 'oportunidad' : 'oportunidades'}',
        s == 0
            ? 'ninguna solicitada'
            : '$s ${s == 1 ? 'solicitada' : 'solicitadas'}',
      ] else
        'Se registró el ${fechaCorta(p.registradoEl, conAnio: true)}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 12,
            children: [
              AvatarIniciales(p.iniciales, tamano: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.nombreCorto,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black)),
                    Text(p.email,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.jobTextMuted)),
                  ],
                ),
              ),
            ],
          ),
          Text(datos,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.jobTextStrong)),
          if (estado == EstadoVinculacion.activa) ...[
            Align(
                alignment: Alignment.centerLeft,
                child: _VeOportunidades(p.equipoVeOportunidades)),
            Row(spacing: 8, children: [
              Expanded(child: _BotonFicha(onTap: onFicha, expandido: true)),
              _MenuMas(onDesactivar: onDesactivar, circulo: true),
            ]),
          ] else ...[
            Text(cuando,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.jobTextStrong)),
            _BotonAccion(
              texto: estado == EstadoVinculacion.rechazada
                  ? 'Aceptar'
                  : 'Volver a activar',
              icono: Icons.check,
              expandido: true,
              onTap: onActivar,
            ),
          ],
        ],
      ),
    );
  }
}
