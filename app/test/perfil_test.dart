import 'package:app/constants/proyectos.dart';
import 'package:app/data/perfil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final lucia = {
    'role': 'Joven',
    'name': 'Lucía',
    'surnames': 'Martín Rodríguez',
    'birthdate': Timestamp.fromDate(DateTime(2008, 3, 27)),
    'proyecto': impulsaCentros,
    'place': 'Andalucía',
    'centroIds': ['ies-los-alcores'],
    'checkPlace': true,
    'situacion': 'Estudio',
    'objetivo': 'Buscar una formación',
  };
  final hoy = DateTime(2026, 10, 30);

  test('lee el doc y sin tocar nada no hay cambios', () {
    final p = Perfil.deUsuario(lucia);
    expect((p.dia, p.mes, p.anio), ('27', '03', '2008'));
    expect(p.distintos(Perfil.deUsuario(lucia)), isEmpty);
    expect(p.errores(Apartado.values, hoy: hoy), isEmpty);
  });

  test('cambiar de proyecto vacía comunidad y ámbito (P-J09) y borra los campos', () {
    final original = Perfil.deUsuario(lucia);
    final p = original.copia()..elegirProyecto(impulsaEmpleoJoven);
    expect(p.comunidad, isNull);
    expect(p.centros, isEmpty);
    expect(p.distintos(original), {Apartado.proyecto});
    expect(p.errores([Apartado.proyecto]).keys, ['Comunidad autónoma', 'Municipio']);
    p
      ..elegirComunidad('Andalucía')
      ..municipio = 'cordoba';
    final cambios = p.cambios([Apartado.proyecto]);
    expect(cambios['municipioId'], 'cordoba');
    expect(cambios['centroIds'], FieldValue.delete());
  });

  test('errores de fecha y nombre con su resumen (P-J04, P-J18)', () {
    final p = Perfil.deUsuario(lucia)
      ..nombre = ' '
      ..dia = '31'
      ..mes = '02';
    final e = p.errores([Apartado.datos], hoy: hoy);
    expect(e['Fecha de nacimiento'], 'Esta fecha no existe. Revisa el día y el mes.');
    expect(resumenErrores(e.keys), 'Revisa 2 campos: Nombre y Fecha de nacimiento.');

    p
      ..nombre = 'Lucía'
      ..dia = '1'
      ..mes = '1'
      ..anio = '2011';
    expect(p.errores([Apartado.datos], hoy: hoy).values.single,
        startsWith('Tienes que tener 16 años o más'));
  });

  test('orientador/a: sin fecha ni situación y al menos un centro (P-O05)', () {
    final p = Perfil.deUsuario({...lucia, 'role': 'Orientador', 'centroIds': []});
    expect(p.apartados, [Apartado.datos, Apartado.proyecto]);
    expect(p.campos(Apartado.datos).containsKey('birthdate'), isFalse);
    expect(p.errores(p.apartados).keys, ['Centros']);
  });

  test('sin proyecto los apellidos son opcionales (P-J03)', () {
    final p = Perfil.deUsuario({
      ...lucia,
      'surnames': '',
      'proyecto': sinProyecto,
      'provincia': 'Sevilla',
    });
    expect(p.errores(Apartado.values, hoy: hoy), isEmpty);
  });
}
