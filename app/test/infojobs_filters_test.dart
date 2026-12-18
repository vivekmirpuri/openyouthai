import 'package:app/constants/infojobs_filters.dart';
import 'package:app/data/ccas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada comunidad tiene sus provincias y cada provincia una sola comunidad', () {
    final claves = jobProvinces.skip(1).map((p) => p.key).toList();
    expect(claves.toSet().length, 52);
    expect(provinciasPorComunidad.keys.toSet(), ccaas.toSet(),
        reason: 'mismo nombre que el que se guarda en users/{uid}.place');
    final repartidas = provinciasPorComunidad.values.expand((p) => p).toList();
    expect(repartidas..sort(), claves..sort());
  });

  test('las provincias de la comunidad de la persona van primero', () {
    final gallegas = provinciasPara('Galicia').map((p) => p.key).take(5);
    expect(gallegas, ['', 'a-coruna', 'lugo', 'ourense', 'pontevedra']);
    expect(provinciasPara('Galicia').length, 53);
    expect(provinciasPara(null), jobProvinces);
  });
}
