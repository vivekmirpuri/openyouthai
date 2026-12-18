import 'package:app/constants/proyectos.dart';
import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Lo que se manda de una oportunidad guardada: sus datos de tarjeta, sin lo
/// que es de quien la guardó (orden, estado, avisos, «Guardado el…»).
Map<String, dynamic> datosParaCompartir(SavedOpportunity o) => {
      ...o.toMap(),
      // El id de la guardada es el de la oferta: así se junta con la del joven.
      if (o.type == OpportunityType.empleo) ...{
        'source': 'infojobs',
        'offerId': o.id,
      },
    };

/// "OS06–OS08 · COMPARTIR CON PARTICIPANTES": diálogo en escritorio y hoja en
/// móvil. Al compartir avisa con «Oportunidad compartida con N participantes»
/// y «Ver en Enviadas». Devuelve true si se compartió.
///
/// [detalle]: lo que falta de la oferta (funciones, requisitos… de InfoJobs).
/// El diálogo se abre sin esperarlo y se añade al enviar, si llega a tiempo.
Future<bool> compartirConParticipantes(
  BuildContext context,
  WidgetRef ref, {
  required SavedOpportunity oportunidad,
  required Map<String, dynamic> datos,
  Future<Map<String, dynamic>>? detalle,
  String? grupo,
  Set<String> yaEnviadaA = const {},
  Set<String> preseleccion = const {},
}) async {
  final movil = MediaQuery.sizeOf(context).width < 700;
  final hoja = _Compartir(
    oportunidad: oportunidad,
    datos: datos,
    detalle: detalle,
    grupo: grupo,
    yaEnviadaA: yaEnviadaA,
    preseleccion: preseleccion,
    movil: movil,
  );
  final nombres = movil
      ? await showModalBottomSheet<List<String>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          builder: (_) => hoja,
        )
      : await showDialog<List<String>>(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.all(24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580), child: hoja),
          ),
        );
  if (nombres == null || !context.mounted) return false;
  final router = GoRouter.of(context);
  avisoOscuro(
    context,
    movil: movil,
    exito: true,
    titulo:
        'Oportunidad compartida con ${nombres.length} ${nombres.length == 1 ? 'participante' : 'participantes'}',
    detalle: 'Enviada a ${listaDeNombres(nombres)}',
    accion: 'Ver en Enviadas',
    onAccion: () => router.go('/orientacion?tab=enviadas'),
    duracion: const Duration(seconds: 6),
  );
  return true;
}

class _Compartir extends ConsumerStatefulWidget {
  const _Compartir({
    required this.oportunidad,
    required this.datos,
    required this.detalle,
    required this.grupo,
    required this.yaEnviadaA,
    required this.preseleccion,
    required this.movil,
  });

  final SavedOpportunity oportunidad;
  final Map<String, dynamic> datos;
  final Future<Map<String, dynamic>>? detalle;
  final String? grupo;
  final Set<String> yaEnviadaA;
  final Set<String> preseleccion;
  final bool movil;

  @override
  ConsumerState<_Compartir> createState() => _CompartirState();
}

class _CompartirState extends ConsumerState<_Compartir> {
  final _para = TextEditingController();
  final _foco = FocusNode();
  final _mensaje = TextEditingController();
  late final List<String> _elegidos = [...widget.preseleccion];
  int _resaltado = 0;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _para.addListener(() => setState(() => _resaltado = 0));
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _para.dispose();
    _foco.dispose();
    _mensaje.dispose();
    super.dispose();
  }

  /// Los vinculados/as activos/as del equipo, sin quienes ya la tienen.
  List<Participante> get _disponibles => [
        for (final p in ref.watch(participantesProvider).valueOrNull ??
            const <Participante>[])
          if (p.estado == EstadoVinculacion.activa &&
              !widget.yaEnviadaA.contains(p.uid))
            p,
      ]..sort((a, b) => a.nombreCompleto.compareTo(b.nombreCompleto));

  /// Como el «Para» de Outlook: nombre, apellidos o correo, sin tildes.
  List<Participante> _coincidencias(List<Participante> todos) {
    final q = sinTildes(_para.text.trim());
    return [
      for (final p in todos)
        if (!_elegidos.contains(p.uid) &&
            (q.isEmpty ||
                sinTildes(p.nombreCompleto).contains(q) ||
                sinTildes(p.email).contains(q)))
          p,
    ];
  }

  void _anadir(Participante p) => setState(() {
        if (!_elegidos.contains(p.uid)) _elegidos.add(p.uid);
        _para.clear();
        _foco.requestFocus();
      });

  KeyEventResult _tecla(KeyEvent evento, List<Participante> lista) {
    if (evento is! KeyDownEvent && evento is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final tecla = evento.logicalKey;
    if (tecla == LogicalKeyboardKey.arrowDown && lista.isNotEmpty) {
      setState(() => _resaltado = (_resaltado + 1) % lista.length);
      return KeyEventResult.handled;
    }
    if (tecla == LogicalKeyboardKey.arrowUp && lista.isNotEmpty) {
      setState(
          () => _resaltado = (_resaltado - 1 + lista.length) % lista.length);
      return KeyEventResult.handled;
    }
    if (tecla == LogicalKeyboardKey.enter && lista.isNotEmpty) {
      _anadir(lista[_resaltado.clamp(0, lista.length - 1)]);
      return KeyEventResult.handled;
    }
    // Borrar con el campo vacío quita el último elegido, como en Outlook.
    if (tecla == LogicalKeyboardKey.backspace &&
        _para.text.isEmpty &&
        _elegidos.isNotEmpty) {
      setState(() => _elegidos.removeLast());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _compartir(List<Participante> todos) async {
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      // InfoJobs a veces tarda: sin su detalle se comparte lo del buscador.
      var extra = const <String, dynamic>{};
      try {
        extra = await widget.detalle?.timeout(const Duration(seconds: 8)) ??
            extra;
      } catch (_) {}
      final resultado = await ref.read(orientacionRepositoryProvider).compartir(
            oportunidad: {...widget.datos, ...extra},
            destinatarios: _elegidos,
            grupo: widget.grupo,
            mensaje: _mensaje.text.trim(),
          );
      if (!mounted) return;
      // Todas las personas elegidas ya la tenían: no se ha enviado nada.
      if (resultado.enviados == 0) {
        setState(() {
          _enviando = false;
          _error = 'Las personas que has elegido ya tenían esta oportunidad.';
        });
        return;
      }
      final porUid = {for (final p in todos) p.uid: p.nombreCorto};
      Navigator.of(context).pop(resultado.nombres.isNotEmpty
          ? resultado.nombres
          : [for (final uid in _elegidos) porUid[uid] ?? '']);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        // El límite diario o una vinculación ya no activa llegan con su
        // mensaje; lo demás es de red.
        _error = e is FirebaseFunctionsException &&
                !['internal', 'unavailable', 'deadline-exceeded', 'unknown']
                    .contains(e.code) &&
                (e.message ?? '').isNotEmpty
            ? e.message
            : 'No se ha podido compartir. Revisa la conexión e inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Con un TextStyle suelto el botón pierde la fuente del tema.
    final boton = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);
    final todos = _disponibles;
    // ?para= de la ficha puede traer a alguien que ya no está disponible (no
    // activo/a o ya la tiene): fuera, para no contarle en «Compartir con N».
    if (ref.watch(participantesProvider).hasValue) {
      _elegidos.removeWhere((uid) => !todos.any((p) => p.uid == uid));
    }
    final porUid = {for (final p in todos) p.uid: p};
    final lista = _coincidencias(todos);
    final escribiendo = _para.text.trim().isNotEmpty;
    final movil = widget.movil;
    final yo = ref.watch(ambitoOrientadorProvider).valueOrNull;

    final cuerpo = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text('Compartir con participante/s',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black)),
                  Text(
                      'Aparecerá en su lista de Mis oportunidades y recibirán un aviso.',
                      style: TextStyle(
                          fontSize: 13, color: AppColors.jobTextMuted)),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Cerrar',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.jobSurface,
                minimumSize: const Size.square(32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.close, size: 18, color: AppColors.black),
            ),
          ],
        ),
        _Vista(widget.oportunidad, movil: movil),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            const Text('Para',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
            const Text(
                'Participantes vinculados/as a tu proyecto y centro/territorio. Escribe un nombre, apellido o correo para filtrar.',
                style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
            _CampoPara(
              controlador: _para,
              foco: _foco,
              elegidos: [
                for (final uid in _elegidos)
                  if (porUid[uid] != null) porUid[uid]!
              ],
              onQuitar: (uid) => setState(() => _elegidos.remove(uid)),
              onTecla: (e) => _tecla(e, lista),
            ),
            if (_foco.hasFocus || escribiendo)
              _Lista(
                lista: lista,
                consulta: _para.text.trim(),
                cabecera: escribiendo
                    ? '${lista.length} ${lista.length == 1 ? 'coincidencia' : 'coincidencias'} con «${_para.text.trim()}»'
                    // «Impulsa Centros · A Coruña · 12 participantes» (OS06).
                    : [
                        nombreProyecto[yo?.proyecto] ?? '',
                        {
                          for (final p in todos)
                            if (p.provincia.isNotEmpty) p.provincia
                        }.join(', '),
                        '${todos.length} participantes',
                      ].where((x) => x.isNotEmpty).join(' · '),
                onAnadirTodos: escribiendo || lista.isEmpty
                    ? null
                    : () => setState(
                        () => _elegidos.addAll([for (final p in lista) p.uid])),
                total: lista.length,
                resaltado: _resaltado,
                movil: movil,
                onElegir: _anadir,
              ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            const Text('Mensaje para los participantes (opcional)',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black)),
            TextField(
              controller: _mensaje,
              minLines: 3,
              maxLines: 5,
              maxLength: 1000,
              style: const TextStyle(fontSize: 14, color: AppColors.black),
              decoration: InputDecoration(
                counterText: '',
                hintText:
                    'Por ejemplo: encaja con lo que hablamos el otro día.',
                hintStyle: const TextStyle(
                    fontSize: 14, color: AppColors.jobTextMuted),
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.jobBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.jobBorder)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.jobAccent, width: 1.5)),
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.blueLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            spacing: 10,
            children: [
              Icon(Icons.info_outline, size: 18, color: AppColors.jobSaved),
              Expanded(
                child: Text(
                  'Verán que se la has compartido tú. Cada participante indicará si la ha solicitado; tú verás su estado en Oportunidades.',
                  style: TextStyle(fontSize: 12, color: AppColors.jobInfoText),
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Text(_error!,
              style: const TextStyle(fontSize: 13, color: AppColors.jobError)),
        Row(
          spacing: 12,
          children: [
            Expanded(
              flex: movil ? 1 : 0,
              child: OutlinedButton(
                onPressed: _enviando ? null : () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  side: const BorderSide(color: AppColors.jobBorder),
                  shape: const StadiumBorder(),
                  foregroundColor: AppColors.black,
                  textStyle: boton,
                ),
                child: const Text('Cancelar'),
              ),
            ),
            if (!movil) const Spacer(),
            Expanded(
              flex: movil ? 1 : 0,
              child: FilledButton(
                onPressed: _elegidos.isEmpty || _enviando
                    ? null
                    : () => _compartir(todos),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.jobAccent,
                  disabledBackgroundColor:
                      AppColors.jobAccent.withValues(alpha: 0.45),
                  disabledForegroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  shape: const StadiumBorder(),
                  textStyle: boton,
                ),
                child: _enviando
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text(_elegidos.isEmpty
                        ? 'Compartir'
                        : 'Compartir con ${_elegidos.length}'),
              ),
            ),
          ],
        ),
      ],
    );

    if (!movil) {
      return SingleChildScrollView(
          padding: const EdgeInsets.all(28), child: cuerpo);
    }
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFC9CDD2),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            cuerpo,
          ],
        ),
      ),
    );
  }
}

/// La oportunidad que se comparte, en pequeño.
class _Vista extends StatelessWidget {
  const _Vista(this.o, {required this.movil});
  final SavedOpportunity o;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final meta = [o.entity, o.location].where((p) => p.isNotEmpty).join(' · ');
    final chips = chipsDeOportunidad(o, movil: movil);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8F9),
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 12,
        children: [
          badgeDeOportunidad(o, movil: true),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(o.title,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black)),
                if (meta.isNotEmpty)
                  Text(meta,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.jobTextMuted)),
                if (chips != null) chips,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «Para: [Lucía García ✕] [Diego Martínez ✕] escribe…» (OS07).
class _CampoPara extends StatelessWidget {
  const _CampoPara({
    required this.controlador,
    required this.foco,
    required this.elegidos,
    required this.onQuitar,
    required this.onTecla,
  });

  final TextEditingController controlador;
  final FocusNode foco;
  final List<Participante> elegidos;
  final ValueChanged<String> onQuitar;
  final KeyEventResult Function(KeyEvent) onTecla;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: foco.requestFocus,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
              color: foco.hasFocus ? AppColors.jobAccent : AppColors.jobBorder,
              width: foco.hasFocus ? 1.5 : 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Para:',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.jobTextStrong)),
            for (final p in elegidos)
              Container(
                padding: const EdgeInsets.fromLTRB(4, 3, 6, 3),
                decoration: BoxDecoration(
                  color: AppColors.blueLight,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    AvatarIniciales(p.iniciales, tamano: 9),
                    Text(p.nombreCorto,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobSaved)),
                    InkWell(
                      onTap: () => onQuitar(p.uid),
                      child: Semantics(
                        label: 'Quitar a ${p.nombreCorto}',
                        child: const Icon(Icons.close,
                            size: 14, color: AppColors.jobSaved),
                      ),
                    ),
                  ],
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 120, maxWidth: 360),
              child: IntrinsicWidth(
                child: Focus(
                  onKeyEvent: (_, evento) => onTecla(evento),
                  child: TextField(
                    controller: controlador,
                    focusNode: foco,
                    style:
                        const TextStyle(fontSize: 14, color: AppColors.black),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      hintText: elegidos.isEmpty
                          ? 'Escribe un nombre, apellido o correo…'
                          : null,
                      hintStyle: const TextStyle(
                          fontSize: 14, color: AppColors.jobTextMuted),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desplegable con los vinculados/as (OS06) o las coincidencias (OS07).
class _Lista extends StatelessWidget {
  const _Lista({
    required this.lista,
    required this.consulta,
    required this.cabecera,
    required this.onAnadirTodos,
    required this.total,
    required this.resaltado,
    required this.movil,
    required this.onElegir,
  });

  final List<Participante> lista;
  final String consulta;
  final String cabecera;
  final VoidCallback? onAnadirTodos;
  final int total;
  final int resaltado;
  final bool movil;
  final ValueChanged<Participante> onElegir;

  static const int _visibles = 5;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(cabecera,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.jobTextStrong)),
                ),
                if (onAnadirTodos != null)
                  InkWell(
                    onTap: onAnadirTodos,
                    child: Text('Añadir a los $total',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobSaved)),
                  ),
              ],
            ),
          ),
          if (lista.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Text(
                  'No hay participantes vinculados/as con ese nombre o correo.',
                  style:
                      TextStyle(fontSize: 13, color: AppColors.jobTextMuted)),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: lista.length,
              itemBuilder: (context, i) {
                final p = lista[i];
                final edad = p.edad(hoy);
                final datos = [
                  if (p.ambitoNombre.isNotEmpty) p.ambitoNombre,
                  if (edad != null) '$edad años',
                ].join(' · ');
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Material(
                    color: i == resaltado
                        ? AppColors.jobAccentSoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () => onElegir(p),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(
                          spacing: 12,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: AppColors.jobSurface,
                              child: Text(p.iniciales,
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.jobTextStrong)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Resaltado(p.nombreCompleto, consulta,
                                      estilo: const TextStyle(
                                          fontSize: 14,
                                          color: AppColors.black)),
                                  if (movil) ...[
                                    _Resaltado(p.email, consulta,
                                        estilo: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.jobTextMuted)),
                                    if (datos.isNotEmpty)
                                      Text(datos,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.jobTextMuted)),
                                  ] else
                                    _Resaltado(
                                        [p.email, if (datos.isNotEmpty) datos]
                                            .join(' · '),
                                        consulta,
                                        estilo: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.jobTextMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (lista.length > _visibles && consulta.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Text(
                  'Desplázate para ver los ${lista.length - _visibles} restantes',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.jobTextMuted)),
            )
          else if (consulta.isNotEmpty && !movil)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Text('↑ ↓ para moverte · Intro para añadir',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
            ),
        ],
      ),
    );
  }
}

/// Pone en negrita lo que coincide con lo escrito (sin tildes).
class _Resaltado extends StatelessWidget {
  const _Resaltado(this.texto, this.consulta, {required this.estilo});
  final String texto;
  final String consulta;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    final q = sinTildes(consulta);
    final i = q.isEmpty ? -1 : sinTildes(texto).indexOf(q);
    // sinTildes no cambia la longitud: los índices valen para el original.
    if (i < 0 || sinTildes(texto).length != texto.length) {
      return Text(texto, style: estilo);
    }
    return Text.rich(TextSpan(style: estilo, children: [
      TextSpan(text: texto.substring(0, i)),
      TextSpan(
          text: texto.substring(i, i + q.length),
          style: const TextStyle(fontWeight: FontWeight.w700)),
      TextSpan(text: texto.substring(i + q.length)),
    ]));
  }
}
