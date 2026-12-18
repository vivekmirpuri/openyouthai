import 'dart:async';

import 'package:app/data/orientacion_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// La primera lectura la deniegan las reglas (vinculación desactivada); las
/// siguientes, no.
class _RepoFalso implements OrientacionRepository {
  var lecturas = 0;

  @override
  Stream<List<OportunidadDeParticipante>> watchOportunidadesDe(String uid,
          {required bool todas}) =>
      ++lecturas == 1
          ? Stream.error(FirebaseException(
              plugin: 'cloud_firestore', code: 'permission-denied'))
          : Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('las oportunidades de un participante se vuelven a leer tras «Deshacer»',
      () async {
    final repo = _RepoFalso();
    final participantes = StreamController<List<Participante>>();
    final container = ProviderContainer(overrides: [
      orientacionRepositoryProvider.overrideWithValue(repo),
      participantesProvider.overrideWith((ref) => participantes.stream),
    ]);
    addTearDown(container.dispose);
    Participante lucia(String estado) =>
        Participante.fromMap({'uid': 'lucia', 'estado': estado});

    container.listen(participantesProvider, (_, __) {});
    participantes.add([lucia('desactivada')]);
    await container.read(participantesProvider.future);
    final oportunidades = container.listen(
        oportunidadesDeParticipanteProvider(('lucia', true)), (_, __) {});
    await pumpEventQueue();
    expect(oportunidades.read().hasError, isTrue);

    participantes.add([lucia('activa')]);
    await pumpEventQueue();
    expect(oportunidades.read().value, isEmpty,
        reason: 'se quedaba con el error de cuando estaba desactivada');
    expect(repo.lecturas, 2);
  });
}
