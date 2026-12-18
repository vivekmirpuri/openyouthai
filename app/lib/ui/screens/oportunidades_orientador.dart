import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:app/ui/screens/compartir_participantes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// "OS01 · ENVIADAS — Lista con estados", OS01b (filtro «Enviadas por»), OS02
/// («Registrar oportunidad») y OS03 (pestaña «Guardadas»), con sus versiones
/// móviles (MO01–MO03). Pestaña y filtro viajan en la URL, como en la lista
/// del joven: al volver de un buscador con `pop()` todo sigue igual.
class OportunidadesOrientadorPage extends ConsumerStatefulWidget {
  const OportunidadesOrientadorPage({
    super.key,
    this.tab = 'enviadas',
    this.soloMias = false,
  });

  /// 'enviadas' | 'guardadas'.
  final String tab;

  /// «Enviadas por: solo yo» (OS01b).
  final bool soloMias;

  @override
  ConsumerState<OportunidadesOrientadorPage> createState() =>
      _OportunidadesOrientadorPageState();
}

/// Empleo y Personalizada: lo que se puede registrar (OS02 / MO02).
const tiposParaRegistrar = [
  OpcionDeTipo(
    titulo: 'Empleo',
    subtitulo: 'Buscar ofertas en Infojobs',
    ruta: '/orientacion/empleo',
    icono: Icons.work_outline,
    fondo: AppColors.jobEmpleoBg,
    color: AppColors.jobEmpleo,
  ),
  OpcionDeTipo(
    titulo: 'Personalizada',
    subtitulo: 'Becas, cursos u otras, a mano',
    ruta: '/orientacion/nueva',
    icono: Icons.star_border,
    fondo: AppColors.jobPersonalizadaBg,
    color: AppColors.jobPersonalizada,
  ),
];

class _OportunidadesOrientadorPageState
    extends ConsumerState<OportunidadesOrientadorPage> {
  static const double _contentWidth = 1148;
  static const int _porTanda = 10;

  int _limite = _porTanda;
  final _abiertas = <String>{};
  final _scroll = ScrollController();

  bool get _enGuardadas => widget.tab == 'guardadas';

  @override
  void didUpdateWidget(covariant OportunidadesOrientadorPage anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.tab != widget.tab || anterior.soloMias != widget.soloMias) {
      _limite = _porTanda;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _navegar({String? tab, bool? soloMias}) {
    final params = {
      'tab': tab ?? widget.tab,
      if (soloMias ?? widget.soloMias) 'enviadas': 'yo',
    };
    context.go(Uri(path: '/orientacion', queryParameters: params).toString());
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(ambitoOrientadorProvider).valueOrNull;
    final enviosAsync = ref.watch(enviosProvider);
    final guardadasAsync = ref.watch(savedOpportunitiesProvider);
    final movil = MediaQuery.sizeOf(context).width < 900;

    final envios = (enviosAsync.valueOrNull ?? const <Envio>[])
        .where((e) => !widget.soloMias || e.enviadaPor == yo?.uid)
        .toList();
    final guardadas = guardadasAsync.valueOrNull ?? const <SavedOpportunity>[];
    // Desactivados/as: el equipo deja de ver sus estados (OS11). Null mientras
    // carga: entonces cuentan todos.
    final activos = ref
        .watch(participantesProvider)
        .valueOrNull
        ?.where((p) => p.estado == EstadoVinculacion.activa)
        .map((p) => p.uid)
        .toSet();
    final cargando = _enGuardadas
        ? guardadasAsync.isLoading && !guardadasAsync.hasValue
        : enviosAsync.isLoading && !enviosAsync.hasValue;
    final total = _enGuardadas ? guardadas.length : envios.length;
    final hayMas = _limite < total;

    if (hayMas) {
      // Lista corta que no llena la pantalla: nada dispararía el scroll.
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
        final estrecho = constraints.maxWidth < 700;
        final lado = margenCentrado(
            constraints.maxWidth, _contentWidth, estrecho ? 20 : 24);
        final hueco = estrecho ? 16.0 : 18.0;

        final cabecera = <Widget>[
          _Cabecera(
            movil: estrecho,
            guardadas: _enGuardadas,
            onRegistrar: (ancla) => _registrar(estrecho, ancla),
          ),
          SizedBox(height: hueco),
          Pestanas(
            movil: estrecho,
            pestanas: [
              (
                'Enviadas (${enviosAsync.valueOrNull?.length ?? 0})',
                !_enGuardadas,
                () => _navegar(tab: 'enviadas'),
              ),
              (
                'Guardadas (${guardadas.length})',
                _enGuardadas,
                () => _navegar(tab: 'guardadas'),
              ),
            ],
          ),
          SizedBox(height: hueco),
          if (!_enGuardadas) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: _FiltroEnviadasPor(
                soloMias: widget.soloMias,
                movil: estrecho,
                onCambiar: (soloMias) => _navegar(soloMias: soloMias),
              ),
            ),
            SizedBox(height: hueco),
          ],
          if (cargando)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.jobAccent)),
            )
          else if (total == 0)
            _Vacio(guardadas: _enGuardadas, soloMias: widget.soloMias),
        ];

        final tarjetas = _enGuardadas
            ? [
                for (final o in guardadas.take(_limite))
                  _TarjetaGuardada(
                    key: ValueKey('g-${o.id}'),
                    oportunidad: o,
                    movil: estrecho,
                    expandida: _abiertas.contains(o.id),
                    onExpandir: () => _alternar(o.id),
                    onCompartir: () => _compartirGuardada(o),
                    onQuitar: () => _quitarGuardada(o),
                  ),
              ]
            : [
                for (final e in envios.take(_limite))
                  _TarjetaEnvio(
                    key: ValueKey('e-${e.grupo}'),
                    envio: e,
                    miUid: yo?.uid ?? '',
                    activos: activos,
                    movil: estrecho,
                    expandida: _abiertas.contains(e.grupo),
                    onExpandir: () => _alternar(e.grupo),
                    onCompartirMas: () => _compartirMas(e, yo),
                    onQuitar: () => _quitarEnvio(e),
                  ),
              ];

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
              ...cabecera,
              for (final t in tarjetas) ...[t, const SizedBox(height: 12)],
              if (hayMas)
                CargandoMas('Cargando más oportunidades…', movil: estrecho),
            ],
          ),
        );
      }),
    );
  }

  void _alternar(String id) => setState(() {
        if (!_abiertas.remove(id)) _abiertas.add(id);
      });

  /// OS02 / MO02: desplegable bajo el botón o, en móvil, hoja inferior.
  Future<void> _registrar(bool movil, Rect? ancla) async {
    final destino = await abrirSelectorDeTipo(context,
        movil: movil,
        ancla: ancla,
        titulo: '¿Qué quieres registrar?',
        opciones: tiposParaRegistrar);
    if (destino != null && mounted) context.push(destino);
  }

  /// «Compartir con más»: en un envío propio se amplía el mismo; en uno de
  /// otra persona del equipo se hace un envío nuevo de la misma oportunidad.
  /// Quien ya la tiene del equipo no vuelve a salir en «Para».
  Future<void> _compartirMas(Envio envio, AmbitoOrientador? yo) =>
      compartirConParticipantes(
        context,
        ref,
        oportunidad: envio.oportunidad,
        datos: envio.datos,
        grupo: envio.enviadaPor == yo?.uid ? envio.grupo : null,
        yaEnviadaA:
            yaLaTienen(ref.read(enviosProvider).valueOrNull ?? const [], envio),
      );

  Future<void> _compartirGuardada(SavedOpportunity o) =>
      compartirConParticipantes(
        context,
        ref,
        oportunidad: o,
        datos: datosParaCompartir(o),
      );

  Future<void> _quitarEnvio(Envio envio) async {
    final quitar = await _confirmar(
      titulo: '¿Quitar del registro?',
      texto:
          'Dejará de verse en «Enviadas» para todo el equipo. Tus participantes conservan la oportunidad en su lista.',
      accion: 'Quitar',
    );
    if (quitar != true || !mounted) return;
    try {
      await ref.read(orientacionRepositoryProvider).quitarEnvio(envio);
    } catch (_) {
      _aviso('No se ha podido quitar del registro. Inténtalo de nuevo.');
    }
  }

  Future<void> _quitarGuardada(SavedOpportunity o) async {
    final uid = ref.read(ambitoOrientadorProvider).valueOrNull?.uid;
    if (uid == null) return;
    final repo = ref.read(savedOpportunityRepositoryProvider);
    final datos = o.toMap();
    await repo.delete(uid, o.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('"${o.title}" ya no está en Guardadas'),
      persist: false,
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () => repo.restore(uid, o.id, datos),
      ),
    ));
  }

  void _aviso(String texto) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(texto)));

  Future<bool?> _confirmar(
          {required String titulo,
          required String texto,
          required String accion}) =>
      showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(titulo,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          content: Text(texto,
              style: const TextStyle(fontSize: 14, color: AppColors.black)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.jobError),
              onPressed: () => Navigator.pop(context, true),
              child: Text(accion),
            ),
          ],
        ),
      );
}

class _Cabecera extends StatelessWidget {
  const _Cabecera(
      {required this.movil,
      required this.guardadas,
      required this.onRegistrar});
  final bool movil;
  final bool guardadas;
  final ValueChanged<Rect?> onRegistrar;

  @override
  Widget build(BuildContext context) {
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text('Oportunidades',
            style: TextStyle(
                fontSize: movil ? 28 : 32,
                fontWeight: FontWeight.w600,
                color: AppColors.black)),
        SizedBox(
          width: 700,
          child: Text(
            guardadas
                ? 'Oportunidades que has guardado para compartirlas más adelante. Solo las ves tú hasta que las envíes.'
                : 'Lo que el equipo de orientación ha compartido con sus participantes y en qué estado está cada una. Los estados los actualiza cada participante.',
            style: const TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
          ),
        ),
      ],
    );
    if (movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          titulo,
          BotonNaranja(
              label: 'Registrar oportunidad',
              icon: Icons.add,
              sufijo: Icons.keyboard_arrow_down,
              expandido: true,
              onTap: () => onRegistrar(null)),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: titulo),
        const SizedBox(width: 24),
        Builder(
          builder: (boton) => BotonNaranja(
              label: 'Registrar oportunidad',
              icon: Icons.add,
              sufijo: Icons.keyboard_arrow_down,
              tamanoTexto: 15,
              onTap: () {
                final caja = boton.findRenderObject() as RenderBox?;
                onRegistrar(caja == null
                    ? null
                    : caja.localToGlobal(Offset.zero) & caja.size);
              }),
        ),
      ],
    );
  }
}

/// «Enviadas por: todo el equipo / solo yo» (OS01b: menú; MO01b: hoja).
class _FiltroEnviadasPor extends StatelessWidget {
  const _FiltroEnviadasPor(
      {required this.soloMias, required this.movil, required this.onCambiar});
  final bool soloMias;
  final bool movil;
  final ValueChanged<bool> onCambiar;

  static const _opciones = [
    (false, 'Todo el equipo', 'Lo enviado por todo el equipo'),
    (true, 'Solo yo', 'Solo lo que has enviado tú'),
  ];

  @override
  Widget build(BuildContext context) {
    return Builder(builder: (boton) {
      return InkWell(
        onTap: () => movil ? _hoja(context) : _menu(boton),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.fromLTRB(14, movil ? 7 : 9, 12, movil ? 7 : 9),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
                color:
                    soloMias ? AppColors.jobAccent : AppColors.jobBorderMuted),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(
                'Enviadas por: ${soloMias ? 'solo yo' : 'todo el equipo'}',
                style: TextStyle(
                    fontSize: movil ? 12 : 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black),
              ),
              const Icon(Icons.keyboard_arrow_down,
                  size: 14, color: AppColors.black),
            ],
          ),
        ),
      );
    });
  }

  Future<void> _menu(BuildContext boton) async {
    final caja = boton.findRenderObject() as RenderBox?;
    if (caja == null) return;
    final ancla = caja.localToGlobal(Offset.zero) & caja.size;
    final elegido = await showDialog<bool>(
      context: boton,
      barrierColor: Colors.transparent,
      builder: (context) => Stack(children: [
        Positioned(
          left: ancla.left,
          top: ancla.bottom + 6,
          width: 300,
          child: Material(
            color: Colors.white,
            elevation: 8,
            shadowColor: const Color(0x33000000),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (valor, titulo, detalle) in _opciones)
                    _Opcion(
                      titulo: titulo,
                      detalle: detalle,
                      elegida: valor == soloMias,
                      onTap: () => Navigator.pop(context, valor),
                    ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
    if (elegido != null && elegido != soloMias) onCambiar(elegido);
  }

  Future<void> _hoja(BuildContext context) async {
    final elegido = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => HojaConTitulo(
        titulo: 'Ver oportunidades enviadas por',
        hijos: [
          for (final (valor, titulo, detalle) in _opciones)
            _Opcion(
              titulo: titulo,
              detalle: detalle,
              elegida: valor == soloMias,
              onTap: () => Navigator.pop(context, valor),
            ),
        ],
      ),
    );
    if (elegido != null && elegido != soloMias) onCambiar(elegido);
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion(
      {required this.titulo,
      required this.detalle,
      required this.elegida,
      required this.onTap});
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: elegida,
      child: Material(
        color: elegida ? AppColors.jobAccentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.black)),
                      Text(detalle,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.jobTextMuted)),
                    ],
                  ),
                ),
                if (elegida)
                  const Icon(Icons.check, size: 16, color: AppColors.jobAccent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un envío (OS01). Plegada es una fila con el resumen de estados;
/// desplegada enseña quién la envió, a quién y el estado de cada participante
/// (solo lectura).
class _TarjetaEnvio extends StatelessWidget {
  const _TarjetaEnvio({
    super.key,
    required this.envio,
    required this.miUid,
    required this.activos,
    required this.movil,
    required this.expandida,
    required this.onExpandir,
    required this.onCompartirMas,
    required this.onQuitar,
  });

  final Envio envio;
  final String miUid;
  final Set<String>? activos;
  final bool movil;
  final bool expandida;
  final VoidCallback onExpandir;
  final VoidCallback onCompartirMas;
  final VoidCallback onQuitar;

  bool get _mia => envio.enviadaPor == miUid;
  bool _activo(String uid) => activos?.contains(uid) ?? true;

  /// Los estados que el equipo puede ver: solo de vinculaciones activas.
  int _cuantos(OpportunityStatus estado) => envio.destinatarios
      .where((d) => _activo(d.uid) && d.estado == estado)
      .length;
  String get _quien => _mia ? 'ti' : envio.enviadaPorNombre;

  /// "Enviada por ti a 4 participantes el 9 sep" / "... a Diego Martínez ...";
  /// desplegada en móvil, con todos los nombres (MO01).
  String get _enviadaA {
    final d = envio.destinatarios;
    final a = d.length == 1
        ? d.single.nombreCorto
        : (movil && expandida)
            ? listaDeNombres([for (final x in d) x.nombreCorto])
            : '${d.length} participantes';
    return 'Enviada por $_quien a $a el ${fechaCorta(envio.enviadaEl)}';
  }

  /// "Solicitada por 1 de 3".
  String get _resumen =>
      'Solicitada por ${_cuantos(OpportunityStatus.solicitada)} de ${envio.destinatarios.where((d) => _activo(d.uid)).length}';

  @override
  Widget build(BuildContext context) =>
      movil ? _movil(context) : _escritorio(context);

  Widget _papelera() => BotonIcono(
      movil: movil,
      icono: Icons.delete_outline,
      tooltip: 'Quitar del registro',
      onTap: onQuitar);

  /// Plegada: una píldora por estado con su número ("2 · Solicitada"); con un
  /// solo destinatario, su estado sin número.
  List<Widget> _resumenEstados() {
    if (envio.destinatarios.length == 1) {
      final d = envio.destinatarios.single;
      return [_activo(d.uid) ? PildoraEstado(d.estado) : const _Desactivado()];
    }
    return [
      for (final estado in const [
        OpportunityStatus.solicitada,
        OpportunityStatus.sinSolicitar,
        OpportunityStatus.denegada,
        OpportunityStatus.descartada,
      ])
        if (_cuantos(estado) > 0)
          PildoraEstado(estado, prefijo: '${_cuantos(estado)}'),
    ];
  }

  List<Widget> _info({required bool conEnviadaA}) {
    final o = envio.oportunidad;
    final chips = chipsDeOportunidad(o, movil: movil);
    // En móvil la línea 2 lleva también «Publicada el…» (MO01); en
    // escritorio, solo desplegada (OS01).
    final meta = [
      o.entity,
      o.location,
      if (movil || !conEnviadaA) o.contextLabel,
      if (conEnviadaA) _enviadaA,
    ].where((p) => p.isNotEmpty).join(' · ');
    return [
      Text(o.title,
          style: TextStyle(
              fontSize: movil ? 15 : 14,
              fontWeight: FontWeight.w600,
              color: AppColors.black)),
      if (meta.isNotEmpty)
        Text(meta,
            style:
                const TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
      if (chips != null) chips,
    ];
  }

  /// Detalle de la oferta, quién la envió y el estado de cada participante.
  Widget _detalle() {
    final o = envio.oportunidad;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (o.hasDetail) DetalleOportunidad(oportunidad: o, movil: movil),
        Text(
          'Enviada por $_quien el ${fechaCorta(envio.enviadaEl, conAnio: true)} · Estados actualizados por cada participante',
          style: const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            const Text('Enviada a · estado de cada participante',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
            if (movil)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  for (final d in envio.destinatarios)
                    _Destinatario(d, activo: _activo(d.uid), movil: true),
                ],
              )
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final d in envio.destinatarios)
                  _Destinatario(d, activo: _activo(d.uid)),
              ]),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline,
                      size: 14, color: AppColors.jobTextMuted),
                ),
                Expanded(
                  child: Text(
                    'Solo puedes consultar el estado. Lo cambia cada participante desde su lista de Mis oportunidades.',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _escritorio(BuildContext context) {
    final o = envio.oportunidad;
    final toggle = ToggleDetalles(expandida: expandida, onTap: onExpandir);
    if (!expandida) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.grayExtraLight),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          spacing: 12,
          children: [
            SizedBox(width: 126, child: _badge(o)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: _info(conEnviadaA: true),
              ),
            ),
            Wrap(spacing: 6, runSpacing: 6, children: _resumenEstados()),
            toggle,
            if (_mia) _papelera(),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.jobAccent),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            spacing: 12,
            children: [
              const _AvatarGrupo(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text(
                      'Enviada por $_quien a ${listaDeNombres([
                            for (final d in envio.destinatarios) d.nombreCorto
                          ])}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black),
                    ),
                    Text('el ${fechaCorta(envio.enviadaEl)}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.jobTextMuted)),
                  ],
                ),
              ),
              _ResumenInfo(_resumen),
              _BotonCompartirMas(onTap: onCompartirMas),
              if (_mia) _papelera(),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.grayExtraLight),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    spacing: 14,
                    children: [
                      SizedBox(width: 126, child: _badge(o)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: _info(conEnviadaA: false),
                        ),
                      ),
                      toggle,
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 0, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.grayExtraLight),
                      _detalle(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// MO01: badge, resumen y papelera arriba; datos; detalle; acciones abajo.
  Widget _movil(BuildContext context) {
    final o = envio.oportunidad;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
            color: expandida ? AppColors.jobAccent : AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 8,
            children: [
              _badge(o),
              const Spacer(),
              if (expandida && envio.destinatarios.length > 1)
                _ResumenInfo(_resumen),
              if (_mia) _papelera(),
            ],
          ),
          ..._info(conEnviadaA: true),
          if (!expandida)
            Wrap(spacing: 6, runSpacing: 6, children: _resumenEstados()),
          if (expandida) ...[
            const Divider(
                height: 1, thickness: 1, color: AppColors.grayExtraLight),
            _detalle(),
          ],
          Row(
            spacing: 8,
            children: [
              _BotonCompartirMas(onTap: onCompartirMas, contorno: true),
              const Spacer(),
              ToggleDetalles(expandida: expandida, onTap: onExpandir),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(SavedOpportunity o) => Align(
      alignment: Alignment.centerLeft,
      child: badgeDeOportunidad(o, movil: movil));
}

/// Avatar del envío desplegado: icono de grupo (sin círculos con iniciales,
/// nota del 23 oct).
class _AvatarGrupo extends StatelessWidget {
  const _AvatarGrupo();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: const BoxDecoration(
          color: AppColors.blueLight,
          borderRadius: BorderRadius.all(Radius.circular(999))),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration:
            const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: const Icon(Icons.groups_outlined,
            size: 18, color: AppColors.jobAccent),
      ),
    );
  }
}

/// "Solicitada por 1 de 3": color de información (nota del 23 oct).
class _ResumenInfo extends StatelessWidget {
  const _ResumenInfo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 5, 13, 5),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(texto,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.jobSaved)),
    );
  }
}

class _BotonCompartirMas extends StatelessWidget {
  const _BotonCompartirMas({required this.onTap, this.contorno = false});
  final VoidCallback onTap;

  /// MO01: blanco con borde naranja y texto corto («Compartir con más»).
  final bool contorno;

  @override
  Widget build(BuildContext context) {
    final color = contorno ? AppColors.jobAccent : Colors.white;
    return Material(
      color: contorno ? Colors.white : AppColors.jobAccent,
      shape: StadiumBorder(
          side: contorno
              ? const BorderSide(color: AppColors.jobAccent)
              : BorderSide.none),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: contorno
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 9)
              : const EdgeInsets.fromLTRB(18, 11, 20, 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Icon(Icons.share_outlined, size: 14, color: color),
              Text(
                contorno
                    ? 'Compartir con más'
                    : 'Compartir con más participantes',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Participante y el estado en que tiene la oportunidad (OS01: píldora gris;
/// MO01: fila a todo el ancho).
class _Destinatario extends StatelessWidget {
  const _Destinatario(this.destinatario,
      {required this.activo, this.movil = false});
  final DestinatarioEnvio destinatario;
  final bool activo;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final nombre = Text(destinatario.nombreCorto,
        style: TextStyle(
            fontSize: movil ? 13 : 12,
            fontWeight: movil ? FontWeight.w600 : FontWeight.w400,
            color: AppColors.jobSharedText));
    return Container(
      padding: EdgeInsets.fromLTRB(6, 5, movil ? 8 : 12, 5),
      decoration: BoxDecoration(
        color: AppColors.jobSurface,
        borderRadius: BorderRadius.circular(movil ? 10 : 16),
      ),
      child: Row(
        mainAxisSize: movil ? MainAxisSize.max : MainAxisSize.min,
        spacing: 8,
        children: [
          AvatarIniciales(destinatario.iniciales),
          movil ? Expanded(child: nombre) : nombre,
          activo ? PildoraEstado(destinatario.estado) : const _Desactivado(),
        ],
      ),
    );
  }
}

/// En lugar del estado de quien ya no está activo/a (OS11).
class _Desactivado extends StatelessWidget {
  const _Desactivado();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 3, 10, 3),
      decoration: BoxDecoration(
        color: AppColors.grayExtraLight,
        borderRadius: BorderRadius.circular(99),
      ),
      child: const Text('Desactivado/a',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.jobTextMuted)),
    );
  }
}

/// Una guardada (OS03): «Compartir con participante/s» y papelera.
class _TarjetaGuardada extends StatelessWidget {
  const _TarjetaGuardada({
    super.key,
    required this.oportunidad,
    required this.movil,
    required this.expandida,
    required this.onExpandir,
    required this.onCompartir,
    required this.onQuitar,
  });

  final SavedOpportunity oportunidad;
  final bool movil;
  final bool expandida;
  final VoidCallback onExpandir;
  final VoidCallback onCompartir;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final o = oportunidad;
    final chips = chipsDeOportunidad(o, movil: movil);
    final info = [
      Text(o.title,
          style: TextStyle(
              fontSize: movil ? 15 : 14,
              fontWeight: FontWeight.w600,
              color: AppColors.black)),
      if (o.contextLine.isNotEmpty)
        Text(o.contextLine,
            style:
                const TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
      if (chips != null) chips,
    ];
    final compartir = BotonContorno(
      texto: 'Compartir con participante/s',
      icono: Icons.share_outlined,
      expandido: movil,
      onTap: onCompartir,
    );
    final papelera = BotonIcono(
        movil: movil,
        icono: Icons.delete_outline,
        tooltip: 'Quitar de Guardadas',
        onTap: onQuitar);
    final toggle = o.hasDetail
        ? ToggleDetalles(expandida: expandida, onTap: onExpandir)
        : null;
    final detalle = expandida && o.hasDetail
        ? DetalleOportunidad(oportunidad: o, movil: movil)
        : null;

    final contenido = movil
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(children: [
                badgeDeOportunidad(o, movil: true),
                const Spacer(),
                papelera,
              ]),
              ...info,
              if (detalle != null) ...[
                const Divider(
                    height: 1, thickness: 1, color: AppColors.grayExtraLight),
                detalle,
              ],
              compartir,
              if (toggle != null)
                SizedBox(width: double.infinity, child: toggle),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 12,
                children: [
                  o.type == OpportunityType.personalizada
                      ? badgeDeOportunidad(o, movil: true)
                      : SizedBox(
                          width: 126,
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: badgeDeOportunidad(o, movil: false))),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: info),
                  ),
                  if (toggle != null) toggle,
                  compartir,
                  papelera,
                ],
              ),
              if (detalle != null)
                Padding(
                  padding: const EdgeInsets.only(left: 138),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.grayExtraLight),
                      detalle,
                    ],
                  ),
                ),
            ],
          );

    return Container(
      padding: movil
          ? const EdgeInsets.all(16)
          : const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
            color: expandida ? AppColors.jobAccent : AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: contenido,
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.guardadas, required this.soloMias});
  final bool guardadas;
  final bool soloMias;

  @override
  Widget build(BuildContext context) {
    final (titulo, texto) = guardadas
        ? (
            'Aún no has guardado oportunidades',
            'Usa «Registrar oportunidad» y pulsa «Guardar» para tenerlas aquí hasta que las compartas.'
          )
        : (
            soloMias
                ? 'Aún no has enviado oportunidades'
                : 'El equipo aún no ha enviado oportunidades',
            'Usa «Registrar oportunidad» para buscar un empleo o crear una oportunidad y compartirla con tus participantes.'
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        spacing: 6,
        children: [
          Text(titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black)),
          Text(texto,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 13, color: AppColors.jobTextMuted)),
        ],
      ),
    );
  }
}
