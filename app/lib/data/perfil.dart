import 'package:app/constants/proyectos.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Apartados de Mi perfil (Figma PERFIL ⚡️ opción A): en escritorio, tarjetas
/// de un único formulario; en móvil, subpáginas que guardan por separado.
enum Apartado {
  datos('Datos personales'),
  proyecto('Proyecto y ubicación'),
  situacion('Tu situación y objetivos');

  const Apartado(this.titulo);
  final String titulo;
}

/// Lo editable de Mi perfil: lo que se pide en el alta (página LOGIN). Se lee
/// del doc `users/{uid}` y [cambios] da lo que hay que escribir. El rol, el
/// correo y la forma de acceso no se editan aquí.
class Perfil {
  Perfil({
    required this.joven,
    this.nombre = '',
    this.apellidos = '',
    this.dia = '',
    this.mes = '',
    this.anio = '',
    this.proyecto,
    this.comunidad,
    Set<String>? centros,
    this.municipio,
    this.provincia,
    this.usarUbicacion = false,
    this.situacion,
    this.situacionOtra,
    this.objetivo,
    this.objetivoOtro,
  }) : centros = centros ?? {};

  factory Perfil.deUsuario(Map<String, dynamic> d) {
    final rol = d['role'];
    final nacimiento = d['birthdate'] is Timestamp
        ? (d['birthdate'] as Timestamp).toDate()
        : null;
    String? texto(Object? v) => v is String && v.isNotEmpty ? v : null;
    String dos(int n) => n.toString().padLeft(2, '0');
    return Perfil(
      joven: rol != 'Orientador',
      nombre: texto(d['name']) ?? '',
      apellidos: texto(d['surnames']) ?? '',
      dia: nacimiento == null ? '' : dos(nacimiento.day),
      mes: nacimiento == null ? '' : dos(nacimiento.month),
      anio: nacimiento == null ? '' : '${nacimiento.year}',
      proyecto: texto(d['proyecto']),
      comunidad: texto(d['place']),
      centros: {for (final c in (d['centroIds'] as List? ?? const [])) '$c'},
      municipio: texto(d['municipioId']),
      provincia: texto(d['provincia']),
      usarUbicacion: d['checkPlace'] == true,
      situacion: texto(d['situacion']),
      situacionOtra: texto(d['situacionOtra']),
      objetivo: texto(d['objetivo']),
      objetivoOtro: texto(d['objetivoOtro']),
    );
  }

  final bool joven;
  String nombre;
  String apellidos;
  String dia;
  String mes;
  String anio;
  String? proyecto;
  String? comunidad;
  final Set<String> centros;
  String? municipio;
  String? provincia;
  bool usarUbicacion;
  String? situacion;
  String? situacionOtra;
  String? objetivo;
  String? objetivoOtro;

  Perfil copia() => Perfil(
        joven: joven,
        nombre: nombre,
        apellidos: apellidos,
        dia: dia,
        mes: mes,
        anio: anio,
        proyecto: proyecto,
        comunidad: comunidad,
        centros: {...centros},
        municipio: municipio,
        provincia: provincia,
        usarUbicacion: usarUbicacion,
        situacion: situacion,
        situacionOtra: situacionOtra,
        objetivo: objetivo,
        objetivoOtro: objetivoOtro,
      );

  /// P-J09: al cambiar de proyecto se vacían comunidad y centro, municipio o
  /// provincia (las comunidades disponibles dependen del proyecto).
  void elegirProyecto(String nuevo) {
    if (nuevo == proyecto) return;
    proyecto = nuevo;
    elegirComunidad(null);
  }

  void elegirComunidad(String? nueva) {
    if (nueva != null && nueva == comunidad) return;
    comunidad = nueva;
    centros.clear();
    municipio = null;
    provincia = null;
  }

  /// Centros (Impulsa Centros) o municipio (Empleo Joven): el ámbito del equipo.
  List<String> get ambitos => switch (proyecto) {
        impulsaCentros => centros.toList(),
        impulsaEmpleoJoven => [if (municipio != null) municipio!],
        _ => const [],
      };

  DateTime? get _nacimiento {
    final (d, m, a) = (int.tryParse(dia), int.tryParse(mes), int.tryParse(anio));
    if (d == null || m == null || a == null) return null;
    final fecha = DateTime(a, m, d);
    return fecha.day == d && fecha.month == m ? fecha : null;
  }

  /// Lo que se guarda de cada apartado, en los campos de `users/{uid}`.
  Map<String, Object?> campos(Apartado apartado) => switch (apartado) {
        Apartado.datos => {
            'name': nombre.trim(),
            'surnames': apellidos.trim(),
            if (joven)
              'birthdate': _nacimiento == null ? null : Timestamp.fromDate(_nacimiento!),
          },
        Apartado.proyecto => {
            'proyecto': proyecto,
            'place': comunidad,
            'centroIds': proyecto == impulsaCentros ? (centros.toList()..sort()) : null,
            'municipioId': proyecto == impulsaEmpleoJoven ? municipio : null,
            'provincia': proyecto == sinProyecto ? provincia : null,
            'checkPlace': usarUbicacion,
          },
        Apartado.situacion => {
            'situacion': situacion,
            'situacionOtra': situacion == opcionesSituacion.last ? situacionOtra?.trim() : null,
            'objetivo': objetivo,
            'objetivoOtro': objetivo == opcionesObjetivo.last ? objetivoOtro?.trim() : null,
          },
      };

  List<Apartado> get apartados =>
      joven ? Apartado.values : const [Apartado.datos, Apartado.proyecto];

  /// Apartados con cambios respecto a [original] (marcan «Tienes cambios sin
  /// guardar» y activan «Guardar cambios»).
  Set<Apartado> distintos(Perfil original) => {
        for (final a in apartados)
          if (!_iguales(campos(a), original.campos(a))) a,
      };

  static bool _iguales(Map<String, Object?> a, Map<String, Object?> b) =>
      a.keys.every((k) => '${a[k]}' == '${b[k]}');

  /// Lo que se escribe para los [apartados]: lo vacío se borra del doc.
  Map<String, Object?> cambios(Iterable<Apartado> apartados) => {
        for (final a in apartados)
          for (final MapEntry(:key, :value) in campos(a).entries)
            key: value ?? FieldValue.delete(),
      };

  /// Errores al guardar (P-J04, P-J18, P-J19, P-O05), por campo y en el
  /// orden del formulario; la clave es el nombre que va en el resumen.
  Map<String, String> errores(Iterable<Apartado> apartados, {DateTime? hoy}) {
    final e = <String, String>{};
    if (apartados.contains(Apartado.datos)) {
      if (nombre.trim().isEmpty) e['Nombre'] = 'Escribe tu nombre.';
      // Sin proyecto (P-J03) los apellidos son opcionales, como en el alta.
      if (apellidos.trim().isEmpty && (!joven || proyecto != sinProyecto)) {
        e['Apellidos'] = 'Escribe tus apellidos.';
      }
      if (joven) {
        final fecha = _nacimiento;
        final ahora = hoy ?? DateTime.now();
        final error = [dia, mes, anio].any((s) => int.tryParse(s) == null)
            ? 'Escribe el día, el mes y el año.'
            : fecha == null
                ? 'Esta fecha no existe. Revisa el día y el mes.'
                : fecha.year < 1900 || fecha.isAfter(ahora)
                    ? 'Revisa el año.'
                    : DateTime(fecha.year + 16, fecha.month, fecha.day).isAfter(ahora)
                        ? 'Tienes que tener 16 años o más para usar YoüthAI. Si te equivocaste al registrarte, escribe a Soporte Técnico.'
                        : null;
        if (error != null) e['Fecha de nacimiento'] = error;
      }
    }
    if (apartados.contains(Apartado.proyecto)) {
      if (proyecto == null) e['Proyecto'] = 'Elige una opción.';
      if (comunidad == null) e['Comunidad autónoma'] = 'Elige tu comunidad autónoma.';
      switch (proyecto) {
        case impulsaCentros when centros.isEmpty:
          if (joven) {
            e['Centro'] = 'Elige tu centro.';
          } else {
            e['Centros'] = 'Elige al menos un centro.';
          }
        case impulsaEmpleoJoven when municipio == null:
          e['Municipio'] = 'Elige tu municipio.';
        case sinProyecto when provincia == null:
          e['Provincia'] = 'Elige tu provincia.';
      }
    }
    return e;
  }
}

/// «Revisa 2 campos: Nombre y Fecha de nacimiento.»
String resumenErrores(Iterable<String> campos) {
  final lista = campos.toList();
  final nombres = lista.length == 1
      ? lista.first
      : '${lista.sublist(0, lista.length - 1).join(', ')} y ${lista.last}';
  return 'Revisa ${lista.length} ${lista.length == 1 ? 'campo' : 'campos'}: $nombres.';
}
