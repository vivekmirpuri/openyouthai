import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "08 · COMPARTIR con orientador/a" del Figma: modal en escritorio (08, 08d)
/// y hoja inferior en móvil (M08, M08d). Al compartir se cierra y sale el
/// aviso "Oportunidad compartida" (08c, M08c).
Future<void> compartirConOrientador(
    BuildContext context, SavedOpportunity oportunidad) async {
  final movil = MediaQuery.sizeOf(context).width < 700;
  final formulario =
      _FormularioCompartir(oportunidad: oportunidad, movil: movil);

  final correo = movil
      ? await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => formulario,
        )
      : await showDialog<String>(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.all(24),
            child: formulario,
          ),
        );

  if (correo == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(avisoCompartida(correo, movil: movil));
}

/// Arroba y dominio con punto: lo mismo que explica el aviso de 08d.
bool correoValido(String valor) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(valor.trim());

const _errorFormato =
    'El correo no tiene un formato válido. Revisa que incluya @ y un dominio, por ejemplo nombre@centro.es.';

class _FormularioCompartir extends ConsumerStatefulWidget {
  const _FormularioCompartir({required this.oportunidad, required this.movil});

  final SavedOpportunity oportunidad;
  final bool movil;

  @override
  ConsumerState<_FormularioCompartir> createState() =>
      _FormularioCompartirState();
}

class _FormularioCompartirState extends ConsumerState<_FormularioCompartir> {
  final _correo = TextEditingController();
  final _mensaje = TextEditingController();
  String? _error;
  bool _enviando = false;

  bool get _movil => widget.movil;

  @override
  void dispose() {
    _correo.dispose();
    _mensaje.dispose();
    super.dispose();
  }

  Future<void> _compartir() async {
    if (_enviando) return;
    final correo = _correo.text.trim();
    if (!correoValido(correo)) {
      setState(() => _error = _errorFormato);
      return;
    }

    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ref.read(savedOpportunityRepositoryProvider).shareWithOrientator(
            opportunityId: widget.oportunidad.id,
            email: correo,
            message: _mensaje.text,
          );
      if (mounted) Navigator.of(context).pop(correo);
    } on FirebaseFunctionsException catch (e) {
      // La función ya devuelve el texto para la persona (correo no registrado,
      // formato, sesión caducada); lo demás es un fallo de red o del servidor.
      final paraMostrar =
          {'not-found', 'invalid-argument', 'unauthenticated', 'resource-exhausted'}.contains(e.code);
      if (mounted) {
        setState(() => _error = paraMostrar && (e.message ?? '').isNotEmpty
            ? e.message
            : 'No hemos podido compartirla. Inténtalo de nuevo en un momento.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No hemos podido compartirla. Inténtalo de nuevo en un momento.');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contenido = <Widget>[
      _cabecera(),
      _Resumen(oportunidad: widget.oportunidad, movil: _movil),
      _campoCorreo(),
      _campoMensaje(),
      _acciones(),
    ];

    if (_movil) {
      // M08: hoja con asa, borde naranja arriba y esquinas de 24.
      return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.orange),
              left: BorderSide(color: AppColors.orange),
              right: BorderSide(color: AppColors.orange),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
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
                  ...contenido,
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 08: modal de 560 con sombra.
    return Container(
      width: 560,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x40000000), blurRadius: 36, offset: Offset(0, 12)),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: contenido,
        ),
      ),
    );
  }

  Widget _cabecera() {
    final titulo = Text(
      'Compartir con tu orientador/a',
      textAlign: _movil ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: _movil ? AppColors.orange : AppColors.black,
      ),
    );
    final subtitulo = Text(
      'Le llegará a su correo electrónico.',
      textAlign: _movil ? TextAlign.center : TextAlign.start,
      style: const TextStyle(fontSize: 13, color: AppColors.jobTextMuted),
    );

    if (_movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [titulo, subtitulo],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [titulo, subtitulo],
          ),
        ),
        Tooltip(
          message: 'Cerrar',
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.jobSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close, size: 16, color: AppColors.black),
            ),
          ),
        ),
      ],
    );
  }

  Widget _etiqueta(String texto) => Text(
        texto,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.black),
      );

  Widget _campoCorreo() {
    final conError = _error != null;
    final borde = conError
        ? const Color(0xFFB42318)
        : (_movil ? AppColors.jobBorderInput : AppColors.jobBorder);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        _etiqueta('Correo electrónico de tu orientador/a'),
        const Text(
          // Se puede compartir con cualquier correo; con el de alta en YoüthAI
          // la tarjeta enseña el nombre de la persona orientadora.
          'Si tu orientador/a está en YoüthAI, usa el correo con el que se dio de alta.',
          style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
        ),
        Container(
          padding: _movil
              ? const EdgeInsets.symmetric(horizontal: 12)
              : const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
                color: borde, width: conError ? (_movil ? 1.5 : 2) : 1),
            borderRadius: BorderRadius.circular(_movil ? 8 : 10),
          ),
          child: Row(
            spacing: _movil ? 8 : 10,
            children: [
              const Icon(Icons.mail_outline,
                  size: 18, color: AppColors.jobTextMuted),
              Expanded(
                child: TextField(
                  controller: _correo,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: const TextStyle(fontSize: 14, color: AppColors.black),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(vertical: _movil ? 11 : 12),
                    hintText: 'nombre@centro.es',
                    hintStyle: const TextStyle(
                        fontSize: 14, color: AppColors.jobBorderMuted),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (conError)
          Semantics(
            liveRegion: true,
            child: Container(
              padding: _movil
                  ? const EdgeInsets.all(10)
                  : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    _movil ? const Color(0xFFFDECEC) : const Color(0xFFFEF3F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const Icon(Icons.error_outline,
                      size: 18, color: Color(0xFFB42318)),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFB42318)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _campoMensaje() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        _etiqueta('Mensaje para tu orientador/a (opcional)'),
        TextField(
          controller: _mensaje,
          minLines: 2,
          maxLines: 5,
          maxLength: 1000,
          buildCounter: (_,
                  {required currentLength, required isFocused, maxLength}) =>
              null,
          style: TextStyle(fontSize: _movil ? 14 : 13, color: AppColors.black),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            contentPadding: _movil
                ? const EdgeInsets.fromLTRB(12, 11, 12, 20)
                : const EdgeInsets.fromLTRB(14, 12, 14, 34),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(_movil ? 8 : 10),
              borderSide: BorderSide(
                  color:
                      _movil ? AppColors.jobBorderInput : AppColors.jobBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(_movil ? 8 : 10),
              borderSide:
                  const BorderSide(color: AppColors.jobAccent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _acciones() {
    final compartir = _enviando
        ? const SizedBox(
            width: 18,
            height: 18,
            child:
                CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        : Text(
            'Compartir',
            style: TextStyle(
                fontSize: _movil ? 16 : 14,
                fontWeight: FontWeight.w600,
                color: Colors.white),
          );

    if (_movil) {
      // M08: dos botones del mismo ancho, gris y naranja, radio 12.
      return Row(
        spacing: 10,
        children: [
          Expanded(
            child: _Boton(
              onTap: _enviando ? null : () => Navigator.of(context).pop(),
              fondo: const Color(0xFFE0E3E6),
              radio: 12,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: const Text(
                'Cancelar',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.jobSharedText),
              ),
            ),
          ),
          Expanded(
            child: _Boton(
              onTap: _compartir,
              fondo: AppColors.jobAccent,
              radio: 12,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: compartir,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 12,
      children: [
        _Boton(
          onTap: _enviando ? null : () => Navigator.of(context).pop(),
          fondo: Colors.white,
          borde: AppColors.jobBorder,
          radio: 22,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          child: const Text(
            'Cancelar',
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.jobSharedText),
          ),
        ),
        _Boton(
          onTap: _compartir,
          fondo: AppColors.jobAccent,
          radio: 22,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
          child: compartir,
        ),
      ],
    );
  }
}

/// "Oportunidad seleccionada": lo que se va a compartir, para no equivocarse.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.oportunidad, required this.movil});

  final SavedOpportunity oportunidad;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final (fondo, color, icono) = colorDeTipo(oportunidad.type);
    final badge = Container(
      padding: movil
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
          : const EdgeInsets.fromLTRB(10, 5, 12, 5),
      decoration: BoxDecoration(
          color: fondo, borderRadius: BorderRadius.circular(movil ? 99 : 14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: movil ? 4 : 6,
        children: [
          Icon(icono, size: 14, color: color),
          Text(
            oportunidad.type.label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
    final linea = [oportunidad.entity, oportunidad.location]
        .where((p) => p.isNotEmpty)
        .join(' · ');
    final textos = <Widget>[
      Text(
        oportunidad.title,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.black),
      ),
      if (linea.isNotEmpty)
        Text(linea,
            style:
                const TextStyle(fontSize: 12, color: AppColors.jobTextMuted)),
    ];

    if (movil) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8F9),
          border: Border.all(color: AppColors.grayExtraLight),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [badge, ...textos],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.jobCardMuted,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 12,
        children: [
          badge,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                ...textos,
                if (oportunidad.decisionChips.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final chip in oportunidad.chips)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border:
                                  Border.all(color: AppColors.jobBorderSoft),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              chip,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.jobTextStrong,
                              ),
                            ),
                          ),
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
}

class _Boton extends StatelessWidget {
  const _Boton({
    required this.onTap,
    required this.fondo,
    required this.radio,
    required this.padding,
    required this.child,
    this.borde,
  });

  final VoidCallback? onTap;
  final Color fondo;
  final Color? borde;
  final double radio;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radio),
        side: borde == null ? BorderSide.none : BorderSide(color: borde!),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(radio)),
        child: Padding(
            padding: padding, child: Center(widthFactor: 1, child: child)),
      ),
    );
  }
}

/// "Oportunidad compartida · Se ha enviado a …" (08c escritorio, M08c móvil).
SnackBar avisoCompartida(String correo, {required bool movil}) {
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: AppColors.black,
    // Rubik es más ancha que la Open Sans del Figma: con 380 el correo
    // saltaba de línea.
    width: movil ? 350 : 400,
    padding: movil
        ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
        : const EdgeInsets.fromLTRB(18, 14, 14, 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    content: Row(
      spacing: 12,
      children: [
        const Icon(Icons.check_circle, size: 20, color: Color(0xFF22C55E)),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              const Text(
                'Oportunidad compartida',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
              Text(
                'Se ha enviado a $correo',
                style: TextStyle(
                  fontSize: movil ? 12 : 13,
                  color:
                      movil ? const Color(0xFFC9CDD2) : const Color(0xFFD1D5DB),
                ),
              ),
            ],
          ),
        ),
        // El ✕ pequeño del diseño: el de showCloseIcon es un botón de 48 px
        // que le quitaba sitio al texto.
        Builder(
          builder: (context) => InkResponse(
            onTap: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
            radius: 18,
            child: const Icon(Icons.close, size: 16, color: Colors.white, semanticLabel: 'Cerrar'),
          ),
        ),
      ],
    ),
  );
}
