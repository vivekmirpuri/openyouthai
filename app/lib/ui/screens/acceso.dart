import 'dart:async';

import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/analytics_service.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/functionality/enlace_correo.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:app/ui/screens/registro.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:universal_html/html.dart' as html;

/// Pantallas de acceso (Figma LOGIN v2 · INICIAR SESIÓN).
enum PantallaAcceso {
  inicio, // L1 · L1b · L1d
  sinCuenta, // L1c
  recuperar, // L2 · L2b · L2c
  nuevaContrasena, // L3 · L3b
}

class AccesoPage extends ConsumerStatefulWidget {
  const AccesoPage({super.key, required this.pantalla, this.consulta = const {}});

  final PantallaAcceso pantalla;

  /// Parámetros del enlace del correo (L3: mode, oobCode).
  final Map<String, String> consulta;

  @override
  ConsumerState<AccesoPage> createState() => _AccesoPageState();
}

class _AccesoPageState extends ConsumerState<AccesoPage> {
  final _textos = <String, TextEditingController>{};
  final _focos = <String, FocusNode>{};
  final _errores = <String, String>{};
  String? _cargando;
  StreamSubscription<User?>? _sesion;
  bool _entrando = false;

  /// L2b: el correo al que se mandó el enlace.
  String? _enviadoA;

  @override
  void initState() {
    super.initState();
    if (widget.pantalla == PantallaAcceso.inicio) {
      // Sesión ya abierta, vuelta del redirect (PWA) o recién iniciada con
      // cualquier botón: el destino lo decide _entrar.
      _sesion = ref
          .read(authRepositoryProvider)
          .authStateChanges()
          .listen((usuario) {
        if (usuario != null) _entrar(usuario);
      });
      // Vuelta del redirect (PWA instalada o popup bloqueado): si falló, se
      // avisa; si se vuelve de Microsoft sin sesión, O2d.
      if (kIsWeb) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (ref.read(authRepositoryProvider).volvioDeMicrosoftConAtras()) {
            return _aOtraOrganizacion();
          }
          try {
            await ref.read(firebaseAuthProvider).getRedirectResult();
          } on FirebaseAuthException catch (e) {
            if (mounted) _avisar('No se pudo iniciar sesión (${e.code}).');
          }
          if (ref.read(authRepositoryProvider).volvioDeMicrosoftSinEntrar() &&
              mounted) {
            _aOtraOrganizacion();
          }
        });
      }
    }
    // Las demás acciones del correo (verificar…) siguen en el handler de
    // Firebase: la URL de acción del proyecto apunta aquí por L3.
    if (widget.pantalla == PantallaAcceso.nuevaContrasena &&
        widget.consulta['mode'] != 'resetPassword') {
      html.window.location.replace(
          Uri(path: '/__/auth/action', queryParameters: widget.consulta)
              .toString());
    }
  }

  @override
  void dispose() {
    _sesion?.cancel();
    for (final texto in _textos.values) {
      texto.dispose();
    }
    for (final foco in _focos.values) {
      foco.dispose();
    }
    super.dispose();
  }

  TextEditingController _texto(String clave) =>
      _textos.putIfAbsent(clave, TextEditingController.new);

  FocusNode _foco(String clave) => _focos.putIfAbsent(clave, FocusNode.new);

  void _avisar(String texto) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(texto)));

  /// O2d · «Lo sentimos» (LOGIN v2: cuenta que no es corporativa → O2d). Su
  /// «‹ Volver» trae de vuelta aquí para probar con otra cuenta.
  void _aOtraOrganizacion() {
    reiniciarRegistro(ref);
    ref.read(registroProvider).rol = Strings.roleTeacher;
    context.go('/registro/${Paso.otraOrganizacion.name}?desde=login');
  }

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

  Future<void> _ocupado(String clave, Future<void> Function() accion) async {
    if (_cargando != null) return;
    setState(() => _cargando = clave);
    try {
      await accion();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'cancelled-popup-request') return;
      // Microsoft rechaza en su propia ventana las cuentas que no son de AeA
      // y nunca vuelve a la app: cerrarla o cualquier fallo de Microsoft lleva
      // a O2d «Lo sentimos» (LOGIN v2). Quien solo cancelaba vuelve con
      // «‹ Volver». Sin red o con el correo ya registrado, el aviso de siempre.
      if (clave == 'microsoft' && !falloAjenoALaCuenta(e.code)) {
        _aOtraOrganizacion();
        return;
      }
      if (e.code == 'popup-closed-by-user') return;
      _avisar(e.code == 'account-exists-with-different-credential'
          ? 'Ya tienes una cuenta con ese correo. Inicia sesión con el método que usaste al registrarte.'
          : 'No se pudo completar (${e.code}). Inténtalo de nuevo.');
    } catch (_) {
      if (mounted) _avisar('No se pudo completar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = null);
    }
  }

  Future<void> _entrar(User usuario) async {
    if (_entrando) return;
    _entrando = true;
    try {
      await _destino(usuario);
    } catch (_) {
      if (mounted) _avisar('No se pudo entrar. Inténtalo de nuevo.');
    } finally {
      _entrando = false;
    }
  }

  /// L1 → orientador/a y joven a su inicio. Sin alta: L1c si ni siquiera
  /// eligió rol; si se quedó a medias, el registro sigue donde lo dejó.
  Future<void> _destino(User usuario) async {
    final auth = ref.read(authRepositoryProvider);
    final proveedor = usuario.providerData.firstOrNull?.providerId ?? 'password';
    final correo = usuario.email ?? usuario.providerData.firstOrNull?.email ?? '';
    if (proveedor == 'microsoft.com' && !esCorreoAeA(correo)) {
      await descartarCuentaSinAlta(ref);
      if (mounted) _aOtraOrganizacion();
      return;
    }
    final doc = (await ref
        .read(userRepositoryProvider)
        .watchUser(userId: usuario.uid)
        .firstWhere((u) => u != null)
        .timeout(const Duration(seconds: 10)))!;
    if (!mounted) return;
    if (doc.status == 'Suspended') {
      await auth.signOut();
      _avisar('Tu cuenta está inhabilitada. Contacta con soporte.');
      return;
    }
    if (doc.name.isNotEmpty) {
      final activa =
          doc.status == 'Activo' || await auth.activateIfEmailVerified();
      if (mounted) {
        context.go(activa
            ? rutaDeVuelta(widget.consulta['volver']) ?? '/onboarding/false'
            : '/auth/verifyGate');
      }
      return;
    }
    final (nombre, apellidos) = nombreYApellidos(usuario.displayName);
    reiniciarRegistro(ref);
    final r = ref.read(registroProvider)
      ..cuenta = proveedor
      ..cuentaPrevia = true
      ..correo = correo
      ..nombre = nombre
      ..apellidos = apellidos;
    if (doc.role.isEmpty) {
      r.guardar();
      return context.go('/login/sin-cuenta');
    }
    r.rol = doc.role;
    if (doc.birthdate case final nacimiento?) {
      r
        ..nacimiento = nacimiento
        ..dia = '${nacimiento.day}'.padLeft(2, '0')
        ..mes = '${nacimiento.month}'.padLeft(2, '0')
        ..anio = '${nacimiento.year}';
    }
    final paso = proveedor == 'password' && !usuario.emailVerified
        ? Paso.confirmaCorreo
        : r.pendiente(Paso.nombre) ?? Paso.nombre;
    r.guardar();
    context.go('/registro/${paso.name}');
  }

  @override
  Widget build(BuildContext context) => switch (widget.pantalla) {
        PantallaAcceso.inicio => _inicio(),
        PantallaAcceso.sinCuenta => _sinCuenta(),
        PantallaAcceso.recuperar => _enviadoA == null ? _recuperar() : _enviado(),
        PantallaAcceso.nuevaContrasena => _nuevaContrasena(),
      };

  Widget _campoCorreo({VoidCallback? onEnviar}) => CampoLogin(
        etiqueta: 'Correo electrónico',
        error: _errores['correo'],
        campo: EntradaTexto(
          controlador: _texto('correo'),
          foco: _foco('correo'),
          marcador: 'nombre@correo.com',
          prefijo: 'mail',
          error: _errores.containsKey('correo'),
          teclado: TextInputType.emailAddress,
          autocompletar: const [AutofillHints.email],
          accion:
              onEnviar == null ? TextInputAction.next : TextInputAction.done,
          onEnviar: onEnviar,
        ),
      );

  static const _correoNoValido =
      'Escribe un correo válido, por ejemplo nombre@correo.com.';

  /// L1 · Iniciar sesión (L1b/L1d: el mismo error, exista o no el correo)
  Widget _inicio() {
    final auth = ref.read(authRepositoryProvider);
    final analitica = ref.read(analyticsServiceProvider);
    return PantallaLogin(
      titulo: 'Te damos la bienvenida',
      subtitulo: const Text('Inicia sesión para seguir donde lo dejaste.'),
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
              onPressed: () => _ocupado('microsoft', () async {
                final router = GoRouter.of(context);
                final credencial = await auth.signInWithMicrosoft(
                    sinCuenta: () {
                  if (mounted) _aOtraOrganizacion();
                });
                // Entró justo después de dar la ventana por cerrada: L1 decide.
                if (!mounted && credencial?.user != null) router.go('/login');
                unawaited(analitica.logLogin(method: 'microsoft'));
              }),
            ),
            // Microsoft rechaza las cuentas ajenas a AeA en su ventana sin
            // volver a la app: mientras espera, se explica qué hacer.
            Text(
              _cargando == 'microsoft'
                  ? 'Esperando a Microsoft… Si no te deja entrar, cierra su ventana: para este acceso necesitas una cuenta @ayudaenaccion.org.'
                  : 'Para personas orientadoras con cuenta corporativa de Ayuda en Acción.',
              textAlign: TextAlign.center,
              style: EstiloLogin.ayuda,
            ),
          ],
        ),
        BotonLogin(
          texto: 'Continuar con Google',
          icono: 'google',
          secundario: true,
          cargando: _cargando == 'google',
          onPressed: () => _ocupado('google', () async {
            await auth.sigInInWithGoogle();
            unawaited(analitica.logLogin(method: 'google'));
          }),
        ),
        const SeparadorLogin('o con tu correo'),
        _campoCorreo(),
        CampoLogin(
          etiqueta: 'Contraseña',
          error: _errores['contrasena'],
          enlaceError: (
            'recupera tu contraseña',
            () => context.go('/login/recuperar')
          ),
          campo: EntradaTexto(
            controlador: _texto('contrasena'),
            foco: _foco('contrasena'),
            marcador: 'Tu contraseña',
            oculto: true,
            error: _errores.containsKey('contrasena'),
            accion: TextInputAction.done,
            autocompletar: const [AutofillHints.password],
            onEnviar: _iniciarSesion,
          ),
          debajo: [
            if (!_errores.containsKey('contrasena'))
              Align(
                alignment: Alignment.centerRight,
                child: EnlaceLogin('¿Has olvidado tu contraseña?',
                    onTap: () => context.go('/login/recuperar')),
              ),
          ],
        ),
      ],
      acciones: [
        BotonLogin(
          texto: 'Iniciar sesión',
          cargando: _cargando == 'correo',
          onPressed: _iniciarSesion,
        ),
      ],
      pie: [
        Container(
          padding: const EdgeInsets.only(top: 24),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.jobBorderSoft)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              const Text('¿Es tu primera vez en YoüthAI?',
                  textAlign: TextAlign.center, style: EstiloLogin.pregunta),
              BotonLogin(
                texto: 'Crear una cuenta',
                secundario: true,
                onPressed: () {
                  reiniciarRegistro(ref);
                  context.go('/registro/${Paso.rol.name}');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _iniciarSesion() {
    final correo = _texto('correo').text.trim();
    final contrasena = _texto('contrasena').text;
    _validar({
      'correo': correoValido(correo) ? null : _correoNoValido,
      'contrasena': contrasena.isEmpty ? 'Escribe tu contraseña.' : null,
    }, () => _ocupado('correo', () async {
          try {
            await ref
                .read(authRepositoryProvider)
                .signInWithEmailAndPassword(correo, contrasena);
            unawaited(ref.read(analyticsServiceProvider).logLogin(method: 'email'));
          } on FirebaseAuthException catch (e) {
            final mensaje = switch (e.code) {
              'invalid-credential' ||
              'wrong-password' ||
              'user-not-found' ||
              'invalid-email' =>
                'El correo o la contraseña no son correctos. Inténtalo de nuevo o recupera tu contraseña.',
              'too-many-requests' =>
                'Has hecho demasiados intentos. Espera unos minutos o recupera tu contraseña.',
              'user-disabled' =>
                'Tu cuenta está inhabilitada. Contacta con soporte.',
              _ => null,
            };
            if (mensaje == null) rethrow;
            setState(() => _errores['contrasena'] = mensaje);
          }
        }));
  }

  /// La sesión sin alta se descarta al salir de L1c.
  Future<void> _volverAlInicio() => _ocupado('volver', () async {
        await descartarCuentaSinAlta(ref);
        reiniciarRegistro(ref);
        if (mounted) context.go('/login');
      });

  /// L1c · Cuenta no encontrada (Google o Ayuda en Acción sin alta)
  Widget _sinCuenta() => PantallaLogin(
        onVolver: _volverAlInicio,
        textoVolver: '‹ Volver a iniciar sesión',
        icono: iconoMensaje(),
        titulo: 'No encontramos tu cuenta',
        separacionFormulario: 28,
        formulario: [
          Text.rich(TextSpan(style: EstiloLogin.mensaje, children: [
            const TextSpan(text: 'No hay ninguna cuenta de YoüthAI asociada a '),
            TextSpan(
                text: ref.read(registroProvider).correo,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const TextSpan(text: '. Puedes crear una ahora con ese mismo correo.'),
          ])),
        ],
        acciones: [
          // El registro ya tiene la cuenta (cuentaPrevia): no la vuelve a pedir.
          BotonLogin(
            texto: 'Crear una cuenta',
            onPressed: () => context.go('/registro/${Paso.rol.name}'),
          ),
          BotonLogin(
            texto: 'Probar con otra cuenta',
            secundario: true,
            cargando: _cargando == 'volver',
            onPressed: _volverAlInicio,
          ),
        ],
      );

  /// L2 · Recuperar contraseña
  Widget _recuperar() => PantallaLogin(
        onVolver: () => context.go('/login'),
        textoVolver: '‹ Volver a iniciar sesión',
        titulo: '¿Has olvidado tu contraseña?',
        subtitulo: const Text(
            'Escribe el correo con el que te registraste y te enviaremos un enlace para crear una nueva.'),
        separacionFormulario: 16,
        formulario: [
          _campoCorreo(onEnviar: _enviarEnlace),
          const AvisoLogin(
              'Si entras con Google o con tu cuenta de Ayuda en Acción, no necesitas contraseña: usa ese botón en la pantalla de inicio de sesión.'),
        ],
        acciones: [
          BotonLogin(
            texto: 'Enviar enlace',
            cargando: _cargando == 'enviar',
            onPressed: _enviarEnlace,
          ),
        ],
      );

  void _enviarEnlace() {
    final correo = _texto('correo').text.trim();
    _validar({'correo': correoValido(correo) ? null : _correoNoValido},
        () => _ocupado('enviar', () async {
              await _mandarEnlace(correo);
              if (mounted) setState(() => _enviadoA = correo);
            }));
  }

  /// Siempre la misma confirmación (L2b = L2c): no se dice si hay cuenta.
  Future<void> _mandarEnlace(String correo) async {
    try {
      await ref.read(authRepositoryProvider).resetPassword(correo);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found' && e.code != 'invalid-email') rethrow;
    }
  }

  /// L2b · Enlace enviado
  Widget _enviado() => PantallaLogin(
        icono: iconoMensaje(exito: true),
        titulo: 'Revisa tu correo',
        separacionFormulario: 28,
        formulario: [
          Text.rich(TextSpan(style: EstiloLogin.mensaje, children: [
            const TextSpan(text: 'Si '),
            TextSpan(
                text: _enviadoA,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const TextSpan(
                text:
                    ' está asociado a una cuenta de YoüthAI, te hemos enviado un enlace para crear una nueva contraseña.'),
          ])),
          TextoConEnlace(
            antes:
                '¿No te ha llegado? Mira en la carpeta de correo no deseado o ',
            enlace: 'vuelve a enviarlo',
            despues:
                '. Si sigue sin llegar, puede que este correo no esté asociado a ninguna cuenta de YoüthAI.',
            estilo: EstiloLogin.mensaje,
            onTap: () => _ocupado('reenviar', () async {
              await _mandarEnlace(_enviadoA!);
              if (mounted) _avisar('Te hemos vuelto a enviar el enlace.');
            }),
          ),
        ],
        acciones: [
          BotonLogin(
            texto: 'Volver a iniciar sesión',
            onPressed: () => context.go('/login'),
          ),
        ],
      );

  /// L3 · Nueva contraseña (L3b: no coinciden)
  Widget _nuevaContrasena() => PantallaLogin(
        titulo: 'Crea una nueva contraseña',
        subtitulo: const Text(
            'La usarás a partir de ahora para iniciar sesión con tu correo.'),
        separacionFormulario: 16,
        formulario: [
          for (final (clave, etiqueta, marcador, ayuda) in const [
            ('nueva', 'Nueva contraseña', 'Escribe la nueva contraseña', 'Mínimo 8 caracteres.'),
            ('repetida', 'Repite la contraseña', 'Vuelve a escribirla', null),
          ])
            CampoLogin(
              etiqueta: etiqueta,
              ayuda: ayuda,
              error: _errores[clave],
              campo: EntradaTexto(
                controlador: _texto(clave),
                foco: _foco(clave),
                marcador: marcador,
                oculto: true,
                error: _errores.containsKey(clave),
                autocompletar: const [AutofillHints.newPassword],
                accion: clave == 'repetida'
                    ? TextInputAction.done
                    : TextInputAction.next,
                onEnviar: clave == 'repetida' ? _guardarContrasena : null,
              ),
            ),
        ],
        acciones: [
          BotonLogin(
            texto: 'Guardar y entrar',
            cargando: _cargando == 'guardar',
            onPressed: _guardarContrasena,
          ),
        ],
      );

  void _guardarContrasena() {
    // Sin espacios al principio ni al final: el inicio de sesión los quita.
    final nueva = _texto('nueva').text.trim();
    final repetida = _texto('repetida').text.trim();
    _validar({
      'nueva': nueva.length >= 8
          ? null
          : 'La contraseña tiene que tener al menos 8 caracteres.',
      'repetida': nueva.length >= 8 && repetida != nueva
          ? 'Las contraseñas no coinciden. Escríbela de nuevo.'
          : null,
    }, () => _ocupado('guardar', () async {
          final firebase = ref.read(firebaseAuthProvider);
          final codigo = widget.consulta['oobCode'] ?? '';
          try {
            final correo = await firebase.verifyPasswordResetCode(codigo);
            await firebase.confirmPasswordReset(code: codigo, newPassword: nueva);
            await ref
                .read(authRepositoryProvider)
                .signInWithEmailAndPassword(correo, nueva);
          } on FirebaseAuthException catch (e) {
            if (e.code != 'expired-action-code' &&
                e.code != 'invalid-action-code') {
              rethrow;
            }
            setState(() => _errores['nueva'] =
                'El enlace ha caducado o ya se ha usado. Pide otro desde «¿Has olvidado tu contraseña?».');
            return;
          }
          // Desde Mi perfil vuelve allí con aviso (P-J22); si no, L1 lleva
          // a cada cual a su sitio.
          final volverA = Uri.tryParse(widget.consulta['continueUrl'] ?? '');
          if (!mounted) return;
          context.go(volverA?.path == '/profile'
              ? '/profile?aviso=contrasena'
              : '/login');
        }));
  }
}
