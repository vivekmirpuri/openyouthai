/// Valores de los desplegables del buscador de empleo.
///
/// Son copia literal de los diccionarios de InfoJobs
/// (GET /api/1/dictionary/{province|workday|teleworking|experience-min}),
/// comprobados contra la API el 2026-09-17. Son enums cortos y estables: se
/// dejan como constantes para no gastar una llamada por cada apertura de la
/// pantalla.
/// ponytail: si InfoJobs añade valores, se refresca a mano desde el diccionario.
class JobFilterOption {
  const JobFilterOption(this.key, this.label);

  /// Valor que viaja a InfoJobs. Vacío = "sin filtro".
  final String key;

  /// Etiqueta que ve la persona usuaria.
  final String label;
}

/// Las 52 provincias de España, por orden alfabético. El buscador consulta
/// InfoJobs en directo, así que vale cualquiera (el chat solo tiene las que
/// recorre `updateAllJobs` en functions/index.js).
const List<JobFilterOption> jobProvinces = [
  JobFilterOption('', 'Provincia'),
  JobFilterOption('a-coruna', 'A Coruña'),
  JobFilterOption('alava-araba', 'Álava/Araba'),
  JobFilterOption('albacete', 'Albacete'),
  JobFilterOption('alicante-alacant', 'Alicante/Alacant'),
  JobFilterOption('almeria', 'Almería'),
  JobFilterOption('asturias', 'Asturias'),
  JobFilterOption('avila', 'Ávila'),
  JobFilterOption('badajoz', 'Badajoz'),
  JobFilterOption('barcelona', 'Barcelona'),
  JobFilterOption('burgos', 'Burgos'),
  JobFilterOption('caceres', 'Cáceres'),
  JobFilterOption('cadiz', 'Cádiz'),
  JobFilterOption('cantabria', 'Cantabria'),
  JobFilterOption('castellon-castello', 'Castellón/Castelló'),
  JobFilterOption('ceuta', 'Ceuta'),
  JobFilterOption('ciudad-real', 'Ciudad Real'),
  JobFilterOption('cordoba', 'Córdoba'),
  JobFilterOption('cuenca', 'Cuenca'),
  JobFilterOption('girona', 'Girona'),
  JobFilterOption('granada', 'Granada'),
  JobFilterOption('guadalajara', 'Guadalajara'),
  JobFilterOption('guipuzcoa-gipuzkoa', 'Guipúzcoa/Gipuzkoa'),
  JobFilterOption('huelva', 'Huelva'),
  JobFilterOption('huesca', 'Huesca'),
  JobFilterOption('illes-balears', 'Islas Baleares/Illes Balears'),
  JobFilterOption('jaen', 'Jaén'),
  JobFilterOption('la-rioja', 'La Rioja'),
  JobFilterOption('las-palmas', 'Las Palmas'),
  JobFilterOption('leon', 'León'),
  JobFilterOption('lleida', 'Lleida'),
  JobFilterOption('lugo', 'Lugo'),
  JobFilterOption('madrid', 'Madrid'),
  JobFilterOption('malaga', 'Málaga'),
  JobFilterOption('melilla', 'Melilla'),
  JobFilterOption('murcia', 'Murcia'),
  JobFilterOption('navarra', 'Navarra'),
  JobFilterOption('ourense', 'Ourense'),
  JobFilterOption('palencia', 'Palencia'),
  JobFilterOption('pontevedra', 'Pontevedra'),
  JobFilterOption('salamanca', 'Salamanca'),
  JobFilterOption('santa-cruz-de-tenerife', 'Santa Cruz de Tenerife'),
  JobFilterOption('segovia', 'Segovia'),
  JobFilterOption('sevilla', 'Sevilla'),
  JobFilterOption('soria', 'Soria'),
  JobFilterOption('tarragona', 'Tarragona'),
  JobFilterOption('teruel', 'Teruel'),
  JobFilterOption('toledo', 'Toledo'),
  JobFilterOption('valencia-valencia', 'Valencia/València'),
  JobFilterOption('valladolid', 'Valladolid'),
  JobFilterOption('vizcaya-bizkaia', 'Vizcaya/Bizkaia'),
  JobFilterOption('zamora', 'Zamora'),
  JobFilterOption('zaragoza', 'Zaragoza'),
];

/// Claves de InfoJobs de las provincias de cada comunidad de `ccaas`.
const Map<String, List<String>> provinciasPorComunidad = {
  'Andalucía': [
    'almeria',
    'cadiz',
    'cordoba',
    'granada',
    'huelva',
    'jaen',
    'malaga',
    'sevilla'
  ],
  'Aragón': ['huesca', 'teruel', 'zaragoza'],
  'Canarias': ['las-palmas', 'santa-cruz-de-tenerife'],
  'Cantabria': ['cantabria'],
  'Castilla y León': [
    'avila',
    'burgos',
    'leon',
    'palencia',
    'salamanca',
    'segovia',
    'soria',
    'valladolid',
    'zamora'
  ],
  'Castilla-La Mancha': [
    'albacete',
    'ciudad-real',
    'cuenca',
    'guadalajara',
    'toledo'
  ],
  'Cataluña': ['barcelona', 'girona', 'lleida', 'tarragona'],
  'Ceuta': ['ceuta'],
  'Comunidad de Madrid': ['madrid'],
  'Comunidad Valenciana': [
    'alicante-alacant',
    'castellon-castello',
    'valencia-valencia'
  ],
  'Extremadura': ['badajoz', 'caceres'],
  'Galicia': ['a-coruna', 'lugo', 'ourense', 'pontevedra'],
  'Islas Baleares': ['illes-balears'],
  'La Rioja': ['la-rioja'],
  'Melilla': ['melilla'],
  'Navarra': ['navarra'],
  'País Vasco': ['alava-araba', 'guipuzcoa-gipuzkoa', 'vizcaya-bizkaia'],
  'Principado de Asturias': ['asturias'],
  'Región de Murcia': ['murcia'],
};

/// Para comparar provincias sin tildes, eñes ni mayúsculas ("cadiz" encuentra
/// "Cádiz", "coruna" encuentra "A Coruña").
String sinTildes(String texto) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñç';
  const sin = 'aaaaeeeeiiiioooouuuunc';
  final buffer = StringBuffer();
  for (final c in texto.trim().toLowerCase().split('')) {
    final i = con.indexOf(c);
    buffer.write(i < 0 ? c : sin[i]);
  }
  return buffer.toString();
}

/// El desplegable de provincias con las de la comunidad de la persona
/// primero; el resto, en orden alfabético.
List<JobFilterOption> provinciasPara(String? comunidad) {
  final propias = provinciasPorComunidad[comunidad] ?? const <String>[];
  return [
    jobProvinces.first,
    ...jobProvinces.where((p) => propias.contains(p.key)),
    ...jobProvinces.skip(1).where((p) => !propias.contains(p.key)),
  ];
}

/// Jornada (`workday`). Se agrupan las parciales/intensivas del diccionario en
/// las opciones que pide el diseño; el resto son ruido para una persona joven.
const List<JobFilterOption> jobWorkdays = [
  JobFilterOption('', 'Jornada'),
  JobFilterOption('completa', 'Jornada completa'),
  JobFilterOption('parcial-indiferente', 'Media jornada'),
  JobFilterOption('parcial-manana', 'Parcial · Mañana'),
  JobFilterOption('parcial-tarde', 'Parcial · Tarde'),
  JobFilterOption('intensiva-indiferente', 'Jornada intensiva'),
  JobFilterOption('indiferente', 'Indiferente'),
];

/// Modalidad (`teleworking`).
const List<JobFilterOption> jobTeleworkings = [
  JobFilterOption('', 'Modalidad'),
  JobFilterOption('trabajo-solo-presencial', 'Presencial'),
  JobFilterOption('teletrabajo-posible', 'Híbrido'),
  JobFilterOption('solo-teletrabajo', 'Solo teletrabajo'),
];

/// Experiencia mínima (`experienceMin`).
const List<JobFilterOption> jobExperiences = [
  JobFilterOption('', 'Experiencia'),
  JobFilterOption('no-requerida', 'Sin experiencia previa'),
  JobFilterOption('al-menos-1-ano', 'Al menos 1 año'),
  JobFilterOption('al-menos-2-anos', 'Al menos 2 años'),
  JobFilterOption('al-menos-3-anos', 'Al menos 3 años'),
];

/// "Ordenar: …" de la cabecera de resultados.
const List<JobFilterOption> jobOrders = [
  JobFilterOption('updated-desc', 'Recientes'),
  JobFilterOption('relevancia-desc', 'Relevancia'),
  JobFilterOption('title', 'Título (A-Z)'),
  JobFilterOption('author', 'Empresa (A-Z)'),
];
