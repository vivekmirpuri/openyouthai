import 'package:equatable/equatable.dart';

/// Una oferta de empleo tal y como la devuelve la callable `searchJobs`
/// (ya aplanada en el backend desde InfoJobs /api/9/offer).
class JobOffer extends Equatable {
  const JobOffer({
    required this.id,
    required this.title,
    required this.company,
    this.companyLogo = '',
    this.city = '',
    this.province = '',
    this.published,
    this.experienceMin = '',
    this.study = '',
    this.teleworking = '',
    this.workDay = '',
    this.contractType = '',
    this.salaryDescription = '',
    this.requirementMin = '',
    this.link = '',
  });

  final String id;
  final String title;
  final String company;
  final String companyLogo;
  final String city;
  final String province;
  final DateTime? published;
  final String experienceMin;
  final String study;
  final String teleworking;
  final String workDay;
  final String contractType;
  final String salaryDescription;
  final String requirementMin;
  final String link;

  /// "Grupo Ferro · Vigo" del diseño. Omite la provincia si repite la ciudad.
  String get companyAndPlace {
    final place = (province.isNotEmpty && province != city)
        ? [city, province].where((p) => p.isNotEmpty).join(', ')
        : city;
    return [company, place].where((p) => p.isNotEmpty).join(' · ');
  }

  /// Cada chip dice de qué es ("Jornada: Completa"), para que se entienda
  /// solo. Chips con borde del diseño: experiencia y estudios.
  List<String> get dataTags => [
        if (experienceMin.isNotEmpty) experienciaRequerida(experienceMin),
        if (study.isNotEmpty) 'Estudios: $study',
      ];

  /// Chips grises del diseño: modalidad, jornada y salario.
  List<String> get plainTags => [
        if (teleworking.isNotEmpty) 'Modalidad: $teleworking',
        if (workDay.isNotEmpty) 'Jornada: $workDay',
        if (_salario.isNotEmpty) 'Salario: $_salario',
      ];

  // InfoJobs manda este literal cuando la empresa no publica salario.
  String get _salario =>
      salaryDescription == 'Salario no disponible' ? '' : salaryDescription;

  /// "Experiencia requerida: ≥ 3 años". InfoJobs manda "Al menos 3 años"
  /// (≥), "Más de 5 años" (>) o "No Requerida"; lo demás va tal cual.
  static String experienciaRequerida(String valor) {
    final v = valor.trim();
    final anos = RegExp(r'^(al menos|más de)\s+(\d+)\s+años?$',
            caseSensitive: false)
        .firstMatch(v);
    final texto = anos != null
        ? '${anos[1]!.toLowerCase() == 'al menos' ? '≥' : '>'} ${anos[2]} '
            '${anos[2] == '1' ? 'año' : 'años'}'
        : RegExp(r'^(?:no requerida|sin experiencia)', caseSensitive: false)
                .hasMatch(v)
            ? 'Ninguna'
            : v;
    return 'Experiencia requerida: $texto';
  }

  List<String> get tags => [...dataTags, ...plainTags];

  /// "Grupo Ferro · Vigo · Publicada el 14 sep" del Figma (05); el año solo
  /// si no es el actual.
  String get subtitle {
    final when = published == null
        ? ''
        : 'Publicada el ${published!.year == DateTime.now().year ? formatDayMonth(published!) : formatShortDate(published!)}';
    return [companyAndPlace, when].where((p) => p.isNotEmpty).join(' · ');
  }

  static String _string(Object? value) => value is String ? value : '';

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  factory JobOffer.fromMap(Map<String, dynamic> data) {
    return JobOffer(
      id: _string(data['id']),
      title: _string(data['title']),
      company: _string(data['company']),
      companyLogo: _string(data['companyLogo']),
      city: _string(data['city']),
      province: _string(data['province']),
      published: _date(data['published']),
      experienceMin: _string(data['experienceMin']),
      study: _string(data['study']),
      teleworking: _string(data['teleworking']),
      workDay: _string(data['workDay']),
      contractType: _string(data['contractType']),
      salaryDescription: _string(data['salaryDescription']),
      requirementMin: _string(data['requirementMin']),
      link: _string(data['link']),
    );
  }

  /// Meses en castellano abreviados, como los pinta el Figma ("15 sep 2026").
  /// Se formatea a mano para no depender de initializeDateFormatting.
  static const _meses = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  static String formatShortDate(DateTime date) =>
      '${date.day} ${_meses[date.month - 1]} ${date.year}';

  /// Día y mes, sin año: es el formato de los chips ámbar ("Publicada el 14
  /// sep", "Inscripción hasta el 30 sep"), que hablan de algo inminente.
  static String formatDayMonth(DateTime date) =>
      '${date.day} ${_meses[date.month - 1]}';

  /// Lo que se guarda en Mis oportunidades, siguiendo el contrato de la hoja
  /// "PARA DESARROLLO · Datos de las tarjetas" del Figma para el tipo Empleo:
  /// dos chips blancos de decisión (experiencia y estudios) y un chip ámbar con
  /// la fecha de publicación. Lo que no existe, no se guarda.
  Map<String, dynamic> toSavedOpportunity({DateTime? savedAt}) {
    final now = savedAt ?? DateTime.now();
    return {
      'source': 'infojobs',
      'type': 'empleo',
      'offerId': id,
      'title': title,
      'entity': company,
      'location': city,
      'contextLabel': 'Guardado el ${formatShortDate(now)}',
      'decisionChips': dataTags,
      'deadlineChip':
          published == null ? '' : 'Publicada el ${formatDayMonth(published!)}',
      // Lo que da el buscador; detalleGuardado() lo completa con el detalle.
      'detailRows': [
        if (requirementMin.isNotEmpty)
          {'label': 'Requisitos', 'value': requirementMin},
        if (condicionesGuardadas().isNotEmpty)
          {'label': 'Condiciones', 'value': condicionesGuardadas()},
      ],
      'links': [
        if (link.isNotEmpty)
          {'label': 'Ver ficha completa en Infojobs', 'url': link},
      ],
      'footer': 'Guardado desde el buscador de empleo',
      'link': link,
      'status': 'sin_solicitar',
      'isNew': false,
    };
  }

  /// Fila "Condiciones" de la tarjeta guardada (hoja "PARA DESARROLLO" del
  /// Figma): jornada, modalidad, contrato y salario, más lo que añada el
  /// detalle (vacantes). Sin repetir lo que ya dice el título ("media
  /// jornada") ni el mismo dato dos veces.
  String condicionesGuardadas([String delDetalle = '']) {
    final titulo = title.toLowerCase();
    final partes = <String>[];
    for (final parte in [
      workDay,
      teleworking,
      contractType,
      _salario,
      ...delDetalle.split(' · '),
    ]) {
      final dato = parte.trim();
      final clave = dato.toLowerCase();
      if (dato.isEmpty || titulo.contains(clave)) continue;
      if (partes.any((p) => p.toLowerCase() == clave)) continue;
      partes.add(dato);
    }
    return partes.join(' · ');
  }

  /// Lo que el detalle de la oferta (`getJobDetail`) añade a la tarjeta
  /// guardada: las mismas filas y enlaces que el acordeón del buscador, para
  /// que en Mis oportunidades se vea lo mismo que al buscar.
  Map<String, dynamic> detalleGuardado(JobOfferDetail detalle) {
    final requisitos =
        detalle.requirements.isNotEmpty ? detalle.requirements : requirementMin;
    final condiciones = condicionesGuardadas(detalle.conditions);
    final oferta = detalle.link.isNotEmpty ? detalle.link : link;
    return {
      'detailRows': [
        if (detalle.functions.isNotEmpty)
          {'label': 'Funciones', 'value': detalle.functions},
        if (requisitos.isNotEmpty) {'label': 'Requisitos', 'value': requisitos},
        if (condiciones.isNotEmpty)
          {'label': 'Condiciones', 'value': condiciones},
      ],
      'links': [
        if (oferta.isNotEmpty)
          {'label': 'Ver ficha completa en Infojobs', 'url': oferta},
        if (detalle.externalUrlForm.isNotEmpty)
          {
            'label': 'Ver web de la empresa',
            'url': detalle.externalUrlForm,
          },
      ],
    };
  }

  @override
  List<Object?> get props => [id];
}

/// Detalle bajo el acordeón "Ver detalles" (callable `getJobDetail`).
class JobOfferDetail extends Equatable {
  const JobOfferDetail({
    required this.id,
    this.title = '',
    this.functions = '',
    this.requirements = '',
    this.conditions = '',
    this.studiesMin = '',
    this.experienceMin = '',
    this.link = '',
    this.externalUrlForm = '',
  });

  final String id;
  final String title;
  final String functions;
  final String requirements;
  final String conditions;
  final String studiesMin;
  final String experienceMin;
  final String link;
  final String externalUrlForm;

  factory JobOfferDetail.fromMap(Map<String, dynamic> data) {
    String get(String key) => data[key] is String ? data[key] as String : '';
    return JobOfferDetail(
      id: get('id'),
      title: get('title'),
      functions: get('functions'),
      requirements: get('requirements'),
      conditions: get('conditions'),
      studiesMin: get('studiesMin'),
      experienceMin: get('experienceMin'),
      link: get('link'),
      externalUrlForm: get('externalUrlForm'),
    );
  }

  @override
  List<Object?> get props => [id, functions, requirements, conditions];
}
