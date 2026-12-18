import 'package:app/constants/colors.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/texto_con_separadores.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Piezas de las tarjetas y listas de oportunidades que comparten «Mis
/// oportunidades» (joven) y las pantallas del equipo de orientación (OS01–OS13).

/// "3 sep" o, con año, "3 sep 2026" (vacío sin fecha).
String fechaCorta(DateTime? fecha, {bool conAnio = false}) => fecha == null
    ? ''
    : (conAnio
        ? JobOffer.formatShortDate(fecha)
        : JobOffer.formatDayMonth(fecha));

/// Fondo, color e icono de cada tipo: los mismos en la tarjeta, el resumen y
/// el selector de tipo.
(Color, Color, IconData) colorDeTipo(OpportunityType tipo) => switch (tipo) {
      OpportunityType.empleo => (
          AppColors.jobEmpleoBg,
          AppColors.jobEmpleo,
          Icons.work_outline
        ),
      OpportunityType.formacion => (
          AppColors.jobFormacionBg,
          AppColors.jobFormacion,
          Icons.school_outlined
        ),
      OpportunityType.personalizada => (
          AppColors.jobPersonalizadaBg,
          AppColors.jobPersonalizada,
          Icons.star_border
        ),
    };

/// Pestañas subrayadas (01, OS01, OS09): la activa en naranja.
class Pestanas extends StatelessWidget {
  const Pestanas({super.key, required this.pestanas, required this.movil});

  final List<(String texto, bool activa, VoidCallback onTap)> pestanas;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    // MO09: con tres pestañas en móvil, más juntas y a 13.
    final tres = movil && pestanas.length > 2;
    final fila = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: tres ? 14 : (movil ? 24 : 28),
      children: [
        for (final (texto, activa, onTap) in pestanas)
          _pestana(texto, activa, onTap, tamano: tres ? 13 : 14),
      ],
    );
    // M01: en móvil la fila lleva una línea gris debajo en todo el ancho. Si
    // no cabe, se desliza en vez de desbordar.
    if (!movil) return fila;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.grayExtraLight)),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal, child: fila),
      ),
    );
  }

  Widget _pestana(String texto, bool activa, VoidCallback onTap,
      {double tamano = 14}) {
    return Semantics(
      selected: activa,
      child: InkWell(
        onTap: onTap,
        // El subrayado mide lo mismo que el texto.
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: tamano,
                  fontWeight: activa ? FontWeight.w600 : FontWeight.w400,
                  color: activa ? AppColors.jobAccent : AppColors.jobTextMuted,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: movil ? 2 : 3,
                decoration: BoxDecoration(
                  color: activa
                      ? AppColors.jobAccent
                      : (movil ? Colors.transparent : AppColors.grayExtraLight),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge de tipo de una tarjeta. Las personalizadas llevan en el badge el
/// tipo que eligió quien la creó (Beca, Voluntariado…) y «Personalizada»
/// debajo, como dato secundario.
/// [ajustado]: en escritorio, el badge mide lo que su texto (la ficha del
/// participante, OS10) en vez de los 116 de Mis oportunidades.
Widget badgeDeOportunidad(SavedOpportunity oportunidad,
    {required bool movil, bool ajustado = false}) {
  final (fondo, color, icono) = colorDeTipo(oportunidad.type);
  // Las personalizadas llevan en el badge el tipo que eligió quien la creó
  // (Beca, Voluntariado…) y «Personalizada» debajo, como dato secundario.
  final subtipo = oportunidad.type == OpportunityType.personalizada
      ? oportunidad.customType
      : '';
  final badge = _BadgeTipo(
    movil: movil,
    ajustado: ajustado,
    etiqueta: subtipo.isEmpty ? oportunidad.type.label : subtipo,
    fondo: fondo,
    color: color,
    icono: icono,
  );
  if (subtipo.isEmpty) return badge;
  final texto = Text(
    OpportunityType.personalizada.label,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.5,
        color: AppColors.jobTextStrong),
  );
  return movil
      ? Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [badge, Flexible(child: texto)],
        )
      : Column(
          mainAxisSize: MainAxisSize.min, spacing: 4, children: [badge, texto]);
}

class _BadgeTipo extends StatelessWidget {
  const _BadgeTipo({
    required this.movil,
    required this.ajustado,
    required this.etiqueta,
    required this.fondo,
    required this.color,
    required this.icono,
  });

  final bool movil;
  final bool ajustado;
  final String etiqueta;
  final Color fondo;
  final Color color;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    // En escritorio todos los badges miden lo mismo (116, como el Figma) para
    // que la información de todas las tarjetas empiece a la misma altura.
    return Container(
      constraints: BoxConstraints(minWidth: movil || ajustado ? 0 : 116),
      padding: movil
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
          : EdgeInsets.fromLTRB(10, ajustado ? 5 : 6, 12, ajustado ? 5 : 6),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(movil ? 99 : 14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: movil ? 4 : 6,
        children: [
          Icon(icono, size: 14, color: color),
          Text(
            etiqueta,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta blanca: dato de decisión (experiencia, estudios, grado, nota…).
class ChipDato extends StatelessWidget {
  const ChipDato(this.texto, {super.key, required this.movil});
  final String texto;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: movil ? 8 : 9, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.jobBorderSoft),
        borderRadius: BorderRadius.circular(movil ? 99 : 12),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          fontWeight: movil ? FontWeight.w400 : FontWeight.w600,
          color: AppColors.jobTextStrong,
        ),
      ),
    );
  }
}

/// Etiqueta ámbar: el plazo que vence (fin de inscripción).
class ChipFecha extends StatelessWidget {
  const ChipFecha(this.texto,
      {super.key,
      required this.movil,
      this.reloj = false,
      this.caducado = false});
  final String texto;
  final bool movil;

  /// «Cierra en N días»: con el icono de reloj del Figma 01c.
  final bool reloj;

  /// «Ha caducado»: rojo de estado, no ámbar de plazo.
  final bool caducado;

  @override
  Widget build(BuildContext context) {
    final (fondo, borde, color) = caducado
        ? (AppColors.jobErrorBg, AppColors.jobErrorBorder, AppColors.jobError)
        : (
            AppColors.jobDeadlineBg,
            AppColors.jobDeadlineBorder,
            AppColors.jobDeadlineText
          );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: movil ? 8 : 9, vertical: 3),
      decoration: BoxDecoration(
        color: fondo,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(movil ? 99 : 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          if (reloj) Icon(Icons.schedule, size: 13, color: color),
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ToggleDetalles extends StatelessWidget {
  const ToggleDetalles(
      {super.key, required this.expandida, required this.onTap});

  final bool expandida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = expandida ? AppColors.jobAccentDark : AppColors.jobTextMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
        decoration: BoxDecoration(
          color: expandida ? AppColors.jobAccentSoft : AppColors.jobSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              expandida ? 'Ocultar detalles' : 'Ver detalles',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
            Icon(expandida ? Icons.expand_less : Icons.expand_more,
                size: 14, color: color),
          ],
        ),
      ),
    );
  }
}

class BotonIcono extends StatelessWidget {
  const BotonIcono({
    super.key,
    required this.movil,
    required this.icono,
    required this.tooltip,
    required this.onTap,
  });

  final bool movil;
  final IconData icono;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.all(movil ? 9 : 8),
          decoration: BoxDecoration(
            color: movil ? AppColors.jobArrowOff : AppColors.jobSurface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icono, size: 16, color: AppColors.jobTextMuted),
        ),
      ),
    );
  }
}

/// Detalle desplegado. En escritorio son filas (etiqueta a la izquierda); en
/// móvil la etiqueta va encima del dato, que en 390 no cabe al lado.
class DetalleOportunidad extends StatelessWidget {
  const DetalleOportunidad(
      {super.key,
      required this.oportunidad,
      required this.movil,
      this.delJoven = false});
  final SavedOpportunity oportunidad;
  final bool movil;

  /// La nota del equipo y «No hay chat…» son de la vista del/de la joven
  /// (14f): el equipo de orientación no las tiene en su Figma.
  final bool delJoven;

  @override
  Widget build(BuildContext context) {
    const etiqueta = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.jobTextMuted,
      height: 1.667,
    );
    const dato = TextStyle(fontSize: 13, color: AppColors.black, height: 1.538);
    const colorEnlace = AppColors.jobSaved;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (oportunidad.detailRows.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: movil ? 10 : 6,
            children: [
              for (final fila in oportunidad.detailRows)
                movil
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        // M01b: en móvil, con el interlineado normal.
                        children: [
                          Text(fila.label,
                              style: etiqueta.copyWith(height: 1.362)),
                          // M01: en móvil el separador es el "·" normal.
                          Text(fila.value, style: dato.copyWith(height: 1.362))
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 16,
                        children: [
                          SizedBox(
                              width: 140,
                              child: Text(fila.label, style: etiqueta)),
                          Expanded(
                              child: Text.rich(conSeparadores(fila.value),
                                  style: dato)),
                        ],
                      ),
            ],
          ),
        if (oportunidad.links.isNotEmpty)
          Wrap(
            spacing: 20,
            runSpacing: movil ? 10 : 6,
            children: [
              for (final enlace in oportunidad.links)
                InkWell(
                  onTap: () => launchUrl(
                    Uri.parse(enlace.url),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: movil ? 6 : 8,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.open_in_new,
                            size: 14, color: colorEnlace),
                      ),
                      // Flexible: en móvil un enlace largo baja de línea en
                      // vez de salirse de la tarjeta.
                      Flexible(
                        child: Text(
                          enlace.label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colorEnlace,
                            decoration: TextDecoration.underline,
                            decorationColor: colorEnlace,
                            // 1,25 px del Figma: Open Sans subraya con ~0,65.
                            decorationThickness: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        if (oportunidad.footer.isNotEmpty)
          Text(
            oportunidad.footer,
            style: TextStyle(
              fontSize: 12,
              color: movil ? AppColors.jobBorderMuted : AppColors.grayForte,
            ),
          ),
        // 14f: la nota de quien la envió y, como no hay chat, que el estado
        // es lo que ve el equipo (sin nota, 01b, no sale ninguna de las dos).
        if (delJoven && oportunidad.mensajeEquipo.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.blueLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                const Icon(Icons.chat_outlined,
                    size: 16, color: AppColors.jobSaved),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        oportunidad.enviadaPorNombre.isEmpty
                            ? 'Nota de tu equipo de orientación'
                            : 'Nota de ${oportunidad.enviadaPorNombre}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobSaved),
                      ),
                      Text(oportunidad.mensajeEquipo,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.black)),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
                  'No hay chat en las oportunidades: usa el estado para que tu equipo de orientación sepa en qué punto estás.',
                  style: TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Aviso oscuro con «Deshacer» (09b, 14c y sus móviles): en escritorio, una
/// línea centrada que mide lo que su texto; en móvil, título y detalle en dos
/// líneas a todo el ancho.
void avisoConDeshacer(
  BuildContext context, {
  required bool movil,
  required String titulo,
  required String detalle,
  required VoidCallback onDeshacer,
}) =>
    avisoOscuro(context,
        movil: movil,
        titulo: titulo,
        detalle: detalle,
        accion: 'Deshacer',
        onAccion: onDeshacer);

/// El aviso oscuro con una acción. [exito] es el de «Oportunidad compartida»
/// (OS08/MO08): en escritorio, check verde, dos líneas y enlace subrayado.
void avisoOscuro(
  BuildContext context, {
  required bool movil,
  required String titulo,
  required String detalle,
  required String accion,
  required VoidCallback onAccion,
  bool exito = false,
  Duration duracion = const Duration(seconds: 5),
}) {
  final mensajero = ScaffoldMessenger.of(context);
  mensajero.showSnackBar(SnackBar(
    // El SnackBar solo lo coloca y lo anuncia; el aviso se pinta entero aquí.
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    clipBehavior: Clip.none,
    margin: EdgeInsets.fromLTRB(20, 0, 20, movil ? 16 : 24),
    duration: duracion,
    content: Center(
      child: _AvisoOscuro(
        movil: movil,
        exito: exito,
        titulo: titulo,
        detalle: detalle,
        accion: accion,
        onAccion: () {
          mensajero.hideCurrentSnackBar();
          onAccion();
        },
        onCerrar: mensajero.hideCurrentSnackBar,
      ),
    ),
  ));
}

class _AvisoOscuro extends StatelessWidget {
  const _AvisoOscuro({
    required this.movil,
    required this.exito,
    required this.titulo,
    required this.detalle,
    required this.accion,
    required this.onAccion,
    required this.onCerrar,
  });

  final bool movil;
  final bool exito;
  final String titulo;
  final String detalle;
  final String accion;
  final VoidCallback onAccion;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final enlace = exito && !movil;
    final boton = enlace
        ? TextButton(
            onPressed: onAccion,
            style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 4)),
            child: Text(accion,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white)),
          )
        : InkWell(
            onTap: onAccion,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: movil
                  ? const EdgeInsets.fromLTRB(14, 11, 14, 12)
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.jobToastAction),
                borderRadius: BorderRadius.circular(movil ? 22 : 18),
              ),
              child: Text(
                accion,
                style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.jobToastAction),
              ),
            ),
          );
    // Botón de 8 px alrededor del icono, como el del Figma en escritorio; en
    // móvil el icono va suelto y esos 8 px salen del hueco de 12.
    final cerrar = IconButton(
      tooltip: 'Cerrar aviso',
      onPressed: onCerrar,
      padding: const EdgeInsets.all(8),
      constraints: const BoxConstraints(),
      style: IconButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
      icon: Icon(Icons.close, size: movil ? 14 : 16, color: Colors.white),
    );
    return Container(
      padding: movil
          ? const EdgeInsets.fromLTRB(14, 12, 6, 12)
          : const EdgeInsets.fromLTRB(18, 12, 12, 12),
      decoration: BoxDecoration(
        color: movil ? AppColors.black : AppColors.jobToast,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: movil ? 0.18 : 0.22),
            offset: Offset(0, movil ? 6 : 8),
            blurRadius: movil ? 18 : 24,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: movil ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (enlace) ...[
            const Icon(Icons.check_circle,
                size: 20, color: AppColors.jobSuccessBorder),
            const SizedBox(width: 12),
          ],
          if (movil || enlace)
            Flexible(
              fit: movil ? FlexFit.tight : FlexFit.loose,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(titulo,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white)),
                  Text(detalle,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.jobToastDetail)),
                ],
              ),
            )
          else
            Flexible(
              child: Text(
                '${titulo.endsWith('.') ? titulo : '$titulo.'} $detalle',
                style: const TextStyle(
                    fontSize: 14, height: 1.5, color: Colors.white),
              ),
            ),
          SizedBox(width: movil ? 12 : 16),
          boton,
          SizedBox(width: movil ? 4 : (enlace ? 8 : 16)),
          cerrar,
        ],
      ),
    );
  }
}

/// "Carga automática al hacer scroll" del Figma: al final de una lista que
/// aún no está entera, con su indicador. Lista completa: no se pinta nada.
class CargandoMas extends StatelessWidget {
  const CargandoMas(this.texto, {super.key, this.movil = false, this.estilo});
  final String texto;
  final bool movil;

  /// El de la búsqueda de empleo, con el interlineado de Figma 05/M05.
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.jobAccent),
            ),
            Text(
              texto,
              style: estilo ??
                  TextStyle(
                      fontSize: movil ? 12 : 13, color: AppColors.jobTextMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector de estado de la tarjeta (14, 14b). Se distinguen por forma y
/// relleno, no solo por color: «Sin solicitar» blanco con borde gris y punto
/// hueco; «Solicitada» con el color de éxito; «Denegada» con el de error;
/// «Descartada» en gris relleno con punto gris claro.
(Color fondo, Color borde, Color texto, Color punto, bool hueco)
    coloresDeEstado(OpportunityStatus estado) => switch (estado) {
          OpportunityStatus.sinSolicitar => (
              Colors.white,
              AppColors.jobBorderMuted,
              AppColors.jobTextStrong,
              AppColors.jobTextStrong,
              true
            ),
          OpportunityStatus.solicitada => (
              AppColors.jobSuccessBg,
              AppColors.jobSuccess,
              AppColors.jobSuccess,
              AppColors.jobSuccess,
              false
            ),
          OpportunityStatus.denegada => (
              AppColors.jobErrorBg,
              AppColors.jobError,
              AppColors.jobError,
              AppColors.jobError,
              false
            ),
          OpportunityStatus.descartada => (
              AppColors.grayExtraLight,
              AppColors.grayExtraLight,
              AppColors.jobTextStrong,
              AppColors.jobBorderSoft,
              false
            ),
        };

/// El punto de cada estado: hueco en «Sin solicitar» (pendiente), relleno en
/// el resto.
class PuntoEstado extends StatelessWidget {
  const PuntoEstado(this.estado, {super.key, this.tamano = 7, this.color});
  final OpportunityStatus estado;

  /// 9 en el desplegable de estado (14b) y 10 en su hoja (M14b), con el aro
  /// de «Sin solicitar» más grueso.
  final double tamano;

  /// En el desplegable, «Descartada» va en gris medio: el claro de la píldora
  /// no se ve sobre blanco.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final (_, _, _, punto, hueco) = coloresDeEstado(estado);
    final c = color ?? punto;
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: hueco ? null : c,
        shape: BoxShape.circle,
        border:
            hueco ? Border.all(color: c, width: tamano > 7 ? 2.5 : 1.5) : null,
      ),
    );
  }
}

/// El estado sin desplegable, para quien solo puede consultarlo (el equipo de
/// orientación: OS01, OS10). [prefijo]: "2 · Solicitada" en el resumen.
class PildoraEstado extends StatelessWidget {
  const PildoraEstado(this.estado, {super.key, this.prefijo = ''});
  final OpportunityStatus estado;
  final String prefijo;

  @override
  Widget build(BuildContext context) {
    final (fondo, borde, color, _, hueco) = coloresDeEstado(estado);
    // OS01: «Descartada» apagada también en el texto.
    final texto =
        estado == OpportunityStatus.descartada ? AppColors.jobTextMuted : color;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 3, 10, 3),
      decoration: BoxDecoration(
        color: fondo,
        // Solo «Sin solicitar» lleva borde: el resto se distingue por relleno.
        border: hueco ? Border.all(color: borde) : null,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          PuntoEstado(estado),
          Text(
            prefijo.isEmpty ? estado.label : '$prefijo · ${estado.label}',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: texto),
          ),
        ],
      ),
    );
  }
}

/// Las entradas del selector de tipo, compartidas por el estado vacío
/// (frame 02) y por el desplegable "Nueva oportunidad" (frame 03).
class OpcionDeTipo {
  const OpcionDeTipo({
    required this.titulo,
    required this.subtitulo,
    required this.ruta,
    required this.icono,
    required this.fondo,
    required this.color,
  });

  final String titulo;
  final String subtitulo;
  final String ruta;
  final IconData icono;
  final Color fondo;
  final Color color;
}

class TarjetaTipo extends StatelessWidget {
  const TarjetaTipo({
    super.key,
    required this.opcion,
    required this.onTap,
    this.padding = const EdgeInsets.all(10),
    this.conBorde = true,
  });

  final OpcionDeTipo opcion;
  final VoidCallback onTap;
  final EdgeInsets padding;

  /// Las opciones del desplegable de escritorio (03) no llevan borde: se
  /// marcan al pasar el ratón.
  final bool conBorde;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(conBorde ? 12 : 8);
    return InkWell(
      onTap: onTap,
      borderRadius: radio,
      hoverColor: const Color(0xFFF7F8F9),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: conBorde ? Colors.white : null,
          border: conBorde ? Border.all(color: AppColors.grayExtraLight) : null,
          borderRadius: radio,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: opcion.fondo,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(opcion.icono, size: 18, color: opcion.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    opcion.titulo,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    opcion.subtitulo,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.jobTextMuted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                size: 14, color: AppColors.jobTextMuted),
          ],
        ),
      ),
    );
  }
}

/// "M03 · NUEVA OPORTUNIDAD — Selector de tipo (bottom sheet)" y, con otro
/// título y otras opciones, "MO02 · REGISTRAR OPORTUNIDAD".
class SelectorDeTipo extends StatelessWidget {
  const SelectorDeTipo({
    super.key,
    required this.titulo,
    required this.opciones,
  });

  final String titulo;
  final List<OpcionDeTipo> opciones;

  @override
  Widget build(BuildContext context) => HojaConTitulo(
        titulo: titulo,
        hijos: [
          for (final opcion in opciones)
            TarjetaTipo(
              opcion: opcion,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => Navigator.of(context).pop(opcion.ruta),
            ),
        ],
      );
}

/// Hoja inferior de la app (M03, MO01b, MO02): asa, título naranja, opciones
/// y «Cancelar».
class HojaConTitulo extends StatelessWidget {
  const HojaConTitulo({super.key, required this.titulo, required this.hijos});
  final String titulo;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    return Container(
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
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
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.orange),
              ),
              ...hijos,
              Material(
                color: const Color(0xFFE0E3E6),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Text(
                      'Cancelar',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.jobSharedText,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Elegir qué crear (03 / M03 del joven, OS02 / MO02 del equipo): hoja en
/// móvil o desplegable bajo el botón. Devuelve la ruta elegida.
Future<String?> abrirSelectorDeTipo(
  BuildContext context, {
  required bool movil,
  required Rect? ancla,
  required String titulo,
  required List<OpcionDeTipo> opciones,
}) =>
    movil || ancla == null
        ? showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => SelectorDeTipo(titulo: titulo, opciones: opciones),
          )
        : showDialog<String>(
            context: context,
            barrierColor: Colors.transparent,
            builder: (_) => DesplegableTipo(
                ancla: ancla, titulo: titulo, opciones: opciones),
          );

/// "03 · NUEVA OPORTUNIDAD — Selector de tipo" en escritorio: desplegable de
/// 330 bajo el botón "Nueva oportunidad", alineado a su borde derecho.
class DesplegableTipo extends StatelessWidget {
  const DesplegableTipo({
    super.key,
    required this.ancla,
    required this.titulo,
    required this.opciones,
  });

  /// Dónde está el botón en pantalla.
  final Rect ancla;
  final String titulo;
  final List<OpcionDeTipo> opciones;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return Stack(
      children: [
        Positioned(
          top: ancla.bottom + 10,
          right: ancho - ancla.right,
          width: 330,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.grayExtraLight),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x24000000),
                      blurRadius: 24,
                      offset: Offset(0, 8)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.jobTextMuted,
                    ),
                  ),
                  for (final opcion in opciones)
                    TarjetaTipo(
                      opcion: opcion,
                      conBorde: false,
                      onTap: () => Navigator.of(context).pop(opcion.ruta),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class BotonNaranja extends StatelessWidget {
  const BotonNaranja({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.expandido = false,
    this.sufijo,
    this.tamanoTexto = 14,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool expandido;

  /// Icono tras el texto: la flecha del desplegable de «Registrar oportunidad».
  final IconData? sufijo;

  /// 15 en «Registrar oportunidad» de escritorio (OS01).
  final double tamanoTexto;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: expandido
            ? const EdgeInsets.symmetric(horizontal: 18, vertical: 11)
            : const EdgeInsets.fromLTRB(20, 12, 22, 12),
        decoration: BoxDecoration(
          color: AppColors.jobAccent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment:
              expandido ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: tamanoTexto,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (sufijo != null) ...[
              const SizedBox(width: 8),
              Icon(sufijo, size: 16, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Lucía García, Diego Martínez y Sara Torres".
String listaDeNombres(List<String> nombres) => switch (nombres.length) {
      0 => '',
      1 => nombres.single,
      _ =>
        '${nombres.sublist(0, nombres.length - 1).join(', ')} y ${nombres.last}',
    };

/// Círculo azul claro con las iniciales (participantes).
class AvatarIniciales extends StatelessWidget {
  const AvatarIniciales(this.iniciales, {super.key, this.tamano = 12});
  final String iniciales;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: tamano * 0.6, vertical: tamano * 0.33),
      decoration: const BoxDecoration(
          color: AppColors.blueLight,
          borderRadius: BorderRadius.all(Radius.circular(999))),
      child: Text(iniciales,
          style: TextStyle(
              fontSize: tamano,
              fontWeight: FontWeight.w600,
              color: AppColors.jobSaved)),
    );
  }
}

/// Botón blanco con borde naranja (Compartir con participante/s, OS03).
class BotonContorno extends StatelessWidget {
  const BotonContorno({
    super.key,
    required this.texto,
    required this.onTap,
    this.icono,
    this.expandido = false,
    this.grande = false,
  });

  final String texto;
  final IconData? icono;
  final VoidCallback? onTap;
  final bool expandido;

  /// «Guardar nota» (OS10): 125×40, con borde de 1,5.
  final bool grande;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: StadiumBorder(
          side:
              BorderSide(color: AppColors.jobAccent, width: grande ? 1.5 : 1)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: grande
              ? const EdgeInsets.symmetric(horizontal: 20, vertical: 10)
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              if (icono != null)
                Icon(icono, size: 14, color: AppColors.jobAccent),
              Flexible(
                child: Text(texto,
                    style: TextStyle(
                        fontSize: 13,
                        height: grande ? 20 / 13 : null,
                        fontWeight: FontWeight.w600,
                        color: AppColors.jobAccent)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Datos clave de una tarjeta y su fecha. «Publicada el…» (InfoJobs) es un
/// dato más, en neutro; el ámbar es solo para plazos. [plazo]: el «Cierra en N
/// días» del joven (01c), que sustituye a la fecha. Null si no hay nada.
Widget? chipsDeOportunidad(SavedOpportunity o,
    {required bool movil, Widget? plazo}) {
  if (o.chips.isEmpty && o.deadlineChip.isEmpty && plazo == null) return null;
  return Wrap(spacing: 6, runSpacing: 6, children: [
    for (final chip in o.chips) ChipDato(chip, movil: movil),
    if (plazo != null)
      plazo
    else if (o.deadlineChip.startsWith('Publicada'))
      ChipDato(o.deadlineChip, movil: movil)
    else if (o.deadlineChip.isNotEmpty)
      ChipFecha(o.deadlineChip, movil: movil),
  ]);
}

/// Vinculaciones pendientes de validar junto a «Participantes» (OS01, MO00).
/// [invertido]: blanco sobre la píldora naranja de la sección abierta.
class ContadorPendientes extends StatelessWidget {
  const ContadorPendientes(this.n, {super.key, this.invertido = false});
  final int n;
  final bool invertido;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$n pendientes de validar',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: invertido ? Colors.white : AppColors.jobAccent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text('$n',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: invertido ? AppColors.jobAccent : Colors.white)),
      ),
    );
  }
}
