import 'package:app/constants/colors.dart';
import 'package:app/domain/user.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/screens/onboarding.dart';
import 'package:app/ui/screens/onboarding_screen_controller.dart';
import 'package:app/ui/components/mobile_top_bar.dart';
import 'package:app/ui/components/tema_figma.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slider_drawer_enhanced/flutter_slider_drawer.dart';
import 'package:go_router/go_router.dart';

/// La sección de la barra lateral que corresponde a una ruta (null: chat).
String? seccionDe(String ruta) {
  if (ruta.startsWith('/participantes')) return 'participantes';
  if (ruta.startsWith('/profile')) return 'perfil';
  if (ruta.startsWith('/oportunidades') || ruta.startsWith('/orientacion')) {
    return 'oportunidades';
  }
  return null;
}

/// El usuario, como lo carga onboarding.dart: no depende de que otra pantalla
/// haya arrancado antes su controlador (entrando directo a /oportunidades la
/// barra lateral no salía).
final _usuarioProvider = StreamProvider.autoDispose<User?>(
  (ref) => ref.read(onboardingScreenControllerProvider.notifier).watchUser(),
);

/// Cabecera y barra lateral de escritorio, UNA sola para el chat
/// (/onboarding) y "Mis oportunidades" (/oportunidades), como la dibujan los
/// frames de escritorio del Figma. Al cambiar de sección solo cambia el
/// contenido: la barra no se vuelve a construir, ni a animar, ni a recargar
/// los chats (antes cada ruta tenía la suya y "Mis oportunidades" la recargaba).
///
/// La vista abierta del chat vive en DesktopOnboardingLayout.vista: la barra
/// la marca y la cambia, y el contenido de /onboarding la pinta.
class SidebarShell extends ConsumerStatefulWidget {
  const SidebarShell({super.key, this.seccion, required this.child});

  /// 'oportunidades' (joven o equipo) o 'participantes'; null en el chat.
  final String? seccion;
  final Widget child;

  /// Oportunidades o Participantes: páginas con el tema del Figma y la barra
  /// de la app en móvil.
  bool get fueraDelChat => seccion != null;

  @override
  ConsumerState<SidebarShell> createState() => _SidebarShellState();
}

class _SidebarShellState extends ConsumerState<SidebarShell> {
  final GlobalKey<SliderDrawerState> _drawerKey = GlobalKey<SliderDrawerState>();

  /// El estado real de la barra lo manda la animación del SliderDrawer, no un
  /// booleano nuestro. Las conversaciones recientes solo se pintan con la
  /// barra abierta.
  bool _abierto = false;

  /// El SliderDrawer no existe hasta que llega el usuario: el listener se
  /// engancha cuando aparece, no en initState (antes no se enganchaba nunca y
  /// la barra se abría sin enseñar los chats).
  AnimationController? _animacion;

  /// Si la persona cerró la barra, se queda cerrada el resto de la sesión.
  static bool _cerradaPorElUsuario = false;

  static const double _barraAbierta = 376;
  static const double _barraCerrada = 56;

  @override
  void initState() {
    super.initState();
    // Al entrar (login, volver del perfil, recarga con ?view=) se abre el chat
    // nuevo o la vista que pide la URL, como antes al crear el layout.
    DesktopOnboardingLayout.vista.value =
        Uri.base.queryParameters['view'] == 'diagnosis' ? 'diagnosis' : 'none';
  }

  /// SliderDrawer no encoge la página: la desplaza a la derecha lo que mide la
  /// barra, y el contenido quedaba descentrado y cortado por la derecha. Este
  /// margen derecho es ese mismo desplazamiento, fotograma a fotograma (misma
  /// curva que el paquete), así la página ocupa justo el hueco visible. El
  /// chat ya se coloca solo (DesktopOnboardingLayout), sin margen.
  Widget _conHuecoDeLaBarra(Widget pagina) {
    double hueco(double t) =>
        _barraCerrada + (_barraAbierta - _barraCerrada) * Curves.decelerate.transform(t);
    return AnimatedBuilder(
      animation: _animacion ?? kAlwaysDismissedAnimation,
      builder: (_, hijo) => Padding(
        padding: EdgeInsets.only(
          right: widget.fueraDelChat ? hueco(_animacion?.value ?? 0) : 0,
        ),
        child: hijo,
      ),
      child: pagina,
    );
  }

  void _engancharBarra() {
    final controller = _drawerKey.currentState?.animationController;
    if (!mounted || controller == null || controller == _animacion) return;
    _animacion?.removeStatusListener(_alCambiarLaAnimacion);
    _animacion = controller..addStatusListener(_alCambiarLaAnimacion);
    setState(() {}); // el hueco de la barra sigue ya a esta animación
    if (_cerradaPorElUsuario) return;
    _drawerKey.currentState?.openSlider();
  }

  void _alCambiarLaAnimacion(AnimationStatus status) {
    if (!mounted) return;
    final abierta = status == AnimationStatus.completed;
    if (status == AnimationStatus.dismissed) _cerradaPorElUsuario = true;
    if (abierta) _cerradaPorElUsuario = false;
    DesktopOnboardingLayout.barraAbierta.value = abierta;
    setState(() => _abierto = abierta);
  }

  @override
  void dispose() {
    _animacion?.removeStatusListener(_alCambiarLaAnimacion);
    super.dispose();
  }

  /// Abre la vista en el chat; desde "Mis oportunidades" vuelve a él sin
  /// tocar la barra.
  void _seleccionar(String vista) {
    if (!vista.startsWith('chat:')) DesktopOnboardingLayout.selectedChat.value = '';
    DesktopOnboardingLayout.vista.value = vista;
    if (widget.fueraDelChat) context.go('/onboarding/false');
  }

  /// Mis oportunidades va en Open Sans y sin espaciado entre letras, como su
  /// Figma (el resto de la app sigue en Rubik).
  Widget get _pagina {
    if (!widget.fueraDelChat) return widget.child;
    return Theme(
      data: temaFigma(Theme.of(context)),
      child: DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: 'OpenSans', letterSpacing: 0),
          child: widget.child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(_usuarioProvider).valueOrNull;

    // Sin sesión no hay barra que pintar: la pantalla se vale sola.
    if (user == null) return _pagina;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Mismo corte que onboarding.dart (> 1000 es escritorio). En móvil el
        // chat trae su propio layout; "Mis oportunidades" (M01) lleva la barra
        // de la app (logo, perfil, soporte y menú) sobre el degradado.
        if (constraints.maxWidth <= 1000) {
          if (!widget.fueraDelChat) return widget.child;
          return Scaffold(
            backgroundColor: AppColors.backgroundChat,
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Image.asset(
                    'assets/degrade_fondo_movil.webp',
                    fit: BoxFit.fitWidth,
                    excludeFromSemantics: true,
                  ),
                ),
                SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                        child: MobileTopBar(origin: widget.seccion!),
                      ),
                      Expanded(child: _pagina),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) => _engancharBarra());

        return Scaffold(
          backgroundColor: AppColors.backgroundChat,
          body: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, AppColors.yellow, AppColors.orange],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                  child: Row(
                    children: [
                      const SizedBox(width: 20),
                      SizedBox(
                        height: 32,
                        width: 100,
                        child: InkWell(
                          onTap: () => _seleccionar('createChat'),
                          child: Image.asset(
                            getFlavor().name == 'dev'
                                ? 'assets/dev/logo_youthai_header.png'
                                : 'assets/prod/logo_youthai_header.png',
                            height: 32,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // «Mi perfil» va al pie de la barra lateral (Figma PERFIL).
                      const SizedBox(width: 20),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 40.0),
                child: SliderDrawer(
                  key: _drawerKey,
                  appBar: SliderAppBar(
                    appBarHeight: 0,
                    appBarPadding: EdgeInsets.zero,
                    drawerIcon: Image.asset('assets/icon_menu_burger.png', height: 0),
                    appBarColor: AppColors.backgroundChat,
                    title: Container(),
                  ),
                  slider: ValueListenableBuilder<String>(
                    valueListenable: DesktopOnboardingLayout.vista,
                    builder: (_, vista, __) => SliderMenu(
                      user: user,
                      selectedView: widget.seccion ?? vista,
                      onSelect: _seleccionar,
                      onDeleteSelectedChat: () =>
                          _seleccionar(vista == 'none' ? 'createChat' : 'none'),
                      isDrawerOpen: _abierto,
                      popupEntry: null,
                      drawerKey: _drawerKey,
                    ),
                  ),
                  isDraggable: false,
                  animationDuration: 300,
                  sliderOpenSize: _barraAbierta,
                  sliderCloseSize: _barraCerrada,
                  child: _conHuecoDeLaBarra(_pagina),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
