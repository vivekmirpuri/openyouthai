import 'package:app/ui/components/oportunidades.dart';
import 'dart:math' as math;

import 'package:app/constants/proyectos.dart';
import 'package:app/ui/components/perfil_componentes.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:app/constants/colors.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/avisos_vistos.dart';
import 'package:app/data/permiso_equipo.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:app/ui/components/aviso_etiquetas_infojobs.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// "01 · MIS OPORTUNIDADES — Vista con datos" y sus variantes del Figma
/// (ALUMNO · SIN FORMACIONES): 02 (estado vacío), 07 (pestaña Inactivas), 12
/// (filtro Recibidas) y 14 (estados y permiso para el equipo de orientación).
///
/// El estado de la lista (pestaña, tipo, recibidas, orden, búsqueda) viaja en
/// la query de la URL: así al volver desde un buscador con `pop()` la lista
/// reaparece tal y como se dejó.
class MyOpportunitiesPage extends ConsumerStatefulWidget {
  const MyOpportunitiesPage({
    super.key,
    this.tab = 'activas',
    this.tipo = 'todas',
    this.soloRecibidas = false,
    this.orden = 'personalizado',
    this.busqueda = '',
    this.abierta,
  });

  final String tab;
  final String tipo;
  final bool soloRecibidas;
  final String orden;
  final String busqueda;

  /// Id de la oportunidad con el acordeón desplegado, si lo hay.
  final String? abierta;

  @override
  ConsumerState<MyOpportunitiesPage> createState() =>
      _MyOpportunitiesPageState();
}

class _MyOpportunitiesPageState extends ConsumerState<MyOpportunitiesPage> {
  /// 1100 de contenido como el frame "CONTENT" del Figma, más los 24 de margen
  /// a cada lado.
  static const double _contentWidth = 1148;

  /// Tarjetas por tanda: las siguientes se cargan solas al acercarse al final
  /// («Cargando más oportunidades…»), sin botón ni paginación.
  static const int _porTanda = 10;

  /// Avisos que no vuelven a salir una vez cerrados (el de cómo ordenar, con
  /// "Entendido"; el de las etiquetas de Infojobs, con la ✕). Hasta que
  /// Firestore lo confirma, se ocultan aquí.
  final _avisosInfoCerrados = <String>{};

  int _limite = _porTanda;

  /// Orden recién arrastrado, hasta que llega de Firestore: sin él la tarjeta
  /// soltada volvería un instante a su sitio antes de saltar al nuevo.
  List<String>? _ordenLocal;

  /// Para bajar hasta una tarjeta desde el aviso de plazo (01c).
  final _scroll = ScrollController();
  final _llaves = <String, GlobalKey>{};

  /// Avisos de plazo cerrados aquí, hasta que Firestore lo confirma.
  final _avisosCerrados = <String>{};

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// «descartadas» llega de enlaces de antes de los estados.
  String get tab => widget.tab == 'descartadas' ? 'inactivas' : widget.tab;

  /// Un solo filtro activo a la vez: con "Recibidas" el tipo no cuenta
  /// (también si llega un enlace antiguo con los dos).
  String get tipo => soloRecibidas ? 'todas' : widget.tipo;
  bool get soloRecibidas => widget.soloRecibidas;

  /// Inactivas (07) siempre por fecha de cambio: el orden personalizado es
  /// para planificar las activas.
  String get orden => _viendoInactivas ? 'recientes' : widget.orden;
  String get busqueda => widget.busqueda;
  String? get abierta => widget.abierta;

  /// Tarjetas desplegadas (01b: puede haber varias a la vez), separadas por
  /// comas en `?abierta=`.
  Set<String> get _abiertas => {...?abierta?.split(',')}..remove('');

  bool get _viendoInactivas => tab == 'inactivas';

  @override
  void didUpdateWidget(covariant MyOpportunitiesPage anterior) {
    super.didUpdateWidget(anterior);
    // Otra pestaña u otro filtro empiezan de nuevo por la primera tanda.
    if (anterior.tab != tab ||
        anterior.tipo != tipo ||
        anterior.soloRecibidas != soloRecibidas ||
        anterior.orden != orden ||
        anterior.busqueda != busqueda) {
      _limite = _porTanda;
      _ordenLocal = null;
    }
  }

  /// Reescribe la URL conservando el resto de filtros. `go` y no `push`: las
  /// pestañas y los chips no deben apilar entradas en el historial.
  void _navigate(
    BuildContext context, {
    String? tab,
    String? tipo,
    bool? recibidas,
    String? orden,
    String? busqueda,
    String? abierta,
    bool limpiarAbierta = false,
  }) {
    final params = <String, String>{
      'tab': tab ?? this.tab,
      'tipo': tipo ?? this.tipo,
      // El de la URL, no el efectivo: volver a Activas recupera el suyo.
      'orden': orden ?? widget.orden,
    };
    if (recibidas ?? soloRecibidas) params['recibidas'] = '1';
    final q = busqueda ?? this.busqueda;
    if (q.isNotEmpty) params['q'] = q;
    final open = limpiarAbierta ? null : (abierta ?? this.abierta);
    if (open != null) params['abierta'] = open;

    context.go(Uri(path: '/oportunidades', queryParameters: params).toString());
  }

  List<SavedOpportunity> _filtrar(List<SavedOpportunity> todas) =>
      filtrarOportunidades(
        todas,
        enInactivas: _viendoInactivas,
        tipo: tipo,
        soloRecibidas: soloRecibidas,
        busqueda: busqueda,
        orden: orden,
      );

  /// Aplica el orden recién arrastrado mientras Firestore no lo devuelve.
  List<SavedOpportunity> _conOrdenLocal(List<SavedOpportunity> lista) {
    final local = _ordenLocal;
    if (local == null) return lista;
    final posicion = {for (var i = 0; i < local.length; i++) local[i]: i};
    final arrastradas = lista.where((o) => posicion.containsKey(o.id)).toList()
      ..sort((a, b) => posicion[a.id]!.compareTo(posicion[b.id]!));
    var j = 0;
    return [
      for (final o in lista) posicion.containsKey(o.id) ? arrastradas[j++] : o
    ];
  }

  @override
  Widget build(BuildContext context) {
    final todasAsync = ref.watch(savedOpportunitiesProvider);
    final avisoOrdenVisto = _avisoInfoVisto(avisoOrdenOportunidades);
    final avisoEtiquetasVisto = _avisoInfoVisto(avisoEtiquetasInfojobs);
    final avisoInactivasVisto = _avisoInfoVisto(avisoInactivas);
    // En móvil el fondo es el degradado que pinta el shell (M01).
    final movil = MediaQuery.sizeOf(context).width < 900;

    return Scaffold(
      backgroundColor: movil ? Colors.transparent : AppColors.backgroundChat,
      // A toda la pantalla: el contenido se centra con el margen de cada fila
      // (margenCentrado) y el scroll funciona también en los laterales.
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox.expand(
          child: todasAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.jobAccent),
            ),
            error: (_, __) => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No hemos podido cargar tus oportunidades. Inténtalo de nuevo en un momento.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
                ),
              ),
            ),
            data: (todas) => _contenido(context, ref, todas,
                avisoOrdenVisto: avisoOrdenVisto,
                avisoEtiquetasVisto: avisoEtiquetasVisto,
                avisoInactivasVisto: avisoInactivasVisto),
          ),
        ),
      ),
    );
  }

  Widget _contenido(
      BuildContext context, WidgetRef ref, List<SavedOpportunity> todas,
      {required bool avisoOrdenVisto,
      required bool avisoEtiquetasVisto,
      required bool avisoInactivasVisto}) {
    final activas = todas.where((o) => !o.inactiva).toList();
    final inactivas = todas.where((o) => o.inactiva).toList();
    final recibidas = activas.where((o) => o.recibida).toList();
    final nuevasRecibidas = recibidas.where((o) => o.isNew).length;
    final visibles = _conOrdenLocal(_filtrar(todas));
    final mostradas = visibles.take(_limite).toList();
    final hayMas = mostradas.length < visibles.length;
    final sinNadaGuardado = todas.isEmpty;
    final reordenable = orden == 'personalizado' && !_viendoInactivas;
    final plazos = plazosQueVencen(todas, DateTime.now())
        .where((o) => !_avisosCerrados.contains(o.id))
        .toList();
    final permiso = ref.watch(permisoEquipoProvider).valueOrNull;
    final vinculacion = ref.watch(vinculacionJovenProvider).valueOrNull;
    final estado = vinculacion?['estado'] as String?;
    final equipo = vinculacion?['ambitoNombre'] as String? ?? '';

    // Lista corta que no llena la pantalla: no hay scroll que dispare la
    // carga de la siguiente tanda, así que se pide aquí.
    if (hayMas) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _scroll.hasClients &&
            _scroll.position.extentAfter < 400) {
          setState(() => _limite += _porTanda);
        }
      });
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // M01: en móvil cambian los márgenes, el contador va en su propia fila
        // junto al orden y el aviso explica el gesto de mantener pulsado.
        final movil = constraints.maxWidth < 700;
        final lado = margenCentrado(
            constraints.maxWidth, _contentWidth, movil ? 20 : 24);
        final hueco = movil ? 16.0 : 20.0;

        final cabecera = <Widget>[
          _Cabecera(
            movil: movil,
            // 02 / M02: sin nada guardado no hay botón; entran las tres opciones.
            onNueva: sinNadaGuardado
                ? null
                : (ancla) => _abrirSelector(context, movil, ancla),
          ),
          SizedBox(height: hueco),
          if (plazos.isNotEmpty) ...[
            _AvisoPlazo(
              plazos: plazos,
              movil: movil,
              onVer: () => _verPlazos(context, plazos),
              onCerrar: () => _cerrarAvisos([for (final o in plazos) o.id]),
            ),
            SizedBox(height: hueco),
          ],
          // 14 / 14d: en todas las pantallas de la lista.
          if (permiso != null) ...[
            _PermisoEquipo(
              movil: movil,
              tieneEquipo: permiso.tieneEquipo,
              permitido: permiso.permitido,
              onCambiar: (valor) => _cambiarPermiso(context, valor),
              solicitud: estado == 'pendiente' || estado == 'rechazada'
                  ? (equipo, estado!)
                  : null,
            ),
            SizedBox(height: hueco),
            if (_avisoSolicitud(context, movil, vinculacion)
                case final aviso?) ...[
              aviso,
              SizedBox(height: hueco),
            ],
          ],
          if (sinNadaGuardado)
            _EstadoVacio(
                movil: movil, onTipo: (destino) => context.push(destino))
          else ...[
            Pestanas(
              movil: movil,
              pestanas: [
                (
                  'Activas (${activas.length})',
                  !_viendoInactivas,
                  () =>
                      _navigate(context, tab: 'activas', limpiarAbierta: true),
                ),
                (
                  'Inactivas (${inactivas.length})',
                  _viendoInactivas,
                  () => _navigate(context,
                      tab: 'inactivas', limpiarAbierta: true),
                ),
              ],
            ),
            SizedBox(height: hueco),
            _Filtros(
              movil: movil,
              tipo: tipo,
              busqueda: busqueda,
              orden: orden,
              soloRecientes: _viendoInactivas,
              recibidas: recibidas.length,
              // 07: en Inactivas el chip no avisa de las nuevas.
              nuevasRecibidas: _viendoInactivas ? 0 : nuevasRecibidas,
              soloRecibidas: soloRecibidas,
              // Elegir un tipo (también "Todas") quita "Recibidas", y al
              // revés: nunca hay dos filtros activos.
              onTipo: (t) => _navigate(context, tipo: t, recibidas: false),
              onBusqueda: (q) => _navigate(context, busqueda: q),
              onOrden: (o) => _navigate(context, orden: o),
              onRecibidas: () =>
                  _navigate(context, recibidas: !soloRecibidas, tipo: 'todas'),
            ),
            if (movil) ...[
              SizedBox(height: hueco),
              _ContadorYOrden(
                texto: _textoContador(visibles.length),
                orden: orden,
                soloRecientes: _viendoInactivas,
                onOrden: (o) => _navigate(context, orden: o),
              ),
            ],
            if (!avisoOrdenVisto && reordenable) ...[
              SizedBox(height: hueco),
              _AvisoInfo(
                  titulo:
                      'Puedes colocar tus oportunidades en el orden que prefieras',
                  // El gesto cambia: en escritorio se arrastra; en móvil se
                  // mantiene pulsado.
                  texto: movil
                      ? 'Mantén pulsado el icono ⠿ y arrastra la tarjeta, o usa los botones ↑ y ↓. El orden se guarda solo.'
                      : 'Arrastra una tarjeta desde el icono de la izquierda o usa los botones ↑ y ↓. El orden se guarda solo.',
                  movil: movil,
                  onEntendido: () => _cerrarAvisoInfo(avisoOrdenOportunidades)),
            ],
            if (_viendoInactivas && !avisoInactivasVisto && visibles.isNotEmpty) ...[
              SizedBox(height: hueco),
              _AvisoInfo(
                  titulo: 'Aquí están las oportunidades denegadas o descartadas',
                  texto:
                      'Para recuperar una, cambia su estado a «Sin solicitar» o «Solicitada» y volverá a Activas.',
                  movil: movil,
                  onEntendido: () => _cerrarAvisoInfo(avisoInactivas)),
            ],
            SizedBox(height: hueco),
            if (visibles.isEmpty) const _SinResultados(),
          ],
        ];

        return NotificationListener<ScrollUpdateNotification>(
          // Carga automática al acercarse al final (sin «Cargar más»).
          onNotification: (aviso) {
            if (hayMas && aviso.metrics.extentAfter < 400) {
              setState(() => _limite += _porTanda);
            }
            return false;
          },
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(lado, movil ? 12 : 28, lado, 0),
                sliver: SliverList.list(children: cabecera),
              ),
              if (!sinNadaGuardado && mostradas.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: lado),
                  // Lista arrastrable (01 y M01: "Arrastra una tarjeta desde
                  // el icono…"). Un sliver y no un ListView anidado para que la
                  // página se desplace sola al arrastrar cerca del borde.
                  sliver: SliverReorderableList(
                    itemCount: mostradas.length,
                    onReorderItem: (de, a) =>
                        _reordenar(context, ref, mostradas, de, a),
                    proxyDecorator: (child, _, __) =>
                        Material(color: Colors.transparent, child: child),
                    itemBuilder: (context, i) {
                      final o = mostradas[i];
                      return Padding(
                        key: ValueKey(o.id),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: KeyedSubtree(
                          key: _llaves.putIfAbsent(o.id, GlobalKey.new),
                          child: _TarjetaOportunidad(
                            oportunidad: o,
                            indice: i,
                            // El aviso de etiquetas sale al abrir los
                            // detalles de una oferta de empleo.
                            onCerrarAvisoEtiquetas: !avisoEtiquetasVisto &&
                                    o.type == OpportunityType.empleo &&
                                    _abiertas.contains(o.id)
                                ? () => _cerrarAvisoInfo(avisoEtiquetasInfojobs)
                                : null,
                            expandida: _abiertas.contains(o.id),
                            reordenable: reordenable,
                            puedeSubir: reordenable && i > 0,
                            puedeBajar: reordenable && i < visibles.length - 1,
                            onExpandir: () {
                              // Entrar en la oportunidad también cierra su aviso.
                              if (plazos.any((p) => p.id == o.id)) {
                                _cerrarAvisos([o.id]);
                              }
                              // «Nueva» hasta que se abre (nota del 22 oct).
                              if (o.isNew) _marcarVista(o);
                              final abiertas = {..._abiertas};
                              if (!abiertas.remove(o.id)) abiertas.add(o.id);
                              _navigate(
                                context,
                                abierta: abiertas.join(','),
                                limpiarAbierta: abiertas.isEmpty,
                              );
                            },
                            onSubir: () =>
                                _mover(context, ref, visibles, i, -1),
                            onBajar: () => _mover(context, ref, visibles, i, 1),
                            onEstado: (estado) =>
                                _cambiarEstado(context, ref, o, estado),
                            onEditar: () =>
                                context.push('/oportunidades/nueva?id=${o.id}'),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(lado, 4, lado, 40),
                sliver: SliverToBoxAdapter(
                  child: sinNadaGuardado || visibles.isEmpty
                      ? const SizedBox.shrink()
                      : _PieLista(
                          movil: movil,
                          cargando: hayMas,
                          contador: soloRecibidas && !_viendoInactivas
                              ? '${_textoContador(visibles.length)} · quita el filtro para ver las ${activas.length}'
                              : _textoContador(visibles.length),
                          notaInactivas: _viendoInactivas && avisoInactivasVisto,
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Cierra el aviso de plazo de estas oportunidades. Si Firestore falla, el
  /// aviso vuelve la próxima vez: mejor eso que perder un plazo.
  void _cerrarAvisos(List<String> ids) {
    setState(() => _avisosCerrados.addAll(ids));
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    ref
        .read(savedOpportunityRepositoryProvider)
        .dismissDeadlineReminder(uid, ids)
        .catchError((Object _) {});
  }

  void _marcarVista(SavedOpportunity o) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    ref
        .read(savedOpportunityRepositoryProvider)
        .markAsSeen(uid, o.id)
        .catchError((Object _) {});
  }

  void _cerrarAvisoInfo(String aviso) {
    setState(() => _avisosInfoCerrados.add(aviso));
    marcarAvisoVisto(ref, aviso);
  }

  bool _avisoInfoVisto(String aviso) =>
      _avisosInfoCerrados.contains(aviso) || avisoVisto(ref, aviso);

  /// "Ver oportunidad(es)": la lista sin filtros que la escondan, con sus
  /// detalles abiertos y bajando hasta ella. La tarjeta no cambia de sitio.
  void _verPlazos(BuildContext context, List<SavedOpportunity> plazos) {
    final ids = [for (final o in plazos) o.id];
    _cerrarAvisos(ids);
    _navigate(
      context,
      tab: 'activas',
      tipo: 'todas',
      recibidas: false,
      busqueda: '',
      abierta: {..._abiertas, ...ids}.join(','),
    );
    _irATarjeta(ids.first);
  }

  /// La lista pinta solo las tarjetas cercanas: se baja a saltos hasta que la
  /// buscada existe y entonces se centra en ella.
  Future<void> _irATarjeta(String id) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    // Que "Cargar más" no la deje fuera.
    final total = ref.read(savedOpportunitiesProvider).valueOrNull?.length ?? 0;
    setState(() => _limite = math.max(_limite, total));
    for (var i = 0; i < 40 && mounted; i++) {
      await WidgetsBinding.instance.endOfFrame;
      final tarjeta = _llaves[id]?.currentContext;
      if (tarjeta != null && tarjeta.mounted) {
        await Scrollable.ensureVisible(tarjeta,
            alignment: 0.05, duration: const Duration(milliseconds: 300));
        return;
      }
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent) return;
      _scroll.jumpTo(
          math.min(p.pixels + p.viewportDimension * 0.8, p.maxScrollExtent));
    }
  }

  /// "8 oportunidades activas" / "1 recibida de tu equipo de orientación"
  /// (M01, M12).
  String _textoContador(int total) {
    if (soloRecibidas && !_viendoInactivas) {
      return '$total ${total == 1 ? 'recibida' : 'recibidas'} de tu equipo de orientación';
    }
    final sustantivo = total == 1 ? 'oportunidad' : 'oportunidades';
    final estado = _viendoInactivas
        ? (total == 1 ? 'inactiva' : 'inactivas')
        : (total == 1 ? 'activa' : 'activas');
    return '$total $sustantivo $estado';
  }

  /// Sin sesión no hay dónde guardar nada. Se dice en vez de dejar el botón
  /// mudo: pulsar y que no pase nada es el peor de los dos fallos.
  String? _uid(BuildContext context, WidgetRef ref) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Inicia sesión para gestionar tus oportunidades.')),
      );
    }
    return uid;
  }

  Future<void> _mover(
    BuildContext context,
    WidgetRef ref,
    List<SavedOpportunity> lista,
    int index,
    int delta,
  ) async {
    final uid = _uid(context, ref);
    if (uid == null) return;
    final destino = index + delta;
    if (destino < 0 || destino >= lista.length) return;
    setState(() => _ordenLocal = null);
    await ref
        .read(savedOpportunityRepositoryProvider)
        .swapOrder(uid, lista[index], lista[destino]);
  }

  /// Soltar una tarjeta arrastrada. Las tarjetas visibles se reparten los
  /// mismos huecos de orden que ya ocupaban, así no se mueve ninguna de las
  /// que están ocultas por un filtro o sin cargar todavía.
  Future<void> _reordenar(
    BuildContext context,
    WidgetRef ref,
    List<SavedOpportunity> lista,
    int de,
    int a,
  ) async {
    if (orden != 'personalizado') return;
    final uid = _uid(context, ref);
    if (uid == null) return;
    // onReorderItem ya da el índice final, con la tarjeta quitada de su sitio.
    if (a == de) return;

    final nueva = [...lista];
    nueva.insert(a, nueva.removeAt(de));
    final huecos = lista.map((o) => o.order).toList()..sort();
    final cambios = <String, int>{
      for (var i = 0; i < nueva.length; i++)
        if (nueva[i].order != huecos[i]) nueva[i].id: huecos[i],
    };

    setState(() => _ordenLocal = nueva.map((o) => o.id).toList());
    try {
      await ref
          .read(savedOpportunityRepositoryProvider)
          .setOrders(uid, cambios);
    } catch (_) {
      if (!context.mounted) return;
      setState(() => _ordenLocal = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se ha podido guardar el nuevo orden.')),
      );
    }
  }

  /// Selector de estado de la tarjeta (14b). Descartar avisa con «Deshacer»
  /// (09b): equivocarse no debe costar buscarla en Inactivas.
  Future<void> _cambiarEstado(
    BuildContext context,
    WidgetRef ref,
    SavedOpportunity oportunidad,
    OpportunityStatus estado,
  ) async {
    if (estado == oportunidad.status) return;
    final uid = _uid(context, ref);
    if (uid == null) return;
    final repo = ref.read(savedOpportunityRepositoryProvider);
    final anterior = oportunidad.status;
    await repo.setStatus(uid, oportunidad.id, estado);

    if (!context.mounted || estado != OpportunityStatus.descartada) return;
    avisoConDeshacer(
      context,
      movil: MediaQuery.sizeOf(context).width < 900,
      titulo: 'Oportunidad descartada',
      detalle: 'La encontrarás en «Inactivas».',
      onDeshacer: () => repo.setStatus(uid, oportunidad.id, anterior),
    );
  }

  /// «Permitir que vean mis oportunidades» (14). Retirarlo avisa con
  /// «Deshacer» (14c).
  /// 15 · 15b · 15c: avisos de la solicitud al equipo tras cambiar de
  /// centro o municipio en Mi perfil. Aceptada y no aceptada se cierran y no
  /// vuelven (avisosVistos, por vinculación y fecha de estado).
  Widget? _avisoSolicitud(
      BuildContext context, bool movil, Map<String, dynamic>? v) {
    final estado = v?['estado'];
    final equipo = v?['ambitoNombre'] as String? ?? '';
    final cuando = v?['estadoEl'];
    final clave =
        'equipo_${estado}_${v?['ambitoId']}_${cuando is Timestamp ? cuando.millisecondsSinceEpoch : ''}';
    void cerrar() => marcarAvisoVisto(ref, clave);
    return switch (estado) {
      'pendiente' when v?['anterior'] != null => AvisoPerfil(
          tipo: TipoAviso.atencion,
          titulo: 'Tu solicitud a $equipo está pendiente',
          texto:
              'Mientras tanto no tienes equipo de orientación y nadie ve tus oportunidades. Te avisaremos cuando la acepten.',
          enlace: ('Ver en Mi perfil', () => context.go('/profile')),
        ),
      'activa' when v?['anterior'] != null && !avisoVisto(ref, clave) =>
        AvisoPerfil(
          tipo: TipoAviso.exito,
          titulo: 'Ya formas parte del equipo de $equipo',
          texto:
              'Sus personas orientadoras han aceptado tu solicitud. Ya pueden ver tus oportunidades según el permiso que tengas activado.',
          onCerrar: cerrar,
        ),
      'rechazada' when !avisoVisto(ref, clave) => AvisoPerfil(
          tipo: TipoAviso.error,
          titulo: '$equipo no ha aceptado tu solicitud',
          texto:
              'Ahora mismo no tienes equipo de orientación. Revisa que hayas elegido bien tu ${v?['proyecto'] == impulsaCentros ? 'centro' : 'municipio'} o escribe a Soporte Técnico.',
          enlace: (
            'Revisar mi ${v?['proyecto'] == impulsaCentros ? 'centro' : 'municipio'}',
            () => movil ? context.push('/profile/proyecto') : context.go('/profile')
          ),
          onCerrar: cerrar,
        ),
      _ => null,
    };
  }

  Future<void> _cambiarPermiso(BuildContext context, bool permitido) async {
    final uid = _uid(context, ref);
    if (uid == null) return;
    final repo = ref.read(savedOpportunityRepositoryProvider);
    await repo.setPermisoEquipo(uid, permitido);
    if (!context.mounted || permitido) return;
    avisoConDeshacer(
      context,
      movil: MediaQuery.sizeOf(context).width < 900,
      titulo:
          'Tu equipo de orientación ya no ve las oportunidades que añades tú.',
      detalle: 'Sigue viendo las que te envía.',
      onDeshacer: () => repo.setPermisoEquipo(uid, true),
    );
  }

  /// "03 · NUEVA OPORTUNIDAD — Selector de tipo": hoja inferior en móvil (M03)
  /// y desplegable bajo el botón en escritorio. En los dos, el atrás del
  /// sistema lo cierra sin salir de la lista.
  Future<void> _abrirSelector(
      BuildContext context, bool movil, Rect? ancla) async {
    final destino = await abrirSelectorDeTipo(context,
        movil: movil,
        ancla: ancla,
        titulo: '¿Qué quieres añadir?',
        opciones: tiposDeOportunidad);
    if (destino != null && context.mounted) context.push(destino);
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.movil, required this.onNueva});
  final bool movil;

  /// Recibe dónde está el botón, para abrir el desplegable justo debajo (03).
  /// Sin él no se pinta el botón (estado vacío).
  final ValueChanged<Rect?>? onNueva;

  @override
  Widget build(BuildContext context) {
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mis oportunidades',
          style: TextStyle(
            fontSize: movil ? 28 : 32,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: 6),
        const SizedBox(
          width: 620,
          child: Text(
            'Guarda, organiza y haz seguimiento de los empleos y oportunidades que te interesan.',
            style: TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
          ),
        ),
      ],
    );

    final nueva = onNueva;
    if (nueva == null) return titulo;

    if (movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titulo,
          const SizedBox(height: 16),
          // En móvil el botón principal ocupa todo el ancho.
          BotonNaranja(
            label: 'Nueva oportunidad',
            icon: Icons.add,
            onTap: () => nueva(null),
            expandido: true,
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: titulo),
        const SizedBox(width: 16),
        Builder(
          builder: (boton) => BotonNaranja(
            label: 'Nueva oportunidad',
            icon: Icons.add,
            onTap: () {
              final caja = boton.findRenderObject() as RenderBox?;
              nueva(caja == null
                  ? null
                  : caja.localToGlobal(Offset.zero) & caja.size);
            },
          ),
        ),
      ],
    );
  }
}

/// Escritorio (01): buscador, chips y orden a la misma altura, la del Figma.
/// Con la altura sacada del contenido cada uno medía distinto (el interlineado
/// de Rubik no es el de un campo de texto).
const double _altoFiltro = 36;

class _Filtros extends StatefulWidget {
  const _Filtros({
    required this.movil,
    required this.tipo,
    required this.busqueda,
    required this.orden,
    this.soloRecientes = false,
    required this.recibidas,
    required this.nuevasRecibidas,
    required this.soloRecibidas,
    required this.onTipo,
    required this.onBusqueda,
    required this.onOrden,
    required this.onRecibidas,
  });

  final bool movil;
  final String tipo;
  final String busqueda;
  final String orden;
  final bool soloRecientes;
  final int recibidas;
  final int nuevasRecibidas;
  final bool soloRecibidas;
  final ValueChanged<String> onTipo;
  final ValueChanged<String> onBusqueda;
  final ValueChanged<String> onOrden;
  final VoidCallback onRecibidas;

  @override
  State<_Filtros> createState() => _FiltrosState();
}

class _FiltrosState extends State<_Filtros> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.busqueda);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static const _tipos = [
    ('todas', 'Todas'),
    ('empleo', 'Empleo'),
    // Formación fuera por ahora (sin catálogo): volver a añadir con la entrada
    // de tiposDeOportunidad y la ruta /oportunidades/formacion.
    // ('formacion', 'Formación'),
    ('personalizada', 'Personalizada'),
  ];

  bool get _movil => widget.movil;

  @override
  Widget build(BuildContext context) {
    final buscador = _buscador();
    final pills = _pills();

    // M01: las pills no se parten en filas, se desplazan en horizontal.
    if (_movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          buscador,
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 8, children: pills),
          ),
        ],
      );
    }

    // 01: buscador, pills y, al final de la misma fila, el orden.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [buscador, ...pills],
          ),
        ),
        const SizedBox(width: 12),
        _OrdenSelector(
            movil: false,
            orden: widget.orden,
            soloRecientes: widget.soloRecientes,
            onOrden: widget.onOrden),
      ],
    );
  }

  Widget _buscador() {
    return Container(
      width: _movil ? double.infinity : 268,
      height: _movil ? null : _altoFiltro,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
            color:
                _movil ? AppColors.jobBorderInput : AppColors.jobBorderMuted),
        borderRadius: BorderRadius.circular(_movil ? 99 : 20),
      ),
      child: Row(
        spacing: 8,
        children: [
          const Icon(Icons.search, size: 16, color: AppColors.jobTextMuted),
          Expanded(
            child: TextField(
              controller: _controller,
              onSubmitted: widget.onBusqueda,
              style:
                  TextStyle(fontSize: _movil ? 14 : 13, color: AppColors.black),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: _movil ? 11 : 0),
                hintText: 'Buscar en mis oportunidades',
                hintStyle: TextStyle(
                  fontSize: _movil ? 14 : 13,
                  color: _movil
                      ? AppColors.jobBorderMuted
                      : AppColors.jobTextMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _pills() {
    final recibidas = widget.recibidas > 0
        ? _ChipRecibidas(
            movil: _movil,
            total: widget.recibidas,
            nuevas: widget.nuevasRecibidas,
            seleccionado: widget.soloRecibidas,
            onTap: widget.onRecibidas,
          )
        : null;
    final tipos = <Widget>[
      for (final (clave, etiqueta) in _tipos)
        _Chip(
          movil: _movil,
          texto: etiqueta,
          // M12: con "Recibidas" activo, ningún tipo se ve elegido.
          seleccionado: widget.tipo == clave && !widget.soloRecibidas,
          onTap: () => widget.onTipo(clave),
        ),
    ];

    if (_movil) {
      if (recibidas == null) return tipos;
      // M12: el filtro activo pasa al principio para que se vea sin desplazar.
      return widget.soloRecibidas
          ? [recibidas, ...tipos]
          : [...tipos, recibidas];
    }
    // 01: los chips de tipo van a 8 entre sí y el grupo, a 12 del resto.
    final grupoTipos =
        Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: tipos);
    if (recibidas == null) return [grupoTipos];
    return [
      grupoTipos,
      // Divisor de 1×24 que el diseño pone entre los chips de tipo y el
      // filtro de recibidas: son dos ejes de filtrado distintos.
      Container(width: 1, height: 24, color: AppColors.jobDivider),
      recibidas,
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.movil,
    required this.texto,
    required this.seleccionado,
    required this.onTap,
  });

  final bool movil;
  final String texto;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(movil ? 99 : 18);
    return InkWell(
      onTap: onTap,
      borderRadius: radio,
      child: Container(
        height: movil ? null : _altoFiltro,
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: movil ? 7 : 0),
        decoration: BoxDecoration(
          color: seleccionado
              ? AppColors.jobAccentSoft
              : (movil ? AppColors.jobArrowOff : AppColors.jobSurface),
          border: Border.all(
            color:
                seleccionado ? AppColors.jobAccent : AppColors.jobBorderMuted,
          ),
          borderRadius: radio,
        ),
        // Centrado en vertical sin ensanchar el chip.
        child: Align(
          widthFactor: 1,
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w400,
              color: seleccionado
                  ? AppColors.jobAccentDark
                  : (movil ? AppColors.jobTextStrong : AppColors.jobTextMuted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filtro "Recibidas (1) · 1 nueva": lo enviado por el equipo de orientación.
/// Fondo blanco y borde gris, distinto de los chips de tipo, porque no
/// pertenece al mismo grupo de filtros. Activo va como cualquier filtro
/// activo (naranja de selección).
class _ChipRecibidas extends StatelessWidget {
  const _ChipRecibidas({
    required this.movil,
    required this.total,
    required this.nuevas,
    required this.seleccionado,
    required this.onTap,
  });

  final bool movil;
  final int total;
  final int nuevas;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texto = nuevas > 0
        ? 'Recibidas ($total) · $nuevas ${nuevas == 1 ? 'nueva' : 'nuevas'}'
        : 'Recibidas ($total)';
    final color = seleccionado
        ? AppColors.jobAccentDark
        : (movil ? AppColors.jobTextStrong : AppColors.jobSharedText);
    final radio = BorderRadius.circular(movil ? 99 : 18);

    return InkWell(
      onTap: onTap,
      borderRadius: radio,
      child: Container(
        height: movil ? null : _altoFiltro,
        padding: movil
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 7)
            : const EdgeInsets.fromLTRB(12, 0, 14, 0),
        decoration: BoxDecoration(
          color: seleccionado ? AppColors.jobAccentSoft : Colors.white,
          border: Border.all(
              color: seleccionado
                  ? AppColors.jobAccent
                  : AppColors.jobBorderMuted),
          borderRadius: radio,
        ),
        // Centrado en vertical sin ensanchar el chip, como _Chip.
        child: Align(
          widthFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: movil ? 6 : 7,
            children: [
              Icon(Icons.person_outline, size: 14, color: color),
              Text(
                texto,
                style: TextStyle(
                  fontSize: movil ? 13 : 12,
                  fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w400,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrdenSelector extends StatelessWidget {
  const _OrdenSelector(
      {required this.movil,
      required this.orden,
      required this.onOrden,
      this.soloRecientes = false});

  final bool movil;
  final String orden;
  final ValueChanged<String> onOrden;

  /// Descartadas (07): solo "Recientes".
  final bool soloRecientes;

  Iterable<(String, String)> get _visibles =>
      soloRecientes ? _opciones.where((o) => o.$1 == 'recientes') : _opciones;

  static const _opciones = [
    ('personalizado', 'Personalizado'),
    ('recientes', 'Recientes'),
  ];

  @override
  Widget build(BuildContext context) {
    // El estilo parte del tema: DropdownButton no hereda la familia de la app
    // si se le pasa un TextStyle suelto, y el texto salía en otra fuente.
    final estilo = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: movil ? 12 : 13,
          fontWeight: FontWeight.w600,
          color: movil ? AppColors.jobTextStrong : AppColors.jobTextMuted,
        );
    return Desplegable<String>(
      valor: orden,
      opciones: _visibles.toList(),
      onChanged: onOrden,
      radio: movil ? 99 : 20,
      anchoMenu: 220,
      builder: (context, abierto, etiqueta) => Container(
        height: movil ? null : _altoFiltro,
        padding: movil
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.fromLTRB(14, 0, 12, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
              color: abierto
                  ? AppColors.jobAccent
                  : (movil
                      ? AppColors.jobBorderSoft
                      : AppColors.grayExtraLight)),
          borderRadius: BorderRadius.circular(movil ? 99 : 20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: movil ? 6 : 8,
          children: [
            Text('Orden: $etiqueta', style: estilo),
            Icon(abierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 14, color: AppColors.jobTextMuted),
          ],
        ),
      ),
    );
  }
}

class _TarjetaOportunidad extends StatelessWidget {
  const _TarjetaOportunidad({
    required this.oportunidad,
    required this.indice,
    required this.expandida,
    required this.reordenable,
    required this.puedeSubir,
    required this.puedeBajar,
    required this.onExpandir,
    required this.onSubir,
    required this.onBajar,
    required this.onEstado,
    required this.onEditar,
    this.onCerrarAvisoEtiquetas,
  });

  final SavedOpportunity oportunidad;

  /// Con valor, la tarjeta enseña el aviso de etiquetas de Infojobs.
  final VoidCallback? onCerrarAvisoEtiquetas;

  /// Posición en la lista arrastrable: la necesita el asa de arrastre.
  final int indice;
  final bool expandida;
  final bool reordenable;
  final bool puedeSubir;
  final bool puedeBajar;
  final VoidCallback onExpandir;
  final VoidCallback onSubir;
  final VoidCallback onBajar;
  final ValueChanged<OpportunityStatus> onEstado;
  final VoidCallback onEditar;

  @override
  Widget build(BuildContext context) {
    // Las inactivas van sobre un fondo apagado (frame 07), no en blanco.
    final descartada = oportunidad.inactiva;
    final dias = diasHastaPlazo(oportunidad, DateTime.now());
    // 01c: en la última semana del plazo la tarjeta cambia de borde, sin
    // moverse de sitio (el orden lo decide el joven).
    final enPlazo = !descartada && dias != null && dias >= 0 && dias <= 7;

    return LayoutBuilder(
      builder: (context, constraints) {
        final movil = constraints.maxWidth < 760;
        final radio = BorderRadius.circular(movil ? 12 : 10);

        return Container(
          decoration: BoxDecoration(
            color: descartada ? const Color(0xFFFBFBFC) : Colors.white,
            border: Border.all(
              color: expandida
                  ? AppColors.jobAccent
                  : (enPlazo
                      ? AppColors.jobDeadlineBorder
                      : AppColors.grayExtraLight),
            ),
            borderRadius: radio,
          ),
          child: movil ? _movil() : _escritorio(),
        );
      },
    );
  }

  Widget _badge({required bool movil}) =>
      badgeDeOportunidad(oportunidad, movil: movil);

  Widget _editar({required bool movil}) => BotonIcono(
      movil: movil,
      icono: Icons.edit_outlined,
      tooltip: 'Editar',
      onTap: onEditar);

  /// El selector de estado (14) sustituye a compartir, a la papelera y a
  /// «Restaurar».
  Widget _selector({required bool movil}) => _SelectorEstado(
      estado: oportunidad.status,
      titulo: oportunidad.title,
      movil: movil,
      onElegir: onEstado);

  Widget? get _toggle => oportunidad.hasDetail
      ? ToggleDetalles(expandida: expandida, onTap: onExpandir)
      : null;

  /// Nota del Figma 01c: con fecha límite, la última semana cuenta «Cierra en
  /// N días · 30 sep» con reloj y, pasada la fecha, «Ha caducado».
  Widget? _chipPlazo({required bool movil}) {
    final fecha = oportunidad.deadlineAt;
    final dias = diasHastaPlazo(oportunidad, DateTime.now());
    if (fecha == null || dias == null || dias > 7) return null;
    if (dias < 0) return ChipFecha('Ha caducado', movil: movil, caducado: true);
    return ChipFecha(textoCuentaAtras(dias, fecha), movil: movil, reloj: true);
  }

  /// Título, línea 2, datos clave y marcadores: igual en móvil y escritorio.
  List<Widget> _info({required bool movil}) {
    final plazo = _chipPlazo(movil: movil);
    final chips = chipsDeOportunidad(oportunidad, movil: movil, plazo: plazo);
    final marcadores = <Widget>[
      if (oportunidad.originLabel.isNotEmpty)
        _MarcadorOrigen(texto: oportunidad.originLabel, movil: movil),
      if (oportunidad.isNew) const _MarcadorNueva(),
    ];
    return [
      Text(
        oportunidad.title,
        style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.black),
      ),
      if (oportunidad.contextLine.isNotEmpty)
        Text(
          oportunidad.contextLine,
          style: const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
        ),
      if (chips != null) chips,
      if (onCerrarAvisoEtiquetas != null)
        AvisoEtiquetasInfojobs(onCerrar: onCerrarAvisoEtiquetas!),
      if (marcadores.isNotEmpty)
        Wrap(spacing: movil ? 6 : 8, runSpacing: 6, children: marcadores),
    ];
  }

  /// M01 / M07: badge y acciones arriba; abajo el asa, las flechas y "Ver
  /// detalles". El detalle se despliega dentro, antes de la fila inferior.
  Widget _movil() {
    final toggle = _toggle;
    final control = oportunidad.inactiva
        ? null
        : _ControlDeOrden(
            movil: true,
            indice: indice,
            reordenable: reordenable,
            puedeSubir: puedeSubir,
            puedeBajar: puedeBajar,
            onSubir: onSubir,
            onBajar: onBajar,
          );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _badge(movil: true),
                ),
              ),
              _editar(movil: true),
            ],
          ),
          ..._info(movil: true),
          if (expandida && oportunidad.hasDetail) ...[
            const Divider(
                height: 1, thickness: 1, color: AppColors.grayExtraLight),
            DetalleOportunidad(
                oportunidad: oportunidad, movil: true, delJoven: true),
          ],
          // M01 / M01b: el estado va en su fila, con su etiqueta, tras el
          // detalle si está abierto.
          Row(
            spacing: 8,
            children: [
              const Expanded(
                child: Text(
                  'Estado',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobTextMuted),
                ),
              ),
              _selector(movil: true),
            ],
          ),
          if (control != null || toggle != null)
            Row(
              children: [
                if (control != null) control,
                const Spacer(),
                if (toggle != null) toggle,
              ],
            ),
        ],
      ),
    );
  }

  /// 01 / 07: una fila con el control de orden, el badge, la información y
  /// las acciones; el detalle se despliega debajo.
  Widget _escritorio() {
    final toggle = _toggle;
    return Column(
      children: [
        Container(
          color: oportunidad.inactiva ? Colors.white : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            spacing: 14,
            children: [
              if (!oportunidad.inactiva)
                _ControlDeOrden(
                  movil: false,
                  indice: indice,
                  reordenable: reordenable,
                  puedeSubir: puedeSubir,
                  puedeBajar: puedeBajar,
                  onSubir: onSubir,
                  onBajar: onBajar,
                ),
              _badge(movil: false),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: _info(movil: false),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  _editar(movil: false),
                  _selector(movil: false),
                  if (toggle != null) toggle,
                ],
              ),
            ],
          ),
        ),
        if (expandida && oportunidad.hasDetail)
          // Divisor y detalle arrancan a 48, pasado el control de orden.
          Padding(
            padding: const EdgeInsets.fromLTRB(48, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                const Divider(
                    height: 1, thickness: 1, color: AppColors.grayExtraLight),
                DetalleOportunidad(
                    oportunidad: oportunidad, movil: false, delJoven: true),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asa de arrastre y flechas ↑/↓. En escritorio se arrastra desde el asa al
/// momento; en móvil hay que mantenerla pulsada ("Mantén pulsado el icono ⠿"),
/// para no confundir el arrastre con el desplazamiento de la página.
class _ControlDeOrden extends StatelessWidget {
  const _ControlDeOrden({
    required this.movil,
    required this.indice,
    required this.reordenable,
    required this.puedeSubir,
    required this.puedeBajar,
    required this.onSubir,
    required this.onBajar,
  });

  final bool movil;
  final int indice;
  final bool reordenable;
  final bool puedeSubir;
  final bool puedeBajar;
  final VoidCallback onSubir;
  final VoidCallback onBajar;

  @override
  Widget build(BuildContext context) {
    final asa = Icon(
      Icons.drag_indicator,
      size: 18,
      color: reordenable ? AppColors.jobTextMuted : AppColors.grayLight,
    );
    final arrastre = !reordenable
        ? asa
        : MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: movil
                ? ReorderableDelayedDragStartListener(index: indice, child: asa)
                : ReorderableDragStartListener(index: indice, child: asa),
          );

    final flechas = [
      _flecha(Icons.keyboard_arrow_up, puedeSubir, onSubir, 'Subir'),
      _flecha(Icons.keyboard_arrow_down, puedeBajar, onBajar, 'Bajar'),
    ];

    // Sin orden personalizado no se reordena: se explica en vez de mover
    // tarjetas a espaldas de quien lo usa.
    return Tooltip(
      message: reordenable
          ? 'Arrastra o usa las flechas para cambiar el orden'
          : 'Cambia a "Orden: Personalizado" para reordenar',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Semantics(label: 'Arrastrar para reordenar', child: arrastre),
          if (movil)
            ...flechas
          else
            Column(
                mainAxisSize: MainAxisSize.min, spacing: 3, children: flechas),
        ],
      ),
    );
  }

  Widget _flecha(
      IconData icono, bool activo, VoidCallback onTap, String semantica) {
    return Semantics(
      button: true,
      label: semantica,
      child: InkWell(
        onTap: activo ? onTap : null,
        borderRadius: BorderRadius.circular(movil ? 8 : 4),
        // Escritorio: los dos estados del SVG "Control de orden" del Figma.
        child: Container(
          width: movil ? 26 : 22,
          height: movil ? 26 : 18,
          decoration: BoxDecoration(
            color: movil
                ? Colors.white
                : (activo ? AppColors.jobArrowOff : AppColors.jobArrowDisabled),
            border: Border.all(
              color: movil
                  ? (activo
                      ? AppColors.jobBorderInput
                      : AppColors.grayExtraLight)
                  : (activo ? AppColors.jobBorderMuted : AppColors.jobDivider),
            ),
            borderRadius: BorderRadius.circular(movil ? 8 : 4.5),
          ),
          child: Icon(
            icono,
            size: 14,
            color: movil
                ? (activo ? AppColors.grayForte : AppColors.grayLight)
                : (activo ? AppColors.jobSharedText : AppColors.jobBorderInput),
          ),
        ),
      ),
    );
  }
}

/// "Recibida de Marta Rivas · orientadora": lo envió el equipo de orientación.
class _MarcadorOrigen extends StatelessWidget {
  const _MarcadorOrigen({required this.texto, required this.movil});
  final String texto;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: movil
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
          : const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        borderRadius: BorderRadius.circular(movil ? 99 : 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: movil ? 4 : 6,
        children: [
          const Icon(Icons.vertical_align_bottom,
              size: 13, color: AppColors.jobSaved),
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12,
                fontWeight: movil ? FontWeight.w400 : FontWeight.w600,
                color: AppColors.jobSaved,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarcadorNueva extends StatelessWidget {
  const _MarcadorNueva();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 3, 11, 3),
      decoration: BoxDecoration(
        color: AppColors.jobAccent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Nueva',
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
      ),
    );
  }
}

/// Móvil (M01): "8 oportunidades activas" a la izquierda y el orden a la
/// derecha. En escritorio el orden va en la fila de filtros y no hay contador.
class _ContadorYOrden extends StatelessWidget {
  const _ContadorYOrden(
      {required this.texto,
      required this.orden,
      required this.onOrden,
      this.soloRecientes = false});

  final String texto;
  final String orden;
  final bool soloRecientes;
  final ValueChanged<String> onOrden;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(texto,
              style:
                  const TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
        ),
        _OrdenSelector(
            movil: true,
            orden: orden,
            soloRecientes: soloRecientes,
            onOrden: onOrden),
      ],
    );
  }
}

/// Aviso azul con «Entendido» ("Aviso · cómo ordenar" del Figma): el de
/// ordenar las tarjetas (01) y el de Inactivas (14e).
class _AvisoInfo extends StatelessWidget {
  const _AvisoInfo(
      {required this.titulo,
      required this.texto,
      required this.movil,
      required this.onEntendido});
  final String titulo;
  final String texto;
  final bool movil;
  final VoidCallback onEntendido;

  @override
  Widget build(BuildContext context) {
    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          titulo,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.black),
        ),
        Text(
          texto,
          style: TextStyle(
            fontSize: movil ? 12 : 13,
            color: movil ? AppColors.jobTextMuted : AppColors.jobInfoText,
          ),
        ),
      ],
    );
    final entendido = InkWell(
      onTap: onEntendido,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: movil
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.jobSaved, width: movil ? 1 : 1.5),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Text(
          'Entendido',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.jobSaved),
        ),
      ),
    );
    const icono = Icon(Icons.info_outline, size: 18, color: AppColors.jobSaved);

    return Container(
      padding: movil
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        border: Border.all(color: AppColors.jobInfoBorder),
        borderRadius: BorderRadius.circular(movil ? 12 : 10),
      ),
      child: movil
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [icono, Expanded(child: textos)],
                ),
                Align(alignment: Alignment.centerRight, child: entendido),
              ],
            )
          : Row(
              spacing: 12,
              children: [icono, Expanded(child: textos), entendido],
            ),
    );
  }
}

/// Pie de la lista: «Cargando más oportunidades…» mientras quedan por pintar
/// (01); con la lista completa, en escritorio, cuántas hay (12, 14e; en móvil
/// van arriba). En Inactivas, con su aviso ya cerrado, cuánto se guardan (07).
class _PieLista extends StatelessWidget {
  const _PieLista({
    required this.movil,
    required this.cargando,
    required this.contador,
    required this.notaInactivas,
  });

  final bool movil;
  final bool cargando;
  final String contador;
  final bool notaInactivas;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: movil ? 10 : 16,
      children: [
        if (cargando)
          const CargandoMas('Cargando más oportunidades…')
        else if (!movil)
          Text(contador,
              style: const TextStyle(
                  fontSize: 13, height: 1.538, color: AppColors.jobTextMuted)),
        if (notaInactivas)
          // Las borra purgarInactivas90Dias (functions/index.js).
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.jobSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Las oportunidades inactivas se guardan 90 días. Para recuperar una, cambia su estado a «Sin solicitar» o «Solicitada» y volverá a Activas.',
              style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
            ),
          ),
      ],
    );
  }
}

/// «Tu equipo de orientación» (14): siempre ve lo que te envía; con el
/// permiso, también lo que añades tú y su estado. Sin equipo (sin proyecto,
/// 14d) el interruptor va desactivado.
class _PermisoEquipo extends StatelessWidget {
  const _PermisoEquipo({
    required this.movil,
    required this.tieneEquipo,
    required this.permitido,
    required this.onCambiar,
    this.solicitud,
  });

  final bool movil;
  final bool tieneEquipo;
  final bool permitido;
  final ValueChanged<bool> onCambiar;

  /// 15 / 15c: centro o municipio y estado ('pendiente', 'rechazada') de la
  /// solicitud mientras no se acepte.
  final (String, String)? solicitud;

  @override
  Widget build(BuildContext context) {
    // Avatar del equipo: círculo azul de información con el icono en blanco.
    // Sin equipo (14d), gris y con una persona.
    final avatar = Container(
      width: movil ? 32 : 36,
      height: movil ? 32 : 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: tieneEquipo ? AppColors.blueLight : AppColors.jobArrowOff,
          shape: BoxShape.circle),
      child: tieneEquipo ? Container(
        width: movil ? 16 : 18,
        height: movil ? 16 : 18,
        alignment: Alignment.center,
        decoration:
            const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: Icon(Icons.groups_outlined,
            size: movil ? 10 : 12, color: AppColors.jobAccent),
      ) : Icon(Icons.person_outline,
          size: movil ? 16 : 18, color: AppColors.jobBorderMuted),
    );
    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              tieneEquipo
                  ? 'Tu equipo de orientación'
                  : 'Aún no tienes equipo de orientación',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black),
            ),
            if (solicitud case (final equipo, final estado)) ...[
              Text('· $equipo',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobTextStrong)),
              estado == 'pendiente'
                  ? const EtiquetaPerfil.pendiente('Pendiente de aceptación')
                  : const EtiquetaPerfil.rechazada('No aceptada'),
            ],
          ],
        ),
        Text(
          switch ((tieneEquipo, permitido)) {
            _ when solicitud?.$2 == 'pendiente' =>
              'Cuando acepten tu solicitud, verán las oportunidades que te envíen y, con este permiso, también las que añadas tú.',
            (false, _) =>
              'Cuando te vincules a un equipo de orientación podrás dejarle ver tus oportunidades desde aquí.',
            (true, true) =>
              'Siempre ven las oportunidades que te envían. Con este permiso, también ven las que añades tú y su estado.',
            // 14c: sin el permiso.
            (true, false) =>
              'Ven solo las oportunidades que te envían. Activa el permiso si quieres que vean también las que añades tú.',
          },
          style: const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
        ),
      ],
    );
    final etiqueta = Text(
      'Permitir que vean mis oportunidades',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: tieneEquipo ? AppColors.black : AppColors.jobBorderMuted,
      ),
    );
    final control = Row(
      mainAxisSize: movil ? MainAxisSize.max : MainAxisSize.min,
      spacing: 10,
      children: [
        // M01: la etiqueta ocupa la fila y el interruptor va al final.
        movil ? Expanded(child: etiqueta) : etiqueta,
        Interruptor(
          etiqueta: 'Permitir que vean mis oportunidades',
          valor: permitido && tieneEquipo,
          onCambiar: tieneEquipo ? onCambiar : null,
          movil: movil,
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(horizontal: movil ? 14 : 16, vertical: 12),
      decoration: BoxDecoration(
        color: tieneEquipo ? Colors.white : AppColors.jobArrowDisabled,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: movil
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  spacing: 10,
                  children: [avatar, Expanded(child: textos)],
                ),
                control,
              ],
            )
          : Row(
              spacing: 14,
              children: [avatar, Expanded(child: textos), control],
            ),
    );
  }
}

/// Interruptor del Figma: píldora de 40 × 22 (44 × 24 en móvil), naranja de
/// acción si está activado, con la bola blanca. Sin [onCambiar], desactivado.
class Interruptor extends StatelessWidget {
  const Interruptor({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.onCambiar,
    this.movil = false,
  });

  final String etiqueta;
  final bool valor;
  final ValueChanged<bool>? onCambiar;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final ancho = movil ? 44.0 : 40.0;
    final alto = movil ? 24.0 : 22.0;
    final activo = onCambiar != null;
    final pista = !activo
        ? AppColors.grayExtraLight
        : (valor ? AppColors.jobAccent : AppColors.jobBorderMuted);
    return Semantics(
      label: etiqueta,
      toggled: valor,
      enabled: activo,
      child: InkWell(
        onTap: activo ? () => onCambiar!(!valor) : null,
        borderRadius: BorderRadius.circular(alto),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: ancho,
          height: alto,
          padding: const EdgeInsets.all(2),
          alignment: valor ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: pista,
            borderRadius: BorderRadius.circular(alto),
          ),
          child: Container(
            width: alto - 4,
            height: alto - 4,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

class _SelectorEstado extends StatelessWidget {
  const _SelectorEstado(
      {required this.estado,
      required this.titulo,
      required this.movil,
      required this.onElegir});

  final OpportunityStatus estado;

  /// El de la oportunidad: subtítulo de la hoja móvil (M14b).
  final String titulo;
  final bool movil;
  final ValueChanged<OpportunityStatus> onElegir;

  Widget _pildora(bool abierto) {
    final (fondo, borde, texto, _, _) = coloresDeEstado(estado);
    return Container(
      padding: EdgeInsets.fromLTRB(10, movil ? 7 : 6, 8, movil ? 7 : 6),
      decoration: BoxDecoration(
        color: fondo,
        border: Border.all(color: abierto ? AppColors.jobAccent : borde),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          PuntoEstado(estado),
          Text(
            estado.label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: texto),
          ),
          Icon(abierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 14, color: texto),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (movil) {
      return Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final elegido = await showModalBottomSheet<OpportunityStatus>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(20))),
              builder: (_) => _HojaEstado(estado: estado, titulo: titulo),
            );
            if (elegido != null) onElegir(elegido);
          },
          child: _pildora(false),
        ),
      );
    }
    return MenuAnchor(
      // Bajo el selector y acabando en su borde derecho, como en el Figma.
      alignmentOffset: const Offset(-300, 6),
      // Si no, el panel mide lo que su contenido y no los 300 del Figma.
      crossAxisUnconstrained: false,
      style: estiloMenuDesplegable(300).copyWith(
        alignment: AlignmentDirectional.bottomEnd,
        shape: const WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: AppColors.grayExtraLight),
        )),
        padding: const WidgetStatePropertyAll(EdgeInsets.fromLTRB(8, 8, 8, 10)),
        maximumSize: const WidgetStatePropertyAll(Size(300, 440)),
      ),
      menuChildren: [
        for (final (i, (grupo, estados)) in _gruposDeEstado.indexed) ...[
          if (i > 0)
            const Divider(
                height: 1, thickness: 1, color: AppColors.grayExtraLight),
          _CabeceraGrupo(grupo, movil: false),
          for (final e in estados)
            _OpcionEstado(e,
                elegido: e == estado, movil: false, onTap: () => onElegir(e)),
        ],
        const _PieEstados(movil: false),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        expanded: menu.isOpen,
        child: InkWell(
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
          borderRadius: BorderRadius.circular(16),
          child: _pildora(menu.isOpen),
        ),
      ),
    );
  }
}

/// 14b: activas e inactivas por separado y qué significa cada estado.
const _gruposDeEstado = [
  ('ACTIVA', [OpportunityStatus.sinSolicitar, OpportunityStatus.solicitada]),
  (
    'INACTIVA · pasa a «Inactivas»',
    [OpportunityStatus.denegada, OpportunityStatus.descartada]
  ),
];

const _significado = {
  OpportunityStatus.sinSolicitar: 'Aún no la has pedido',
  OpportunityStatus.solicitada: 'Ya has enviado tu solicitud',
  OpportunityStatus.denegada: 'No te han aceptado',
  OpportunityStatus.descartada: 'Ya no te interesa',
};

/// M14b: la lista del desplegable en una hoja inferior.
class _HojaEstado extends StatelessWidget {
  const _HojaEstado({required this.estado, required this.titulo});
  final OpportunityStatus estado;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.jobToastDetail,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Semantics(
              header: true,
              child: const Text(
                'Estado de la oportunidad',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black),
              ),
            ),
            Text(titulo,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.jobTextMuted)),
            for (final (grupo, estados) in _gruposDeEstado) ...[
              _CabeceraGrupo(grupo, movil: true),
              for (final e in estados)
                _OpcionEstado(e,
                    elegido: e == estado,
                    movil: true,
                    onTap: () => Navigator.pop(context, e)),
            ],
            const _PieEstados(movil: true),
          ],
        ),
      ),
    );
  }
}

class _CabeceraGrupo extends StatelessWidget {
  const _CabeceraGrupo(this.texto, {required this.movil});
  final String texto;
  final bool movil;

  @override
  Widget build(BuildContext context) => Padding(
        padding: movil
            ? const EdgeInsets.only(top: 12, bottom: 4)
            : const EdgeInsets.fromLTRB(10, 6, 10, 4),
        child: Text(
          texto,
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.jobTextMuted),
        ),
      );
}

/// Una opción del estado: punto, nombre y qué significa; la elegida, salmón
/// y con ✓.
class _OpcionEstado extends StatelessWidget {
  const _OpcionEstado(this.estado,
      {required this.elegido, required this.movil, required this.onTap});
  final OpportunityStatus estado;
  final bool elegido;
  final bool movil;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contenido = Row(
      spacing: movil ? 12 : 10,
      children: [
        PuntoEstado(estado,
            tamano: movil ? 10 : 9,
            color: estado == OpportunityStatus.descartada
                ? AppColors.jobBorderMuted
                : null),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(estado.label,
                  style: TextStyle(
                      fontSize: movil ? 14 : 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black)),
              Text(_significado[estado]!,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.jobTextMuted)),
            ],
          ),
        ),
        if (elegido)
          Icon(Icons.check, size: movil ? 18 : 16, color: AppColors.jobAccent),
      ],
    );
    final forma =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(movil ? 10 : 8));
    final fondo = elegido ? AppColors.jobAccentSoft : Colors.transparent;
    if (movil) {
      return Material(
        color: fondo,
        shape: forma,
        child: InkWell(
          customBorder: forma,
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(12), child: contenido),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: MenuItemButton(
        onPressed: onTap,
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(fondo),
          overlayColor: WidgetStateProperty.resolveWith((estados) =>
              estados.contains(WidgetState.hovered) ||
                      estados.contains(WidgetState.focused)
                  ? AppColors.black.withValues(alpha: 0.04)
                  : null),
          shape: WidgetStatePropertyAll(forma),
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        // 300 del panel menos sus 8 + 8 y los 10 + 10 de la opción.
        child: SizedBox(width: 264, child: contenido),
      ),
    );
  }
}

class _PieEstados extends StatelessWidget {
  const _PieEstados({required this.movil});
  final bool movil;

  @override
  Widget build(BuildContext context) => Padding(
        padding: movil
            ? const EdgeInsets.only(top: 10)
            : const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: const Row(
          spacing: 6,
          children: [
            Icon(Icons.visibility_outlined,
                size: 13, color: AppColors.jobTextMuted),
            Expanded(
              child: Text(
                'Tu equipo de orientación verá el estado que elijas.',
                style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
              ),
            ),
          ],
        ),
      );
}

/// "02 · MIS OPORTUNIDADES — Estado vacío" y M02.
class _EstadoVacio extends StatelessWidget {
  const _EstadoVacio({required this.movil, required this.onTipo});
  final bool movil;
  final ValueChanged<String> onTipo;

  @override
  Widget build(BuildContext context) {
    final opciones = [
      for (final opcion in tiposDeOportunidad)
        TarjetaTipo(
          opcion: opcion,
          padding: movil
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
              : const EdgeInsets.all(10),
          onTap: () => onTipo(opcion.ruta),
        ),
    ];

    return Container(
      padding: movil
          ? const EdgeInsets.symmetric(horizontal: 18, vertical: 28)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 56),
      decoration: BoxDecoration(
        color: movil ? Colors.white : AppColors.jobCardMuted,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(movil ? 16 : 12),
      ),
      child: Column(
        spacing: 14,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: AppColors.jobAccentSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bookmarks_outlined,
                size: 32, color: AppColors.jobAccent),
          ),
          Text(
            'Añade tu primera oportunidad',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: movil ? 18 : 20,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: const Text(
              'Guarda aquí los empleos y oportunidades que te interesen para volver a ellos '
              'cuando quieras. Puedes buscarlos dentro de YoüthAI o añadir a mano cualquier '
              'oportunidad que encuentres fuera.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14, color: AppColors.jobTextMuted, height: 1.5),
            ),
          ),
          if (movil)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: opciones,
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final o in opciones) SizedBox(width: 306, child: o)
              ],
            ),
        ],
      ),
    );
  }
}

/// Días de calendario hasta la fecha límite: 0 es hoy y negativo, ya pasó.
int? diasHastaPlazo(SavedOpportunity o, DateTime hoy) {
  final fecha = o.deadlineAt;
  if (fecha == null) return null;
  // En UTC: con horas locales, un cambio de hora descuadra inDays.
  return DateTime.utc(fecha.year, fecha.month, fecha.day)
      .difference(DateTime.utc(hoy.year, hoy.month, hoy.day))
      .inDays;
}

/// 01c: las activas con "Avísame 7 días antes" cuyo plazo cierra en la
/// próxima semana y cuyo aviso sigue abierto, la más urgente primero.
List<SavedOpportunity> plazosQueVencen(
        List<SavedOpportunity> todas, DateTime hoy) =>
    [
      for (final o in todas)
        if (!o.inactiva && o.remindBeforeDeadline && !o.reminderDismissed)
          if (diasHastaPlazo(o, hoy) case final dias?
              when dias >= 0 && dias <= 7)
            o,
    ]..sort((a, b) => a.deadlineAt!.compareTo(b.deadlineAt!));

/// «Cierra en 7 días · 30 sep» del chip de la tarjeta.
String textoCuentaAtras(int dias, DateTime fecha) {
  final cuando = switch (dias) {
    0 => 'Cierra hoy',
    1 => 'Cierra en 1 día',
    _ => 'Cierra en $dias días',
  };
  return '$cuando · ${JobOffer.formatDayMonth(fecha)}';
}

const _mesesLargos = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// "01c / M01c · Aviso de plazo (7 días antes)": bajo la cabecera y antes de
/// las pestañas, porque el recordatorio llega días después de guardar y un
/// toast se perdería. Se queda hasta que el joven lo cierra o entra en la
/// oportunidad. Con varios plazos, un único aviso agrupado: nunca se apilan.
class _AvisoPlazo extends StatelessWidget {
  const _AvisoPlazo({
    required this.plazos,
    required this.movil,
    required this.onVer,
    required this.onCerrar,
  });

  final List<SavedOpportunity> plazos;
  final bool movil;
  final VoidCallback onVer;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final varios = plazos.length > 1;
    final primera = plazos.first;
    final dias = diasHastaPlazo(primera, DateTime.now()) ?? 0;
    final fecha = primera.deadlineAt!;
    final fechaLarga = '${fecha.day} de ${_mesesLargos[fecha.month - 1]}';

    final titulo = varios
        ? 'Tienes ${plazos.length} plazos que cierran esta semana'
        : switch (dias) {
            0 => 'Hoy es el último día para inscribirte en «${primera.title}»',
            1 => 'Queda 1 día para inscribirte en «${primera.title}»',
            _ => 'Quedan $dias días para inscribirte en «${primera.title}»',
          };
    final descripcion = varios
        ? 'Revisa los requisitos y prepara tus solicitudes con tiempo.'
        : dias == 0
            ? 'El plazo cierra hoy, $fechaLarga. Revisa los requisitos y envía tu solicitud.'
            : 'El plazo cierra el $fechaLarga. Revisa los requisitos y prepara tu solicitud con tiempo.';

    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        // M01c: en móvil, 13 y 12 con el interlineado normal.
        Text(
          titulo,
          style: TextStyle(
            fontSize: movil ? 13 : 14,
            fontWeight: FontWeight.w600,
            height: movil ? 1.362 : 1.43,
            color: AppColors.black,
          ),
        ),
        Text(
          descripcion,
          style: TextStyle(
              fontSize: movil ? 12 : 13,
              height: movil ? 1.362 : 1.54,
              color: AppColors.jobDeadlineText),
        ),
      ],
    );

    final ver = Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: AppColors.jobAccent, width: movil ? 1 : 1.5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: onVer,
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: movil ? 14 : 16, vertical: movil ? 7 : 8),
          child: Text(
            varios ? 'Ver oportunidades' : 'Ver oportunidad',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.jobAccent,
            ),
          ),
        ),
      ),
    );

    // 28 × 28 como el Figma: Material 3 lo hacía de 40 y robaba ancho al texto.
    final cerrar = IconButton(
      onPressed: onCerrar,
      tooltip: 'Cerrar aviso de plazo',
      style: IconButton.styleFrom(
        padding: const EdgeInsets.all(7),
        minimumSize: const Size.square(28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: const Icon(Icons.close, size: 14, color: AppColors.jobAccent),
    );

    // La campana es decorativa.
    final campana = ExcludeSemantics(
      child: movil
          ? const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.notifications_none,
                  size: 18, color: AppColors.jobDeadlineText),
            )
          : Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.jobDeadlineBorder),
              ),
              child: const Icon(Icons.notifications_none,
                  size: 18, color: AppColors.jobDeadlineText),
            ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Aviso de plazo',
      child: Container(
        padding: movil
            ? const EdgeInsets.all(14)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.jobDeadlineBg,
          border: Border.all(color: AppColors.jobDeadlineBorder),
          borderRadius: BorderRadius.circular(movil ? 12 : 10),
        ),
        child: movil
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 10,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [campana, Expanded(child: textos), cerrar],
                  ),
                  ver,
                ],
              )
            : Row(
                spacing: 12,
                children: [campana, Expanded(child: textos), ver, cerrar],
              ),
      ),
    );
  }
}

const tiposDeOportunidad = [
  // Formación fuera por ahora (sin catálogo). Para recuperarla, descomentar
  // esto, el filtro 'formacion' de _Filtros y la ruta en routing.dart.
  // OpcionDeTipo(
  //   titulo: 'Formación',
  //   subtitulo: 'Buscar en el catálogo de cursos',
  //   ruta: '/oportunidades/formacion',
  //   icono: Icons.school_outlined,
  //   fondo: AppColors.jobFormacionBg,
  //   color: AppColors.jobFormacion,
  // ),
  OpcionDeTipo(
    titulo: 'Empleo',
    subtitulo: 'Buscar ofertas de trabajo',
    ruta: '/oportunidades/empleo',
    icono: Icons.work_outline,
    fondo: AppColors.jobEmpleoBg,
    color: AppColors.jobEmpleo,
  ),
  OpcionDeTipo(
    titulo: 'Personalizada',
    subtitulo: 'Añadir a mano cualquier otra',
    ruta: '/oportunidades/nueva',
    icono: Icons.star_border,
    fondo: AppColors.jobPersonalizadaBg,
    color: AppColors.jobPersonalizada,
  ),
];

class _SinResultados extends StatelessWidget {
  const _SinResultados();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Text(
            'No hay oportunidades con estos filtros',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.black),
          ),
          SizedBox(height: 6),
          Text(
            'Prueba a quitar algún filtro o a cambiar de pestaña.',
            style: TextStyle(fontSize: 13, color: AppColors.jobTextMuted),
          ),
        ],
      ),
    );
  }
}

/// Qué tarjetas se ven, dadas pestaña, tipo, filtro de recibidas, texto y orden.
///
/// Vive fuera del widget para poder comprobarla sin montar la pantalla: es la
/// única lógica no trivial de la vista.
List<SavedOpportunity> filtrarOportunidades(
  List<SavedOpportunity> todas, {
  required bool enInactivas,
  String tipo = 'todas',
  bool soloRecibidas = false,
  String busqueda = '',
  String orden = 'personalizado',
}) {
  final texto = busqueda.trim().toLowerCase();
  var lista = todas.where((o) => o.inactiva == enInactivas);

  if (tipo != 'todas') {
    lista = lista.where((o) => o.type.key == tipo);
  }
  if (soloRecibidas) {
    lista = lista.where((o) => o.recibida);
  }
  if (texto.isNotEmpty) {
    lista = lista.where(
      (o) =>
          o.title.toLowerCase().contains(texto) ||
          o.contextLine.toLowerCase().contains(texto),
    );
  }

  final resultado = lista.toList();
  // 'personalizado' respeta el orden que ya trae el repositorio.
  if (orden == 'recientes') {
    resultado.sort(enInactivas
        ? (a, b) =>
            (b.statusAt ?? DateTime(0)).compareTo(a.statusAt ?? DateTime(0))
        : (a, b) => b.order.compareTo(a.order));
  }
  return resultado;
}
