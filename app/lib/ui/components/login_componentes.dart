import 'package:app/constants/colors.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/components/left_description_panel.dart';
import 'package:app/ui/components/support_help_footer.dart';
import 'package:app/ui/components/tema_figma.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Textos del Figma "LOGIN v2". El Figma usa Open Sans; aquí Rubik, como el
/// login actual y el resto de la app. `height` es el lineHeight del Figma.
abstract final class EstiloLogin {
  static const titulo = TextStyle(
      fontFamily: 'Rubik',
      fontSize: 30,
      fontWeight: FontWeight.w600,
      height: 1.179,
      color: AppColors.black);
  static const subtitulo =
      TextStyle(fontSize: 16, height: 1.45, color: AppColors.jobTextMuted);
  static const pregunta = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.black);
  static const etiqueta = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.black);
  // Los TextField no heredan el DefaultTextStyle: van con su letterSpacing.
  static const valor = TextStyle(
      fontSize: 16, height: 1.361, letterSpacing: 0, color: AppColors.black);
  static const marcador = TextStyle(
      fontSize: 16,
      height: 1.361,
      letterSpacing: 0,
      color: AppColors.jobTextMuted);
  static const ayuda =
      TextStyle(fontSize: 13, height: 1.399, color: AppColors.jobTextMuted);
  static const paso = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.jobTextMuted);
  static const volver = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.jobSaved);
  static const secundario =
      TextStyle(fontSize: 14, height: 1.361, color: AppColors.jobTextMuted);
  static const enlace = TextStyle(
      fontWeight: FontWeight.w600,
      color: AppColors.jobSaved,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.jobSaved);
  static const boton =
      TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.361);
  static const resultados = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.jobTextMuted);
  static const seleccionados = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.361,
      color: AppColors.jobAccentDark);
  static const aviso = TextStyle(fontSize: 14, height: 1.45);
  static const mensaje =
      TextStyle(fontSize: 16, height: 1.5, color: AppColors.jobTextStrong);
  static const error =
      TextStyle(fontSize: 13, height: 1.399, color: AppColors.jobError);
}

/// Icono de assets/login (exportado del Figma); [color] lo tiñe entero.
SvgPicture svgLogin(String nombre, {double lado = 20, Color? color}) =>
    SvgPicture.asset('assets/login/$nombre.svg',
        width: lado,
        height: lado,
        colorFilter:
            color == null ? null : ColorFilter.mode(color, BlendMode.srcIn));

/// Pantalla del Figma LOGIN v2 (escritorio 1440): cabecera, ilustración de
/// marca a la izquierda y, a la derecha, una columna de 400 con navegación,
/// encabezado, formulario y acciones a 28 px, y el pie de soporte a 56.
class PantallaLogin extends StatelessWidget {
  const PantallaLogin({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.progreso,
    this.onVolver,
    this.textoVolver = '‹ Volver',
    this.icono,
    this.formulario = const [],
    this.separacionFormulario = 22,
    this.acciones = const [],
    this.pie = const [],
    this.centrada = false,
  });

  final String titulo;

  /// Hereda [EstiloLogin.subtitulo].
  final Widget? subtitulo;

  /// «Paso X de N» y la barra.
  final (int, int)? progreso;
  final VoidCallback? onVolver;
  final String textoVolver;

  /// Círculo de aviso de las pantallas de mensaje (J2a, L1c, L2b, V1).
  final Widget? icono;
  final List<Widget> formulario;
  final double separacionFormulario;
  final List<Widget> acciones;

  /// Bloques tras las acciones, a 28 px (el «Crear cuenta» de L1).
  final List<Widget> pie;

  /// Pantallas finales (O2d): sin progreso y centradas en vertical.
  final bool centrada;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final escritorio = ancho >= 800;
    final navegacion = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        if (onVolver != null)
          Semantics(
            button: true,
            child: InkWell(
              onTap: onVolver,
              child: Text(textoVolver, style: EstiloLogin.volver),
            ),
          ),
        if (progreso case (final paso, final total))
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text('Paso $paso de $total', style: EstiloLogin.paso),
              LinearProgressIndicator(
                value: paso / total,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: AppColors.jobAccent,
                backgroundColor: AppColors.grayExtraLight,
              ),
            ],
          ),
      ],
    );
    final encabezado = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(
          header: true,
          child: Text(titulo,
              style: escritorio
                  ? EstiloLogin.titulo
                  : EstiloLogin.titulo.copyWith(fontSize: 26)),
        ),
        if (subtitulo != null)
          DefaultTextStyle.merge(
              style: escritorio
                  ? EstiloLogin.subtitulo
                  : EstiloLogin.subtitulo.copyWith(fontSize: 15),
              child: subtitulo!),
      ],
    );
    final conNavegacion = onVolver != null || progreso != null;
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 28,
      children: [
        if (conNavegacion) navegacion,
        if (icono != null) Align(alignment: Alignment.centerLeft, child: icono),
        encabezado,
        if (formulario.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: separacionFormulario,
            children: formulario,
          ),
        if (acciones.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: acciones,
          ),
        ...pie,
      ],
    );
    const soporte =
        SupportHelpFooter(originPage: 'registro', padding: EdgeInsets.zero);
    final logo = Image.asset(
      'assets/${getFlavor() == Flavor.dev ? 'dev' : 'prod'}/logo_youthai_header.png',
      height: escritorio ? 45 : 23,
      semanticLabel: 'YoüthAI',
    );
    // Figma: Open Sans en todo salvo los títulos (Rubik) y sin espaciado entre
    // letras (Material 3 pone 0,1–0,5 en botones, campos y en cada Material,
    // como las opciones). Por el tema llega también a la hoja del selector.
    return Theme(
      data: temaFigma(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: DefaultTextStyle.merge(
          style: const TextStyle(letterSpacing: 0),
          child: escritorio
              ? _escritorio(logo, contenido, soporte,
                  ilustracion: ancho >= 1200)
              : _movil(logo, conNavegacion ? navegacion : null, encabezado,
                  contenido, soporte),
        ),
      ),
    );
  }

  /// Cabecera con raya y, debajo, la ilustración y la columna de 400.
  /// Escritorio: cabecera y, si caben, la ilustración (720) y el formulario.
  Widget _escritorio(Widget logo, Widget contenido, Widget soporte,
          {required bool ilustracion}) =>
      Column(
        children: [
          Container(
            height: 90,
            alignment: Alignment.topLeft,
            padding: const EdgeInsets.only(left: 120, top: 29),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                  bottom: BorderSide(color: Color(0xFFBEBEC3), width: 0.7)),
            ),
            child: logo,
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sin sitio para la ilustración (720) y el formulario con
                // 40 de margen, solo el formulario, centrado.
                if (ilustracion) const LeftDescriptionPanel(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: Padding(
                          padding: centrada
                              ? const EdgeInsets.symmetric(vertical: 40)
                              : const EdgeInsets.fromLTRB(0, 64, 0, 40),
                          child: Column(
                            mainAxisAlignment: centrada
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            spacing: 56,
                            children: [
                              for (final hijo in [contenido, soporte])
                                SizedBox(width: 400, child: hijo),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  /// Móvil (390): logo, cuerpo con 20 de margen y el pie abajo del todo si
  /// sobra pantalla. En las finales (O2d) el mensaje queda en medio.
  Widget _movil(Widget logo, Widget? navegacion, Widget encabezado,
          Widget contenido, Widget soporte) =>
      SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 55,
                        alignment: Alignment.topLeft,
                        padding: const EdgeInsets.only(left: 20, top: 26),
                        child: logo,
                      ),
                      Padding(
                        padding:
                            EdgeInsets.fromLTRB(20, 12, 20, centrada ? 0 : 32),
                        child: centrada ? navegacion : contenido,
                      ),
                    ],
                  ),
                  // Figma: el mensaje centrado en lo que queda hasta el pie
                  // (32 del cuerpo + 48 propios abajo).
                  if (centrada)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 80),
                      child: encabezado,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: soporte,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// "Login · Botón" (primario naranja o [secundario] con borde) y "Botón de
/// proveedor" ([icono] de 20 px delante del texto).
class BotonLogin extends StatelessWidget {
  const BotonLogin({
    super.key,
    required this.texto,
    required this.onPressed,
    this.secundario = false,
    this.icono,
    this.cargando = false,
    this.rellenoVertical = 14,
  });

  final String texto;
  final VoidCallback? onPressed;
  final bool secundario;
  final String? icono;
  final bool cargando;

  /// 12 en el de dos líneas de O2.
  final double rellenoVertical;

  @override
  Widget build(BuildContext context) {
    final fondo = secundario ? Colors.white : AppColors.jobAccent;
    final color = secundario ? AppColors.jobTextStrong : Colors.white;
    // El borde cuenta en el tamaño, como en el Figma.
    final borde = secundario ? 1.0 : 0.0;
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: fondo,
        disabledBackgroundColor: fondo,
        foregroundColor: color,
        disabledForegroundColor: color,
        side:
            secundario ? const BorderSide(color: AppColors.jobTextMuted) : null,
        shape: const StadiumBorder(),
        padding: EdgeInsets.symmetric(
            horizontal: (icono == null ? 24 : 20) + borde,
            vertical: rellenoVertical + borde),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: cargando
          ? SizedBox(
              height: 22,
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: color),
                ),
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                if (icono != null) svgLogin(icono!),
                Flexible(
                  child: Text(texto,
                      textAlign: TextAlign.center, style: EstiloLogin.boton),
                ),
              ],
            ),
    );
  }
}

/// Pantalla de opciones = fieldset: la [leyenda] es el título o la pregunta
/// ([pregunta] la pinta encima) y las opciones van a 10 px.
class GrupoOpciones extends StatelessWidget {
  const GrupoOpciones({
    super.key,
    required this.leyenda,
    required this.opciones,
    this.pregunta = false,
    this.error,
  });

  final String leyenda;
  final List<Widget> opciones;
  final bool pregunta;
  final String? error;

  @override
  Widget build(BuildContext context) => Semantics(
        role: SemanticsRole.radioGroup,
        label: leyenda,
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            if (pregunta)
              ExcludeSemantics(
                  child: Text(leyenda, style: EstiloLogin.pregunta)),
            ...opciones,
            if (error != null) ErrorLogin(error!),
          ],
        ),
      );
}

/// "Login · Opción" (tarjeta) y "Login · Opción de lista" ([fila]): radio o
/// [casilla], icono opcional, texto y descripción. Elegida: fondo salmón,
/// borde naranja de 2 px y texto en negrita.
class OpcionLogin extends StatelessWidget {
  const OpcionLogin({
    super.key,
    required this.texto,
    required this.seleccionada,
    required this.onTap,
    this.descripcion,
    this.icono,
    this.casilla = false,
    this.fila = false,
    this.resaltada = false,
    this.fondoBlanco = false,
  });

  final String texto;
  final bool seleccionada;
  final VoidCallback onTap;
  final String? descripcion;
  final String? icono;
  final bool casilla;
  final bool fila;

  /// Fila marcada con las flechas del teclado.
  final bool resaltada;

  /// Mi perfil: elegida con borde naranja sobre blanco, sin salmón.
  final bool fondoBlanco;

  @override
  Widget build(BuildContext context) {
    final borde = fila ? 0.0 : (seleccionada ? 2.0 : 1.0);
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(fila ? 8 : 12),
      side: fila
          ? BorderSide.none
          : BorderSide(
              color: seleccionada ? AppColors.jobAccent : AppColors.jobBorder,
              width: borde),
    );
    return Semantics(
      checked: seleccionada,
      inMutuallyExclusiveGroup: !casilla,
      child: Material(
        color: seleccionada && !fondoBlanco
            ? AppColors.jobAccentSoft
            : (resaltada ? AppColors.jobSurface : Colors.white),
        shape: forma,
        child: InkWell(
          onTap: onTap,
          customBorder: forma,
          // En la lista el foco se queda en el buscador (flechas y Enter).
          canRequestFocus: !fila,
          // El Figma suma el borde al relleno ("strokes included in layout"):
          // la elegida, con borde de 2, crece 2 px.
          child: Padding(
            padding: fila
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                : EdgeInsets.symmetric(
                    horizontal: 16 + borde, vertical: 14 + borde),
            child: Row(
              spacing: 12,
              children: [
                svgLogin(
                    '${casilla ? 'casilla' : 'radio'}${seleccionada ? '_on' : ''}'),
                if (icono != null)
                  svgLogin(icono!,
                      lado: 22,
                      color: seleccionada
                          ? AppColors.jobAccent
                          : AppColors.jobTextStrong),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(texto,
                          style: TextStyle(
                              fontSize: fila ? 15 : 16,
                              height: 1.361,
                              fontWeight: seleccionada
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: AppColors.black)),
                      if (descripcion != null)
                        Text(descripcion!,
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
      ),
    );
  }
}

/// "Login · Entrada": 13/16 de relleno, radio 10 y borde gris de 1 px; naranja
/// de 2 px [abierta], rojo de 2 px con [error] y fondo gris si está [vacia].
class CajaEntrada extends StatelessWidget {
  const CajaEntrada({
    super.key,
    required this.hijo,
    this.prefijo,
    this.sufijo,
    this.abierta = false,
    this.error = false,
    this.vacia = false,
  });

  final Widget hijo;
  final String? prefijo;
  final String? sufijo;
  final bool abierta;
  final bool error;
  final bool vacia;

  @override
  Widget build(BuildContext context) {
    final (color, ancho) = error
        ? (AppColors.jobError, 2.0)
        : abierta
            ? (AppColors.jobAccent, 2.0)
            : (AppColors.jobBorder, 1.0);
    // Container suma el borde al relleno, como el Figma ("strokes included in
    // layout"): abierta o con error, la caja crece 2 px.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: vacia ? AppColors.jobSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: ancho),
      ),
      child: Row(
        spacing: 10,
        children: [
          if (prefijo != null) svgLogin(prefijo!),
          Expanded(child: hijo),
          if (sufijo != null) svgLogin(sufijo!),
        ],
      ),
    );
  }
}

/// "Login · Entrada" con texto: [marcador] en gris hasta que se escribe.
class EntradaTexto extends StatelessWidget {
  const EntradaTexto({
    super.key,
    required this.controlador,
    required this.marcador,
    required this.foco,
    this.error = false,
    this.abierta = false,
    this.prefijo,
    this.oculto = false,
    this.teclado,
    this.accion = TextInputAction.next,
    this.formato,
    this.autocompletar,
    this.onEnviar,
    this.onCambio,
  });

  final TextEditingController controlador;
  final String marcador;
  final FocusNode foco;
  final bool error;

  /// Borde naranja: el campo editado en Mi perfil (P-J08).
  final bool abierta;
  final String? prefijo;
  final bool oculto;
  final TextInputType? teclado;
  final TextInputAction accion;
  final List<TextInputFormatter>? formato;
  final Iterable<String>? autocompletar;
  final VoidCallback? onEnviar;
  final ValueChanged<String>? onCambio;

  // Toda la caja lleva al campo, no solo la línea de texto: Día y Mes miden
  // 72 px y con el relleno apenas quedaba sitio donde pulsar.
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.text,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: foco.requestFocus,
          child: CajaEntrada(
            error: error,
            abierta: abierta,
            prefijo: prefijo,
            hijo: TextField(
              controller: controlador,
              focusNode: foco,
              obscureText: oculto,
              keyboardType: teclado,
              textInputAction: accion,
              inputFormatters: formato,
              autofillHints: autocompletar,
              onSubmitted: onEnviar == null ? null : (_) => onEnviar!(),
              onChanged: onCambio,
              style: EstiloLogin.valor,
              cursorColor: AppColors.black,
              decoration: InputDecoration.collapsed(
                  hintText: marcador, hintStyle: EstiloLogin.marcador),
            ),
          ),
        ),
      );
}

/// "Separador · o con tu correo": raya, texto y raya.
class SeparadorLogin extends StatelessWidget {
  const SeparadorLogin(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        spacing: 12,
        children: [
          const Expanded(
              child: Divider(
                  height: 1, thickness: 1, color: AppColors.jobBorderSoft)),
          Text(texto,
              style: const TextStyle(
                  fontSize: 13, height: 1.361, color: AppColors.jobTextMuted)),
          const Expanded(
              child: Divider(
                  height: 1, thickness: 1, color: AppColors.jobBorderSoft)),
        ],
      );
}

/// Campo con su etiqueta encima y, debajo, el error o la ayuda (6 px entre
/// cada parte). [debajo] va al final (la lista abierta de un selector).
class CampoLogin extends StatelessWidget {
  const CampoLogin({
    super.key,
    required this.campo,
    this.etiqueta,
    this.ayuda,
    this.error,
    this.enlaceError,
    this.debajo = const [],
  });

  final Widget campo;
  final String? etiqueta;
  final String? ayuda;
  final String? error;
  final (String, VoidCallback)? enlaceError;
  final List<Widget> debajo;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          if (etiqueta != null) Text(etiqueta!, style: EstiloLogin.etiqueta),
          Semantics(
            validationResult: error == null
                ? SemanticsValidationResult.none
                : SemanticsValidationResult.invalid,
            child: campo,
          ),
          if (error != null)
            ErrorLogin(error!, enlace: enlaceError)
          else if (ayuda != null)
            Text(ayuda!, style: EstiloLogin.ayuda),
          ...debajo,
        ],
      );
}

/// Símbolo en un círculo de color («!» de error y de aviso, «i» de info).
Widget signoLogin(String signo, Color color,
        {required double lado, required double letra}) =>
    Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(signo,
          style: TextStyle(
              fontSize: letra,
              fontWeight: FontWeight.w700,
              height: 1,
              color: Colors.white)),
    );

/// Icono de 56 px de las pantallas de mensaje: «!» ámbar o ✓ verde.
Widget iconoMensaje({bool exito = false}) => exito
    ? svgLogin('exito', lado: 56)
    : signoLogin('!', AppColors.jobDeadlineText, lado: 56, letra: 34);

/// Error bajo un campo (J9 · Faltan datos): «!» rojo de 18 px y el texto.
class ErrorLogin extends StatelessWidget {
  const ErrorLogin(this.texto, {super.key, this.enlace});

  final String texto;

  /// Parte del texto que es un enlace («recupera tu contraseña» en L1b).
  final (String, VoidCallback)? enlace;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            signoLogin('!', AppColors.jobError, lado: 18, letra: 11),
            Expanded(
              child: switch (enlace) {
                (final parte, final onTap) when texto.contains(parte) =>
                  TextoConEnlace(
                    antes: texto.substring(0, texto.indexOf(parte)),
                    enlace: parte,
                    despues:
                        texto.substring(texto.indexOf(parte) + parte.length),
                    onTap: onTap,
                    estilo: EstiloLogin.error,
                  ),
                _ => Text(texto, style: EstiloLogin.error),
              },
            ),
          ],
        ),
      );
}

/// "Aviso · información" (azul, «i») y "Aviso · atención" (ámbar, «!").
class AvisoLogin extends StatelessWidget {
  const AvisoLogin(this.texto, {super.key, this.atencion = false});

  final String texto;
  final bool atencion;

  @override
  Widget build(BuildContext context) {
    final color = atencion ? AppColors.jobDeadlineText : AppColors.jobSaved;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: atencion ? AppColors.jobDeadlineBg : AppColors.blueLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: atencion
                ? AppColors.jobDeadlineBorder
                : AppColors.jobInfoBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          signoLogin(atencion ? '!' : 'i', color, lado: 20, letra: 12),
          Expanded(
              child:
                  Text(texto, style: EstiloLogin.aviso.copyWith(color: color))),
        ],
      ),
    );
  }
}

/// "Login · Elemento elegido": etiqueta salmón con ✕ para quitarla.
class ChipElegido extends StatelessWidget {
  const ChipElegido({super.key, required this.texto, required this.onQuitar});

  final String texto;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
        decoration: BoxDecoration(
          color: AppColors.jobAccentSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.jobAccent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(texto, style: EstiloLogin.seleccionados),
            Semantics(
              button: true,
              label: 'Quitar $texto',
              excludeSemantics: true,
              child: InkWell(
                onTap: onQuitar,
                customBorder: const CircleBorder(),
                child: svgLogin('quitar', lado: 24),
              ),
            ),
          ],
        ),
      );
}

/// Enlace suelto («¿Has olvidado tu contraseña?», «Omitir esta pregunta»).
class EnlaceLogin extends StatelessWidget {
  const EnlaceLogin(this.texto, {super.key, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: InkWell(
          onTap: onTap,
          child:
              Text(texto, style: EstiloLogin.volver.merge(EstiloLogin.enlace)),
        ),
      );
}

/// Frase con un enlace dentro («¿Ya tienes una cuenta? Inicia sesión»). El
/// enlace es un widget para que se llegue a él con el tabulador.
class TextoConEnlace extends StatelessWidget {
  const TextoConEnlace({
    super.key,
    required this.antes,
    required this.enlace,
    required this.onTap,
    this.despues = '',
    this.estilo = EstiloLogin.secundario,
    this.estiloEnlace = EstiloLogin.enlace,
    this.alineacion = TextAlign.start,
  });

  final String antes;
  final String enlace;
  final VoidCallback onTap;
  final String despues;
  final TextStyle estilo;
  final TextStyle estiloEnlace;
  final TextAlign alineacion;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(style: estilo, children: [
          TextSpan(text: antes),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Semantics(
              link: true,
              child: InkWell(
                onTap: onTap,
                child: Text(enlace, style: estilo.merge(estiloEnlace)),
              ),
            ),
          ),
          TextSpan(text: despues),
        ]),
        textAlign: alineacion,
      );
}

/// Casilla de la Política de privacidad (O6, J9): el enlace abre la política
/// y el resto de la fila marca o desmarca.
class CasillaPrivacidad extends StatelessWidget {
  const CasillaPrivacidad({
    super.key,
    required this.valor,
    required this.onChanged,
    required this.onPolitica,
    this.error = false,
    this.foco,
  });

  final bool valor;
  final ValueChanged<bool> onChanged;
  final VoidCallback onPolitica;
  final bool error;
  final FocusNode? foco;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: valor,
        child: InkWell(
          focusNode: foco,
          onTap: () => onChanged(!valor),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              svgLogin('casilla${valor ? '_on' : error ? '_error' : ''}'),
              Expanded(
                child: TextoConEnlace(
                  antes: 'He leído y acepto la ',
                  enlace: 'Política de privacidad',
                  despues: '.',
                  onTap: onPolitica,
                  estilo: const TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppColors.jobTextStrong),
                ),
              ),
            ],
          ),
        ),
      );
}

/// "Login · Aviso de cuenta creada" en la pantalla de destino: el SnackBar
/// del ScaffoldMessenger sobrevive al cambio de ruta, es role=status y se va
/// solo a los 6 s.
void mostrarAvisoCuentaCreada(BuildContext context) => mostrarAvisoExito(
    context, 'Tu cuenta se ha creado. Te damos la bienvenida a YoüthAI.');

/// El mismo aviso verde con otro texto (Mi perfil: P-J05, P-J21, P-J22).
void mostrarAvisoExito(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 380,
        elevation: 0,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        duration: const Duration(seconds: 6),
        content: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.jobSuccessBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.jobSuccessBorder),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x1F0F1721),
                  offset: Offset(0, 8),
                  blurRadius: 24),
            ],
          ),
          child: Row(
            spacing: 12,
            children: [
              svgLogin('aviso_ok', lado: 22),
              Expanded(
                child: Text(
                  texto,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.361,
                      letterSpacing: 0,
                      color: AppColors.jobSuccess),
                ),
              ),
            ],
          ),
        ),
      ),
    );
