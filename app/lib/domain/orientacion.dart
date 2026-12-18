import 'package:app/constants/proyectos.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Lo que ve el equipo de orientación (Figma OS01–OS13). Todo cuelga del
/// ámbito: `proyectos/{proyecto}/ambitos/{ambitoId}`, donde el ámbito es un
/// centro (Impulsa Centros) o un municipio (Impulsa Empleo Joven). Lo
/// escriben las funciones (vinculaciones, envíos); el equipo solo cambia el
/// estado de una vinculación.

DateTime? _fecha(Object? v) => switch (v) {
      Timestamp t => t.toDate(),
      String s => DateTime.tryParse(s),
      _ => null,
    };

String _texto(Object? v) => v is String ? v : '';

int _numero(Object? v) => v is num ? v.toInt() : 0;

/// "LG" de Lucía García (avatar de los participantes).
String inicialesDe(String nombre, String apellidos) {
  String primera(String s) => s.trim().isEmpty ? '' : s.trim()[0];
  return (primera(nombre) + primera(apellidos)).toUpperCase();
}

/// Quién es el/la orientador/a y en qué ámbitos trabaja (sus centros o su
/// municipio dentro de su proyecto).
class AmbitoOrientador {
  const AmbitoOrientador({
    required this.uid,
    required this.nombre,
    required this.proyecto,
    required this.ambitos,
  });

  final String uid;

  /// "Marta Rivas": firma los envíos y los cambios de estado.
  final String nombre;
  final String proyecto;
  final List<String> ambitos;

  /// Null si no tiene equipo (sin proyecto o sin centro/municipio).
  static AmbitoOrientador? deUsuario(String uid, Map<String, dynamic> d) {
    // Como ambitosDelOrientador (functions): un/a joven no tiene equipo que leer.
    if (d['role'] != 'Orientador') return null;
    final proyecto = _texto(d['proyecto']);
    // Solo los proyectos con equipo (nombreProyecto); 'ninguno' no tiene.
    if (!nombreProyecto.containsKey(proyecto)) return null;
    final ambitos = proyecto == impulsaCentros
        ? [for (final c in (d['centroIds'] as List? ?? const [])) '$c']
        : [if (_texto(d['municipioId']).isNotEmpty) _texto(d['municipioId'])];
    if (ambitos.isEmpty) return null;
    final nombre = [_texto(d['name']), _texto(d['surnames'])]
        .where((p) => p.trim().isNotEmpty)
        .join(' ');
    return AmbitoOrientador(
      uid: uid,
      nombre: nombre,
      proyecto: proyecto,
      ambitos: ambitos,
    );
  }

  String ruta(String ambito) => 'proyectos/$proyecto/ambitos/$ambito';
}

enum EstadoVinculacion {
  pendiente('pendiente'),
  activa('activa'),
  desactivada('desactivada'),
  rechazada('rechazada');

  const EstadoVinculacion(this.key);
  final String key;

  static EstadoVinculacion fromKey(Object? v) => values
      .firstWhere((e) => e.key == v, orElse: () => EstadoVinculacion.pendiente);
}

/// Un/a joven vinculado/a al ámbito, como lo deja la función en
/// `proyectos/{p}/ambitos/{a}/participantes/{uid}` (OS09–OS13).
class Participante {
  const Participante({
    required this.uid,
    required this.nombre,
    required this.apellidos,
    required this.email,
    required this.proyecto,
    required this.ambitoId,
    this.ambitoNombre = '',
    this.provincia = '',
    this.place = '',
    this.nacimiento,
    this.situacion = '',
    this.situacionOtra = '',
    this.objetivo = '',
    this.objetivoOtro = '',
    this.registradoEl,
    this.estado = EstadoVinculacion.pendiente,
    this.estadoEl,
    this.estadoPor,
    this.estadoPorNombre = '',
    this.vinculadaDesde,
    this.equipoVeOportunidades = false,
    this.total = 0,
    this.solicitadas = 0,
    this.enviadas = 0,
    this.solicitadasEnviadas = 0,
    this.ultimaActividad,
    this.ambitoAnterior,
  });

  final String uid;
  final String nombre;
  final String apellidos;
  final String email;
  final String proyecto;
  final String ambitoId;

  /// Nombre del centro o del municipio.
  final String ambitoNombre;

  /// Provincia del centro o del municipio (cabecera de «Para», OS06).
  final String provincia;

  /// Comunidad autónoma.
  final String place;
  final DateTime? nacimiento;
  final String situacion;
  final String situacionOtra;
  final String objetivo;
  final String objetivoOtro;
  final DateTime? registradoEl;
  final EstadoVinculacion estado;
  final DateTime? estadoEl;
  final String? estadoPor;
  final String estadoPorNombre;
  final DateTime? vinculadaDesde;
  final bool equipoVeOportunidades;
  final int total;
  final int solicitadas;
  final int enviadas;
  final int solicitadasEnviadas;
  final DateTime? ultimaActividad;

  /// Centro o municipio de antes si la vinculación llegó por un cambio desde
  /// Mi perfil (`anterior`, P-J10); null si es un registro nuevo.
  final String? ambitoAnterior;

  factory Participante.fromMap(Map<String, dynamic> d) {
    final o = d['oportunidades'] is Map
        ? Map<String, dynamic>.from(d['oportunidades'] as Map)
        : const <String, dynamic>{};
    return Participante(
      uid: _texto(d['uid']),
      nombre: _texto(d['nombre']),
      apellidos: _texto(d['apellidos']),
      email: _texto(d['email']),
      proyecto: _texto(d['proyecto']),
      ambitoId: _texto(d['ambitoId']),
      ambitoNombre: _texto(d['ambitoNombre']),
      provincia: _texto(d['ambitoProvincia']),
      place: _texto(d['place']),
      nacimiento: _fecha(d['nacimiento']),
      situacion: _texto(d['situacion']),
      situacionOtra: _texto(d['situacionOtra']),
      objetivo: _texto(d['objetivo']),
      objetivoOtro: _texto(d['objetivoOtro']),
      registradoEl: _fecha(d['registradoEl']),
      estado: EstadoVinculacion.fromKey(d['estado']),
      estadoEl: _fecha(d['estadoEl']),
      estadoPor: d['estadoPor'] as String?,
      estadoPorNombre: _texto(d['estadoPorNombre']),
      vinculadaDesde: _fecha(d['vinculadaDesde']),
      equipoVeOportunidades: d['equipoVeOportunidades'] == true,
      total: _numero(o['total']),
      solicitadas: _numero(o['solicitadas']),
      enviadas: _numero(o['enviadas']),
      solicitadasEnviadas: _numero(o['solicitadasEnviadas']),
      ultimaActividad: _fecha(d['ultimaActividad']),
      ambitoAnterior: d['anterior'] is Map
          ? _texto((d['anterior'] as Map)['ambitoNombre'])
          : null,
    );
  }

  String get ruta => 'proyectos/$proyecto/ambitos/$ambitoId/participantes/$uid';

  String get nombreCompleto =>
      [nombre, apellidos].where((p) => p.trim().isNotEmpty).join(' ');

  /// "Lucía García" en listas y chips: nombre y primer apellido.
  String get nombreCorto {
    final primero = apellidos.trim().split(RegExp(r'\s+')).first;
    return [nombre, primero].where((p) => p.trim().isNotEmpty).join(' ');
  }

  String get iniciales => inicialesDe(nombre, apellidos);

  int? edad(DateTime hoy) {
    final n = nacimiento;
    if (n == null) return null;
    var edad = hoy.year - n.year;
    if (hoy.month < n.month || (hoy.month == n.month && hoy.day < n.day)) {
      edad--;
    }
    return edad;
  }

  /// Con «Otra» se enseña lo que escribió.
  String get situacionTexto => situacion == 'Otra' && situacionOtra.isNotEmpty
      ? situacionOtra
      : situacion;
  String get objetivoTexto =>
      objetivo == 'Otro' && objetivoOtro.isNotEmpty ? objetivoOtro : objetivo;

  /// Lo que el equipo puede ver: todas si lo permite; si no, las que envió.
  int get oportunidadesVisibles => equipoVeOportunidades ? total : enviadas;
  int get solicitadasVisibles =>
      equipoVeOportunidades ? solicitadas : solicitadasEnviadas;
}

/// Un destinatario de un envío y el estado en que tiene la oportunidad (lo
/// cambia él/ella; el equipo solo lo ve).
class DestinatarioEnvio {
  const DestinatarioEnvio({
    required this.uid,
    required this.nombre,
    required this.apellidos,
    required this.estado,
    this.estadoEl,
  });

  final String uid;
  final String nombre;
  final String apellidos;
  final OpportunityStatus estado;
  final DateTime? estadoEl;

  String get nombreCorto {
    final primero = apellidos.trim().split(RegExp(r'\s+')).first;
    return [nombre, primero].where((p) => p.trim().isNotEmpty).join(' ');
  }

  String get iniciales => inicialesDe(nombre, apellidos);
}

/// Una oportunidad enviada por el equipo (OS01). Si los destinatarios eran de
/// varios ámbitos hay un doc por ámbito con el mismo `grupo`: aquí van juntos.
class Envio {
  const Envio({
    required this.grupo,
    required this.enviadaPor,
    required this.enviadaPorNombre,
    required this.enviadaEl,
    required this.oportunidad,
    required this.datos,
    required this.destinatarios,
    required this.rutas,
  });

  final String grupo;
  final String enviadaPor;
  final String enviadaPorNombre;
  final DateTime? enviadaEl;
  final SavedOpportunity oportunidad;

  /// Los datos tal cual se enviaron: «Compartir con más» los vuelve a mandar.
  final Map<String, dynamic> datos;
  final List<DestinatarioEnvio> destinatarios;

  /// Docs que lo forman (uno por ámbito): quitarlo del registro los borra.
  final List<String> rutas;

  /// Junta los docs de un mismo grupo y ordena del más reciente al más antiguo.
  static List<Envio> agrupar(Iterable<(String, Map<String, dynamic>)> docs) {
    final porGrupo = <String, List<(String, Map<String, dynamic>)>>{};
    for (final doc in docs) {
      final grupo =
          _texto(doc.$2['grupo']).isEmpty ? doc.$1 : _texto(doc.$2['grupo']);
      porGrupo.putIfAbsent(grupo, () => []).add(doc);
    }
    final envios = [
      for (final MapEntry(key: grupo, value: partes) in porGrupo.entries)
        _deDocs(grupo, partes),
    ]..sort((a, b) =>
        (b.enviadaEl ?? DateTime(0)).compareTo(a.enviadaEl ?? DateTime(0)));
    return envios;
  }

  static Envio _deDocs(
      String grupo, List<(String, Map<String, dynamic>)> partes) {
    final primero = partes.first.$2;
    final oportunidad = primero['oportunidad'] is Map
        ? Map<String, dynamic>.from(primero['oportunidad'] as Map)
        : <String, dynamic>{};
    final destinatarios = <DestinatarioEnvio>[];
    for (final (_, data) in partes) {
      final mapa = data['destinatarios'];
      if (mapa is! Map) continue;
      for (final MapEntry(key: uid, value: d) in mapa.entries) {
        if (d is! Map) continue;
        destinatarios.add(DestinatarioEnvio(
          uid: '$uid',
          nombre: _texto(d['nombre']),
          apellidos: _texto(d['apellidos']),
          estado: OpportunityStatus.fromData({'status': d['estado']}),
          estadoEl: _fecha(d['estadoEl']),
        ));
      }
    }
    destinatarios.sort((a, b) => a.nombreCorto.compareTo(b.nombreCorto));
    return Envio(
      grupo: grupo,
      enviadaPor: _texto(primero['enviadaPor']),
      enviadaPorNombre: _texto(primero['enviadaPorNombre']),
      enviadaEl: _fecha(primero['enviadaEl']),
      oportunidad: SavedOpportunity.fromMap(oportunidad, grupo),
      datos: oportunidad,
      destinatarios: destinatarios,
      rutas: [for (final (ruta, _) in partes) ruta],
    );
  }

  int cuantos(OpportunityStatus estado) =>
      destinatarios.where((d) => d.estado == estado).length;
}

/// Quien ya tiene la oferta de InfoJobs [offerId] por algún envío del equipo
/// («Compartida con N» cuenta personas, no envíos).
Set<String> conLaOferta(Iterable<Envio> envios, String offerId) => {
      for (final e in envios)
        if (e.datos['offerId'] == offerId)
          for (final d in e.destinatarios) d.uid,
    };

/// «Compartir con más»: quien ya la tiene del equipo (los de este envío y, si
/// es de InfoJobs, los de cualquier envío de la misma oferta) no vuelve a salir
/// en «Para»: duplicaría su tarjeta o llevaría su estado a otro envío.
Set<String> yaLaTienen(Iterable<Envio> envios, Envio envio) {
  final oferta = envio.datos['offerId'];
  return {
    for (final d in envio.destinatarios) d.uid,
    if (oferta is String) ...conLaOferta(envios, oferta),
  };
}

/// Nota privada de seguimiento (OS10): solo la ve quien la escribe.
class NotaSeguimiento {
  const NotaSeguimiento({
    required this.id,
    required this.participanteId,
    required this.texto,
    required this.creadaEl,
    this.editadaEl,
  });

  final String id;
  final String participanteId;
  final String texto;
  final DateTime creadaEl;
  final DateTime? editadaEl;

  factory NotaSeguimiento.fromMap(String id, Map<String, dynamic> d) =>
      NotaSeguimiento(
        id: id,
        participanteId: _texto(d['participanteId']),
        texto: _texto(d['texto']),
        // Recién creada, el serverTimestamp aún no ha vuelto: cuenta como ahora.
        creadaEl: _fecha(d['creadaEl']) ?? DateTime.now(),
        editadaEl: _fecha(d['editadaEl']),
      );
}
