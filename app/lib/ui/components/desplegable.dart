import 'package:app/constants/colors.dart';
import 'package:flutter/material.dart';

/// Desplegable de Mis oportunidades ("Desplegable · Tipo de oportunidad" y
/// "Opción · Desplegable" del Figma): el menú se abre bajo el disparador y la
/// opción actual lleva fondo y ✓. Cada pantalla pinta su disparador con
/// [builder], que sabe si el menú está abierto (borde naranja, flecha arriba).
class Desplegable<T> extends StatelessWidget {
  const Desplegable({
    super.key,
    required this.valor,
    required this.opciones,
    required this.onChanged,
    required this.builder,
    this.radio = 10,
    this.anchoMenu,
  });

  final T valor;
  final List<(T, String)> opciones;
  final ValueChanged<T> onChanged;
  final Widget Function(BuildContext context, bool abierto, String etiqueta)
      builder;

  /// Radio del disparador, para que el efecto al pulsar no se salga de él.
  final double radio;

  /// Ancho del menú; por defecto, el del disparador.
  final double? anchoMenu;

  @override
  Widget build(BuildContext context) {
    final etiqueta = opciones
        .firstWhere((o) => o.$1 == valor, orElse: () => opciones.first)
        .$2;
    return LayoutBuilder(
      builder: (context, constraints) => MenuAnchor(
        alignmentOffset: const Offset(0, 6),
        // Sin esto el panel mide lo que su contenido, no lo que el campo.
        crossAxisUnconstrained: false,
        style: estiloMenuDesplegable(anchoMenu ??
            (constraints.hasBoundedWidth ? constraints.maxWidth : 220)),
        menuChildren: [
          for (final (opcion, texto) in opciones)
            OpcionDesplegable(
              texto: texto,
              seleccionada: opcion == valor,
              onPressed: () => onChanged(opcion),
            ),
        ],
        builder: (context, menu, _) => Semantics(
          button: true,
          expanded: menu.isOpen,
          child: InkWell(
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            borderRadius: BorderRadius.circular(radio),
            child: builder(context, menu.isOpen, etiqueta),
          ),
        ),
      ),
    );
  }
}

/// Panel del menú: blanco, borde gris y 6 px de aire alrededor de las opciones.
MenuStyle estiloMenuDesplegable(double ancho) => MenuStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.white),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(8),
      shadowColor: const WidgetStatePropertyAll(_sombra),
      shape: const WidgetStatePropertyAll(_formaMenu),
      padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
      minimumSize: WidgetStatePropertyAll(Size(ancho, 0)),
      maximumSize: WidgetStatePropertyAll(Size(ancho, 360)),
    );

/// El mismo panel fuera de un MenuAnchor (las opciones del buscador de
/// provincia).
Widget panelDesplegable({required double ancho, required Widget child}) =>
    Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: _sombra,
      shape: _formaMenu,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(minWidth: ancho, maxWidth: ancho, maxHeight: 280),
        child: Padding(padding: const EdgeInsets.all(6), child: child),
      ),
    );

// La sombra del Figma (0 8 24 rgba(15,23,33,.12)) con la elevación de Material:
// el color va opaco porque Material ya la aclara.
const _sombra = Color(0xFF0F1721);
const _formaMenu = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(10)),
  side: BorderSide(color: AppColors.grayExtraLight),
);

/// "Opción · Desplegable": por defecto texto normal; la seleccionada, con fondo
/// salmón, texto naranja oscuro y ✓.
class OpcionDesplegable extends StatelessWidget {
  const OpcionDesplegable({
    super.key,
    required this.texto,
    required this.seleccionada,
    required this.onPressed,
    this.resaltada = false,
    this.focoAlPasar = true,
  });

  final String texto;
  final bool seleccionada;
  final VoidCallback onPressed;

  /// Resaltado de las flechas del teclado cuando el foco no está en la opción.
  final bool resaltada;

  /// Fuera de un MenuAnchor va a false: el foco debe seguir en el campo.
  final bool focoAlPasar;

  @override
  Widget build(BuildContext context) {
    final fondo = seleccionada
        ? AppColors.jobAccentSoft
        : (resaltada ? AppColors.jobSurface : Colors.transparent);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: MenuItemButton(
        onPressed: onPressed,
        requestFocusOnHover: focoAlPasar,
        trailingIcon: seleccionada
            ? const Icon(Icons.check, size: 16, color: AppColors.jobAccent)
            : null,
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(fondo),
          overlayColor: WidgetStateProperty.resolveWith((estados) =>
              estados.contains(WidgetState.hovered) ||
                      estados.contains(WidgetState.focused)
                  ? AppColors.black.withValues(alpha: 0.04)
                  : null),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)))),
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          minimumSize: const WidgetStatePropertyAll(Size(0, 41)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          texto,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium!.merge(TextStyle(
                fontSize: 14,
                height: 1.5,
                fontWeight: seleccionada ? FontWeight.w600 : FontWeight.w400,
                color: seleccionada ? AppColors.jobAccentDark : AppColors.black,
              )),
        ),
      ),
    );
  }
}
