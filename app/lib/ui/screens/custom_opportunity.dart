import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:app/ui/screens/compartir_participantes.dart';
import 'package:flutter/material.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Los tipos que ofrece el desplegable del frame 06. Son un dato descriptivo
/// de la oportunidad: el badge de la tarjeta sigue siendo "Personalizada",
/// como muestra la vista previa del propio diseño.
const List<String> tiposPersonalizada = [
  'Empleo',
  'Formación',
  'Beca',
  'Voluntariado',
  'Otra',
];

/// "06 · CREAR — Personalizada (formulario)" del Figma.
///
/// Dos columnas: el formulario a la izquierda y, a la derecha, un panel fijo de
/// 330 px con la vista previa en vivo de la tarjeta y un bloque de ayuda.
/// Alto de los campos del formulario en el Figma (06/M06): texto, "Tipo" y
/// fecha iguales. Sacado del contenido, el desplegable salía mucho más alto
/// que los campos de texto.
const double _altoCampo = 42;

/// Interlineado fijo del texto de los campos: con él, relleno + línea da
/// exactamente _altoCampo en web y en los tests.
const double _interlineado = 1.2;
const double _relleno = (_altoCampo - 14 * _interlineado) / 2;

class CustomOpportunityPage extends ConsumerStatefulWidget {
  const CustomOpportunityPage(
      {super.key, this.opportunityId, this.orientador = false, this.para});

  /// Si viene, el formulario edita esa oportunidad en vez de crear una nueva.
  final String? opportunityId;

  /// "OS05 · CREAR PERSONALIZADA — Guardar o compartir" (equipo de
  /// orientación): se guarda en «Guardadas» o se comparte ya.
  final bool orientador;

  /// Participante que llega ya puesto en el «Para» (desde su ficha).
  final String? para;

  bool get esEdicion => opportunityId != null;

  @override
  ConsumerState<CustomOpportunityPage> createState() =>
      _CustomOpportunityPageState();
}

class _CustomOpportunityPageState extends ConsumerState<CustomOpportunityPage> {
  static const double _contentWidth = 1100;
  static const double _sidePanelWidth = 330;

  final _formKey = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _organizacion = TextEditingController();
  final _ubicacion = TextEditingController();
  final _enlace = TextEditingController();
  final _descripcion = TextEditingController();

  // Filas del detalle que el formulario ya no pide ("Requisitos",
  // "Condiciones" de antes): al editar se conservan tal cual.
  List<Map<String, String>> _otrasFilas = const [];

  String _tipo = tiposPersonalizada.first;
  DateTime? _fechaLimite;
  bool _avisar = true;

  /// La fecha con la que se abrió la edición: si cambia, el aviso de plazo
  /// (01c) vuelve a salir aunque se hubiera cerrado.
  DateTime? _fechaOriginal;
  bool _guardando = false;

  /// En edición los campos se rellenan una sola vez, cuando llega el documento:
  /// si se repitiera en cada snapshot se borraría lo que se esté escribiendo.
  bool _precargado = false;

  @override
  void initState() {
    super.initState();
    // La vista previa es en vivo: cualquier tecla la repinta.
    for (final c in [_titulo, _organizacion, _ubicacion]) {
      c.addListener(_repintar);
    }
  }

  void _repintar() => setState(() {});

  void _precargar(List<SavedOpportunity> todas) {
    if (_precargado || !widget.esEdicion) return;
    final actual = todas.where((o) => o.id == widget.opportunityId).firstOrNull;
    if (actual == null) return;

    _precargado = true;
    _titulo.text = actual.title;
    _organizacion.text = actual.entity;
    _ubicacion.text = actual.location;
    _enlace.text = actual.link;
    String fila(String etiqueta) => actual.detailRows
        .where((r) => r.label == etiqueta)
        .map((r) => r.value)
        .join('\n');
    _descripcion.text = fila('Qué ofrece');
    _otrasFilas = [
      for (final r in actual.detailRows)
        if (r.label != 'Qué ofrece') {'label': r.label, 'value': r.value},
    ];
    if (tiposPersonalizada.contains(actual.customType)) {
      _tipo = actual.customType;
    }
    _fechaLimite = _fechaOriginal = actual.deadlineAt;
    _avisar = actual.remindBeforeDeadline;
  }

  @override
  void dispose() {
    for (final c in [_titulo, _organizacion, _ubicacion]) {
      c.removeListener(_repintar);
    }
    for (final c in [
      _titulo,
      _organizacion,
      _ubicacion,
      _enlace,
      _descripcion,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _volver() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.para != null
          ? '/participantes/${widget.para}'
          : widget.orientador
              ? '/orientacion'
              : '/oportunidades');
    }
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fechaLimite ?? hoy,
      firstDate: hoy,
      lastDate: DateTime(hoy.year + 5),
      locale: const Locale('es'),
      helpText: 'Fecha límite de inscripción',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (elegida != null) setState(() => _fechaLimite = elegida);
  }

  /// "Inscripción hasta el 30 sep": día y mes abreviado, sin año, como el chip
  /// ámbar del diseño.
  String get _chipFecha {
    final fecha = _fechaLimite;
    if (fecha == null) return '';
    return 'Inscripción hasta el ${JobOffer.formatDayMonth(fecha)}';
  }

  Map<String, dynamic> _datos() {
    final descripcion = _descripcion.text.trim();
    final enlace = _enlace.text.trim();

    return {
      'source': 'manual',
      'type': 'personalizada',
      'customType': _tipo,
      'title': _titulo.text.trim(),
      'entity': _organizacion.text.trim(),
      'location': _ubicacion.text.trim(),
      'contextLabel': 'Guardado el ${JobOffer.formatShortDate(DateTime.now())}',
      'decisionChips': const <String>[],
      'deadlineChip': _chipFecha,
      'deadlineAt': _fechaLimite?.toIso8601String() ?? '',
      'remindBeforeDeadline': _fechaLimite != null && _avisar,
      if (!widget.esEdicion || _fechaLimite != _fechaOriginal)
        'deadlineReminderDismissed': false,
      'detailRows': [
        if (descripcion.isNotEmpty)
          {'label': 'Qué ofrece', 'value': descripcion},
        ..._otrasFilas,
      ],
      'links': [
        if (enlace.isNotEmpty) {'label': 'Ver la oferta', 'url': enlace},
      ],
      'footer': 'Oportunidad personalizada creada por ti',
      'link': enlace,
      if (!widget.esEdicion) 'status': 'sin_solicitar',
      if (!widget.esEdicion) 'isNew': false,
    };
  }

  /// OS05: compartir sin guardar. A los participantes les llega sin lo que es
  /// de quien la crea («Guardado el…», «creada por ti»).
  Future<void> _compartir() async {
    if (!_formKey.currentState!.validate()) return;
    // Lo que es de quien la crea («Guardado el…», estado) lo descarta el
    // servidor (sanearOportunidad).
    final datos = _datos();
    final compartida = await compartirConParticipantes(
      context,
      ref,
      oportunidad: SavedOpportunity.fromMap(datos, 'nueva'),
      datos: datos,
      preseleccion: {if (widget.para != null) widget.para!},
    );
    if (compartida && mounted) _volver();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate() || _guardando) return;

    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      _aviso('Inicia sesión para guardar tus oportunidades.');
      return;
    }

    setState(() => _guardando = true);
    try {
      final datos = _datos();
      final repo = ref.read(savedOpportunityRepositoryProvider);
      if (widget.esEdicion) {
        await repo.updateCustom(uid, widget.opportunityId!, datos);
      } else {
        await repo.createCustom(uid, datos);
      }

      if (!mounted) return;
      _volver();
    } catch (_) {
      if (mounted) {
        _aviso('No se ha podido guardar la oportunidad. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _aviso(String mensaje) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.esEdicion) {
      _precargar(ref.watch(savedOpportunitiesProvider).valueOrNull ?? const []);
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundChat,
      // A toda la pantalla, con el contenido centrado por el margen: el scroll
      // funciona también en los laterales (margenCentrado).
      body: LayoutBuilder(
        builder: (context, pantalla) => SizedBox.expand(
          child: ListView(
            padding: EdgeInsets.symmetric(
                horizontal:
                    margenCentrado(pantalla.maxWidth, _contentWidth, 24),
                vertical: 28),
            children: [
              _EnlaceVolver(
                  onTap: _volver,
                  orientador: widget.orientador,
                  participante: widget.para != null),
              const SizedBox(height: 18),
              _Titulo(edicion: widget.esEdicion, orientador: widget.orientador),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  // M06: en móvil el aviso va primero, luego el formulario, la
                  // vista previa y, al final y a lo ancho, los dos botones.
                  if (constraints.maxWidth < 700) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: [
                        _queGuardar(),
                        _formulario(conAcciones: false),
                        _vistaPreviaPanel(),
                        _acciones(expandido: true),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _formulario(conAcciones: true)),
                      const SizedBox(width: 24),
                      SizedBox(
                        width: _sidePanelWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: [_vistaPreviaPanel(), _queGuardar()],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formulario({required bool conAcciones}) {
    return Container(
      // M06: 12 en móvil; con 24 los campos quedaban estrechos y el texto
      // largo partía en más líneas que en el diseño.
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 760 ? 12 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Los campos marcados con * son obligatorios.',
              style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Título de la oportunidad *',
              child: _entrada(
                controller: _titulo,
                hint: 'Beca Erasmus+ de prácticas en Portugal',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Pon un título para reconocerla luego.'
                    : null,
              ),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Tipo de oportunidad *',
              ayuda: 'Empleo · Formación · Beca · Voluntariado · Otra',
              child: _desplegableTipo(),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Organización, centro, entidad u ofertante *',
              child: _entrada(
                controller: _organizacion,
                hint:
                    'SEPIE — Servicio Español para la Internacionalización de la Educación',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Di quién ofrece esta oportunidad.'
                    : null,
              ),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Ubicación',
              ayuda: 'Escribe “Online” si no es presencial.',
              child: _entrada(controller: _ubicacion, hint: 'Lisboa, Portugal'),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Enlace a la oferta',
              ayuda:
                  'Pega la dirección completa. Podrás abrirla luego desde la tarjeta.',
              child: _entrada(
                controller: _enlace,
                hint: 'https://www.sepie.es/convocatorias/practicas-portugal',
                keyboardType: TextInputType.url,
                validator: _validarEnlace,
              ),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Fecha límite de inscripción',
              ayuda: widget.orientador
                  ? 'Si la indicas, avisaremos a los participantes antes de que se cierre.'
                  : 'Si la indicas, te avisaremos antes de que se cierre el plazo.',
              child: _selectorFecha(),
            ),
            const SizedBox(height: 18),
            _Campo(
              etiqueta: 'Descripción o notas',
              child: _entrada(
                controller: _descripcion,
                hint:
                    'Prácticas de 3 meses en empresas portuguesas. Incluye ayuda de '
                    'viaje y alojamiento.',
                maxLines: 4,
              ),
            ),
            const SizedBox(height: 18),
            _checkboxRecordatorio(),
            if (conAcciones) ...[
              const SizedBox(height: 24),
              _acciones(),
            ],
          ],
        ),
      ),
    );
  }

  /// Un enlace mal escrito no debe guardarse en silencio: luego la tarjeta
  /// ofrecería un "Ver la oferta" que no lleva a ninguna parte.
  String? _validarEnlace(String? value) {
    final texto = (value ?? '').trim();
    if (texto.isEmpty) return null;
    final uri = Uri.tryParse(texto);
    final valido = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        (uri.host.contains('.'));
    return valido
        ? null
        : 'Escribe la dirección completa, empezando por https://';
  }

  Widget _entrada({
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    final unaLinea = maxLines == 1;
    // En web de escritorio la densidad adaptativa es "compacta" y le quitaba
    // ~8 px a cada campo de texto (33 px frente a los 42 de "Tipo" y la
    // fecha). Con la estándar miden lo mismo en web, en móvil y en los tests.
    return Theme(
      data: Theme.of(context).copyWith(visualDensity: VisualDensity.standard),
      child: TextFormField(
        controller: controller,
        validator: validator,
        // M06: los campos de una línea crecen con el texto en vez de desplazarlo
        // (un título u organización larga se leía cortada por el principio).
        // "Siguiente" sigue pasando al campo de abajo: no mete saltos de línea.
        keyboardType: keyboardType ?? (unaLinea ? TextInputType.text : null),
        textAlignVertical: unaLinea ? TextAlignVertical.center : null,
        textInputAction: unaLinea ? TextInputAction.next : null,
        maxLines: unaLinea ? null : maxLines,
        // La descripción es un área de 4 líneas desde el principio (06), no un
        // campo de una que crece al escribir.
        minLines: unaLinea ? 1 : maxLines,
        style: const TextStyle(
            fontSize: 14, height: _interlineado, color: AppColors.black),
        decoration: _decoracion(hint),
      ),
    );
  }

  InputDecoration _decoracion(String hint) {
    OutlineInputBorder borde(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color),
        );

    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      hintText: hint,
      // Una línea: con dos, un campo vacío salía más alto que los demás.
      hintMaxLines: 1,
      hintStyle: const TextStyle(
          fontSize: 14, height: _interlineado, color: AppColors.grayForte),
      // Una línea mide justo _altoCampo; con más líneas, el campo crece.
      contentPadding: const EdgeInsets.fromLTRB(14, _relleno, 12, _relleno),
      border: borde(AppColors.jobBorder),
      enabledBorder: borde(AppColors.jobBorder),
      focusedBorder: borde(AppColors.jobAccent),
      errorBorder: borde(AppColors.jobError),
      focusedErrorBorder: borde(AppColors.jobError),
      errorStyle: const TextStyle(fontSize: 12, color: AppColors.jobError),
    );
  }

  Widget _desplegableTipo() => _desplegable(
        valor: _tipo,
        opciones: tiposPersonalizada,
        onChanged: (v) => setState(() => _tipo = v),
      );

  /// Desplegable del formulario, del mismo alto que los campos de texto. La
  /// opción vacía se lee "Sin indicar".
  Widget _desplegable({
    required String valor,
    required List<String> opciones,
    required ValueChanged<String> onChanged,
  }) {
    return Desplegable<String>(
      valor: valor,
      opciones: [for (final o in opciones) (o, o.isEmpty ? 'Sin indicar' : o)],
      onChanged: onChanged,
      // Mismo alto que los campos de texto; con el menú abierto, el borde
      // naranja del campo enfocado.
      builder: (context, abierto, etiqueta) => Container(
        height: _altoCampo,
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
              color: abierto ? AppColors.jobAccent : AppColors.jobBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                etiqueta,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium!.merge(
                    const TextStyle(fontSize: 14, color: AppColors.black)),
              ),
            ),
            Icon(abierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 16),
          ],
        ),
      ),
    );
  }

  Widget _selectorFecha() {
    final fecha = _fechaLimite;
    return InkWell(
      onTap: _elegirFecha,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: _altoCampo,
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.jobBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                fecha == null
                    ? 'DD / MM / AAAA'
                    : '${_dosDigitos(fecha.day)} / ${_dosDigitos(fecha.month)} / ${fecha.year}',
                style: TextStyle(
                  fontSize: 14,
                  color: fecha == null ? AppColors.grayForte : AppColors.black,
                ),
              ),
            ),
            if (fecha != null)
              InkWell(
                onTap: () => setState(() => _fechaLimite = null),
                child: const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.close,
                      size: 14, color: AppColors.jobTextMuted),
                ),
              ),
            const Icon(Icons.calendar_today_outlined,
                size: 16, color: AppColors.jobTextMuted),
          ],
        ),
      ),
    );
  }

  static String _dosDigitos(int n) => n.toString().padLeft(2, '0');

  Widget _checkboxRecordatorio() {
    // Sin fecha límite no hay nada de lo que avisar: la casilla se apaga en vez
    // de prometer un aviso que nunca llegaría.
    final activo = _fechaLimite != null;
    return Opacity(
      opacity: activo ? 1 : 0.5,
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: activo && _avisar,
              onChanged:
                  activo ? (v) => setState(() => _avisar = v ?? false) : null,
              activeColor: AppColors.jobAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              widget.orientador
                  ? 'Avisar a los participantes 7 días antes de que acabe el plazo'
                  : 'Avísame 7 días antes de la fecha límite',
              style: const TextStyle(fontSize: 13, color: AppColors.black),
            ),
          ),
        ],
      ),
    );
  }

  Widget _acciones({bool expandido = false}) {
    final botones = [
      if (widget.orientador) ...[
        _BotonIcono(
          texto: 'Compartir con participante/s',
          icono: Icons.share_outlined,
          relleno: true,
          expandido: expandido,
          onTap: _compartir,
        ),
        _BotonIcono(
          texto: 'Guardar oportunidad',
          icono: Icons.bookmark_border,
          relleno: false,
          expandido: expandido,
          cargando: _guardando,
          onTap: _guardar,
        ),
      ] else
        InkWell(
          onTap: _guardando ? null : _guardar,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
            alignment: expandido ? Alignment.center : null,
            decoration: BoxDecoration(
              color: AppColors.jobAccent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: _guardando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    widget.esEdicion
                        ? 'Guardar cambios'
                        : 'Guardar oportunidad',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      InkWell(
        onTap: _volver,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          alignment: expandido ? Alignment.center : null,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.jobBorder),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.jobTextMuted,
            ),
          ),
        ),
      ),
    ];

    if (expandido) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: botones,
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: botones,
    );
  }

  Widget _vistaPreviaPanel() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.jobCardMuted,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.orientador
                ? 'Así la verán tus participantes'
                : 'Así se verá en tu lista',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          _VistaPrevia(
            tipo: _tipo,
            titulo: _titulo.text.trim(),
            organizacion: _organizacion.text.trim(),
            ubicacion: _ubicacion.text.trim(),
            chipFecha: _chipFecha,
          ),
        ],
      ),
    );
  }

  Widget _queGuardar() {
    final (titulo, texto) = widget.orientador
        ? (
            '¿Qué tiene sentido crear aquí?',
            'Convocatorias del centro, becas municipales, charlas, prácticas '
                'que te pase una empresa… Si la guardas, la encontrarás en '
                '«Guardadas» para enviarla cuando quieras.'
          )
        : (
            '¿Qué puedes guardar aquí?',
            'Formaciones, becas y ayudas al estudio, voluntariados, ofertas de '
                'empleo encontradas en otras plataformas o cualquier enlace que '
                'encuentres tú.'
          );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontSize: 13,
              height: 1.538,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            texto,
            style: const TextStyle(
                fontSize: 12, height: 1.5, color: AppColors.jobInfoText),
          ),
        ],
      ),
    );
  }
}

class _EnlaceVolver extends StatelessWidget {
  const _EnlaceVolver(
      {required this.onTap,
      this.orientador = false,
      this.participante = false});
  final VoidCallback onTap;
  final bool orientador;

  /// Se llegó desde la ficha de un/a participante: «Volver» lleva allí.
  final bool participante;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.arrow_back_ios_new,
                size: 14, color: AppColors.jobLink),
            const SizedBox(width: 4),
            Text(
              participante
                  ? 'Volver al participante'
                  : orientador
                      ? 'Volver a Oportunidades'
                      : 'Volver a Mis oportunidades',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.jobLink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo({required this.edicion, this.orientador = false});
  final bool edicion;
  final bool orientador;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          edicion ? 'Editar oportunidad' : 'Crear oportunidad personalizada',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 700,
          child: Text(
            edicion
                ? 'Cambia lo que quieras de tu copia guardada. La oferta original no se '
                    'modifica.'
                : orientador
                    ? 'Para convocatorias del centro, becas o cualquier cosa que no '
                        'esté en el buscador. Puedes guardarla para más adelante o '
                        'compartirla ya con tus participantes.'
                    : 'Para becas, voluntariados o cualquier oferta que no esté en nuestro '
                        'buscador.',
            style: const TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
          ),
        ),
      ],
    );
  }
}

class _Campo extends StatelessWidget {
  const _Campo({required this.etiqueta, required this.child, this.ayuda});

  final String etiqueta;
  final Widget child;
  final String? ayuda;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (ayuda != null) ...[
          const SizedBox(height: 6),
          Text(
            ayuda!,
            style: const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
          ),
        ],
      ],
    );
  }
}

/// La tarjeta tal y como quedará en Mis oportunidades, con lo que se lleve
/// escrito. Los huecos se rellenan con el ejemplo del diseño en gris para que
/// la vista previa nunca aparezca vacía.
class _VistaPrevia extends StatelessWidget {
  const _VistaPrevia({
    required this.tipo,
    required this.titulo,
    required this.organizacion,
    required this.ubicacion,
    required this.chipFecha,
  });

  final String tipo;
  final String titulo;
  final String organizacion;
  final String ubicacion;
  final String chipFecha;

  @override
  Widget build(BuildContext context) {
    final sinTitulo = titulo.isEmpty;
    final contexto =
        [organizacion, ubicacion].where((p) => p.isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Nota del 23 oct: el tipo va en el badge y «Personalizada» al lado.
          badgeDeOportunidad(
            SavedOpportunity(
                id: '',
                type: OpportunityType.personalizada,
                title: '',
                customType: tipo),
            movil: true,
          ),
          const SizedBox(height: 8),
          Text(
            sinTitulo ? 'Beca Erasmus+ de prácticas en Portugal' : titulo,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: sinTitulo ? AppColors.grayLight : AppColors.black,
            ),
          ),
          if (contexto.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              contexto,
              style:
                  const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
            ),
          ],
          if (chipFecha.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.jobDeadlineBg,
                    border: Border.all(color: AppColors.jobDeadlineBorder),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    chipFecha,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobDeadlineText,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// «Compartir con participante/s» (relleno) y «Guardar oportunidad»
/// (contorno) del formulario del equipo (OS05).
class _BotonIcono extends StatelessWidget {
  const _BotonIcono({
    required this.texto,
    required this.icono,
    required this.relleno,
    required this.onTap,
    this.expandido = false,
    this.cargando = false,
  });

  final String texto;
  final IconData icono;
  final bool relleno;
  final VoidCallback onTap;
  final bool expandido;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    final color = relleno ? Colors.white : AppColors.jobAccent;
    return Material(
      color: relleno ? AppColors.jobAccent : Colors.white,
      shape: StadiumBorder(
          side: relleno
              ? BorderSide.none
              : const BorderSide(color: AppColors.jobAccent)),
      child: InkWell(
        onTap: cargando ? null : onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              cargando
                  ? SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: color))
                  : Icon(icono, size: 16, color: color),
              Text(texto,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
