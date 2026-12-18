import 'dart:math' as math;

/// Margen lateral que centra un bloque de [ancho] (con [relleno] dentro) en
/// una lista que ocupa toda la pantalla.
///
/// La lista no se encierra en un ConstrainedBox: así la rueda del ratón
/// también desplaza sobre los laterales en blanco y la barra de scroll va al
/// borde de la pantalla, no pegada al contenido.
double margenCentrado(double disponible, double ancho, double relleno) =>
    math.max(0.0, (disponible - ancho) / 2) + relleno;
