import 'package:equatable/equatable.dart';

import 'job_offer.dart';

/// Los tres tipos de oportunidad del diseño, cada uno con su badge.
enum OpportunityType {
  empleo('empleo', 'Empleo'),
  formacion('formacion', 'Formación'),
  personalizada('personalizada', 'Personalizada');

  const OpportunityType(this.key, this.label);
  final String key;
  final String label;

  static OpportunityType fromKey(Object? value) {
    return OpportunityType.values.firstWhere(
      (t) => t.key == value,
      orElse: () => OpportunityType.personalizada,
    );
  }
}

/// Estado de una oportunidad, que solo cambia el/la joven (Figma 14 · 14b).
/// Activas: «Sin solicitar» y «Solicitada»; inactivas: «Denegada» y
/// «Descartada», que se guardan 90 días.
enum OpportunityStatus {
  sinSolicitar('sin_solicitar', 'Sin solicitar'),
  solicitada('solicitada', 'Solicitada'),
  denegada('denegada', 'Denegada'),
  descartada('descartada', 'Descartada');

  const OpportunityStatus(this.key, this.label);
  final String key;
  final String label;

  bool get activa => this == sinSolicitar || this == solicitada;

  /// Las guardadas antes de los estados solo tenían `discarded`.
  static OpportunityStatus fromData(Map<String, dynamic> data) =>
      OpportunityStatus.values.firstWhere((s) => s.key == data['status'],
          orElse: () => data['discarded'] == true ? descartada : sinSolicitar);
}

/// Una fila del detalle desplegable: etiqueta a la izquierda, datos a la derecha.
class OpportunityDetailRow extends Equatable {
  const OpportunityDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  factory OpportunityDetailRow.fromMap(Map<String, dynamic> data) {
    return OpportunityDetailRow(
      label: data['label'] as String? ?? '',
      value: data['value'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {'label': label, 'value': value};

  @override
  List<Object?> get props => [label, value];
}

/// Un enlace oficial del detalle.
class OpportunityLink extends Equatable {
  const OpportunityLink({required this.label, required this.url});

  final String label;
  final String url;

  factory OpportunityLink.fromMap(Map<String, dynamic> data) {
    return OpportunityLink(
      label: data['label'] as String? ?? '',
      url: data['url'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {'label': label, 'url': url};

  @override
  List<Object?> get props => [label, url];
}

/// Una oportunidad guardada en users/{uid}/opportunities/{id}.
///
/// Sigue el contrato de la hoja "PARA DESARROLLO · Datos de las tarjetas de
/// oportunidad" del Figma. La regla que manda sobre todas: **un dato que no
/// existe no se pinta** — ni su etiqueta, ni su fila, ni un "Sin datos". Por eso
/// aquí casi todo es opcional y las listas llegan ya filtradas.
class SavedOpportunity extends Equatable {
  const SavedOpportunity({
    required this.id,
    required this.type,
    required this.title,
    this.entity = '',
    this.location = '',
    this.contextLabel = '',
    this.decisionChips = const [],
    this.deadlineChip = '',
    this.originLabel = '',
    this.isNew = false,
    this.detailRows = const [],
    this.links = const [],
    this.footer = '',
    this.order = 0,
    this.status = OpportunityStatus.sinSolicitar,
    this.sharedByName = '',
    this.sharedAt,
    this.link = '',
    this.customType = '',
    this.deadlineAt,
    this.remindBeforeDeadline = false,
    this.reminderDismissed = false,
    this.statusAt,
    this.enviadaPorNombre = '',
    this.mensajeEquipo = '',
  });

  final String id;
  final OpportunityType type;
  final String title;

  /// Empresa, centro u organización. Primer elemento de la línea 2.
  final String entity;

  /// Localidad o "Online". Segundo elemento de la línea 2.
  final String location;

  /// Tercer elemento de la línea 2: "Guardado el 3 sep 2026", "Inicio el 6 oct
  /// 2026"… Cambia según el tipo, por eso llega ya formateado.
  final String contextLabel;

  /// Chips blancos: los datos con los que se decide (experiencia, estudios,
  /// nota de corte, grado FP, requisitos previos).
  final List<String> decisionChips;

  /// Chip ámbar: la fecha que caduca (fin de inscripción, publicación).
  final String deadlineChip;

  /// Marcador de origen: "Compartida con Marta Rivas · hace 2 días".
  final String originLabel;

  /// Marcador "Nueva" (fondo naranja sólido).
  final bool isNew;

  final List<OpportunityDetailRow> detailRows;
  final List<OpportunityLink> links;

  /// Pie del detalle: "Guardado desde el buscador de empleo · Última revisión:
  /// hoy" o, en las personalizadas, "Oportunidad personalizada creada por ti…".
  final String footer;

  /// Quién del equipo de orientación la envió y su nota (14f: «Nota de Marta
  /// Rivas»). Vacíos si la guardó el/la joven.
  final String enviadaPorNombre;
  final String mensajeEquipo;

  /// Posición en el orden personalizado (flechas ↑/↓ y arrastre).
  final int order;

  final OpportunityStatus status;

  /// Pestaña «Inactivas»: «Denegada» o «Descartada».
  bool get inactiva => !status.activa;

  /// Nombre de la persona orientadora con quien se compartió, si se compartió.
  final String sharedByName;

  /// Cuándo se compartió. El "hace 2 días" del marcador se calcula al pintar,
  /// no se guarda: guardado se quedaría viejo.
  final DateTime? sharedAt;

  /// Enlace principal (la oferta en InfoJobs, la ficha del centro…).
  final String link;

  /// Tipo elegido en el formulario de alta manual (Empleo, Formación, Beca,
  /// Voluntariado u Otra). Es la etiqueta del badge; «Personalizada» va debajo.
  final String customType;

  /// Fecha límite en crudo, para poder reeditarla. El chip que se pinta es
  /// `deadlineChip`, ya formateado.
  final DateTime? deadlineAt;

  final bool remindBeforeDeadline;

  /// El aviso de plazo (01c) ya se cerró o se entró en la oportunidad: no
  /// vuelve a salir. Se reinicia al cambiar la fecha límite.
  final bool reminderDismissed;

  /// Cuándo pasó a inactiva. La pestaña Inactivas enseña "Descartada el …"
  /// o "Denegada el …" en lugar del "Guardado el …" original.
  final DateTime? statusAt;

  /// Enviada por su equipo de orientación («Recibida de Marta Rivas ·
  /// orientadora»): es lo que cuenta el filtro «Recibidas».
  bool get recibida => originLabel.isNotEmpty;

  /// Los chips tal como se pintan. Las ofertas de empleo guardadas antes de
  /// que los chips dijeran su categoría tienen la experiencia sola ("Al menos
  /// 3 años"): es el único chip sin "Categoría: ".
  List<String> get chips => type == OpportunityType.empleo
      ? [
          for (final chip in decisionChips)
            chip.contains(': ') ? chip : JobOffer.experienciaRequerida(chip),
        ]
      : decisionChips;

  /// Línea 2 del diseño: "Entidad · Localidad · contexto". Si falta un
  /// elemento se omite junto con su separador.
  String get contextLine {
    final tercero = (inactiva && statusAt != null)
        ? '${status.label} el ${_fechaCorta(statusAt!)}'
        : contextLabel;
    return [entity, location, tercero].where((p) => p.isNotEmpty).join(' · ');
  }

  static const _meses = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  static String _fechaCorta(DateTime d) => '${d.day} ${_meses[d.month - 1]} ${d.year}';

  /// Hay algo que enseñar al desplegar "Ver detalles".
  bool get hasDetail =>
      detailRows.isNotEmpty ||
      links.isNotEmpty ||
      footer.isNotEmpty ||
      mensajeEquipo.isNotEmpty;

  static String _string(Object? value) => value is String ? value.trim() : '';

  static List<String> _stringList(Object? value) {
    if (value is! List) return const [];
    return value.map(_string).where((v) => v.isNotEmpty).toList();
  }

  static List<T> _objectList<T>(Object? value, T Function(Map<String, dynamic>) build) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((m) => build(Map<String, dynamic>.from(m)))
        .toList();
  }

  factory SavedOpportunity.fromMap(Map<String, dynamic> data, String id) {
    return SavedOpportunity(
      id: id,
      type: OpportunityType.fromKey(data['type']),
      title: _string(data['title']),
      entity: _string(data['entity']),
      location: _string(data['location']),
      contextLabel: _string(data['contextLabel']),
      decisionChips: _stringList(data['decisionChips']),
      deadlineChip: _string(data['deadlineChip']),
      originLabel: _string(data['originLabel']),
      isNew: data['isNew'] == true,
      detailRows: _objectList(data['detailRows'], OpportunityDetailRow.fromMap)
          .where((r) => r.label.isNotEmpty && r.value.isNotEmpty)
          .toList(),
      links: _objectList(data['links'], OpportunityLink.fromMap)
          .where((l) => l.label.isNotEmpty && l.url.isNotEmpty)
          .toList(),
      footer: _string(data['footer']),
      order: (data['order'] as num?)?.toInt() ?? 0,
      status: OpportunityStatus.fromData(data),
      sharedByName: _string(data['sharedByName']),
      sharedAt: DateTime.tryParse(_string(data['sharedAt'])),
      link: _string(data['link']),
      customType: _string(data['customType']),
      deadlineAt: DateTime.tryParse(_string(data['deadlineAt'])),
      remindBeforeDeadline: data['remindBeforeDeadline'] == true,
      reminderDismissed: data['deadlineReminderDismissed'] == true,
      statusAt: DateTime.tryParse(
          _string(data['statusAt'] ?? data['discardedAt'])),
      enviadaPorNombre: _string(data['enviadaPorNombre']),
      mensajeEquipo: _string(data['mensajeEquipo']),
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type.key,
        'title': title,
        'entity': entity,
        'location': location,
        'contextLabel': contextLabel,
        'decisionChips': decisionChips,
        'deadlineChip': deadlineChip,
        'originLabel': originLabel,
        'isNew': isNew,
        'detailRows': detailRows.map((r) => r.toMap()).toList(),
        'links': links.map((l) => l.toMap()).toList(),
        'footer': footer,
        'order': order,
        'status': status.key,
        'sharedByName': sharedByName,
        'sharedAt': sharedAt?.toIso8601String() ?? '',
        'link': link,
        'customType': customType,
        'deadlineAt': deadlineAt?.toIso8601String() ?? '',
        'remindBeforeDeadline': remindBeforeDeadline,
        'deadlineReminderDismissed': reminderDismissed,
        'statusAt': statusAt?.toIso8601String() ?? '',
      };

  SavedOpportunity copyWith(
      {int? order,
      OpportunityStatus? status,
      DateTime? statusAt,
      bool? isNew,
      bool? reminderDismissed}) {
    return SavedOpportunity(
      id: id,
      type: type,
      title: title,
      entity: entity,
      location: location,
      contextLabel: contextLabel,
      decisionChips: decisionChips,
      deadlineChip: deadlineChip,
      originLabel: originLabel,
      isNew: isNew ?? this.isNew,
      detailRows: detailRows,
      links: links,
      footer: footer,
      order: order ?? this.order,
      status: status ?? this.status,
      sharedByName: sharedByName,
      sharedAt: sharedAt,
      link: link,
      customType: customType,
      deadlineAt: deadlineAt,
      remindBeforeDeadline: remindBeforeDeadline,
      reminderDismissed: reminderDismissed ?? this.reminderDismissed,
      statusAt: statusAt ?? this.statusAt,
      enviadaPorNombre: enviadaPorNombre,
      mensajeEquipo: mensajeEquipo,
    );
  }

  @override
  List<Object?> get props =>
      [id, order, status, isNew, sharedByName, sharedAt, reminderDismissed];
}
