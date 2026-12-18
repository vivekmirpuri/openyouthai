import 'package:app/constants/proyectos.dart';
import 'dart:async';
import 'dart:convert';

import 'package:app/constants/colors.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/analytics_service.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/ccas.dart';
import 'package:app/data/registro_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:app/ui/components/selector_con_buscador.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:universal_html/html.dart' as html;
import 'package:url_launcher/url_launcher.dart';

/// Pasos del alta (Figma LOGIN v2 · ALTA ORIENTADOR/A y ALTA JOVEN). La ruta
/// es /registro/<nombre del paso>.
enum Paso {
  rol, // O1 · J1
  acceso, // O2
  otraOrganizacion, // O2d
  fecha, // J2
  menor, // J2a
  cuenta, // J3
  confirmaCorreo, // V1
  proyecto, // O3 · J4
  comunidad, // O4 · J5a/b/c
  centros, // O5A · J6a
  municipio, // O5B · J6b
  provincia, // J6c
  situacion, // J7
  objetivo, // J8
  nombre, // O6 · J9 · J9c
}

/// Contacto de O2d para quien no es de Ayuda en Acción.
// El de Soporte Técnico (APP_ADMIN_EMAIL en functions/index.js).
const correoOtraOrganizacion = 'youthAI@ayudaenaccion.org';

/// Las cuentas de orientación son solo del personal de Ayuda en Acción.
bool esCorreoAeA(String? correo) =>
    (correo ?? '').trim().toLowerCase().endsWith('@ayudaenaccion.org');

/// Fallos al entrar con Microsoft que no dicen nada de la cuenta (doble clic,
/// sin red, correo ya registrado con otro método, configuración del proyecto,
/// cuenta inhabilitada): llevan su aviso. Los demás llevan a O2d.
bool falloAjenoALaCuenta(String codigo) => const {
      'cancelled-popup-request',
      'network-request-failed',
      'account-exists-with-different-credential',
      'unauthorized-domain',
      'operation-not-allowed',
      'invalid-api-key',
      'app-not-authorized',
      'too-many-requests',
      'user-disabled',
    }.contains(codigo);

bool correoValido(String correo) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(correo.trim());

/// «Lucía Martín Rodríguez» → (Lucía, Martín Rodríguez).
(String, String) nombreYApellidos(String? completo) {
  final partes = (completo ?? '').trim().split(RegExp(r'\s+'));
  return (partes.first, partes.skip(1).join(' '));
}

/// Quita la cuenta de Auth en uso si no tiene alta (doc sin nombre): no se
/// guarda nada de quien no termina el registro (menores de 16, otra cuenta).
Future<void> descartarCuentaSinAlta(WidgetRef ref) async {
  final auth = ref.read(authRepositoryProvider);
  final usuario = auth.currentUser;
  if (usuario == null) return;
  final doc =
      await ref.read(userRepositoryProvider).fetchUser(userId: usuario.uid);
  if (doc?.name.isNotEmpty ?? false) return auth.signOut();
  try {
    await usuario.delete();
  } on FirebaseAuthException {
    await auth.signOut(); // requires-recent-login
  }
}

/// Respuestas del alta. Viven mientras la app está abierta para que «‹ Volver»
/// conserve lo respondido; se guardan en users/{uid} al finalizar (el rol y la
/// fecha del joven, al crear la cuenta: así le llega el correo de V1).
class Registro {
  String? rol;

  /// Proveedor de la cuenta de Auth ya creada: password, google.com o
  /// microsoft.com (de Ayuda en Acción).
  String? cuenta;

  /// La cuenta existía al empezar (login sin alta, L1c): no se pide otra.
  bool cuentaPrevia = false;
  String correo = '';
  String dia = '', mes = '', anio = '';
  DateTime? nacimiento;
  String? proyecto;
  String? comunidad;
  final centros = <String>{};
  String? municipio;
  String? provincia;
  String? situacion, situacionOtra;
  String? objetivo, objetivoOtro;
  String nombre = '';
  String apellidos = '';

  /// Sin rol elegido se cuentan los pasos del joven (Figma J1: «Paso 1 de 9»).
  bool get joven => rol != Strings.roleTeacher;

  Paso get _territorio => switch (proyecto) {
        impulsaEmpleoJoven => Paso.municipio,
        sinProyecto => Paso.provincia,
        _ => Paso.centros,
      };

  /// Rutas de las notas del Figma; con cuenta previa se salta J3 (joven) u O2
  /// (orientador/a con cuenta de Ayuda en Acción).
  List<Paso> get pasos => joven
      ? [
          Paso.rol,
          Paso.fecha,
          if (!cuentaPrevia) Paso.cuenta,
          Paso.proyecto,
          Paso.comunidad,
          _territorio,
          Paso.situacion,
          Paso.objetivo,
          Paso.nombre,
        ]
      : [
          Paso.rol,
          if (!(cuentaPrevia && cuenta == 'microsoft.com')) Paso.acceso,
          Paso.proyecto,
          Paso.comunidad,
          _territorio,
          Paso.nombre,
        ];

  /// Cambiar el proyecto o la comunidad deja sin valor lo que dependía de ellos.
  void elegirProyecto(String valor) {
    if (valor == proyecto) return;
    proyecto = valor;
    elegirComunidad(null);
  }

  void elegirComunidad(String? valor) {
    if (valor != null && valor == comunidad) return;
    comunidad = valor;
    centros.clear();
    municipio = null;
    provincia = null;
  }

  bool _respondido(Paso paso) => switch (paso) {
        Paso.rol => rol != null,
        Paso.acceso => cuenta == 'microsoft.com',
        Paso.fecha => nacimiento != null,
        Paso.cuenta => cuenta != null,
        Paso.proyecto => proyecto != null,
        Paso.comunidad => comunidad != null,
        Paso.centros => centros.isNotEmpty,
        Paso.municipio => municipio != null,
        Paso.provincia => provincia != null,
        Paso.situacion || Paso.objetivo => true, // opcionales
        Paso.otraOrganizacion ||
        Paso.menor ||
        Paso.confirmaCorreo ||
        Paso.nombre =>
          false,
      };

  /// El primer paso sin responder antes de [paso]: no se entra a mitad del
  /// alta (al recargar o con un enlace). Null si [paso] se puede mostrar.
  Paso? pendiente(Paso paso) => switch (paso) {
        Paso.otraOrganizacion || Paso.menor => const [Paso.rol],
        Paso.confirmaCorreo => const [Paso.rol, Paso.fecha, Paso.cuenta],
        _ => pasos.takeWhile((p) => p != paso),
      }
          .where((p) => !_respondido(p))
          .firstOrNull;

  /// Lo respondido va al sessionStorage de la pestaña: sobrevive a recargar
  /// y al redirect de Google y Microsoft en la PWA instalada.
  void guardar() => html.window.sessionStorage[_claveSesion] = jsonEncode({
        'rol': rol,
        'cuenta': cuenta,
        'cuentaPrevia': cuentaPrevia,
        'correo': correo,
        'dia': dia,
        'mes': mes,
        'anio': anio,
        'nacimiento': nacimiento?.toIso8601String(),
        'proyecto': proyecto,
        'comunidad': comunidad,
        'centros': centros.toList(),
        'municipio': municipio,
        'provincia': provincia,
        'situacion': situacion,
        'situacionOtra': situacionOtra,
        'objetivo': objetivo,
        'objetivoOtro': objetivoOtro,
        'nombre': nombre,
        'apellidos': apellidos,
      });

  static Registro leer() {
    final guardado = html.window.sessionStorage[_claveSesion];
    if (guardado == null) return Registro();
    final m = jsonDecode(guardado) as Map<String, dynamic>;
    return Registro()
      ..rol = m['rol']
      ..cuenta = m['cuenta']
      ..cuentaPrevia = m['cuentaPrevia'] ?? false
      ..correo = m['correo'] ?? ''
      ..dia = m['dia'] ?? ''
      ..mes = m['mes'] ?? ''
      ..anio = m['anio'] ?? ''
      ..nacimiento = DateTime.tryParse(m['nacimiento'] ?? '')
      ..proyecto = m['proyecto']
      ..comunidad = m['comunidad']
      ..centros.addAll([...?m['centros']].cast<String>())
      ..municipio = m['municipio']
      ..provincia = m['provincia']
      ..situacion = m['situacion']
      ..situacionOtra = m['situacionOtra']
      ..objetivo = m['objetivo']
      ..objetivoOtro = m['objetivoOtro']
      ..nombre = m['nombre'] ?? ''
      ..apellidos = m['apellidos'] ?? '';
  }

  Map<String, Object?> get datos => {
        // El del joven se guarda al crear la cuenta, con la fecha.
        if (!joven) 'role': Strings.roleTeacher,
        'place': comunidad,
        'proyecto': proyecto,
        if (proyecto == impulsaCentros) 'centroIds': centros.toList(),
        if (proyecto == impulsaEmpleoJoven) 'municipioId': municipio,
        if (proyecto == sinProyecto) 'provincia': provincia,
        if (joven) ...{
          'situacion': situacion,
          'situacionOtra': situacionOtra,
          'objetivo': objetivo,
          'objetivoOtro': objetivoOtro,
        },
        'name': nombre,
        'surnames': apellidos,
        'privacyAcceptedAt': FieldValue.serverTimestamp(),
      };
}

const _claveSesion = 'registro';

final registroProvider = Provider((ref) => Registro.leer());

/// Alta nueva (o la terminada): fuera lo guardado en la pestaña.
void reiniciarRegistro(WidgetRef ref) {
  html.window.sessionStorage.remove(_claveSesion);
  ref.invalidate(registroProvider);
}

/// go_router reutiliza la misma página en todos los pasos (/registro/:paso): la
/// clave da a cada paso su propio estado. Si no, la lista de centros, los
/// textos, los errores e initState se quedaban los del primer paso visitado.
class RegistroPage extends StatelessWidget {
  const RegistroPage({super.key, required this.paso});

  final Paso paso;

  @override
  Widget build(BuildContext context) =>
      _PasoDelAlta(key: ValueKey(paso), paso: paso);
}

class _PasoDelAlta extends ConsumerStatefulWidget {
  const _PasoDelAlta({super.key, required this.paso});

  final Paso paso;

  @override
  ConsumerState<_PasoDelAlta> createState() => _RegistroPageState();
}

class _RegistroPageState extends ConsumerState<_PasoDelAlta> {
  late final Registro _r;
  final _textos = <String, TextEditingController>{};

  /// Creados en el orden de la pantalla: el foco va al primero con error.
  final _focos = <String, FocusNode>{};
  final _errores = <String, String>{};
  bool _privacidad = false;

  /// Botón que está trabajando (uno a la vez).
  String? _cargando;
  Timer? _comprobarCorreo;
  late final Future<List<OpcionLista>> _opciones = _r.proyecto == impulsaCentros
      ? ref.read(registroRepositoryProvider).centros(_r.comunidad!)
      : ref
          .read(registroRepositoryProvider)
          .municipios(_r.proyecto!, _r.comunidad!);
  late final Future<List<String>> _comunidades =
      _r.proyecto == null || _r.proyecto == sinProyecto
          ? Future.value(ccaas)
      : ref.read(registroRepositoryProvider).comunidades(_r.proyecto!);

  @override
  void initState() {
    super.initState();
    _r = ref.read(registroProvider);
    // Google y Microsoft vuelven por redirect (PWA instalada, o navegador que
    // bloquea el popup), recargando la app en J3 u O2 (las respuestas vienen
    // del sessionStorage). Sin leerlo aquí, O2 se quedaba en bucle.
    if (kIsWeb && (widget.paso == Paso.cuenta || widget.paso == Paso.acceso)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ocupado('redirect',
              () async {
            // «Atrás» desde Microsoft: O2d sin esperar a getRedirectResult.
            if (widget.paso == Paso.acceso &&
                ref.read(authRepositoryProvider).volvioDeMicrosoftConAtras()) {
              return _ir(Paso.otraOrganizacion);
            }
            final credencial =
                await ref.read(firebaseAuthProvider).getRedirectResult();
            // Vuelta de Microsoft sin sesión: cuenta rechazada en su ventana.
            if (ref.read(authRepositoryProvider).volvioDeMicrosoftSinEntrar() &&
                widget.paso == Paso.acceso &&
                mounted) {
              return _ir(Paso.otraOrganizacion);
            }
            if (credencial.user == null || !mounted) return;
            final proveedor = credencial.credential?.providerId ??
                credencial.user!.providerData.firstOrNull?.providerId;
            if (proveedor == 'google.com' && widget.paso == Paso.cuenta) {
              await _conGoogle(credencial);
            } else if (proveedor == 'microsoft.com' &&
                widget.paso == Paso.acceso) {
              await _conAeA(credencial);
            }
          }));
    }
    // V1: al abrir el enlace en otra pestaña, esta también sigue.
    if (widget.paso == Paso.confirmaCorreo) {
      _comprobarCorreo = Timer.periodic(const Duration(seconds: 5), (_) async {
        if (await ref.read(authRepositoryProvider).activateIfEmailVerified() &&
            mounted) {
          _comprobarCorreo?.cancel();
          _siguiente();
        }
      });
    }
  }

  @override
  void dispose() {
    _comprobarCorreo?.cancel();
    for (final texto in _textos.values) {
      texto.dispose();
    }
    for (final foco in _focos.values) {
      foco.dispose();
    }
    super.dispose();
  }

  TextEditingController _texto(String clave, [String inicial = '']) =>
      _textos.putIfAbsent(clave, () => TextEditingController(text: inicial));

  FocusNode _foco(String clave) => _focos.putIfAbsent(clave, FocusNode.new);

  void _ir(Paso paso) {
    _r.guardar();
    context.go('/registro/${paso.name}');
  }

  /// «‹ Volver» conserva también lo escrito sin pulsar «Continuar»: cada paso
  /// tiene su propio estado y lo que sobrevive está en _r.
  void _volver(Paso paso) {
    String? escrito(String clave) => _textos[clave]?.text.trim();
    _r
      ..correo = escrito('correo') ?? _r.correo
      ..nombre = escrito('nombre') ?? _r.nombre
      ..apellidos = escrito('apellidos') ?? _r.apellidos;
    _ir(paso);
  }

  void _siguiente() {
    final pasos = _r.pasos;
    final i = pasos.indexOf(widget.paso);
    // V1 va detrás de J3.
    _ir(pasos[(i < 0 ? pasos.indexOf(Paso.cuenta) : i) + 1]);
  }

  void _avisar(String texto) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(texto)));

  /// Valida al pulsar el botón, no al escribir: pinta los errores, lleva el
  /// foco al primero y, si no hay, sigue.
  void _validar(Map<String, String?> errores, VoidCallback siguiente) {
    setState(() => _errores
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in errores.entries)
          if (value != null) key: value,
      }));
    if (_errores.isEmpty) return siguiente();
    _focos[_errores.keys.first]?.requestFocus();
  }

  /// Ejecuta [accion] con [clave] cargando; los fallos de Auth van a un aviso.
  Future<void> _ocupado(String clave, Future<void> Function() accion) async {
    if (_cargando != null) return;
    setState(() => _cargando = clave);
    try {
      await accion();
    } on FirebaseAuthException catch (e) {
      if (!mounted ||
          const {'popup-closed-by-user', 'cancelled-popup-request'}
              .contains(e.code)) {
        return;
      }
      _avisar(e.code == 'account-exists-with-different-credential'
          ? 'Ya tienes una cuenta con ese correo. Inicia sesión con el método que usaste al registrarte.'
          : 'No se pudo completar (${e.code}). Inténtalo de nuevo.');
    } catch (_) {
      if (mounted) _avisar('No se pudo completar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = null);
    }
  }

  /// El doc lo crea onUserCreated al dar de alta la cuenta: se espera a él.
  Future<void> _esperarDoc(String uid) => ref
      .read(userRepositoryProvider)
      .watchUser(userId: uid)
      .firstWhere((u) => u != null)
      .timeout(const Duration(seconds: 10));

  /// Rol y fecha del joven en cuanto hay cuenta (J3, o J2 con cuenta previa).
  Future<void> _guardarJoven() async {
    final uid = ref.read(authRepositoryProvider).currentUser!.uid;
    await _esperarDoc(uid);
    await ref.read(userRepositoryProvider).updateFields(userId: uid, data: {
      'role': Strings.roleStudent,
      'birthdate': Timestamp.fromDate(_r.nacimiento!),
    });
  }

  BotonLogin _continuar(String? error) => BotonLogin(
        texto: 'Continuar',
        onPressed: () => _validar({'opcion': error}, _siguiente),
      );

  PantallaLogin _pantalla({
    required String titulo,
    Widget? subtitulo,
    List<Widget> formulario = const [],
    double separacionFormulario = 22,
    List<Widget> acciones = const [],
  }) {
    final pasos = _r.pasos;
    final i = pasos.indexOf(widget.paso);
    return PantallaLogin(
      titulo: titulo,
      subtitulo: subtitulo,
      progreso: (i + 1, pasos.length),
      onVolver: i > 0 ? () => _volver(pasos[i - 1]) : null,
      formulario: formulario,
      separacionFormulario: separacionFormulario,
      acciones: acciones,
    );
  }

  Widget get _yaTienesCuenta => TextoConEnlace(
        antes: '¿Ya tienes una cuenta? ',
        enlace: 'Inicia sesión',
        onTap: () => context.go('/login'),
        alineacion: TextAlign.center,
      );

  @override
  Widget build(BuildContext context) => switch (widget.paso) {
        Paso.rol => _rol(),
        Paso.acceso => _acceso(),
        Paso.otraOrganizacion => _otraOrganizacion(),
        Paso.fecha => _fecha(),
        Paso.menor => _menor(),
        Paso.cuenta => _cuenta(),
        Paso.confirmaCorreo => _confirmaCorreo(),
        Paso.proyecto => _proyecto(),
        Paso.comunidad => _comunidad(),
        Paso.centros || Paso.municipio => _territorio(),
        Paso.provincia => _provincia(),
        Paso.situacion => _pregunta(
            titulo: '¿Cuál es tu situación ahora mismo?',
            opciones: opcionesSituacion,
            valor: _r.situacion,
            otra: _r.situacionOtra,
            guardar: (valor, otra) => _r
              ..situacion = valor
              ..situacionOtra = otra,
          ),
        Paso.objetivo => _pregunta(
            titulo: '¿Qué quieres conseguir?',
            opciones: opcionesObjetivo,
            valor: _r.objetivo,
            otra: _r.objetivoOtro,
            guardar: (valor, otra) => _r
              ..objetivo = valor
              ..objetivoOtro = otra,
          ),
        Paso.nombre => _nombreYPrivacidad(),
      };

  /// O1 · J1 · Rol
  Widget _rol() => _pantalla(
        titulo: 'Únete a YoüthAI\ny construye tu futuro',
        formulario: [
          GrupoOpciones(
            leyenda: '¿Cuál describe mejor tu rol?',
            pregunta: true,
            error: _errores['opcion'],
            opciones: [
              for (final (rol, texto, icono) in const [
                (Strings.roleStudent, 'Joven', 'joven'),
                (Strings.roleTeacher, 'Orientador/a', 'orientador'),
              ])
                OpcionLogin(
                  texto: texto,
                  icono: icono,
                  seleccionada: _r.rol == rol,
                  onTap: () => setState(() => _r.rol = rol),
                ),
            ],
          ),
        ],
        acciones: [
          BotonLogin(
            texto: 'Continuar',
            onPressed: () => _validar(
              {'opcion': _r.rol == null ? 'Elige tu rol para continuar.' : null},
              () {
                // Una cuenta de Microsoft no sirve para el alta de joven: J3.
                if (_r.joven && _r.cuenta == 'microsoft.com') {
                  _r
                    ..cuenta = null
                    ..cuentaPrevia = false;
                }
                _siguiente();
              },
            ),
          ),
          _yaTienesCuenta,
        ],
      );

  /// O2 · Forma de acceso
  Widget _acceso() => _pantalla(
        titulo: '¿Cómo quieres acceder?',
        subtitulo:
            const Text('Elige una forma de crear tu cuenta de orientador/a.'),
        separacionFormulario: 16,
        formulario: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              BotonLogin(
                texto: 'Continuar con Ayuda en Acción',
                icono: 'microsoft',
                secundario: true,
                cargando: _cargando == 'microsoft',
                onPressed: () => _ocupado('microsoft', _entrarConAeA),
              ),
              // Microsoft rechaza las cuentas ajenas a AeA en su ventana sin
              // volver a la app: mientras espera, se explica qué hacer.
              Text(
                _cargando == 'microsoft'
                    ? 'Esperando a Microsoft… Si no te deja entrar, cierra su ventana: para este acceso necesitas una cuenta @ayudaenaccion.org.'
                    : 'Si trabajas en Ayuda en Acción, entra con tu cuenta corporativa.',
                textAlign: TextAlign.center,
                style: EstiloLogin.ayuda,
              ),
            ],
          ),
          BotonLogin(
            texto: 'Continuar como orientador/a de otra organización',
            secundario: true,
            rellenoVertical: 12,
            onPressed: () => _ir(Paso.otraOrganizacion),
          ),
        ],
        acciones: [_yaTienesCuenta],
      );

  /// «Continuar con Ayuda en Acción»: cuenta de Microsoft Entra; si el correo
  /// no es de Ayuda en Acción, O2d y la cuenta de Auth recién creada se borra.
  Future<void> _entrarConAeA() async {
    if (_r.cuenta == 'microsoft.com') return _siguiente();
    // Una cuenta anterior sin alta (p. ej. Google desde L1c) no se queda.
    await descartarCuentaSinAlta(ref);
    unawaited(
        ref.read(analyticsServiceProvider).logSignUpStart(method: 'microsoft'));
    final router = GoRouter.of(context);
    final UserCredential? credencial;
    try {
      credencial = await ref.read(authRepositoryProvider).signInWithMicrosoft(
          sinCuenta: () {
        if (mounted) _ir(Paso.otraOrganizacion);
      });
    } on FirebaseAuthException catch (e) {
      // Con una cuenta que no es de AeA (p. ej. de Google Workspace o
      // personal), Microsoft no deja entrar en su ventana y nunca vuelve:
      // cerrarla o cualquier fallo de Microsoft lleva a O2d «Lo sentimos».
      // Quien solo cancelaba vuelve con «‹ Volver».
      if (falloAjenoALaCuenta(e.code)) rethrow;
      if (mounted) _ir(Paso.otraOrganizacion);
      return;
    }
    // Entró justo después de dar la ventana por cerrada: L1 sigue el alta.
    if (!mounted && credencial?.user != null) return router.go('/login');
    // Null: redirect; sigue en initState al volver.
    if (credencial != null && mounted) await _conAeA(credencial);
  }

  Future<void> _conAeA(UserCredential credencial) async {
    final usuario = credencial.user!;
    if (!esCorreoAeA(usuario.email ?? usuario.providerData.firstOrNull?.email)) {
      await descartarCuentaSinAlta(ref);
      if (mounted) _ir(Paso.otraOrganizacion);
      return;
    }
    final doc =
        await ref.read(userRepositoryProvider).fetchUser(userId: usuario.uid);
    if (!mounted) return;
    // Ya tiene cuenta: el login la lleva a su inicio.
    if (doc?.name.isNotEmpty ?? false) return context.go('/login');
    final perfil = credencial.additionalUserInfo?.profile;
    final (nombre, apellidos) = nombreYApellidos(usuario.displayName);
    _r
      ..cuenta = 'microsoft.com'
      ..nombre = perfil?['givenName'] as String? ?? nombre
      ..apellidos = perfil?['surname'] as String? ?? apellidos;
    _siguiente();
  }

  /// O2d · Otra organización
  Widget _otraOrganizacion() => PantallaLogin(
        centrada: true,
        // Desde «Iniciar sesión» se vuelve allí a probar con otra cuenta; en
        // el alta, a O2.
        onVolver: () =>
            GoRouterState.of(context).uri.queryParameters['desde'] == 'login'
                ? context.go('/login')
                : _ir(Paso.acceso),
        titulo: 'Lo sentimos',
        subtitulo: TextoConEnlace(
          antes:
              'En estos momentos las cuentas de orientación están restringidas a personal de Ayuda en Acción. Si deseas probar la herramienta, puedes preguntarnos escribiendo al correo: ',
          enlace: correoOtraOrganizacion,
          despues: '.',
          onTap: () => launchUrl(Uri.parse('mailto:$correoOtraOrganizacion')),
          // Tamaño y color del subtítulo (15 en móvil), con más interlineado.
          estilo: const TextStyle(height: 1.5),
        ),
      );

  /// J2 · Fecha de nacimiento (día, mes y año)
  Widget _fecha() {
    final error = _errores['dia'] ?? _errores['mes'] ?? _errores['anio'];
    return _pantalla(
      titulo: '¿Cuándo naciste?',
      subtitulo:
          const Text('Solo la usamos para comprobar que tienes 16 años o más.'),
      formulario: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            const Text('Fecha de nacimiento', style: EstiloLogin.etiqueta),
            Text('Por ejemplo: 27 03 2008',
                style: EstiloLogin.ayuda.copyWith(height: 1.361)),
            Row(
              // Arriba, como el Figma: con error, Día y Mes crecen 2 y Año no baja.
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                for (final (clave, etiqueta, ancho, cifras, inicial) in [
                  ('dia', 'Día', 72.0, 2, _r.dia),
                  ('mes', 'Mes', 72.0, 2, _r.mes),
                  ('anio', 'Año', 104.0, 4, _r.anio),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(etiqueta,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.361,
                              color: AppColors.jobTextStrong)),
                      SizedBox(
                        width: ancho,
                        child: Semantics(
                          label: etiqueta,
                          child: EntradaTexto(
                            controlador: _texto(clave, inicial),
                            foco: _foco(clave),
                            marcador: '',
                            error: _errores.containsKey(clave),
                            teclado: TextInputType.number,
                            // Enter pasa de Día a Mes y a Año; en Año, Continuar.
                            accion: clave == 'anio'
                                ? TextInputAction.done
                                : TextInputAction.next,
                            onEnviar: clave == 'anio' ? _continuarFecha : null,
                            formato: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(cifras),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (error != null) ErrorLogin(error),
          ],
        ),
      ],
      acciones: [
        BotonLogin(
          texto: 'Continuar',
          cargando: _cargando == 'fecha',
          onPressed: _continuarFecha,
        ),
      ],
    );
  }

  void _continuarFecha() {
    final [dia, mes, anio] = [
      for (final clave in ['dia', 'mes', 'anio']) _texto(clave).text.trim()
    ];
    _r
      ..dia = dia
      ..mes = mes
      ..anio = anio;
    final (d, m, a) = (int.tryParse(dia), int.tryParse(mes), int.tryParse(anio));
    final hoy = DateTime.now();
    final fecha = DateTime(a ?? 0, m ?? 0, d ?? 0);
    const vacia = 'Escribe el día, el mes y el año.';
    const imposible = 'Esta fecha no existe. Revisa el día y el mes.';
    const anioMal = 'Revisa el año.';
    final errores = d == null || m == null || a == null
        ? {
            'dia': d == null ? vacia : null,
            'mes': m == null ? vacia : null,
            'anio': a == null ? vacia : null,
          }
        : fecha.day != d || fecha.month != m
            ? {'dia': imposible, 'mes': imposible}
            : a < 1900 || fecha.isAfter(hoy)
                ? {'anio': anioMal}
                : <String, String?>{};
    _validar(errores, () {
      // Menores de 16: fin sin guardar nada (ni la cuenta, si la había).
      if (DateTime(a! + 16, m!, d!).isAfter(hoy)) {
        _r
          ..dia = ''
          ..mes = ''
          ..anio = '';
        _ocupado('fecha', () async {
          await descartarCuentaSinAlta(ref);
          if (mounted) _ir(Paso.menor);
        });
        return;
      }
      _r.nacimiento = fecha;
      _ocupado('fecha', () async {
        if (_r.cuenta != null) await _guardarJoven();
        if (mounted) _siguiente();
      });
    });
  }

  /// J2a · Menor de 16 (fin)
  Widget _menor() => PantallaLogin(
        icono: iconoMensaje(),
        titulo: 'Todavía no puedes registrarte',
        separacionFormulario: 28,
        formulario: const [
          Text(
              'Lo sentimos, pero esta aplicación solo está disponible para personas de 16 años o más.',
              style: EstiloLogin.mensaje),
        ],
        acciones: [
          BotonLogin(
            texto: 'Volver al inicio',
            onPressed: () {
              reiniciarRegistro(ref);
              context.go('/');
            },
          ),
        ],
      );

  /// J3 · Crea tu cuenta (Google o correo y contraseña)
  Widget _cuenta() => _pantalla(
        titulo: 'Crea tu cuenta',
        subtitulo: const Text('Elige cómo quieres acceder a YoüthAI.'),
        separacionFormulario: 16,
        formulario: [
          BotonLogin(
            texto: 'Continuar con Google',
            icono: 'google',
            secundario: true,
            cargando: _cargando == 'google',
            onPressed: () => _ocupado('google', _crearConGoogle),
          ),
          const SeparadorLogin('o con tu correo'),
          CampoLogin(
            etiqueta: 'Correo electrónico',
            error: _errores['correo'],
            enlaceError: ('inicia sesión', () => context.go('/login')),
            campo: EntradaTexto(
              controlador: _texto('correo', _r.correo),
              foco: _foco('correo'),
              marcador: 'nombre@correo.com',
              prefijo: 'mail',
              error: _errores.containsKey('correo'),
              teclado: TextInputType.emailAddress,
              autocompletar: const [AutofillHints.email],
            ),
          ),
          CampoLogin(
            etiqueta: 'Contraseña',
            ayuda: 'Mínimo 8 caracteres.',
            error: _errores['contrasena'],
            campo: EntradaTexto(
              controlador: _texto('contrasena'),
              foco: _foco('contrasena'),
              marcador: 'Crea una contraseña',
              oculto: true,
              error: _errores.containsKey('contrasena'),
              accion: TextInputAction.done,
              autocompletar: const [AutofillHints.newPassword],
              onEnviar: _crearConCorreo,
            ),
          ),
        ],
        acciones: [
          BotonLogin(
            texto: 'Continuar con mi correo',
            cargando: _cargando == 'correo',
            onPressed: _crearConCorreo,
          ),
          _yaTienesCuenta,
        ],
      );

  Future<void> _crearConGoogle() async {
    await descartarCuentaSinAlta(ref);
    unawaited(
        ref.read(analyticsServiceProvider).logSignUpStart(method: 'google'));
    final credencial = await ref.read(authRepositoryProvider).sigInInWithGoogle();
    // Null: redirect; sigue en initState al volver.
    if (credencial != null && mounted) await _conGoogle(credencial);
  }

  Future<void> _conGoogle(UserCredential credencial) async {
    final usuario = credencial.user!;
    final doc =
        await ref.read(userRepositoryProvider).fetchUser(userId: usuario.uid);
    if (!mounted) return;
    if (doc?.name.isNotEmpty ?? false) return context.go('/login');
    final (nombre, apellidos) = nombreYApellidos(usuario.displayName);
    _r
      ..cuenta = 'google.com'
      ..correo = usuario.email ?? ''
      ..nombre = nombre
      ..apellidos = apellidos;
    await _guardarJoven();
    if (mounted) _siguiente();
  }

  void _crearConCorreo() {
    final correo = _texto('correo').text.trim();
    final contrasena = _texto('contrasena').text;
    _validar({
      'correo': correoValido(correo)
          ? null
          : 'Escribe un correo válido, por ejemplo nombre@correo.com.',
      // Se guarda sin espacios a los lados (auth_repository): se cuentan así.
      'contrasena': contrasena.trim().length >= 8
          ? null
          : 'La contraseña tiene que tener al menos 8 caracteres.',
    }, () => _ocupado('correo', () async {
          await descartarCuentaSinAlta(ref);
          unawaited(ref
              .read(analyticsServiceProvider)
              .logSignUpStart(method: 'email'));
          try {
            await ref
                .read(authRepositoryProvider)
                .createUserWithEmailAndPassword(correo, contrasena);
          } on FirebaseAuthException catch (e) {
            if (e.code != 'email-already-in-use' && e.code != 'invalid-email') {
              rethrow;
            }
            // No se dice si el correo ya tiene cuenta.
            setState(() => _errores['correo'] = e.code == 'invalid-email'
                ? 'Escribe un correo válido, por ejemplo nombre@correo.com.'
                : 'No hemos podido crear la cuenta con este correo. Si ya tienes una, inicia sesión o recupera tu contraseña.');
            _foco('correo').requestFocus();
            return;
          }
          _r
            ..cuenta = 'password'
            ..correo = correo;
          await _guardarJoven();
          if (mounted) _ir(Paso.confirmaCorreo);
        }));
  }

  /// V1 · Confirma tu correo
  Widget _confirmaCorreo() {
    final correo = ref.read(authRepositoryProvider).currentUser?.email ?? _r.correo;
    return PantallaLogin(
      icono: iconoMensaje(exito: true),
      titulo: 'Confirma tu correo',
      separacionFormulario: 28,
      formulario: [
        Text.rich(
          TextSpan(style: EstiloLogin.mensaje, children: [
            const TextSpan(text: 'Te hemos enviado un enlace a '),
            TextSpan(
                text: correo,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const TextSpan(
                text:
                    '. Ábrelo para confirmar que es tu correo y seguir con el registro.'),
          ]),
        ),
        TextoConEnlace(
          antes:
              '¿No te ha llegado? Mira en la carpeta de correo no deseado o ',
          enlace: 'vuelve a enviarlo',
          despues: '.',
          estilo: EstiloLogin.mensaje,
          onTap: () => _ocupado('reenviar', () async {
            await FirebaseFunctions.instanceFor(region: 'us-central1')
                .httpsCallable('resendVerificationEmail')
                .call();
            if (mounted) _avisar('Te hemos vuelto a enviar el enlace a $correo.');
          }),
        ),
      ],
      acciones: [
        BotonLogin(
          texto: 'Cambiar el correo',
          secundario: true,
          cargando: _cargando == 'cambiar',
          // La cuenta sin confirmar se borra: se vuelve a crear con el nuevo.
          onPressed: () => _ocupado('cambiar', () async {
            await descartarCuentaSinAlta(ref);
            _r.cuenta = null;
            if (mounted) _ir(Paso.cuenta);
          }),
        ),
      ],
    );
  }

  /// O3 · J4 · Proyecto
  Widget _proyecto() {
    final joven = _r.joven;
    final titulo = joven
        ? '¿Participas en algún proyecto de Ayuda en Acción?'
        : '¿En qué proyecto trabajas?';
    final opciones = joven
        ? const [
            (impulsaCentros, 'Sí, en Impulsa Centros', null),
            (impulsaEmpleoJoven, 'Sí, en Impulsa Empleo Joven', null),
            (sinProyecto, 'No participo en ninguno de estos proyectos', null),
          ]
        : const [
            (
              impulsaCentros,
              'Impulsa Centros',
              'Acompañas a jóvenes de uno o varios centros educativos.'
            ),
            (
              impulsaEmpleoJoven,
              'Impulsa Empleo Joven',
              'Acompañas a jóvenes de un municipio.'
            ),
          ];
    return _pantalla(
      titulo: titulo,
      subtitulo: joven
          ? null
          : const Text(
              'Elige el proyecto de Ayuda en Acción en el que acompañas a jóvenes.'),
      formulario: [
        GrupoOpciones(
          leyenda: titulo,
          error: _errores['opcion'],
          opciones: [
            for (final (proyecto, texto, descripcion) in opciones)
              OpcionLogin(
                texto: texto,
                descripcion: descripcion,
                seleccionada: _r.proyecto == proyecto,
                onTap: () => setState(() => _r.elegirProyecto(proyecto)),
              ),
          ],
        ),
      ],
      acciones: [
        _continuar(_r.proyecto == null ? 'Elige una opción para continuar.' : null),
      ],
    );
  }

  /// Campo "Desplegable" (comunidad, provincia): sin opciones, caja gris.
  Widget _desplegable({
    required String etiqueta,
    required String ayuda,
    required String marcador,
    required List<String> opciones,
    required String? valor,
    required ValueChanged<String> onChanged,
    String? error,
  }) {
    final hijo = Text(
      valor ?? marcador,
      style: valor == null ? EstiloLogin.marcador : EstiloLogin.valor,
    );
    return CampoLogin(
      etiqueta: etiqueta,
      ayuda: ayuda,
      error: error,
      campo: opciones.isEmpty
          ? CajaEntrada(
              sufijo: 'chevron', error: error != null, vacia: true, hijo: hijo)
          : Desplegable<String?>(
              valor: valor,
              opciones: [for (final o in opciones) (o, o)],
              onChanged: (o) => setState(() => onChanged(o!)),
              builder: (context, abierto, _) => CajaEntrada(
                sufijo: 'chevron',
                abierta: abierto,
                error: error != null,
                hijo: hijo,
              ),
            ),
    );
  }

  /// O4 · J5a/b · Comunidad autónoma: solo donde el proyecto tiene centros o
  /// municipios dados de alta. J5c (ningún proyecto): todas.
  Widget _comunidad() => FutureBuilder(
        future: _comunidades,
        builder: (context, lista) => _pantalla(
          titulo: switch ((_r.joven, _r.proyecto)) {
            (false, _) => '¿En qué comunidad autónoma trabajas?',
            (true, impulsaCentros) => '¿En qué comunidad autónoma está tu centro?',
            (true, impulsaEmpleoJoven) =>
              '¿En qué comunidad autónoma participas?',
            _ => '¿En qué comunidad autónoma vives?',
          },
          formulario: [
            _desplegable(
              etiqueta: 'Comunidad autónoma',
              ayuda: switch (_r.proyecto) {
                impulsaCentros =>
                  'Solo aparecen las comunidades donde está activo Impulsa Centros.',
                impulsaEmpleoJoven =>
                  'Solo aparecen las comunidades donde está activo Impulsa Empleo Joven.',
                _ => 'Aparecen todas las comunidades autónomas.',
              },
              marcador: 'Elige una comunidad autónoma',
              opciones: lista.data ?? const [],
              valor: _r.comunidad,
              onChanged: _r.elegirComunidad,
              error: _errores['opcion'],
            ),
          ],
          acciones: [
            _continuar(_r.comunidad == null
                ? 'Elige tu comunidad autónoma para continuar.'
                : null),
          ],
        ),
      );

  /// O5A · J6a · Centros y O5B · J6b · Municipio. Orientador/a: varios
  /// centros; joven: uno.
  Widget _territorio() => FutureBuilder(
        future: _opciones,
        builder: (context, lista) {
          final joven = _r.joven;
          final centros = _r.proyecto == impulsaCentros;
          final comunidad = _r.comunidad!;
          // Todas las comunidades se pueden elegir: puede no haber nada dado de
          // alta (O5B · Sin municipios libres, y lo mismo con centros).
          final vacia = lista.hasData && lista.data!.isEmpty;
          final error = _errores['opcion'] ??
              (lista.hasError
                  ? 'No hemos podido cargar la lista. Recarga la página.'
                  : null);
          return _pantalla(
            titulo: switch ((joven, centros)) {
              (false, true) => '¿Con qué centros trabajas?',
              (true, true) => '¿En qué centro estudias?',
              (false, false) => '¿En qué municipio trabajas?',
              (true, false) => '¿En qué municipio participas?',
            },
            subtitulo: Text(switch ((joven, centros)) {
              (false, true) =>
                'Puedes elegir uno o varios. Solo aparecen los centros de Impulsa Centros en $comunidad.',
              (true, true) =>
                'Elige tu centro. Solo aparecen los de Impulsa Centros en $comunidad.',
              (false, false) =>
                'Elige un municipio. Solo aparecen los de Impulsa Empleo Joven en $comunidad.',
              (true, false) =>
                'Elige el municipio donde participas. Solo aparecen los de Impulsa Empleo Joven en $comunidad.',
            }),
            formulario: [
              if (centros)
                SelectorConBuscador(
                  etiqueta: joven ? 'Centro' : 'Centros',
                  tituloHoja: joven ? 'Elige tu centro' : 'Elige tus centros',
                  marcador: vacia
                      ? 'No hay centros disponibles'
                      : joven
                          ? 'Busca y elige tu centro'
                          : 'Busca y elige uno o varios centros',
                  marcadorBusqueda: 'Buscar centro o localidad',
                  ayuda: vacia
                      ? 'Impulsa Centros todavía no tiene centros dados de alta en $comunidad.'
                      : joven
                          ? 'Escribe el nombre de tu centro o tu localidad para filtrar la lista.'
                          : 'Escribe el nombre del centro o la localidad para filtrar la lista.',
                  opciones: lista.data ?? const [],
                  seleccion: _r.centros,
                  multiple: !joven,
                  vacio: vacia,
                  error: error,
                  onElegir: (id) => setState(() {
                    if (joven) _r.centros.clear();
                    if (!_r.centros.remove(id)) _r.centros.add(id);
                  }),
                  resultados: (n) => '$n ${n == 1 ? 'centro' : 'centros'}',
                  sinResultados: (busqueda) =>
                      'No hay centros que coincidan con «$busqueda». Revisa cómo lo has escrito o busca por localidad.',
                  contador: (n) =>
                      '$n ${n == 1 ? 'centro seleccionado' : 'centros seleccionados'}',
                )
              else
                SelectorConBuscador(
                  etiqueta: 'Municipio',
                  tituloHoja: 'Elige tu municipio',
                  marcador: vacia
                      ? 'No hay municipios disponibles'
                      : 'Busca y elige tu municipio',
                  marcadorBusqueda: 'Buscar municipio',
                  ayuda: vacia
                      ? 'Impulsa Empleo Joven todavía no tiene municipios dados de alta en $comunidad.'
                      : 'Escribe el nombre del municipio para filtrar la lista.',
                  opciones: lista.data ?? const [],
                  seleccion: {if (_r.municipio != null) _r.municipio!},
                  vacio: vacia,
                  error: error,
                  onElegir: (id) => setState(() => _r.municipio = id),
                  resultados: (n) => '$n ${n == 1 ? 'municipio' : 'municipios'}',
                  sinResultados: (busqueda) =>
                      'No hay municipios que coincidan con «$busqueda». Revisa cómo lo has escrito.',
                ),
              if (vacia)
                AvisoLogin(
                    'Escribe a Soporte Técnico y te ayudaremos a vincularte a ${centros ? 'un centro' : 'un territorio'}. Mientras tanto no puedes terminar el registro.',
                    atencion: true)
              else if (!centros && !joven)
                const AvisoLogin(
                    'Si no encuentras tu municipio, escribe a Soporte Técnico.'),
            ],
            acciones: [
              if (vacia)
                BotonLogin(
                  texto: 'Escribir a Soporte Técnico',
                  onPressed: () => context.push('/support?from=registro'),
                )
              else
                _continuar(centros
                    ? (_r.centros.isEmpty
                        ? (joven
                            ? 'Elige tu centro para continuar.'
                            : 'Elige al menos un centro para continuar.')
                        : null)
                    : (_r.municipio == null
                        ? 'Elige tu municipio para continuar.'
                        : null)),
            ],
          );
        },
      );

  /// J6c · Provincia (sin proyecto)
  Widget _provincia() {
    final comunidad = _r.comunidad!;
    final propias = provinciasPorComunidad[comunidad] ?? const <String>[];
    return _pantalla(
      titulo: '¿En qué provincia vives?',
      formulario: [
        _desplegable(
          etiqueta: 'Provincia',
          ayuda: 'Solo aparecen las provincias de $comunidad.',
          marcador: 'Elige tu provincia',
          opciones: [
            for (final p in jobProvinces)
              if (propias.contains(p.key)) p.label,
          ],
          valor: _r.provincia,
          onChanged: (p) => _r.provincia = p,
          error: _errores['opcion'],
        ),
      ],
      acciones: [
        _continuar(
            _r.provincia == null ? 'Elige tu provincia para continuar.' : null),
      ],
    );
  }

  /// J7 · J8: preguntas opcionales; «Otra»/«Otro» abre un texto opcional.
  Widget _pregunta({
    required String titulo,
    required List<String> opciones,
    required String? valor,
    required String? otra,
    required void Function(String? valor, String? otra) guardar,
  }) {
    final texto = _texto('otra', otra ?? '');
    void seguir(String? elegida) {
      guardar(elegida,
          elegida == opciones.last && texto.text.trim().isNotEmpty
              ? texto.text.trim()
              : null);
      _siguiente();
    }

    return _pantalla(
      titulo: titulo,
      subtitulo: const Text(
          'Pregunta opcional. Nos ayuda a darte respuestas más útiles.'),
      formulario: [
        GrupoOpciones(
          leyenda: titulo,
          opciones: [
            for (final opcion in opciones)
              OpcionLogin(
                texto: opcion,
                seleccionada: valor == opcion,
                onTap: () => setState(() => guardar(opcion, otra)),
              ),
            if (valor == opciones.last)
              EntradaTexto(
                controlador: texto,
                foco: _foco('otra'),
                marcador: 'Cuéntanos cuál (opcional)',
                accion: TextInputAction.done,
              ),
          ],
        ),
      ],
      acciones: [
        BotonLogin(texto: 'Continuar', onPressed: () => seguir(valor)),
        Center(
            child: EnlaceLogin('Omitir esta pregunta',
                onTap: () => seguir(null))),
      ],
    );
  }

  /// O6 · J9 · J9c · Nombre y privacidad
  Widget _nombreYPrivacidad() {
    final joven = _r.joven;
    final conProyecto = _r.proyecto != sinProyecto;
    final deGoogle = joven && _r.cuenta == 'google.com';
    final apellidosObligatorios = !joven || conProyecto;
    return _pantalla(
      titulo: 'Ya casi está',
      subtitulo: Text(!joven
          ? 'Dinos cómo te llamas para terminar tu registro. Lo traemos relleno desde tu cuenta de Ayuda en Acción.'
          : deGoogle
              ? 'Hemos tomado tu nombre de tu cuenta de Google. Revísalo antes de terminar.'
              : 'Dinos cómo te llamas para terminar tu registro.'),
      formulario: [
        for (final (clave, etiqueta, marcador, inicial) in [
          ('nombre', 'Nombre', 'Tu nombre', _r.nombre),
          (
            'apellidos',
            apellidosObligatorios ? 'Apellidos' : 'Apellidos (opcional)',
            'Tus apellidos',
            _r.apellidos
          ),
        ])
          CampoLogin(
            etiqueta: etiqueta,
            ayuda: clave == 'apellidos' && deGoogle
                ? 'Puedes cambiar el nombre y los apellidos si lo necesitas.'
                : null,
            error: _errores[clave],
            campo: EntradaTexto(
              controlador: _texto(clave, inicial),
              foco: _foco(clave),
              marcador: marcador,
              error: _errores.containsKey(clave),
              autocompletar: [
                clave == 'nombre'
                    ? AutofillHints.givenName
                    : AutofillHints.familyName
              ],
            ),
          ),
        if (joven && conProyecto)
          const AvisoLogin(
              'Como participas en un proyecto de Ayuda en Acción, al registrarte las personas orientadoras responsables de tu centro o territorio podrán ver tu perfil.'),
        CampoLogin(
          error: _errores['privacidad'],
          campo: CasillaPrivacidad(
            valor: _privacidad,
            error: _errores.containsKey('privacidad'),
            foco: _foco('privacidad'),
            onChanged: (valor) => setState(() => _privacidad = valor),
            onPolitica: () => launchUrl(Uri.parse(Strings.privacyPolicyUrl)),
          ),
        ),
      ],
      acciones: [
        BotonLogin(
          texto: joven ? 'Registrarme' : 'Finalizar registro',
          cargando: _cargando == 'finalizar',
          onPressed: () => _validar({
            'nombre':
                _texto('nombre').text.trim().isEmpty ? 'Escribe tu nombre.' : null,
            'apellidos': apellidosObligatorios &&
                    _texto('apellidos').text.trim().isEmpty
                ? 'Escribe tus apellidos.'
                : null,
            'privacidad': _privacidad
                ? null
                : 'Tienes que aceptar la Política de privacidad para registrarte.',
          }, () => _ocupado('finalizar', _finalizar)),
        ),
      ],
    );
  }

  Future<void> _finalizar() async {
    _r
      ..nombre = _texto('nombre').text.trim()
      ..apellidos = _texto('apellidos').text.trim();
    final auth = ref.read(authRepositoryProvider);
    // Sin sesión (caducó, o se cerró en otra pestaña): el login retoma el alta.
    final uid = auth.currentUser?.uid;
    if (uid == null) {
      _r.guardar();
      context.go('/login');
      return;
    }
    await _esperarDoc(uid);
    await ref
        .read(userRepositoryProvider)
        .updateFields(userId: uid, data: _r.datos);
    unawaited(ref.read(analyticsServiceProvider).logSignUpCompleted(
        role: _r.joven ? Strings.roleStudent : Strings.roleTeacher));
    final activa = await auth.activateIfEmailVerified();
    if (!mounted) return;
    reiniciarRegistro(ref);
    if (activa) mostrarAvisoCuentaCreada(context);
    context.go(activa ? '/onboarding/false' : '/auth/verifyGate');
  }
}
