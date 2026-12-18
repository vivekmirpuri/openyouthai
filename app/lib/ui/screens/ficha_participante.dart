import 'package:app/constants/proyectos.dart';
import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:app/ui/screens/oportunidades_orientador.dart';
import 'package:app/ui/screens/participantes.dart' show confirmarDesactivar;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:universal_html/html.dart' as html;

/// "OS10 · Ficha del participante", con los datos del registro desplegados
/// (OS10b) y el aviso «Nota eliminada» con «Deshacer» (OS10c); en móvil,
/// MO10–MO10c. Las notas son privadas de cada orientador/a; las
/// oportunidades se ven como las ve el/la joven, sin poder cambiar su estado.
class FichaParticipantePage extends ConsumerStatefulWidget {
  const FichaParticipantePage({super.key, required this.uid});
  final String uid;

  @override
  ConsumerState<FichaParticipantePage> createState() =>
      _FichaParticipantePageState();
}

class _FichaParticipantePageState extends ConsumerState<FichaParticipantePage> {
  static const double _contentWidth = 1148;

  final _nuevaNota = TextEditingController();
  final _edicion = TextEditingController();
  final _scrollNotas = ScrollController();
  String? _editando;
  bool _recientesPrimero = true;
  /// Null: lo que eligió la última vez esta persona orientadora (OS10 · 2).
  bool? _datosAbiertos;

  /// 'todas' | 'equipo' | 'propias'.
  String _origen = 'todas';
  bool _enInactivas = false;
  final _abiertas = <String>{};

  @override
  void dispose() {
    _nuevaNota.dispose();
    _edicion.dispose();
    _scrollNotas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final todos = ref.watch(participantesProvider);
    final p = todos.valueOrNull?.where((x) => x.uid == widget.uid).firstOrNull;
    final movil = MediaQuery.sizeOf(context).width < 900;

    return Scaffold(
      backgroundColor: movil ? Colors.transparent : AppColors.backgroundChat,
      body: LayoutBuilder(builder: (context, constraints) {
        final estrecho = constraints.maxWidth < 900;
        final lado = margenCentrado(
            constraints.maxWidth, _contentWidth, estrecho ? 20 : 24);
        final volver = Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () =>
                context.canPop() ? context.pop() : context.go('/participantes'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Icon(Icons.arrow_back_ios_new,
                    size: 14, color: AppColors.jobSaved),
                Text('Volver a Seguimiento de participantes',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.jobSaved)),
              ],
            ),
          ),
        );

        if (p == null) {
          return ListView(
            padding: EdgeInsets.fromLTRB(lado, estrecho ? 12 : 28, lado, 40),
            children: [
              volver,
              const SizedBox(height: 40),
              Center(
                child: todos.isLoading
                    ? const CircularProgressIndicator(
                        color: AppColors.jobAccent)
                    : const Text(
                        'Este/a participante no está vinculado/a a tu equipo.',
                        style: TextStyle(
                            fontSize: 14, color: AppColors.jobTextMuted)),
              ),
            ],
          );
        }

        final notas = _Notas(
            participante: p,
            scroll: _scrollNotas,
            movil: estrecho,
            nuevaNota: _nuevaNota,
            edicion: _edicion,
            editando: _editando,
            recientesPrimero: _recientesPrimero,
            onOrden: (recientes) =>
                setState(() => _recientesPrimero = recientes),
            onGuardar: () => _guardarNota(p),
            onEditar: (n) => setState(() {
              _editando = n.id;
              _edicion.text = n.texto;
            }),
            onGuardarEdicion: (n) => _guardarEdicion(n),
            onCancelarEdicion: () => setState(() => _editando = null),
            onEliminar: (n) => _eliminarNota(n, movil: estrecho),
          );
        final derecha = _Oportunidades(
          participante: p,
          miUid: ref.watch(ambitoOrientadorProvider).valueOrNull?.uid,
          movil: estrecho,
          enInactivas: _enInactivas,
          origen: _origen,
          abiertas: _abiertas,
          onInactivas: (v) => setState(() => _enInactivas = v),
          onOrigen: (v) => setState(() => _origen = v),
          onAlternar: (id) => setState(() {
            if (!_abiertas.remove(id)) _abiertas.add(id);
          }),
        );

        final cabecera = _Cabecera(
          participante: p,
          movil: estrecho,
          datosAbiertos: _datosAbiertosAhora,
          onAlternarDatos: _alternarDatos,
          onCompartir: () => _compartir(p, estrecho),
          onEstado: (estado) => _cambiarEstado(p, estado),
        );

        if (estrecho) {
          return ListView(
            padding: EdgeInsets.fromLTRB(lado, 12, lado, 40),
            children: [
              volver,
              const SizedBox(height: 16),
              cabecera,
              const SizedBox(height: 16),
              notas,
              const SizedBox(height: 24),
              _DatosRegistro(
                participante: p,
                abiertos: _datosAbiertosAhora,
                onAlternar: _alternarDatos,
              ),
              const SizedBox(height: 24),
              derecha,
            ],
          );
        }

        // OS10 (27 oct): las notas quedan fijas arriba mientras se recorren
        // las oportunidades; los datos del registro van en la cabecera.
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(lado, 28, lado, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [volver, const SizedBox(height: 18), cabecera],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(lado, 0, lado, 40),
              sliver: SliverCrossAxisGroup(
                slivers: [
                  SliverConstrainedCrossAxis(
                    maxExtent: 330 + 24,
                    // Como position: sticky con top: 24 (OS10 · 3): en reposo
                    // a 18 de la cabecera y fijas a 24 del borde. scrollOffset
                    // es cuánto ha pasado esta columna por arriba.
                    sliver: SliverLayoutBuilder(
                      builder: (context, columna) => PinnedHeaderSliver(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 24, right: 24),
                          child: Transform.translate(
                            offset: Offset(
                                0, columna.scrollOffset.clamp(0.0, 6.0) - 6),
                            child: notas,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.only(top: 18),
                    sliver: SliverToBoxAdapter(child: derecha),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  String get _claveDatos => 'fichaDatosAbiertos.${_uid ?? ''}';

  bool get _datosAbiertosAhora {
    if (_datosAbiertos case final abiertos?) return abiertos;
    try {
      return html.window.localStorage[_claveDatos] == '1';
    } catch (_) {
      return false; // Sin almacenamiento (p. ej. bloqueado): plegados.
    }
  }

  void _alternarDatos() {
    final abiertos = !_datosAbiertosAhora;
    try {
      html.window.localStorage[_claveDatos] = abiertos ? '1' : '0';
    } catch (_) {}
    setState(() => _datosAbiertos = abiertos);
  }

  String? get _uid => ref.read(ambitoOrientadorProvider).valueOrNull?.uid;

  Future<void> _guardarNota(Participante p) async {
    final texto = _nuevaNota.text.trim();
    final uid = _uid;
    if (texto.isEmpty || uid == null) return;
    _nuevaNota.clear();
    try {
      await ref
          .read(orientacionRepositoryProvider)
          .crearNota(uid, p.uid, texto);
    } catch (_) {
      _nuevaNota.text = texto;
      _aviso('No se ha podido guardar la nota. Inténtalo de nuevo.');
    }
  }

  Future<void> _guardarEdicion(NotaSeguimiento n) async {
    final texto = _edicion.text.trim();
    final uid = _uid;
    if (texto.isEmpty || uid == null) return;
    try {
      await ref
          .read(orientacionRepositoryProvider)
          .editarNota(uid, n.id, texto);
      // Se cierra al guardar: si falla, lo escrito sigue en el editor.
      if (mounted && _editando == n.id) setState(() => _editando = null);
    } catch (_) {
      _aviso('No se ha podido guardar la nota. Inténtalo de nuevo.');
    }
  }

  /// OS10c: «Nota eliminada.» con «Deshacer», el aviso oscuro de Mis
  /// oportunidades.
  Future<void> _eliminarNota(NotaSeguimiento n, {required bool movil}) async {
    final uid = _uid;
    if (uid == null) return;
    final repo = ref.read(orientacionRepositoryProvider);
    try {
      await repo.borrarNota(uid, n.id);
    } catch (_) {
      _aviso('No se ha podido eliminar la nota. Inténtalo de nuevo.');
      return;
    }
    if (!mounted) return;
    avisoConDeshacer(
      context,
      movil: movil,
      titulo: 'Nota eliminada',
      // En escritorio el Figma solo dice «Nota eliminada.».
      detalle: movil ? 'Puedes recuperarla durante unos segundos.' : '',
      onDeshacer: () => repo.restaurarNota(uid, n),
    );
  }

  Future<void> _cambiarEstado(Participante p, EstadoVinculacion estado) async {
    final yo = ref.read(ambitoOrientadorProvider).valueOrNull;
    if (yo == null) return;
    if (estado == EstadoVinculacion.desactivada &&
        await confirmarDesactivar(context, p) != true) {
      return;
    }
    try {
      await ref
          .read(orientacionRepositoryProvider)
          .cambiarEstado(p, estado, yo);
    } catch (_) {
      _aviso('No se ha podido guardar el cambio. Inténtalo de nuevo.');
    }
  }

  /// «Compartir oportunidad»: se elige qué registrar y el «Para» llega con
  /// este/a participante ya puesto.
  Future<void> _compartir(Participante p, bool movil) async {
    const titulo = '¿Qué quieres compartir?';
    final destino = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: movil ? null : const BoxConstraints(maxWidth: 480),
      builder: (_) =>
          const SelectorDeTipo(titulo: titulo, opciones: tiposParaRegistrar),
    );
    if (destino != null && mounted) context.push('$destino?para=${p.uid}');
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.participante,
    required this.movil,
    required this.datosAbiertos,
    required this.onAlternarDatos,
    required this.onCompartir,
    required this.onEstado,
  });

  final Participante participante;
  final bool movil;

  /// Solo en escritorio: en móvil los datos van en su propio bloque (MO10).
  final bool datosAbiertos;
  final VoidCallback onAlternarDatos;
  final VoidCallback onCompartir;
  final ValueChanged<EstadoVinculacion> onEstado;

  @override
  Widget build(BuildContext context) {
    final p = participante;
    final (etiqueta, fondo, color) = switch (p.estado) {
      EstadoVinculacion.activa => (
          'Vinculación activa',
          AppColors.jobSuccessBg,
          AppColors.jobSuccess
        ),
      EstadoVinculacion.pendiente => (
          'Pendiente de validar',
          AppColors.blueLight,
          AppColors.jobSaved
        ),
      EstadoVinculacion.desactivada => (
          'Desactivado/a',
          AppColors.grayExtraLight,
          AppColors.jobTextStrong
        ),
      EstadoVinculacion.rechazada => (
          'Rechazado/a',
          AppColors.jobErrorBg,
          AppColors.jobError
        ),
    };
    final linea = [
      p.email,
      nombreProyecto[p.proyecto] ?? '',
      p.ambitoNombre,
      if (p.estado == EstadoVinculacion.activa && p.vinculadaDesde != null)
        'Vinculada desde el ${fechaCorta(p.vinculadaDesde, conAnio: true)}',
    ].where((x) => x.isNotEmpty).join(' · ');

    final estado = Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          Text(etiqueta,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );

    final acciones = <Widget>[
      if (p.estado == EstadoVinculacion.activa) ...[
        _Boton(
          texto: 'Desactivar',
          icono: Icons.person_remove_outlined,
          relleno: false,
          color: AppColors.jobError,
          expandido: movil,
          onTap: () => onEstado(EstadoVinculacion.desactivada),
        ),
        _Boton(
          texto: 'Compartir oportunidad',
          icono: Icons.share_outlined,
          expandido: movil,
          onTap: onCompartir,
        ),
      ] else if (p.estado == EstadoVinculacion.pendiente) ...[
        _Boton(
          texto: 'Rechazar',
          icono: Icons.close,
          relleno: false,
          expandido: movil,
          onTap: () => onEstado(EstadoVinculacion.rechazada),
        ),
        _Boton(
          texto: 'Validar',
          icono: Icons.check,
          expandido: movil,
          onTap: () => onEstado(EstadoVinculacion.activa),
        ),
      ] else
        _Boton(
          texto: p.estado == EstadoVinculacion.rechazada
              ? 'Aceptar'
              : 'Volver a activar',
          icono: Icons.check,
          expandido: movil,
          onTap: () => onEstado(EstadoVinculacion.activa),
        ),
    ];

    final nombre = Text(p.nombreCompleto,
        style: TextStyle(
            fontSize: movil ? 20 : 24,
            fontWeight: FontWeight.w600,
            color: AppColors.black));
    final avatar = Container(
      width: movil ? 52 : 56,
      height: movil ? 52 : 56,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
          color: AppColors.blueLight, shape: BoxShape.circle),
      child: Text(p.iniciales,
          style: TextStyle(
              fontSize: movil ? 17 : 18,
              fontWeight: FontWeight.w600,
              color: AppColors.jobSaved)),
    );

    // OS10/OS10b: enlace bajo la línea de correo y centro; los datos se
    // despliegan dentro de la tarjeta, a todo el ancho.
    final enlaceDatos = Semantics(
      button: true,
      expanded: datosAbiertos,
      child: InkWell(
        onTap: onAlternarDatos,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Text(
                  datosAbiertos
                      ? 'Ocultar datos del registro'
                      : 'Ver datos del registro',
                  style: const TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobSaved)),
              Icon(datosAbiertos ? Icons.expand_less : Icons.expand_more,
                  size: 14, color: AppColors.jobSaved),
            ],
          ),
        ),
      ),
    );

    return Container(
      padding: movil
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: movil
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    avatar,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [nombre, estado],
                      ),
                    ),
                  ],
                ),
                Text(linea,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.jobTextMuted)),
                ...acciones.reversed,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                Row(
                  spacing: 16,
                  children: [
                    avatar,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [nombre, estado],
                          ),
                          Text(linea,
                              style: const TextStyle(
                                  fontSize: 13, color: AppColors.jobTextMuted)),
                          enlaceDatos,
                        ],
                      ),
                    ),
                    ...acciones,
                  ],
                ),
                if (datosAbiertos) _PanelDatos(participante: p),
              ],
            ),
    );
  }
}

/// Lo que indicó al darse de alta, en el orden del Figma: OS10b en escritorio
/// (cinco columnas) y MO10b en móvil, con el correo, que es largo, al final.
List<(String, String)> _datosDelRegistro(Participante p, {required bool movil}) {
  final edad = p.edad(DateTime.now());
  final n = p.nacimiento;
  final nacimiento = n == null
      ? ''
      : '${n.day.toString().padLeft(2, '0')}/${n.month.toString().padLeft(2, '0')}/${n.year}${edad == null ? '' : ' ($edad años)'}';
  final correo = ('Correo', p.email);
  final alta = ('Fecha de alta', fechaCorta(p.registradoEl, conAnio: true));
  return [
    ('Nombre', p.nombre),
    ('Apellidos', p.apellidos),
    if (!movil) correo,
    ('Fecha de nacimiento', nacimiento),
    if (!movil) alta,
    ('Proyecto', nombreProyecto[p.proyecto] ?? ''),
    ('Comunidad autónoma', p.place),
    (
      p.proyecto == 'impulsa_centros' ? 'Centro' : 'Municipio',
      {p.ambitoNombre, p.provincia}.where((x) => x.isNotEmpty).join(' · ')
    ),
    ('Situación actual', p.situacionTexto),
    ('Qué quiere conseguir', p.objetivoTexto),
    if (movil) ...[alta, correo],
  ].where((d) => d.$2.isNotEmpty).toList();
}

/// OS10b: datos del registro desplegados en la cabecera, en 5 columnas y 2
/// filas; en una tarjeta estrecha (ventana de menos de 1280 px), en 3.
class _PanelDatos extends StatelessWidget {
  const _PanelDatos({required this.participante});
  final Participante participante;

  @override
  Widget build(BuildContext context) {
    final datos = _datosDelRegistro(participante, movil: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const Divider(height: 1, thickness: 1, color: AppColors.grayExtraLight),
        const Text(
            'Datos del registro · Lo que indicó al darse de alta en YoüthAI.',
            style: TextStyle(
                fontSize: 13, height: 18 / 13, color: AppColors.jobTextMuted)),
        LayoutBuilder(builder: (context, c) {
          final columnas = c.maxWidth >= 1000 ? 5 : 3;
          final ancho = (c.maxWidth - 16 * (columnas - 1)) / columnas;
          return Wrap(
            spacing: 16,
            runSpacing: 14,
            children: [
              for (final d in datos)
                SizedBox(
                  width: ancho,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(d.$1,
                          style: const TextStyle(
                              fontSize: 12,
                              height: 16 / 12,
                              color: AppColors.jobTextMuted)),
                      Text(d.$2,
                          style: const TextStyle(
                              fontSize: 14,
                              height: 20 / 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black)),
                    ],
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

class _Boton extends StatelessWidget {
  const _Boton({
    required this.texto,
    required this.icono,
    required this.onTap,
    this.relleno = true,
    this.expandido = false,
    this.color = AppColors.jobAccent,
  });

  final String texto;
  final IconData icono;
  final VoidCallback onTap;
  final bool relleno;
  final bool expandido;

  /// Desactivar va en rojo (OS10).
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tinta = relleno ? Colors.white : color;
    return Material(
      color: relleno ? color : Colors.white,
      shape: StadiumBorder(
          side: relleno ? BorderSide.none : BorderSide(color: color)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              Icon(icono, size: 15, color: tinta),
              Text(texto,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: tinta)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloque blanco con título e icono (Notas, Datos del registro).
class _Bloque extends StatelessWidget {
  const _Bloque(
      {required this.icono,
      required this.titulo,
      required this.hijos,
      required this.movil,
      this.extra,
      this.colorIcono = AppColors.jobTextStrong});
  final IconData icono;
  final String titulo;
  final Widget? extra;
  final List<Widget> hijos;
  final bool movil;
  final Color colorIcono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: movil
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: movil ? 10 : 12,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(icono, size: 16, color: colorIcono),
              Expanded(
                child: Text(titulo,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black)),
              ),
              if (extra != null) extra!,
            ],
          ),
          ...hijos,
        ],
      ),
    );
  }
}

/// «Notas de seguimiento» (OS10): privadas, con orden y su propio scroll a
/// partir de unas tres notas y media.
class _Notas extends ConsumerWidget {
  const _Notas({
    required this.participante,
    required this.scroll,
    required this.movil,
    required this.nuevaNota,
    required this.edicion,
    required this.editando,
    required this.recientesPrimero,
    required this.onOrden,
    required this.onGuardar,
    required this.onEditar,
    required this.onGuardarEdicion,
    required this.onCancelarEdicion,
    required this.onEliminar,
  });

  final Participante participante;
  final ScrollController scroll;
  final bool movil;
  final TextEditingController nuevaNota;
  final TextEditingController edicion;
  final String? editando;
  final bool recientesPrimero;
  final ValueChanged<bool> onOrden;
  final VoidCallback onGuardar;
  final ValueChanged<NotaSeguimiento> onEditar;
  final ValueChanged<NotaSeguimiento> onGuardarEdicion;
  final VoidCallback onCancelarEdicion;
  final ValueChanged<NotaSeguimiento> onEliminar;

  /// ≈ 3 notas y media (nota del 23 oct).
  static const double _altoMaximo = 230;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notas = [...?ref.watch(notasProvider(participante.uid)).valueOrNull]
      ..sort((a, b) => recientesPrimero
          ? b.creadaEl.compareTo(a.creadaEl)
          : a.creadaEl.compareTo(b.creadaEl));
    final campo = OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.jobBorder));

    return _Bloque(
      icono: Icons.edit_outlined,
      titulo: 'Notas de seguimiento',
      movil: movil,
      extra: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.grayLight),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(Icons.lock_outline, size: 12, color: AppColors.jobTextMuted),
            Text('Privado',
                style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
          ],
        ),
      ),
      hijos: [
        Text(
            'Solo las ves tú. ${participante.nombre} y el resto del equipo no las ven.',
            style:
                const TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
        const Text('Nueva nota',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.black)),
        TextField(
          controller: nuevaNota,
          minLines: 2,
          maxLines: 5,
          maxLength: 2000,
          style: const TextStyle(
              fontSize: 13, height: 20 / 13, color: AppColors.black),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Escribe una nota sobre ${participante.nombre}…',
            hintStyle: const TextStyle(
                fontSize: 13, height: 20 / 13, color: AppColors.jobTextMuted),
            contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            border: campo,
            enabledBorder: campo,
            focusedBorder: campo.copyWith(
                borderSide:
                    const BorderSide(color: AppColors.jobAccent, width: 1.5)),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: BotonContorno(
              texto: 'Guardar nota', onTap: onGuardar, grande: true),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.grayExtraLight),
        Row(
          children: [
            Expanded(
              child: Text(
                  '${notas.length} ${notas.length == 1 ? 'nota' : 'notas'}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.jobTextMuted)),
            ),
            PopupMenuButton<bool>(
              tooltip: 'Ordenar notas',
              color: Colors.white,
              position: PopupMenuPosition.under,
              onSelected: onOrden,
              itemBuilder: (_) => const [
                PopupMenuItem(value: true, child: Text('Más recientes')),
                PopupMenuItem(value: false, child: Text('Más antiguas')),
              ],
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.jobBorderMuted),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(recientesPrimero ? 'Más recientes' : 'Más antiguas',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobSharedText)),
                    const Icon(Icons.keyboard_arrow_down,
                        size: 14, color: AppColors.jobSharedText),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (notas.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: _altoMaximo),
            child: Scrollbar(
              controller: scroll,
              thumbVisibility: notas.length > 3,
              child: ListView.separated(
                controller: scroll,
                shrinkWrap: true,
                padding: const EdgeInsets.only(right: 8),
                itemCount: notas.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, i) {
                  final n = notas[i];
                  if (editando == n.id) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        TextField(
                          controller: edicion,
                          autofocus: true,
                          minLines: 2,
                          maxLines: 5,
                          maxLength: 2000,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.black),
                          decoration: InputDecoration(
                            counterText: '',
                            contentPadding: const EdgeInsets.all(12),
                            border: campo,
                            enabledBorder: campo,
                            focusedBorder: campo.copyWith(
                                borderSide: const BorderSide(
                                    color: AppColors.jobAccent, width: 1.5)),
                          ),
                        ),
                        Row(
                          spacing: 8,
                          children: [
                            BotonContorno(
                                texto: 'Guardar',
                                icono: Icons.check,
                                onTap: () => onGuardarEdicion(n)),
                            TextButton(
                                onPressed: onCancelarEdicion,
                                child: const Text('Cancelar')),
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(fechaCorta(n.creadaEl, conAnio: true),
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.jobTextMuted)),
                            Text(n.texto,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black)),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Opciones de la nota',
                        color: Colors.white,
                        position: PopupMenuPosition.under,
                        // OS10b: 200 de ancho, alineado a la derecha del botón.
                        offset: const Offset(32 - 200, 2),
                        constraints: const BoxConstraints.tightFor(width: 200),
                        menuPadding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                        elevation: 8,
                        shadowColor: const Color(0x2E0F1721),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                                color: AppColors.grayExtraLight)),
                        onSelected: (accion) =>
                            accion == 'editar' ? onEditar(n) : onEliminar(n),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'editar',
                              height: 34,
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text('Editar nota',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black))),
                          PopupMenuItem(
                            value: 'eliminar',
                            height: 34,
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text('Eliminar nota',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.jobError)),
                          ),
                        ],
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.jobSurface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.more_horiz,
                              size: 16, color: AppColors.jobTextStrong),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// «Datos del registro» en móvil (MO10 plegado con resumen; MO10b
/// desplegado, en dos columnas). En escritorio van en la cabecera (OS10b).
class _DatosRegistro extends StatelessWidget {
  const _DatosRegistro({
    required this.participante,
    required this.abiertos,
    required this.onAlternar,
  });

  final Participante participante;
  final bool abiertos;
  final VoidCallback onAlternar;

  /// «Encontrar trabajo» → «Quiere encontrar trabajo».
  static String _quiere(String objetivo) {
    if (objetivo.isEmpty) return '';
    if (objetivo == 'No lo sé') return 'Aún no sabe qué quiere conseguir';
    return 'Quiere ${objetivo[0].toLowerCase()}${objetivo.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = participante;
    final resumen = [p.ambitoNombre, p.situacionTexto, _quiere(p.objetivoTexto)]
        .where((x) => x.isNotEmpty)
        .join(' · ');
    final datos = _datosDelRegistro(p, movil: true);

    Widget dato((String, String) d) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(d.$1,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.jobTextMuted)),
            Text(d.$2,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
          ],
        );

    return _Bloque(
      icono: Icons.person_outline,
      colorIcono: AppColors.jobSaved,
      titulo: 'Datos del registro',
      movil: true,
      hijos: [
        const Text('Lo que indicó al darse de alta en YoüthAI.',
            style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
        if (!abiertos && resumen.isNotEmpty)
          Text(resumen,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black)),
        if (abiertos)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              for (var i = 0; i < datos.length; i += 2)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(child: dato(datos[i])),
                    Expanded(
                        child: i + 1 < datos.length
                            ? dato(datos[i + 1])
                            : const SizedBox.shrink()),
                  ],
                ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: AppColors.jobSurface,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onAlternar,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Text(
                        abiertos
                            ? 'Ocultar datos del registro'
                            : 'Ver datos del registro',
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.jobTextStrong)),
                    Icon(abiertos ? Icons.expand_less : Icons.expand_more,
                        size: 16, color: AppColors.jobTextStrong),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.grayExtraLight),
        _AvisoPermiso(participante: p, movil: true),
      ],
    );
  }
}

/// Si el/la joven deja ver al equipo las oportunidades que crea. En
/// escritorio va en la columna de oportunidades (OS10 · 4); en móvil, en
/// «Datos del registro» (MO10).
class _AvisoPermiso extends StatelessWidget {
  const _AvisoPermiso({required this.participante, required this.movil});
  final Participante participante;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final p = participante;
    return Container(
      padding: movil
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: movil ? 10 : 8,
        children: [
          Icon(
              p.equipoVeOportunidades
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 16,
              color: AppColors.jobSaved),
          Expanded(
            child: Text(
              p.equipoVeOportunidades
                  ? '${p.nombre} deja que su equipo de orientación vea también las oportunidades que crea. Puede retirar el permiso cuando quiera.'
                  : '${p.nombre} no comparte con el equipo las oportunidades que crea: solo ves las que le habéis enviado.',
              style: const TextStyle(fontSize: 12, color: AppColors.jobInfoText),
            ),
          ),
        ],
      ),
    );
  }
}

/// «Oportunidades de Lucía» (OS10): lo mismo que ve ella, sin cambiar estados.
class _Oportunidades extends ConsumerWidget {
  const _Oportunidades({
    required this.participante,
    required this.miUid,
    required this.movil,
    required this.enInactivas,
    required this.origen,
    required this.abiertas,
    required this.onInactivas,
    required this.onOrigen,
    required this.onAlternar,
  });

  final Participante participante;
  final String? miUid;
  final bool movil;
  final bool enInactivas;
  final String origen;
  final Set<String> abiertas;
  final ValueChanged<bool> onInactivas;
  final ValueChanged<String> onOrigen;
  final ValueChanged<String> onAlternar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = participante;
    final titulo = Text('Oportunidades de ${p.nombre}',
        style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.black));

    // Desvinculado/a: el equipo deja de ver su actividad (OS11).
    if (p.estado != EstadoVinculacion.activa) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          titulo,
          Text(
              p.estado == EstadoVinculacion.pendiente
                  ? 'Valida la vinculación para ver sus oportunidades.'
                  : 'No ves su actividad mientras no esté activo/a.',
              style:
                  const TextStyle(fontSize: 13, color: AppColors.jobTextMuted)),
        ],
      );
    }

    final async = ref.watch(
        oportunidadesDeParticipanteProvider((p.uid, p.equipoVeOportunidades)));
    // OS10: Activas / Inactivas (Denegada o Descartada), como las ve el/la
    // joven. La lista de Participantes sigue contando solo las activas.
    final todas = async.valueOrNull ?? const <OportunidadDeParticipante>[];
    final activas = todas.where((o) => !o.oportunidad.inactiva).length;
    final enviadas = todas.where((o) => o.enviadaPorEquipo).length;
    final propias = todas.length - enviadas;
    final visibles = [
      for (final o in todas)
        if (o.oportunidad.inactiva == enInactivas &&
            (origen == 'todas' || (origen == 'equipo') == o.enviadaPorEquipo))
          o,
    ];

    final pestanas = movil
        ? Pestanas(movil: true, pestanas: [
            ('Activas ($activas)', !enInactivas, () => onInactivas(false)),
            (
              'Inactivas (${todas.length - activas})',
              enInactivas,
              () => onInactivas(true)
            ),
          ])
        : Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            _Pildora(
                'Activas ($activas)', !enInactivas, () => onInactivas(false)),
            _Pildora('Inactivas (${todas.length - activas})', enInactivas,
                () => onInactivas(true)),
          ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (movil) ...[titulo, pestanas] else
          Row(children: [Expanded(child: titulo), pestanas]),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(spacing: 8, children: [
            _Pildora('Todas', origen == 'todas', () => onOrigen('todas'),
                movil: movil),
            if (enviadas > 0 || p.equipoVeOportunidades)
              _Pildora('Enviadas por el equipo ($enviadas)', origen == 'equipo',
                  () => onOrigen('equipo'),
                  movil: movil),
            if (p.equipoVeOportunidades)
              _Pildora('Creadas por ${p.nombre} ($propias)',
                  origen == 'propias', () => onOrigen('propias'),
                  movil: movil),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            spacing: 8,
            children: [
              const Icon(Icons.lock_outline,
                  size: 14, color: AppColors.jobTextStrong),
              Expanded(
                child: Text(
                    'Ves lo mismo que ve ${p.nombre}. El estado solo puede cambiarlo ${p.nombre}.',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.jobTextStrong)),
              ),
            ],
          ),
        ),
        if (!movil) _AvisoPermiso(participante: p, movil: false),
        if (async.isLoading && !async.hasValue)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
                child: CircularProgressIndicator(color: AppColors.jobAccent)),
          )
        else if (visibles.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('No hay oportunidades en esta vista.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.jobTextMuted)),
          )
        else
          for (final o in visibles)
            _TarjetaSoloLectura(
              item: o,
              participante: p,
              miUid: miUid,
              movil: movil,
              expandida: abiertas.contains(o.oportunidad.id),
              onExpandir: () => onAlternar(o.oportunidad.id),
            ),
      ],
    );
  }
}

class _Pildora extends StatelessWidget {
  const _Pildora(this.texto, this.activa, this.onTap, {this.movil = false});
  final String texto;
  final bool activa;
  final VoidCallback onTap;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: activa,
      button: true,
      child: Material(
        // OS10 / MO10: sin elegir va en gris (más oscuro en móvil), no en blanco.
        color: activa
            ? AppColors.jobAccentSoft
            : (movil ? AppColors.jobArrowOff : AppColors.jobSurface),
        shape: StadiumBorder(
            side: BorderSide(
                color:
                    activa ? AppColors.jobAccent : AppColors.jobBorderMuted)),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(texto,
                style: TextStyle(
                    fontSize: movil ? 13 : 12,
                    fontWeight: activa ? FontWeight.w600 : FontWeight.w400,
                    color: activa
                        ? AppColors.jobAccentDark
                        : AppColors.jobTextMuted)),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de la ficha: el estado con candado, sin selector.
class _TarjetaSoloLectura extends StatelessWidget {
  const _TarjetaSoloLectura({
    required this.item,
    required this.participante,
    required this.miUid,
    required this.movil,
    required this.expandida,
    required this.onExpandir,
  });

  final OportunidadDeParticipante item;
  final Participante participante;
  final String? miUid;
  final bool movil;
  final bool expandida;
  final VoidCallback onExpandir;

  @override
  Widget build(BuildContext context) {
    final o = item.oportunidad;
    final meta = [o.entity, o.location].where((x) => x.isNotEmpty).join(' · ');
    final chips = chipsDeOportunidad(o, movil: movil);
    final quien = item.enviadaPor == miUid ? 'ti' : item.enviadaPorNombre;
    final marcador = item.enviadaPorEquipo
        ? _Marcador(
            icono: Icons.send_outlined,
            texto: 'Enviada por $quien · ${fechaCorta(item.enviadaEl)}',
            fondo: AppColors.jobAccentSoft,
            color: AppColors.jobAccentDark)
        : _Marcador(
            icono: Icons.person_outline,
            texto:
                'Creada por ${participante.nombre}${item.guardadaEl == null ? '' : ' · ${fechaCorta(item.guardadaEl)}'}',
            fondo: AppColors.blueLight,
            color: AppColors.jobSaved);
    final estado = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const Icon(Icons.lock_outline, size: 12, color: AppColors.jobTextMuted),
        PildoraEstado(o.status),
      ],
    );
    final toggle = o.hasDetail
        ? ToggleDetalles(expandida: expandida, onTap: onExpandir)
        : null;
    final info = [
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
      Align(alignment: Alignment.centerLeft, child: marcador),
    ];
    final detalle = expandida && o.hasDetail
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              const Divider(
                  height: 1, thickness: 1, color: AppColors.grayExtraLight),
              DetalleOportunidad(oportunidad: o, movil: movil),
              if (item.enviadaPorEquipo)
                Text(
                    'Enviada por $quien el ${fechaCorta(item.enviadaEl, conAnio: true)} · Estado actualizado por ${participante.nombre}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.jobTextMuted)),
            ],
          )
        : null;

    return Container(
      padding: movil
          ? const EdgeInsets.all(14)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: o.inactiva ? const Color(0xFFFBFBFC) : Colors.white,
        border: Border.all(
            color: expandida ? AppColors.jobAccent : AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(movil ? 12 : 10),
      ),
      child: movil
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Align(
                    alignment: Alignment.centerLeft,
                    child: badgeDeOportunidad(o, movil: true)),
                ...info,
                if (detalle != null) detalle,
                Row(children: [
                  const Expanded(
                    child: Text('Estado',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobTextMuted)),
                  ),
                  estado,
                ]),
                if (toggle != null)
                  Align(alignment: Alignment.centerLeft, child: toggle),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: 14,
                  children: [
                    // OS10: el tipo, a la izquierda; con «Personalizada» debajo,
                    // centrado. «Voluntariado» se sale 2 px en el Figma: aquí
                    // se encoge un pelo en vez de desbordar.
                    SizedBox(
                        width: 116,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment:
                                o.type == OpportunityType.personalizada
                                    ? Alignment.center
                                    : Alignment.centerLeft,
                            child: badgeDeOportunidad(o,
                                movil: false, ajustado: true))),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: info),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 6,
                      children: [estado, if (toggle != null) toggle],
                    ),
                  ],
                ),
                if (detalle != null)
                  Padding(
                      padding: const EdgeInsets.fromLTRB(48, 0, 16, 18),
                      child: detalle),
              ],
            ),
    );
  }
}

class _Marcador extends StatelessWidget {
  const _Marcador(
      {required this.icono,
      required this.texto,
      required this.fondo,
      required this.color});
  final IconData icono;
  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(icono, size: 12, color: color),
          Flexible(
            child: Text(texto,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ),
        ],
      ),
    );
  }
}
