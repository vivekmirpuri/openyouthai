import 'package:app/constants/colors.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Piezas del Figma PERFIL ⚡️ (opción A). Mismos tokens que el alta (LOGIN v2)
/// y Mis oportunidades.

const _borde = Color(0xFFE7E8E9);
const _negro = Color(0xFF0F1822);

abstract final class EstiloPerfil {
  static const tituloPagina = TextStyle(
      fontSize: 32, fontWeight: FontWeight.w600, height: 1.44, color: _negro);
  static const tituloTarjeta = TextStyle(
      fontSize: 18, fontWeight: FontWeight.w600, height: 1.44, color: _negro);
  static const descripcion =
      TextStyle(fontSize: 14, height: 1.43, color: AppColors.jobTextMuted);
  static const etiquetaDato = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.jobTextMuted);
  static const valorDato = TextStyle(fontSize: 14, height: 1.43, color: _negro);
  static const opcion = TextStyle(
      fontSize: 15, fontWeight: FontWeight.w600, height: 1.47, color: _negro);
  static const seccion = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.43,
      color: AppColors.jobTextMuted);
}

/// Icono de assets/perfil (exportado del Figma).
Widget svgPerfil(String nombre, {double lado = 18}) => SvgPicture.asset(
    'assets/perfil/$nombre.svg',
    width: lado,
    height: lado,
    excludeFromSemantics: true);

/// «Tarjeta · Datos personales» y el resto: blanca, borde gris, radio 12.
class TarjetaPerfil extends StatelessWidget {
  const TarjetaPerfil({
    super.key,
    this.titulo,
    this.descripcion,
    this.opcional = false,
    required this.hijos,
    this.separacion = 20,
    this.relleno = 24,
  });

  final String? titulo;
  final String? descripcion;
  final bool opcional;
  final List<Widget> hijos;
  final double separacion;
  final double relleno;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(relleno),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: separacion,
          children: [
            if (titulo != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Semantics(
                    header: true,
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(titulo!, style: EstiloPerfil.tituloTarjeta),
                        if (opcional)
                          const EtiquetaPerfil('Opcional',
                              fondo: Color(0xFFF3F4F6),
                              color: AppColors.jobTextMuted),
                      ],
                    ),
                  ),
                  if (descripcion != null)
                    Text(descripcion!, style: EstiloPerfil.descripcion),
                ],
              ),
            ...hijos,
          ],
        ),
      );
}

/// Etiqueta de estado («Joven», «Aceptada», «Pendiente de aceptación»…).
class EtiquetaPerfil extends StatelessWidget {
  const EtiquetaPerfil(this.texto,
      {super.key, required this.fondo, required this.color});

  const EtiquetaPerfil.rol(this.texto, {super.key})
      : fondo = AppColors.jobAccentSoft,
        color = AppColors.jobAccentDark;
  const EtiquetaPerfil.aceptada(this.texto, {super.key})
      : fondo = AppColors.jobSuccessBg,
        color = AppColors.jobSuccess;
  const EtiquetaPerfil.pendiente(this.texto, {super.key})
      : fondo = AppColors.jobDeadlineBg,
        color = AppColors.jobDeadlineText;
  const EtiquetaPerfil.rechazada(this.texto, {super.key})
      : fondo = AppColors.jobErrorBg,
        color = AppColors.jobError;

  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
            color: fondo, borderRadius: BorderRadius.circular(12)),
        child: Text(texto,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: color)),
      );
}

/// «Perfil · Chip de opción»: role=radio, seleccionada con borde naranja de 2
/// sobre salmón y ✓.
class ChipOpcion extends StatelessWidget {
  const ChipOpcion({
    super.key,
    required this.texto,
    required this.seleccionada,
    required this.onTap,
  });

  final String texto;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
          color: seleccionada ? AppColors.jobAccent : AppColors.jobBorder,
          width: seleccionada ? 2 : 1),
    );
    return Semantics(
      checked: seleccionada,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: seleccionada ? AppColors.jobAccentSoft : Colors.white,
        shape: forma,
        child: InkWell(
          onTap: onTap,
          customBorder: forma,
          child: Padding(
            padding: seleccionada
                ? const EdgeInsets.fromLTRB(12, 8, 16, 8)
                : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (seleccionada) svgPerfil('check', lado: 16),
                Text(texto,
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.47,
                        fontWeight:
                            seleccionada ? FontWeight.w600 : FontWeight.w400,
                        color: seleccionada
                            ? AppColors.jobAccentDark
                            : _negro)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «Dato · Proyecto»: etiqueta gris pequeña y el valor.
class DatoPerfil extends StatelessWidget {
  const DatoPerfil(this.etiqueta, this.valor,
      {super.key, this.extra = const [], this.icono});

  final String etiqueta;
  final String valor;
  final List<Widget> extra;
  final Widget? icono;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(etiqueta, style: EstiloPerfil.etiquetaDato),
          Row(
            spacing: 8,
            children: [
              Expanded(child: Text(valor, style: EstiloPerfil.valorDato)),
              if (icono != null) icono!,
            ],
          ),
          ...extra,
        ],
      );
}

/// «Opción · Cambiar contraseña» y el resto de la tarjeta Cuenta.
class OpcionCuenta extends StatelessWidget {
  const OpcionCuenta({
    super.key,
    required this.icono,
    required this.texto,
    required this.onTap,
    this.peligro = false,
    this.externa = false,
    this.subtitulo,
  });

  final String icono;
  final String texto;
  final VoidCallback onTap;
  final bool peligro;
  final bool externa;
  final String? subtitulo;

  @override
  Widget build(BuildContext context) => Semantics(
        button: !externa,
        link: externa,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                svgPerfil(icono),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(texto,
                          style: EstiloPerfil.opcion.copyWith(
                              color: peligro ? AppColors.jobError : null)),
                      if (subtitulo != null)
                        Text(subtitulo!, style: EstiloLogin.ayuda),
                    ],
                  ),
                ),
                svgPerfil(externa ? 'externo' : (peligro ? 'ir_rojo' : 'ir'),
                    lado: 16),
              ],
            ),
          ),
        ),
      );
}

const separadorPerfil =
    Divider(height: 1, thickness: 1, color: _borde);

/// Avatar: la foto o, sin foto, las iniciales sobre #FDEAE4 (P-J20).
class AvatarPerfil extends StatelessWidget {
  const AvatarPerfil(
      {super.key, required this.foto, required this.iniciales, this.lado = 96});

  final String? foto;
  final String iniciales;
  final double lado;

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: 'Foto de perfil',
        child: ClipOval(
          child: SizedBox.square(
            dimension: lado,
            child: foto != null && foto!.isNotEmpty
                ? Image.network(foto!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _iniciales())
                : _iniciales(),
          ),
        ),
      );

  Widget _iniciales() => ColoredBox(
        color: AppColors.jobAccentSoft,
        child: Center(
          child: Text(iniciales,
              style: TextStyle(
                  fontSize: lado * 0.36,
                  fontWeight: FontWeight.w600,
                  color: AppColors.jobAccentDark)),
        ),
      );
}

/// «Botón · Cambiar foto»: contorno naranja, icono de cámara.
class BotonFoto extends StatelessWidget {
  const BotonFoto({super.key, required this.texto, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.jobAccent,
          side: const BorderSide(color: AppColors.jobAccent, width: 1.5),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: Size.zero,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            svgPerfil('camara', lado: 16),
            Text(texto,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, height: 1.43)),
          ],
        ),
      );
}

/// Enlace azul subrayado («Quitar foto», «Cancelar solicitud»).
class EnlacePerfil extends StatelessWidget {
  const EnlacePerfil(this.texto,
      {super.key, required this.onTap, this.color = AppColors.jobSaved});

  final String texto;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: InkWell(
          onTap: onTap,
          child: Text(texto,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.43,
                  color: color,
                  decoration: TextDecoration.underline,
                  decorationColor: color)),
        ),
      );
}

enum TipoAviso { atencion, error, exito }

/// Aviso arriba del formulario: «Solicitud pendiente de aceptación» (ámbar),
/// «Tu solicitud no se ha aceptado» o «No hemos podido guardar» (rojo).
class AvisoPerfil extends StatelessWidget {
  const AvisoPerfil({
    super.key,
    required this.tipo,
    required this.titulo,
    required this.texto,
    this.enlace,
    this.onCerrar,
  });

  final TipoAviso tipo;
  final String titulo;
  final String texto;
  final (String, VoidCallback)? enlace;

  /// La X de los avisos que no vuelven (Mis oportunidades 15b y 15c).
  final VoidCallback? onCerrar;

  @override
  Widget build(BuildContext context) {
    final (fondo, borde, color) = switch (tipo) {
      TipoAviso.atencion => (
          AppColors.jobDeadlineBg,
          AppColors.jobDeadlineBorder,
          AppColors.jobDeadlineText
        ),
      TipoAviso.error => (
          AppColors.jobErrorBg,
          AppColors.jobErrorBorder,
          AppColors.jobError
        ),
      TipoAviso.exito => (
          AppColors.jobSuccessBg,
          AppColors.jobSuccessBorder,
          AppColors.jobSuccess
        ),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borde),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
tipo == TipoAviso.exito
                ? svgLogin('aviso_ok', lado: 20)
                : signoLogin('!', color, lado: 20, letra: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(titulo,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.43,
                          color: color)),
                  Text(texto,
                      style:
                          TextStyle(fontSize: 14, height: 1.43, color: color)),
                  if (enlace != null)
                    EnlacePerfil(enlace!.$1, onTap: enlace!.$2, color: color),
                ],
              ),
            ),
            if (onCerrar != null)
              IconButton(
                tooltip: 'Cerrar aviso',
                onPressed: onCerrar,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 18, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

/// Casilla «Usar mi ubicación en mis conversaciones».
class CasillaPerfil extends StatelessWidget {
  const CasillaPerfil({
    super.key,
    required this.valor,
    required this.texto,
    required this.descripcion,
    required this.onChanged,
  });

  final bool valor;
  final String texto;
  final String descripcion;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: valor,
        child: InkWell(
          onTap: () => onChanged(!valor),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              spacing: 12,
              children: [
                svgLogin('casilla${valor ? '_on' : ''}'),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(texto,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1.361,
                              color: _negro)),
                      Text(descripcion,
                          style: const TextStyle(
                              fontSize: 13,
                              height: 1.361,
                              color: AppColors.jobTextMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Diálogo de confirmación (P-J06, P-J07, P-J08b, P-J10, P-J17, P-O03,
/// P-O04): modal en escritorio y hoja inferior en móvil. True con [confirmar],
/// false con [cancelar] y null si se cierra.
Future<bool?> confirmarPerfil(
  BuildContext context, {
  required String titulo,
  required List<String> parrafos,
  required String confirmar,
  String cancelar = 'Cancelar',
  IconData? icono,
  bool peligro = false,
  (String, String)? nota,
}) async {
  final movil = MediaQuery.sizeOf(context).width <= 1000;
  Widget contenido(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Row(
            spacing: 12,
            children: [
              if (icono != null)
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: peligro ? AppColors.jobErrorBg : AppColors.blueLight,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icono,
                      size: 20,
                      color: peligro ? AppColors.jobError : AppColors.jobSaved),
                ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(titulo,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: _negro)),
                ),
              ),
              IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: _negro),
                ),
            ],
          ),
          for (final p in parrafos)
            Text(p,
                style: const TextStyle(
                    fontSize: 14, height: 1.5, color: AppColors.jobTextStrong)),
          if (nota != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: AppColors.jobSurface,
                  borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(nota.$1,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _negro)),
                  Text(nota.$2,
                      style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppColors.jobTextMuted)),
                ],
              ),
            ),
          Flex(
            direction: movil ? Axis.vertical : Axis.horizontal,
            mainAxisAlignment: MainAxisAlignment.end,
            verticalDirection:
                movil ? VerticalDirection.up : VerticalDirection.down,
            spacing: 12,
            children: [
              BotonLogin(
                texto: cancelar,
                secundario: true,
                onPressed: () => Navigator.pop(context, false),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      peligro ? AppColors.jobError : AppColors.jobAccent,
                  shape: const StadiumBorder(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                child: Text(confirmar, style: EstiloLogin.boton),
              ),
            ],
          ),
        ],
      );

  return movil
      ? showModalBottomSheet<bool>(
          context: context,
          backgroundColor: Colors.white,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                        color: AppColors.jobToastDetail,
                        borderRadius: BorderRadius.circular(2)),
                  ),
                  contenido(context),
                ],
              ),
            ),
          ),
        )
      : showDialog<bool>(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: contenido(context),
              ),
            ),
          ),
        );
}

/// P-J05, P-J20, P-J22 en escritorio: aviso verde sobre el formulario
/// (role=status), con acción opcional («Deshacer»). Se va solo a los 6 s.
class AvisoExitoPerfil extends StatelessWidget {
  const AvisoExitoPerfil(this.texto, {super.key, this.accion});

  final String texto;
  final (String, VoidCallback)? accion;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.jobSuccessBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.jobSuccessBorder),
          ),
          child: Row(
            spacing: 12,
            children: [
              svgLogin('aviso_ok', lado: 20),
              Expanded(
                child: Text(texto,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.43,
                        color: AppColors.jobSuccess)),
              ),
              if (accion != null)
                EnlacePerfil(accion!.$1,
                    onTap: accion!.$2, color: AppColors.jobTextStrong),
            ],
          ),
        ),
      );
}
