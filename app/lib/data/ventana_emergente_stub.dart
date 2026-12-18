/// Fuera de la web no se llega con «atrás» del navegador.
bool llegoConAtras() => false;

/// Fuera de la web no hay ventana que vigilar.
Future<T> vigilarVentana<T>(Future<T> Function() abrir,
        {required void Function() alCerrar, String? origenAuth}) =>
    abrir();
