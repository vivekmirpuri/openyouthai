import 'dart:async';

import 'package:app/constants/colors.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:app/constants/proyectos.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/ccas.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/data/perfil.dart';
import 'package:app/data/permiso_equipo.dart';
import 'package:app/data/registro_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:app/ui/components/oportunidades.dart' show avisoOscuro;
import 'package:app/ui/components/perfil_componentes.dart';
import 'package:app/ui/components/recorte_foto.dart';
import 'package:app/ui/components/selector_con_buscador.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:universal_html/html.dart' as html;
import 'package:url_launcher/url_launcher_string.dart';

/// Doc `users/{uid}` tal cual: Mi perfil edita campos que el modelo User no
/// lleva (proyecto, centroIds, situación…).
final docUsuarioProvider =
    StreamProvider.autoDispose<(String, Map<String, dynamic>)?>((ref) {
  final auth = ref.watch(authStateChangesProvider);
  // Sesión aún cargando ≠ sin sesión: si no, build() manda a /login y Acceso
  // devuelve al chat (Mi perfil se abre y se cierra).
  if (!auth.hasValue) return const Stream.empty();
  final uid = auth.value?.uid;
  if (uid == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .doc('users/$uid')
      .snapshots()
      .map((d) => d.data() == null ? null : (uid, d.data()!));
});

/// 'password', 'google.com' o 'microsoft.com': lo que muestra «Forma de acceso».
final proveedorAccesoProvider = Provider.autoDispose<String>((ref) {
  ref.watch(authStateChangesProvider);
  final ids = {
    for (final d
        in ref.read(authRepositoryProvider).currentUser?.providerData ??
            const [])
      d.providerId
  };
  return ['password', 'microsoft.com', 'google.com']
          .where(ids.contains)
          .firstOrNull ??
      '';
});

final _comunidadesProvider = FutureProvider.autoDispose
    .family<List<String>, String>((ref, proyecto) => proyecto == sinProyecto
        ? Future.value(ccaas)
        : ref.read(registroRepositoryProvider).comunidades(proyecto));

final _nombresProvider = FutureProvider.autoDispose
    .family<Map<String, String>, (String, String)>((ref, clave) => ref
        .read(registroRepositoryProvider)
        .nombres(clave.$1, clave.$2.split(',').where((s) => s.isNotEmpty)));

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// Figma PERFIL ⚡️ · opción A (P-J01–P-J22 joven, P-O01–P-O05 orientador/a).
/// Escritorio: formulario único con panel lateral. Móvil: portada y una
/// subpágina por [apartado], cada una con su «Guardar cambios».
class MiPerfilPage extends ConsumerStatefulWidget {
  const MiPerfilPage({super.key, this.apartado, this.aviso});

  final Apartado? apartado;

  /// «contrasena» al volver de L3 (P-J22).
  final String? aviso;

  static _MiPerfilState? _abierta;

  /// P-J08b: al salir de Mi perfil (onExit de la ruta) con cambios pendientes.
  static Future<bool> puedeSalir(BuildContext context) async =>
      _abierta == null || await _abierta!._confirmarSalida();

  @override
  ConsumerState<MiPerfilPage> createState() => _MiPerfilState();
}

class _MiPerfilState extends ConsumerState<MiPerfilPage> {
  Perfil? _original;
  Perfil? _p;
  Map<String, String> _errores = {};
  bool _guardando = false;
  final _textos = <String, TextEditingController>{};
  final _focos = <String, FocusNode>{};
  final _claves = <String, GlobalKey>{};
  final _scroll = ScrollController();
  StreamSubscription<html.Event>? _antesDeCerrar;
  (String, (String, VoidCallback)?)? _exito;
  Timer? _finExito;

  bool get _movil => MediaQuery.sizeOf(context).width <= 1000;

  /// Lo que se edita y se guarda junto: en móvil, solo la subpágina.
  List<Apartado> get _visibles => [
        for (final a in widget.apartado != null && _movil
            ? [widget.apartado!]
            : (_p?.apartados ?? const <Apartado>[]))
          if (a != Apartado.proyecto || !_equipoBloqueado) a,
      ];

  /// Orientador/a de antes sin cuenta de Ayuda en Acción: las reglas no le
  /// dejan cambiar su equipo (camposPropiosPermitidos); solo el panel.
  bool get _equipoBloqueado =>
      _p != null &&
      !_p!.joven &&
      ref.read(proveedorAccesoProvider) != 'microsoft.com';

  List<Widget> _proyecto() => _equipoBloqueado
      ? [
          DatoPerfil(
              'Proyecto', nombreProyecto[_original!.proyecto] ?? 'Ninguno'),
          if (_nombreAmbito(_original!) case final a when a.isNotEmpty)
            DatoPerfil(
                _original!.proyecto == impulsaCentros ? 'Centros' : 'Municipio',
                '$a (${_original!.comunidad ?? ''})'),
          const AvisoLogin(
              'Para cambiar tu proyecto, tus centros o tu municipio, escribe a Soporte Técnico.'),
        ]
      : _camposProyecto();

  Set<Apartado> get _distintos => _p == null || _original == null
      ? const {}
      : _p!.distintos(_original!).intersection(_visibles.toSet());

  @override
  void initState() {
    super.initState();
    MiPerfilPage._abierta = this;
    // P-J08b también al cerrar la pestaña.
    _antesDeCerrar = html.window.onBeforeUnload.listen((e) {
      if (_distintos.isNotEmpty) (e as html.BeforeUnloadEvent).returnValue = '';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.aviso == 'contrasena') {
        _avisarExito('Tu contraseña se ha cambiado.');
      }
    });
  }

  @override
  void dispose() {
    if (MiPerfilPage._abierta == this) MiPerfilPage._abierta = null;
    _antesDeCerrar?.cancel();
    _finExito?.cancel();
    for (final c in _textos.values) {
      c.dispose();
    }
    for (final f in _focos.values) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  TextEditingController _texto(String clave, String inicial) =>
      _textos.putIfAbsent(clave, () => TextEditingController(text: inicial));
  FocusNode _foco(String clave) => _focos.putIfAbsent(clave, FocusNode.new);
  GlobalKey _clave(String campo) => _claves.putIfAbsent(campo, GlobalKey.new);

  /// El doc cambió (al guardar, al cancelar la solicitud): sin cambios
  /// pendientes, el formulario lo sigue.
  void _sincronizar(Map<String, dynamic> doc) {
    final nuevo = Perfil.deUsuario(doc);
    _original = nuevo;
    _p = nuevo.copia();
    _volcarTextos();
  }

  void _volcarTextos() {
    final p = _p!;
    for (final (clave, valor) in [
      ('nombre', p.nombre),
      ('apellidos', p.apellidos),
      ('dia', p.dia),
      ('mes', p.mes),
      ('anio', p.anio),
      ('situacionOtra', p.situacionOtra ?? ''),
      ('objetivoOtro', p.objetivoOtro ?? ''),
    ]) {
      final c = _texto(clave, valor);
      if (c.text != valor) c.text = valor;
    }
  }

  void _editar(void Function(Perfil p) cambio) => setState(() {
        cambio(_p!);
        if (_errores.isNotEmpty) _errores = {};
      });

  void _descartar() => setState(() {
        _p = _original!.copia();
        _errores = {};
        _volcarTextos();
      });

  // ---- Guardar ----

  /// Valida, confirma el cambio de equipo (P-J10, P-O04) y guarda. True si
  /// se guardó.
  Future<bool> _guardar() async {
    final apartados = _distintos;
    if (apartados.isEmpty) return true;
    final errores = _p!.errores(apartados);
    if (errores.isNotEmpty) {
      setState(() => _errores = errores);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final contexto = _claves[errores.keys.first]?.currentContext;
        if (contexto != null) {
          Scrollable.ensureVisible(contexto, alignment: 0.2);
        }
        const focos = {
          'Nombre': 'nombre',
          'Apellidos': 'apellidos',
          'Fecha de nacimiento': 'dia'
        };
        _focos[focos[errores.keys.first]]?.requestFocus();
      });
      return false;
    }
    try {
      if (apartados.contains(Apartado.proyecto) && !await _confirmarEquipo()) {
        return false;
      }
    } catch (_) {
      if (mounted)
        _avisarError(
            'No hemos podido guardar los cambios. Inténtalo de nuevo.');
      return false;
    }
    setState(() => _guardando = true);
    try {
      final (uid, _) = ref.read(docUsuarioProvider).value!;
      await ref
          .read(userRepositoryProvider)
          .updateFields(userId: uid, data: _p!.cambios(apartados));
      _original = _p!.copia();
      if (!mounted) return true;
      setState(() => _errores = {});
      if (widget.apartado == null) {
        _avisarExito('Tus cambios se han guardado.');
      }
      return true;
    } catch (_) {
      if (mounted)
        _avisarError(
            'No hemos podido guardar los cambios. Inténtalo de nuevo.');
      return false;
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Aviso de éxito: en escritorio, verde sobre el formulario; en móvil,
  /// flotante (nota para desarrollo del Figma). Se va solo a los 6 s.
  void _avisarExito(String texto, {(String, VoidCallback)? accion}) {
    if (_movil) {
      if (accion == null) {
        mostrarAvisoExito(context, texto);
      } else {
        avisoOscuro(context,
            movil: true,
            titulo: texto,
            detalle: '',
            accion: accion.$1,
            onAccion: accion.$2,
            duracion: const Duration(seconds: 6));
      }
      return;
    }
    _finExito?.cancel();
    setState(() => _exito = (texto, accion));
    _finExito = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _exito = null);
    });
  }

  void _avisarError(String texto) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(texto)));

  Future<Map<String, String>> _nombres(
          String? proyecto, Iterable<String> ids) =>
      proyecto == null || ids.isEmpty
          ? Future.value(const {})
          : ref.read(registroRepositoryProvider).nombres(proyecto, ids);

  Future<bool> _confirmarEquipo() async {
    final antes = _original!;
    final ahora = _p!;
    if (antes.joven) {
      final de = antes.ambitos.firstOrNull;
      final a = ahora.ambitos.firstOrNull;
      if (de == null || (antes.proyecto == ahora.proyecto && de == a)) {
        return true;
      }
      final viejo = (await _nombres(antes.proyecto, [de]))[de] ?? de;
      final nuevo = a == null ? null : (await _nombres(ahora.proyecto, [a]))[a];
      if (!mounted) return false;
      final que = antes.proyecto != ahora.proyecto
          ? 'proyecto'
          : ahora.proyecto == impulsaCentros
              ? 'centro'
              : 'municipio';
      return await confirmarPerfil(
            context,
            icono: Icons.swap_horiz,
            titulo: '¿Cambiar de $que?',
            parrafos: nuevo == null
                ? [
                    'Vas a dejar de participar en ${nombreProyecto[antes.proyecto]}.',
                    'El equipo de $viejo dejará de verte.',
                  ]
                : [
                    'Vas a pasar de $viejo a $nuevo.',
                    'Enviaremos una solicitud a las personas orientadoras de $nuevo. Hasta que la acepten no podrán ver tu perfil ni tus oportunidades, y el equipo de $viejo dejará de verte.',
                  ],
            confirmar: 'Sí, cambiar de $que',
          ) ==
          true;
    }
    // Orientador/a (P-O04).
    final quitados = antes.ambitos.toSet();
    final anadidos = ahora.ambitos.toSet();
    if (antes.proyecto == ahora.proyecto) {
      final comunes = quitados.intersection(anadidos);
      quitados.removeAll(comunes);
      anadidos.removeAll(comunes);
    }
    if (quitados.isEmpty && anadidos.isEmpty) return true;
    final nombres = {
      ...await _nombres(antes.proyecto, quitados),
      ...await _nombres(ahora.proyecto, anadidos),
    };
    String lista(Set<String> ids) {
      final n = [for (final id in ids) nombres[id] ?? id];
      return n.length == 1
          ? n.first
          : '${n.sublist(0, n.length - 1).join(', ')} y ${n.last}';
    }

    final dejas = (ref.read(participantesProvider).valueOrNull ?? const [])
        .where((p) => quitados.contains(p.ambitoId))
        .length;
    if (!mounted) return false;
    return await confirmarPerfil(
          context,
          icono: Icons.swap_horiz,
          titulo: ahora.proyecto == impulsaCentros &&
                  antes.proyecto == impulsaCentros
              ? '¿Guardar los cambios en tus centros?'
              : '¿Guardar los cambios en tu territorio?',
          parrafos: [
            [
                  if (quitados.isNotEmpty) 'Has quitado ${lista(quitados)}',
                  if (anadidos.isNotEmpty)
                    '${quitados.isEmpty ? 'Has añadido' : 'añadido'} ${lista(anadidos)}',
                ].join(' y ') +
                '.',
            [
              if (quitados.isNotEmpty)
                'Dejarás de ver a ${dejas == 1 ? 'la persona participante' : 'las $dejas personas participantes'} de ${lista(quitados)} y vuestras oportunidades compartidas.',
              if (anadidos.isNotEmpty)
                'Las de ${lista(anadidos)} te llegarán como solicitudes en Seguimiento de participantes para que las valides.',
            ].join(' '),
          ],
          confirmar: 'Guardar cambios',
        ) ==
        true;
  }

  /// P-J08b · ¿Salir sin guardar?
  Future<bool> _confirmarSalida() async {
    final distintos = _distintos;
    if (distintos.isEmpty) return true;
    final apartados = [for (final a in distintos) a.titulo].join(' y ');
    final respuesta = await confirmarPerfil(
      context,
      icono: Icons.edit_outlined,
      titulo: '¿Salir sin guardar?',
      parrafos: ['Tienes cambios en $apartados. Si sales ahora, se perderán.'],
      confirmar: 'Guardar y salir',
      cancelar: 'Salir sin guardar',
    );
    if (respuesta == null) return false;
    if (respuesta) return _guardar();
    _descartar();
    return true;
  }

  // ---- Solicitud de equipo (joven) ----

  /// P-J17: vuelve al centro o municipio de antes; la función restaura la
  /// vinculación sin nueva aceptación.
  Future<void> _cancelarSolicitud(
      Map<String, dynamic> anterior, String pendiente) async {
    final volver = anterior['ambitoNombre'] as String? ?? '';
    final ok = await confirmarPerfil(
      context,
      icono: Icons.undo,
      titulo: '¿Cancelar tu solicitud?',
      parrafos: [
        'Dejaremos de esperar la respuesta de $pendiente.',
        // Solo vuelve aceptada si ya lo estaba (participanteTrasCambio).
        anterior['estado'] == 'activa'
            ? 'Volverás a $volver y su equipo de orientación podrá verte de nuevo, sin tener que aceptarte otra vez.'
            : 'Volverás a $volver y tu solicitud a su equipo de orientación seguirá como estaba.',
      ],
      confirmar: 'Cancelar solicitud',
      cancelar: 'Seguir esperando',
    );
    if (ok != true || !mounted) return;
    final proyecto = anterior['proyecto'] as String?;
    final id = anterior['ambitoId'] as String?;
    final (uid, _) = ref.read(docUsuarioProvider).value!;
    try {
      await ref.read(userRepositoryProvider).updateFields(userId: uid, data: {
        'proyecto': proyecto,
        'place': anterior['place'] ?? FieldValue.delete(),
        'centroIds': proyecto == impulsaCentros ? [id] : FieldValue.delete(),
        'municipioId':
            proyecto == impulsaEmpleoJoven ? id : FieldValue.delete(),
        'provincia': FieldValue.delete(),
      });
      // Que el formulario siga al doc restaurado.
      if (mounted) setState(() => _p = null);
    } catch (_) {
      if (mounted) {
        _avisarError(
            'No hemos podido cancelar la solicitud. Inténtalo de nuevo.');
      }
    }
  }

  void _revisarCentro() {
    if (_movil) {
      context.push('/profile/proyecto');
      return;
    }
    final contexto = _claves['Proyecto']?.currentContext;
    if (contexto != null) Scrollable.ensureVisible(contexto, alignment: 0.1);
  }

  // ---- Cuenta ----

  Future<void> _cambiarContrasena(String correo) async {
    Future<void> enviar() => ref
        .read(authRepositoryProvider)
        .resetPassword(correo, volverA: '${Uri.base.origin}/profile');
    try {
      await enviar();
    } catch (_) {
      if (mounted)
        _avisarError('No hemos podido enviar el correo. Inténtalo de nuevo.');
      return;
    }
    while (mounted) {
      if (!context.mounted) return;
      final respuesta = await confirmarPerfil(
        context,
        icono: Icons.mail_outline,
        titulo: 'Revisa tu correo',
        parrafos: [
          'Te hemos enviado un enlace a $correo para crear una nueva contraseña. Caduca en 1 hora.',
          'Tu contraseña actual seguirá funcionando hasta que crees la nueva.',
        ],
        nota: (
          '¿No te ha llegado?',
          'Mira en la carpeta de correo no deseado. Si sigue sin llegar, vuelve a enviarlo o escribe a Soporte Técnico.'
        ),
        confirmar: 'Entendido',
        cancelar: 'Reenviar correo',
      );
      if (respuesta != false) return;
      await enviar().catchError((_) {});
    }
  }

  Future<void> _eliminarCuenta(String uid, bool joven) async {
    final ok = await confirmarPerfil(
      context,
      icono: Icons.delete_outline,
      peligro: true,
      titulo: '¿Eliminar tu cuenta?',
      parrafos: [
        joven
            ? 'Se borrarán tu perfil, tus conversaciones y tus oportunidades guardadas, y tu equipo de orientación dejará de verte. Esta acción no se puede deshacer.'
            : 'Se borrarán tu perfil y tus conversaciones. Las personas participantes dejarán de verte y ya no podrás compartir oportunidades con ellas. Esta acción no se puede deshacer.',
      ],
      confirmar: 'Eliminar mi cuenta',
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(userRepositoryProvider).markUserAsRemoved(userId: uid);
    } catch (_) {
      if (mounted) {
        _avisarError('No hemos podido eliminar tu cuenta. Inténtalo de nuevo.');
      }
      return;
    }
    MiPerfilPage._abierta = null;
    await ref.read(authRepositoryProvider).signOut();
    if (!mounted) return;
    // P-J21: el aviso sobrevive al cambio de ruta (ScaffoldMessenger raíz).
    mostrarAvisoExito(
        context, 'Tu cuenta se ha eliminado. Sentimos que te vayas.');
    context.go('/login');
  }

  Future<void> _cerrarSesion() async {
    if (!await MiPerfilPage.puedeSalir(context)) return;
    MiPerfilPage._abierta = null;
    await ref.read(authRepositoryProvider).signOut();
    if (mounted) context.go('/login');
  }

  // ---- Foto ----

  Future<void> _cambiarFoto() async {
    final png = await cambiarFoto(context);
    if (png == null || !mounted) return;
    try {
      await ref
          .read(createUserScreenControllerProvider.notifier)
          .uploadUserAvatar(
              XFile.fromData(png, mimeType: 'image/png', name: 'avatar.png'));
    } catch (_) {
      if (mounted)
        _avisarError('No hemos podido subir la foto. Inténtalo de nuevo.');
    }
  }

  /// P-J20: se quita al momento, con «Deshacer».
  Future<void> _quitarFoto(String uid, String foto) async {
    final usuarios = ref.read(userRepositoryProvider);
    Future<bool> poner(String valor) => usuarios.updateFields(
            userId: uid,
            data: {'avatar': valor}).then((_) => true, onError: (_) {
          if (mounted)
            _avisarError(
                'No hemos podido cambiar la foto. Inténtalo de nuevo.');
          return false;
        });
    if (!await poner('') || !mounted) return;
    _avisarExito('Has quitado tu foto de perfil.', accion: (
      'Deshacer',
      () {
        setState(() => _exito = null);
        poner(foto);
      }
    ));
  }

  // ---- Pantalla ----

  @override
  Widget build(BuildContext context) {
    // Sin sesión (enlace directo, sesión caducada): a Iniciar sesión.
    final doc = ref.watch(docUsuarioProvider);
    if (doc.hasValue && doc.value == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/login');
      });
    }
    final datos = doc.valueOrNull;
    if (datos == null) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.jobAccent));
    }
    final (uid, d) = datos;
    if (_p == null ||
        _distintos.isEmpty && !_iguales(Perfil.deUsuario(d), _original!)) {
      _sincronizar(d);
    }
    final ctx = _Contexto(uid, d, _original!);
    if (!_movil) return _escritorio(ctx);
    return widget.apartado == null ? _portada(ctx) : _subpagina(ctx);
  }

  static bool _iguales(Perfil a, Perfil b) => b.distintos(a).isEmpty;
  static bool _iguales2(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  /// La vinculación del/de la joven con su equipo (nombre y estado).
  Map<String, dynamic>? get _vinculacion =>
      ref.watch(vinculacionJovenProvider).valueOrNull;

  String _nombreAmbito(Perfil o) {
    final ids = o.ambitos;
    if (ids.isEmpty) return o.provincia ?? '';
    final nombres =
        ref.watch(_nombresProvider((o.proyecto!, ids.join(',')))).valueOrNull ??
            const {};
    return [for (final id in ids) nombres[id] ?? '']
        .where((n) => n.isNotEmpty)
        .join(' · ');
  }

  // Avisos de arriba: errores (P-J04), pendiente (P-J11), no aceptada (P-J12).
  List<Widget> _avisos(_Contexto c) {
    final v = _vinculacion;
    final equipo = v?['ambitoNombre'] as String? ?? _nombreAmbito(c.original);
    return [
      if (_exito case (final texto, final accion)?)
        AvisoExitoPerfil(texto, accion: accion),
      if (_errores.isNotEmpty)
        AvisoPerfil(
          tipo: TipoAviso.error,
          titulo: _movil
              ? 'No hemos podido guardar'
              : 'No hemos podido guardar los cambios',
          texto: resumenErrores(_errores.keys),
        ),
      if (v?['estado'] == 'pendiente' && v?['anterior'] is Map)
        AvisoPerfil(
          tipo: TipoAviso.atencion,
          titulo: _movil
              ? 'Solicitud pendiente'
              : 'Solicitud pendiente de aceptación',
          texto: _movil
              ? 'Hemos enviado tu solicitud a $equipo. Mientras tanto no tienes equipo de orientación. Te avisaremos cuando la acepten.'
              : 'Hemos enviado tu solicitud a las personas orientadoras de $equipo. Mientras tanto no tienes equipo de orientación, pero puedes usar YoüthAI con normalidad. Te avisaremos cuando la acepten.',
          enlace: (
            'Cancelar solicitud',
            () => _cancelarSolicitud(
                Map<String, dynamic>.from(v!['anterior'] as Map), equipo)
          ),
        ),
      if (v?['estado'] == 'rechazada')
        AvisoPerfil(
          tipo: TipoAviso.error,
          titulo: _movil
              ? 'Solicitud no aceptada'
              : 'Tu solicitud no se ha aceptado',
          texto: _movil
              ? '$equipo no ha aceptado tu solicitud. Revisa tu centro o escribe a Soporte Técnico.'
              : 'Las personas orientadoras de $equipo no han aceptado tu solicitud. Revisa que hayas elegido bien tu ${c.original.proyecto == impulsaCentros ? 'centro' : 'municipio'} o escribe a Soporte Técnico.',
          enlace: (
            'Revisar mi ${c.original.proyecto == impulsaCentros ? 'centro' : 'municipio'}',
            _revisarCentro
          ),
        ),
    ];
  }

  Widget _escritorio(_Contexto c) {
    final joven = c.original.joven;
    return ColoredBox(
      color: AppColors.backgroundChat,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                    header: true,
                    child: const Text('Mi perfil',
                        style: EstiloPerfil.tituloPagina)),
                const SizedBox(height: 6),
                Text(
                    joven
                        ? 'Revisa y actualiza tus datos cuando quieras. Son los que nos diste al registrarte y nos ayudan a darte respuestas más útiles.'
                        : 'Revisa y actualiza tus datos cuando quieras. Con ellos te vinculamos a las personas participantes de tu proyecto y territorio.',
                    style: EstiloPerfil.descripcion),
                const SizedBox(height: 24),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 24,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.only(bottom: 40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 24,
                            children: [
                              ..._avisos(c),
                              for (final a in _p!.apartados) _tarjeta(a),
                              _acciones(),
                            ],
                          ),
                        ),
                      ),
                      // Panel lateral fijo al hacer scroll.
                      SizedBox(
                        width: 330,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 40),
                          child: Column(
                            spacing: 16,
                            children: [_tarjetaTuPerfil(c), _tarjetaCuenta(c)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// «Acciones del formulario» (P-J01, P-J08).
  Widget _acciones() {
    final cambios = _distintos.isNotEmpty;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 220,
          child: Opacity(
            opacity: cambios ? 1 : 0.4,
            child: BotonLogin(
              texto: 'Guardar cambios',
              cargando: _guardando,
              onPressed: cambios ? _guardar : null,
            ),
          ),
        ),
        if (cambios)
          BotonLogin(
              texto: 'Descartar cambios',
              secundario: true,
              onPressed: _descartar),
        Text(
            cambios
                ? 'Tienes cambios sin guardar'
                : 'No hay cambios por guardar',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.38,
                color: cambios ? AppColors.jobAccent : AppColors.jobTextMuted)),
      ],
    );
  }

  Widget _tarjeta(Apartado a) {
    final joven = _p!.joven;
    return KeyedSubtree(
      key: a == Apartado.proyecto ? _clave('Proyecto') : null,
      child: switch (a) {
        Apartado.datos =>
          TarjetaPerfil(titulo: a.titulo, hijos: _camposDatos()),
        Apartado.proyecto => TarjetaPerfil(
            titulo: joven ? a.titulo : 'Proyecto y territorio',
            descripcion: joven
                ? 'Con estos datos te vinculamos a las personas orientadoras de tu centro o territorio y te damos resultados cercanos.'
                : 'Decide qué personas participantes pueden solicitar unirse a tu equipo y cuáles ves en Seguimiento de participantes.',
            hijos: _proyecto(),
          ),
        Apartado.situacion => TarjetaPerfil(
            titulo: 'Tu situación y lo que quieres conseguir',
            opcional: true,
            descripcion:
                'Nos ayuda a darte respuestas más útiles. Cámbialo cuando cambie tu situación.',
            hijos: _camposSituacion(),
          ),
      },
    );
  }

  // ---- Campos ----

  Widget _campoTexto(String clave, String etiqueta, String error,
          String Function(Perfil) actual, void Function(Perfil, String) poner,
          {String marcador = ''}) =>
      KeyedSubtree(
        key: _clave(etiqueta),
        child: CampoLogin(
          etiqueta: etiqueta,
          error: _errores[error],
          campo: EntradaTexto(
            controlador: _texto(clave, actual(_p!)),
            foco: _foco(clave),
            marcador: marcador,
            error: _errores.containsKey(error),
            abierta: actual(_p!) != actual(_original!),
            onCambio: (v) => _editar((p) => poner(p, v)),
          ),
        ),
      );

  List<Widget> _camposDatos() {
    final p = _p!;
    final nombre = _campoTexto(
        'nombre', 'Nombre', 'Nombre', (p) => p.nombre, (p, v) => p.nombre = v,
        marcador: 'Tu nombre');
    final apellidos = _campoTexto('apellidos', 'Apellidos', 'Apellidos',
        (p) => p.apellidos, (p, v) => p.apellidos = v,
        marcador: p.joven && p.proyecto == sinProyecto
            ? 'Opcional'
            : 'Tus apellidos');
    final errorFecha = _errores['Fecha de nacimiento'];
    return [
      if (_movil) ...[nombre, apellidos] else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [Expanded(child: nombre), Expanded(child: apellidos)],
        ),
      if (p.joven)
        Align(
          key: _clave('Fecha de nacimiento'),
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                const Text('Fecha de nacimiento', style: EstiloLogin.etiqueta),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    for (final (clave, etiqueta, cifras) in [
                      ('dia', 'Día', 2),
                      ('mes', 'Mes', 2),
                      ('anio', 'Año', 4),
                    ])
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 6,
                          children: [
                            Text(etiqueta,
                                style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.54,
                                    color: AppColors.jobTextMuted)),
                            Semantics(
                              label: etiqueta,
                              child: EntradaTexto(
                                controlador: _texto(clave, ''),
                                foco: _foco(clave),
                                marcador: '',
                                teclado: TextInputType.number,
                                error: errorFecha != null &&
                                    (clave != 'anio' ||
                                        !errorFecha.startsWith('Esta fecha')),
                                abierta: _texto(clave, '').text !=
                                    switch (clave) {
                                      'dia' => _original!.dia,
                                      'mes' => _original!.mes,
                                      _ => _original!.anio,
                                    },
                                formato: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(cifras),
                                ],
                                onCambio: (v) => _editar((p) => switch (clave) {
                                      'dia' => p.dia = v,
                                      'mes' => p.mes = v,
                                      _ => p.anio = v,
                                    }),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (errorFecha != null)
                  ErrorLogin(errorFecha)
                else
                  const Text(
                      'Tienes que tener 16 años o más para usar YoüthAI.',
                      style: EstiloLogin.ayuda),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _camposProyecto() {
    final p = _p!;
    final joven = p.joven;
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
    final pregunta = joven
        ? '¿Participas en algún proyecto de Ayuda en Acción?'
        : '¿En qué proyecto trabajas?';
    final cambioProyecto = p.proyecto != _original!.proyecto;
    final segundo = switch (p.proyecto) {
      impulsaCentros => joven ? 'centro' : 'centros',
      impulsaEmpleoJoven => 'municipio',
      _ => 'provincia',
    };
    final comunidad = KeyedSubtree(
      key: _clave('Comunidad autónoma'),
      child: _ComunidadCampo(
        proyecto: p.proyecto,
        valor: p.comunidad,
        error: _errores['Comunidad autónoma'],
        resaltada: p.comunidad != _original!.comunidad,
        onChanged: (c) => _editar((p) => p.elegirComunidad(c)),
      ),
    );
    final territorio = KeyedSubtree(
      key: _clave(switch (p.proyecto) {
        impulsaCentros => joven ? 'Centro' : 'Centros',
        impulsaEmpleoJoven => 'Municipio',
        _ => 'Provincia',
      }),
      child: _territorio(),
    );
    return [
      GrupoOpciones(
        leyenda: pregunta,
        pregunta: true,
        error: _errores['Proyecto'],
        opciones: [
          for (final (proyecto, texto, descripcion) in opciones)
            OpcionLogin(
              texto: texto,
              descripcion: descripcion,
              fondoBlanco: true,
              seleccionada: p.proyecto == proyecto,
              onTap: () => _editar((p) => p.elegirProyecto(proyecto)),
            ),
        ],
      ),
      if (cambioProyecto && p.proyecto != null)
        AvisoLogin(
          'Al cambiar de proyecto hemos vaciado la comunidad y ${segundo == 'provincia' ? 'la' : 'el'} $segundo. Elígelos de nuevo para poder guardar.'
          '${p.proyecto == sinProyecto ? '' : ' Al guardar, enviaremos una solicitud a las personas ${joven ? 'orientadoras del nuevo $segundo' : 'participantes de tu nuevo territorio para que las valides'}.'}',
        ),
      if (p.proyecto != null) ...[
        if (_movil) ...[
          comunidad,
          territorio
        ] else if (!joven) ...[
          // Orientador/a: la comunidad a media columna y los centros debajo.
          FractionallySizedBox(
              widthFactor: 0.5,
              alignment: Alignment.centerLeft,
              child: comunidad),
          territorio,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [Expanded(child: comunidad), Expanded(child: territorio)],
          ),
      ],
      if (p.proyecto == impulsaCentros || p.proyecto == impulsaEmpleoJoven)
        AvisoLogin(switch ((joven, p.proyecto, _movil)) {
          (true, impulsaCentros, false) =>
            'Las personas orientadoras de tu centro tienen que aceptar tu solicitud para ver tu perfil y acompañarte. Si cambias de proyecto o de centro, enviaremos una nueva solicitud al nuevo equipo.',
          (true, impulsaCentros, true) =>
            'Las personas orientadoras de tu centro tienen que aceptar tu solicitud para ver tu perfil y acompañarte. Si cambias de centro, enviaremos una nueva solicitud.',
          (true, _, false) =>
            'Las personas orientadoras de tu municipio tienen que aceptar tu solicitud para ver tu perfil y acompañarte. Si cambias de proyecto o de municipio, enviaremos una nueva solicitud al nuevo equipo.',
          (true, _, true) =>
            'Las personas orientadoras de tu municipio tienen que aceptar tu solicitud para ver tu perfil y acompañarte. Si cambias de municipio, enviaremos una nueva solicitud.',
          (false, impulsaCentros, false) =>
            'Si quitas un centro, dejarás de ver a sus participantes. Las personas de los centros nuevos te llegarán como solicitudes en Seguimiento de participantes para que las valides.',
          (false, impulsaCentros, true) =>
            'Si quitas un centro, dejarás de ver a sus participantes. Los de centros nuevos te llegarán como solicitudes para que las valides.',
          (_, _, false) =>
            'Si cambias de proyecto, comunidad o municipio, dejarás de ver a las personas participantes actuales. Las del nuevo territorio te llegarán como solicitudes para que las valides.',
          _ =>
            'Si cambias de municipio, dejarás de ver a tus participantes actuales. Los del nuevo te llegarán como solicitudes.',
        }),
      CasillaPerfil(
        valor: p.usarUbicacion,
        texto: 'Usar mi ubicación en mis conversaciones',
        descripcion:
            'El chat tendrá en cuenta tu comunidad y ${switch (p.proyecto) {
          impulsaCentros => joven ? 'tu centro' : 'tus centros',
          impulsaEmpleoJoven => 'tu municipio',
          _ => 'tu provincia',
        }} para darte resultados cercanos.',
        onChanged: (v) => _editar((p) => p.usarUbicacion = v),
      ),
    ];
  }

  Widget _territorio() {
    final p = _p!;
    final joven = p.joven;
    if (p.proyecto == sinProyecto) {
      final propias = provinciasPorComunidad[p.comunidad] ?? const <String>[];
      final lista = [
        for (final o in jobProvinces)
          if (propias.contains(o.key)) o.label,
      ];
      final error = _errores['Provincia'];
      final hijo = Text(p.provincia ?? 'Elige tu provincia',
          style:
              p.provincia == null ? EstiloLogin.marcador : EstiloLogin.valor);
      return CampoLogin(
        etiqueta: 'Provincia',
        ayuda: p.comunidad == null
            ? 'Elige antes la comunidad autónoma.'
            : 'Solo aparecen las provincias de ${p.comunidad}.',
        error: error,
        campo: lista.isEmpty
            ? CajaEntrada(
                sufijo: 'chevron',
                vacia: true,
                error: error != null,
                hijo: hijo)
            : Desplegable<String?>(
                valor: p.provincia,
                opciones: [for (final o in lista) (o, o)],
                onChanged: (o) => _editar((p) => p.provincia = o),
                builder: (context, abierto, _) => CajaEntrada(
                  sufijo: 'chevron',
                  abierta: abierto || p.provincia != _original!.provincia,
                  error: error != null,
                  hijo: hijo,
                ),
              ),
      );
    }
    final centros = p.proyecto == impulsaCentros;
    final comunidad = p.comunidad;
    // Jóvenes de antes de LOGIN v2: comunidad sin proyecto. Sin proyecto no
    // hay lista que pedir (antes: null check y pantalla gris).
    final proyecto = p.proyecto;
    return FutureBuilder<List<OpcionLista>>(
      future: comunidad == null || proyecto == null
          ? null
          : _opciones(proyecto, comunidad),
      builder: (context, lista) {
        final vacia = comunidad == null ||
            proyecto == null ||
            (lista.hasData && lista.data!.isEmpty);
        final error =
            _errores[centros ? (joven ? 'Centro' : 'Centros') : 'Municipio'];
        return centros
            ? SelectorConBuscador(
                lupa: true,
                marcado: !_iguales2(p.centros, _original!.centros),
                etiqueta: joven ? 'Centro' : 'Centros',
                tituloHoja: joven ? 'Elige tu centro' : 'Elige tus centros',
                marcador: comunidad == null
                    ? 'Elige primero la comunidad'
                    : joven
                        ? 'Busca y elige tu centro'
                        : _movil
                            ? 'Busca y elige centros'
                            : 'Busca y elige uno o varios centros',
                marcadorBusqueda: 'Buscar centro o localidad',
                ayuda: joven
                    ? 'Escribe el nombre de tu centro o tu localidad para filtrar la lista.'
                    : _movil
                        ? 'Escribe el nombre del centro o la localidad.'
                        : 'Escribe el nombre del centro o la localidad para filtrar la lista.',
                opciones: lista.data ?? const [],
                seleccion: p.centros,
                multiple: !joven,
                vacio: vacia,
                error: error,
                onElegir: (id) => _editar((p) {
                  if (joven) p.centros.clear();
                  if (!p.centros.remove(id)) p.centros.add(id);
                }),
                resultados: (n) => '$n ${n == 1 ? 'centro' : 'centros'}',
                sinResultados: (b) =>
                    'No hay centros que coincidan con «$b». Revisa cómo lo has escrito o busca por localidad.',
                contador: (n) =>
                    '$n ${n == 1 ? 'centro seleccionado' : 'centros seleccionados'}',
              )
            : SelectorConBuscador(
                lupa: true,
                marcado: p.municipio != _original!.municipio,
                etiqueta: 'Municipio',
                tituloHoja: 'Elige tu municipio',
                marcador: comunidad == null
                    ? 'Elige primero la comunidad'
                    : 'Busca y elige tu municipio',
                marcadorBusqueda: 'Buscar municipio',
                ayuda: joven
                    ? 'Escribe el nombre del municipio para filtrar la lista.'
                    : _movil
                        ? 'Si no encuentras el tuyo, escribe a Soporte Técnico.'
                        : 'Escribe el nombre del municipio para filtrar la lista. Si no encuentras el tuyo, escribe a Soporte Técnico.',
                opciones: lista.data ?? const [],
                seleccion: {if (p.municipio != null) p.municipio!},
                vacio: vacia,
                error: error,
                onElegir: (id) => _editar((p) => p.municipio = id),
                resultados: (n) => '$n ${n == 1 ? 'municipio' : 'municipios'}',
                sinResultados: (b) =>
                    'No hay municipios que coincidan con «$b». Revisa cómo lo has escrito.',
              );
      },
    );
  }

  final _cacheOpciones = <String, Future<List<OpcionLista>>>{};
  Future<List<OpcionLista>> _opciones(String proyecto, String comunidad) =>
      _cacheOpciones.putIfAbsent('$proyecto/$comunidad', () {
        final repo = ref.read(registroRepositoryProvider);
        return proyecto == impulsaCentros
            ? repo.centros(comunidad)
            : repo.municipios(proyecto, comunidad);
      });

  List<Widget> _camposSituacion() {
    final p = _p!;
    Widget grupo(
            String pregunta,
            List<String> opciones,
            String? valor,
            String claveOtra,
            void Function(Perfil, String?) poner,
            void Function(Perfil, String) ponerOtra) =>
        Semantics(
          role: SemanticsRole.radioGroup,
          label: pregunta,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              ExcludeSemantics(
                  child: Text(pregunta, style: EstiloLogin.etiqueta)),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in opciones)
                    ChipOpcion(
                      texto: o,
                      seleccionada: valor == o,
                      // Volver a pulsar la elegida la quita: la pregunta es opcional.
                      onTap: () =>
                          _editar((p) => poner(p, valor == o ? null : o)),
                    ),
                ],
              ),
              if (valor == opciones.last)
                EntradaTexto(
                  controlador: _texto(claveOtra, ''),
                  foco: _foco(claveOtra),
                  marcador: 'Cuéntanos cuál (opcional)',
                  onCambio: (v) => _editar((p) => ponerOtra(p, v)),
                ),
            ],
          ),
        );
    return [
      grupo(
          '¿Cuál es tu situación ahora mismo?',
          opcionesSituacion,
          p.situacion,
          'situacionOtra',
          (p, v) => p.situacion = v,
          (p, v) => p.situacionOtra = v),
      grupo(
          '¿Qué quieres conseguir?',
          opcionesObjetivo,
          p.objetivo,
          'objetivoOtro',
          (p, v) => p.objetivo = v,
          (p, v) => p.objetivoOtro = v),
    ];
  }

  // ---- Panel lateral / portada ----

  Widget _resumenFoto(_Contexto c) {
    final foto = c.doc['avatar'] as String? ?? '';
    final o = c.original;
    return Column(
      spacing: 10,
      children: [
        AvatarPerfil(foto: foto, iniciales: inicialesDe(o.nombre, o.apellidos)),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            BotonFoto(
                texto: foto.isEmpty ? 'Añadir foto' : 'Cambiar foto',
                onTap: _cambiarFoto),
            if (foto.isNotEmpty)
              EnlacePerfil('Quitar foto',
                  onTap: () => _quitarFoto(c.uid, foto)),
          ],
        ),
        Text('${o.nombre} ${o.apellidos}'.trim(),
            textAlign: TextAlign.center, style: EstiloPerfil.tituloTarjeta),
        EtiquetaPerfil.rol(o.joven ? 'Joven' : 'Orientador/a'),
      ],
    );
  }

  Widget? _etiquetaEquipo(Map<String, dynamic>? v) => switch (v?['estado']) {
        'activa' => const EtiquetaPerfil.aceptada('Aceptada'),
        'pendiente' => EtiquetaPerfil.pendiente(
            _movil ? 'Pendiente' : 'Pendiente de aceptación'),
        'rechazada' => const EtiquetaPerfil.rechazada('No aceptada'),
        'desactivada' => const EtiquetaPerfil('Desactivada',
            fondo: AppColors.jobSurface, color: AppColors.jobTextMuted),
        _ => null,
      };

  String _desde(_Contexto c) {
    final v = c.doc['createDate'];
    final fecha = v is Timestamp ? v.toDate() : DateTime.tryParse('$v');
    return fecha == null ? '' : '${_meses[fecha.month - 1]} de ${fecha.year}';
  }

  Widget _tarjetaTuPerfil(_Contexto c) {
    final o = c.original;
    final v = _vinculacion;
    final desde = _desde(c);
    final participantes =
        ref.watch(participantesProvider).valueOrNull ?? const [];
    final pendientes = ref.watch(pendientesProvider);
    final vinculados =
        participantes.where((p) => p.estado == EstadoVinculacion.activa).length;
    final ambito = _nombreAmbito(c.original);
    return TarjetaPerfil(
      separacion: 16,
      hijos: [
        _resumenFoto(c),
        separadorPerfil,
        DatoPerfil('Proyecto', nombreProyecto[o.proyecto] ?? 'Ninguno'),
        if (ambito.isNotEmpty)
          DatoPerfil(
            switch (o.proyecto) {
              impulsaCentros => o.joven ? 'Centro' : 'Centros',
              impulsaEmpleoJoven => 'Municipio',
              _ => 'Provincia',
            },
            o.joven
                ? '$ambito · ${o.comunidad ?? ''}'
                : '$ambito (${o.comunidad ?? ''})',
          ),
        if (c.conEquipo)
          DatoPerfil(
              'Equipo de orientación', v?['ambitoNombre'] as String? ?? ambito,
              extra: [if (_etiquetaEquipo(v) case final e?) e]),
        if (!o.joven && o.ambitos.isNotEmpty)
          DatoPerfil(
            'Participantes',
            '$vinculados vinculados/as',
            extra: [
              if (pendientes > 0)
                EtiquetaPerfil.pendiente('$pendientes pendientes de validar'),
              EnlacePerfil('Ir a Seguimiento de participantes',
                  onTap: () => context.go('/participantes')),
            ],
          ),
        if (desde.isNotEmpty) DatoPerfil('En YoüthAI desde', desde),
      ],
    );
  }

  List<Widget> _datosCuenta(_Contexto c) {
    final proveedor = ref.watch(proveedorAccesoProvider);
    final correo = c.doc['email'] as String? ?? '';
    return [
      DatoPerfil('Correo electrónico', correo,
          icono: svgPerfil('candado', lado: 14),
          extra: const [
            Text('No se puede cambiar.', style: EstiloPerfil.etiquetaDato),
          ]),
      DatoPerfil(
        'Forma de acceso',
        switch (proveedor) {
          'password' => 'Correo electrónico y contraseña',
          'google.com' => 'Cuenta de Google',
          'microsoft.com' => 'Cuenta corporativa de Ayuda en Acción',
          _ => '',
        },
        extra: [
          if (proveedor == 'google.com')
            const Text('Tu contraseña se gestiona desde tu cuenta de Google.',
                style: EstiloLogin.ayuda),
          if (proveedor == 'microsoft.com')
            const Text(
                'Tu contraseña se gestiona desde esa cuenta, no desde YoüthAI.',
                style: EstiloLogin.ayuda),
        ],
      ),
      if (proveedor == 'password')
        OpcionCuenta(
            icono: 'llave',
            texto: 'Cambiar contraseña',
            onTap: () => _cambiarContrasena(correo)),
    ];
  }

  List<Widget> _opcionesCuenta(_Contexto c) => [
        OpcionCuenta(
            icono: 'escudo',
            texto: 'Política de privacidad',
            externa: true,
            onTap: () => launchUrlString(Strings.privacyPolicyUrl)),
        OpcionCuenta(
            icono: 'correo',
            texto: 'Buzón de contacto',
            onTap: () => context.go('/contactInside')),
        OpcionCuenta(
            icono: 'salir', texto: 'Cerrar sesión', onTap: _cerrarSesion),
        separadorPerfil,
        OpcionCuenta(
            icono: 'papelera',
            texto: 'Eliminar cuenta',
            peligro: true,
            onTap: () => _eliminarCuenta(c.uid, c.original.joven)),
      ];

  Widget _tarjetaCuenta(_Contexto c) => TarjetaPerfil(
        titulo: 'Cuenta',
        separacion: 12,
        hijos: [
          ..._datosCuenta(c),
          separadorPerfil,
          ..._opcionesCuenta(c),
        ],
      );

  // ---- Móvil ----

  Widget _portada(_Contexto c) {
    final o = c.original;
    final v = _vinculacion;
    final ambito = _nombreAmbito(c.original);
    final pendientes = ref.watch(pendientesProvider);
    final vinculados =
        (ref.watch(participantesProvider).valueOrNull ?? const [])
            .where((p) => p.estado == EstadoVinculacion.activa)
            .length;
    String? subtitulo(Apartado a) => switch (a) {
          Apartado.datos => [
              '${o.nombre} ${o.apellidos}'.trim(),
              if (o.joven && o.dia.isNotEmpty) '${o.dia}/${o.mes}/${o.anio}',
            ].join(' · '),
          Apartado.proyecto => switch (o.proyecto) {
              sinProyecto => 'Sin proyecto · ${o.provincia ?? ''}',
              impulsaCentros when !o.joven =>
                'Impulsa Centros · ${o.centros.length} ${o.centros.length == 1 ? 'centro' : 'centros'} en ${o.comunidad ?? ''}',
              _ => '${nombreProyecto[o.proyecto] ?? ''} · $ambito',
            },
          Apartado.situacion =>
            [o.situacion, o.objetivo].whereType<String>().join(' · '),
        };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Semantics(
            header: true,
            child: const Text('Mi perfil', style: EstiloPerfil.tituloPagina)),
        const SizedBox(height: 16),
        for (final aviso in _avisos(c)) ...[aviso, const SizedBox(height: 16)],
        TarjetaPerfil(
          relleno: 20,
          separacion: 16,
          hijos: [
            _resumenFoto(c),
            if ((c.conEquipo) || (!o.joven && o.ambitos.isNotEmpty)) ...[
              separadorPerfil,
              Row(
                children: [
                  Expanded(
                    child: o.joven
                        ? DatoPerfil(
                            'Equipo de orientación',
                            o.proyecto == impulsaEmpleoJoven
                                ? 'Municipio de ${v?['ambitoNombre'] ?? ambito}'
                                : v?['ambitoNombre'] as String? ?? ambito)
                        : DatoPerfil(
                            'Participantes', '$vinculados vinculados/as',
                            extra: [
                                EnlacePerfil(
                                    'Ir a Seguimiento de participantes',
                                    onTap: () => context.go('/participantes')),
                              ]),
                  ),
                  if (o.joven)
                    if (_etiquetaEquipo(v) case final e?) e,
                  if (!o.joven && pendientes > 0)
                    EtiquetaPerfil.pendiente('$pendientes por validar'),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
        const Text('Mis datos', style: EstiloPerfil.seccion),
        const SizedBox(height: 8),
        TarjetaPerfil(
          relleno: 16,
          separacion: 0,
          hijos: [
            for (final (i, a) in o.apartados.indexed) ...[
              if (i > 0) separadorPerfil,
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => context.push('/profile/${a.name}'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(
                                  a == Apartado.proyecto && !o.joven
                                      ? 'Proyecto y territorio'
                                      : a.titulo,
                                  style: EstiloPerfil.opcion),
                              if (subtitulo(a) case final s? when s.isNotEmpty)
                                Text(s, style: EstiloLogin.ayuda),
                            ],
                          ),
                        ),
                        svgPerfil('ir', lado: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
        const Text('Cuenta', style: EstiloPerfil.seccion),
        const SizedBox(height: 8),
        TarjetaPerfil(relleno: 16, separacion: 12, hijos: _datosCuenta(c)),
        const SizedBox(height: 16),
        TarjetaPerfil(relleno: 16, separacion: 0, hijos: _opcionesCuenta(c)),
      ],
    );
  }

  Widget _subpagina(_Contexto c) {
    final a = widget.apartado!;
    final cambios = _distintos.isNotEmpty;
    final joven = c.original.joven;
    final titulo =
        a == Apartado.proyecto && !joven ? 'Proyecto y territorio' : a.titulo;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.pop(),
                  icon:
                      const Icon(Icons.chevron_left, color: Color(0xFF0F1822)),
                  label: const Text('Mi perfil',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F1822))),
                ),
              ),
              Semantics(
                  header: true,
                  child: Text(titulo,
                      style: EstiloPerfil.tituloPagina.copyWith(fontSize: 26))),
              if (a != Apartado.datos) ...[
                const SizedBox(height: 4),
                Text(
                    switch ((a, joven)) {
                      (Apartado.situacion, _) =>
                        'Opcional. Nos ayuda a darte respuestas más útiles.',
                      (_, true) =>
                        'Con estos datos te vinculamos a tu equipo de orientación y te damos resultados cercanos.',
                      _ =>
                        'Decide qué participantes pueden solicitar unirse a tu equipo.',
                    },
                    style: EstiloPerfil.descripcion),
              ],
              const SizedBox(height: 16),
              if (_errores.isNotEmpty) ...[
                _avisos(c).first,
                const SizedBox(height: 16)
              ],
              TarjetaPerfil(
                relleno: 16,
                hijos: switch (a) {
                  Apartado.datos => _camposDatos(),
                  Apartado.proyecto => _proyecto(),
                  Apartado.situacion => _camposSituacion(),
                },
              ),
            ],
          ),
        ),
        // Barra fija: «Guardar cambios» desactivado hasta que hay cambios.
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE7E8E9))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (cambios)
                    const Text('Tienes cambios sin guardar',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.jobAccent)),
                  Row(
                    spacing: 12,
                    children: [
                      if (cambios)
                        Expanded(
                          child: BotonLogin(
                              texto: 'Descartar',
                              secundario: true,
                              onPressed: _descartar),
                        ),
                      Expanded(
                        child: Opacity(
                          opacity: cambios ? 1 : 0.4,
                          child: BotonLogin(
                            texto: cambios ? 'Guardar' : 'Guardar cambios',
                            cargando: _guardando,
                            onPressed: cambios
                                ? () async {
                                    if (await _guardar() && mounted) {
                                      // Vuelve a la portada con el aviso (P-J05).
                                      mostrarAvisoExito(context,
                                          'Tus cambios se han guardado.');
                                      context.pop();
                                    }
                                  }
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lo que comparten las tarjetas: el doc y su perfil guardado.
class _Contexto {
  _Contexto(this.uid, this.doc, this.original);
  final String uid;
  final Map<String, dynamic> doc;
  final Perfil original;

  /// Joven con centro o municipio: tiene (o espera) equipo de orientación.
  bool get conEquipo => original.joven && original.ambitos.isNotEmpty;
}

/// «Comunidad autónoma»: solo las del proyecto (o todas sin proyecto).
class _ComunidadCampo extends ConsumerWidget {
  const _ComunidadCampo({
    required this.proyecto,
    required this.valor,
    required this.error,
    required this.resaltada,
    required this.onChanged,
  });

  final String? proyecto;
  final String? valor;
  final String? error;
  final bool resaltada;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opciones =
        ref.watch(_comunidadesProvider(proyecto ?? sinProyecto)).valueOrNull ??
            const <String>[];
    final hijo = Text(valor ?? 'Elige tu comunidad autónoma',
        style: valor == null ? EstiloLogin.marcador : EstiloLogin.valor);
    return CampoLogin(
      etiqueta: 'Comunidad autónoma',
      ayuda: switch (proyecto) {
        impulsaCentros =>
          'Solo aparecen las comunidades donde está activo Impulsa Centros.',
        impulsaEmpleoJoven =>
          'Solo aparecen las comunidades donde está activo Impulsa Empleo Joven.',
        _ => 'Aparecen todas las comunidades autónomas.',
      },
      error: error,
      campo: opciones.isEmpty
          ? CajaEntrada(
              sufijo: 'chevron', vacia: true, error: error != null, hijo: hijo)
          : Desplegable<String?>(
              valor: valor,
              opciones: [for (final o in opciones) (o, o)],
              onChanged: onChanged,
              builder: (context, abierto, _) => CajaEntrada(
                sufijo: 'chevron',
                abierta: abierto || resaltada,
                error: error != null,
                hijo: hijo,
              ),
            ),
    );
  }
}
