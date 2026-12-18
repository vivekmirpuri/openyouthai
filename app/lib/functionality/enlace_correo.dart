/// Sin sesión, un enlace de correo a la app pasa por el login y vuelve a su
/// destino, en vez de abrir una lista vacía que parece que no hay nada.
String? aLoginSinSesion(Object? usuario, Uri destino) => usuario != null
    ? null
    : Uri(path: '/login', queryParameters: {'volver': destino.toString()})
        .toString();

/// El `volver` del login: solo rutas de la app, nada que salga del dominio.
String? rutaDeVuelta(String? volver) =>
    volver != null && volver.startsWith('/') && !volver.startsWith('//')
        ? volver
        : null;
