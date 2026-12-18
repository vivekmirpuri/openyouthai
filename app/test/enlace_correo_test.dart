import 'package:app/functionality/enlace_correo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final enlace = Uri.parse('/oportunidades?recibidas=1');

  test('sin sesión, el enlace del correo pasa por el login y vuelve', () {
    final aLogin = aLoginSinSesion(null, enlace)!;
    expect(Uri.parse(aLogin).path, '/login');
    expect(rutaDeVuelta(Uri.parse(aLogin).queryParameters['volver']),
        '/oportunidades?recibidas=1');
  });

  test('con sesión no se redirige', () {
    expect(aLoginSinSesion(Object(), enlace), isNull);
  });

  test('volver solo acepta rutas de la app', () {
    expect(rutaDeVuelta(null), isNull);
    expect(rutaDeVuelta('https://otro.sitio/x'), isNull);
    expect(rutaDeVuelta('//otro.sitio/x'), isNull);
  });
}
