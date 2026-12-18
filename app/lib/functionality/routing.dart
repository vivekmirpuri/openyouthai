import 'package:app/ui/components/chat_widget_toggle_button.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/functionality/enlace_correo.dart';
import 'package:app/ui/screens/about_me.dart';
import 'package:app/ui/screens/acceso.dart';
import 'package:app/ui/screens/chats.dart';
import 'package:app/ui/screens/finishAboutMe.dart';
import 'package:app/ui/screens/identifications.dart';
import 'package:app/ui/screens/custom_opportunity.dart';
import 'package:app/ui/screens/ficha_participante.dart';
import 'package:app/ui/screens/oportunidades_orientador.dart';
import 'package:app/ui/screens/participantes.dart';
import 'package:app/ui/screens/job_search.dart';
import 'package:app/ui/screens/my_opportunities.dart';
import 'package:app/ui/screens/sidebar_shell.dart';
// import 'package:app/ui/screens/training_search.dart';
import 'package:app/ui/screens/interests.dart';
import 'package:app/ui/screens/landing.dart';
import 'package:app/ui/screens/loadingVocacionalDiagnosis.dart';
import 'package:app/data/perfil.dart';
import 'package:app/ui/screens/mi_perfil.dart';
import 'package:app/ui/screens/registro.dart';
import 'package:app/ui/screens/share_results.dart';
import 'package:app/ui/screens/support.dart';
import 'package:app/ui/screens/share_results_orientator.dart';
import 'package:app/ui/screens/vocacional_diagnosis.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../ui/finish_contact_inside.dart';
import '../ui/screens/contact_inside.dart';
import '../ui/screens/finishVocacionalDiagnosis.dart';
import '../ui/screens/onboarding.dart';
import '../ui/screens/verified.dart';
import '../ui/screens/verify_gate_page.dart';
import '../ui/screens/vocacionalCategoriesDiagnosisResult.dart';

final router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const LandingPage(),
    ),
    GoRoute(
      path: '/auth/verified',
      builder: (context, state) => VerifiedLandingPage(
        uid: state.uri.queryParameters['uid'],
        verifiedParam: state.uri.queryParameters['verified'],
      ),
    ),
    GoRoute(
      path: '/auth/verifyGate',
      builder: (context, state) => const VerifyGatePage(),
    ),
    GoRoute(
      path: '/registro/:paso',
      // No se entra a mitad del alta (recarga, enlace): al primer paso sin
      // responder.
      redirect: (context, state) {
        final paso = Paso.values.asNameMap()[state.pathParameters['paso']];
        final pendiente = paso == null
            ? Paso.rol
            : ProviderScope.containerOf(context, listen: false)
                .read(registroProvider)
                .pendiente(paso);
        return pendiente == null ? null : '/registro/${pendiente.name}';
      },
      builder: (context, state) =>
          RegistroPage(paso: Paso.values.byName(state.pathParameters['paso']!)),
    ),
    // Alta y acceso anteriores al LOGIN v2: los enlaces viejos siguen
    // funcionando (el login retoma un alta a medias).
    GoRoute(path: '/createAccount', redirect: (_, __) => '/registro/rol'),
    for (final ruta in const [
      '/selectRole',
      '/selectDate',
      '/selectPlace',
      '/selectName',
      '/activeAccount',
      '/finish',
    ])
      GoRoute(path: ruta, redirect: (_, __) => '/login'),
    // ShellRoute y no un wrapper por ruta: así la barra lateral se construye
    // UNA vez para el chat y todo "Mis oportunidades". Con una barra por ruta,
    // cada navegación creaba un State nuevo, corría su initState y reabría la
    // barra (y recargaba los chats).
    ShellRoute(
      builder: (context, state, child) => SidebarShell(
        seccion: seccionDe(state.uri.path),
        child: child,
      ),
      routes: [
        GoRoute(
          path: '/onboarding/:showCuestionary',
          pageBuilder: (context, state) {
            final showCuestionary = state.pathParameters['showCuestionary']!;
            return CustomTransitionPage<void>(
              key: state.pageKey,
              child: OnboardingPage(showCuentionary: showCuestionary,),
              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                final offsetAnimation = Tween<Offset>(
                  begin: const Offset(0.0, 0.0),
                  end: Offset.zero,
                ).animate(animation);

                return SlideTransition(
                  position: offsetAnimation,
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                );
              },
            );
          },
        ),
        // Los buscadores cuelgan de '/oportunidades' para que go_router
        // construya la pila [lista, buscador] y "Volver a Mis oportunidades"
        // sea un pop() que devuelve la lista con sus filtros y su scroll.
        GoRoute(
          path: '/oportunidades',
          // Aquí llega el «Verla en YoüthAI» del correo. Con sesión no espera
          // a nada; sin ella aguarda a que Auth la restaure antes de decidir.
          redirect: (context, state) {
            final c = ProviderScope.containerOf(context, listen: false);
            final usuario = c.read(authRepositoryProvider).currentUser;
            if (usuario != null) return null;
            return c
                .read(authStateChangesProvider.future)
                .then((u) => aLoginSinSesion(u, state.uri));
          },
          builder: (context, state) {
            final q = state.uri.queryParameters;
            return MyOpportunitiesPage(
              tab: q['tab'] ?? 'activas',
              tipo: q['tipo'] ?? 'todas',
              // «compartidas» llega de enlaces de antes de «Recibidas».
              soloRecibidas: q['recibidas'] == '1' || q['compartidas'] == '1',
              orden: q['orden'] ?? 'personalizado',
              busqueda: q['q'] ?? '',
              abierta: q['abierta'],
            );
          },
          routes: [
            GoRoute(
              path: 'empleo',
              builder: (context, state) => const JobSearchPage(),
            ),
            // Formación fuera por ahora (sin catálogo).
            // GoRoute(
            //   path: 'formacion',
            //   builder: (context, state) => const TrainingSearchPage(),
            // ),
            GoRoute(
              path: 'nueva',
              builder: (context, state) => CustomOpportunityPage(
                opportunityId: state.uri.queryParameters['id'],
              ),
            ),
          ],
        ),
        // Equipo de orientación (Figma OS01–OS13). Los buscadores cuelgan de
        // la lista por lo mismo que los del joven: «Volver» es un pop().
        GoRoute(
          path: '/orientacion',
          builder: (context, state) => OportunidadesOrientadorPage(
            tab: state.uri.queryParameters['tab'] ?? 'enviadas',
            soloMias: state.uri.queryParameters['enviadas'] == 'yo',
          ),
          routes: [
            GoRoute(
              path: 'empleo',
              builder: (context, state) => JobSearchPage(
                  orientador: true, para: state.uri.queryParameters['para']),
            ),
            GoRoute(
              path: 'nueva',
              builder: (context, state) => CustomOpportunityPage(
                  orientador: true, para: state.uri.queryParameters['para']),
            ),
          ],
        ),
        // Mi perfil (Figma PERFIL ⚡️ opción A). En móvil, cada apartado es una
        // subpágina; al salir con cambios se pide confirmación (P-J08b).
        GoRoute(
          path: '/profile',
          onExit: (context, state) => MiPerfilPage.puedeSalir(context),
          builder: (context, state) =>
              MiPerfilPage(aviso: state.uri.queryParameters['aviso']),
          routes: [
            GoRoute(
              path: ':apartado',
              onExit: (context, state) => MiPerfilPage.puedeSalir(context),
              builder: (context, state) => MiPerfilPage(
                  apartado: Apartado.values
                      .asNameMap()[state.pathParameters['apartado']]),
            ),
          ],
        ),
        GoRoute(
          path: '/participantes',
          builder: (context, state) => ParticipantesPage(
              tab: state.uri.queryParameters['tab'] ?? 'activos'),
          routes: [
            GoRoute(
              path: ':uid',
              builder: (context, state) =>
                  FichaParticipantePage(uid: state.pathParameters['uid']!),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => AccesoPage(
          pantalla: PantallaAcceso.inicio,
          consulta: state.uri.queryParameters),
    ),
    GoRoute(
      path: '/login/sin-cuenta',
      // Sin sesión no hay cuenta que mostrar (recarga): al inicio de sesión.
      redirect: (context, state) =>
          ProviderScope.containerOf(context, listen: false)
                      .read(authRepositoryProvider)
                      .currentUser ==
                  null
              ? '/login'
              : null,
      builder: (context, state) =>
          const AccesoPage(pantalla: PantallaAcceso.sinCuenta),
    ),
    GoRoute(
      path: '/login/recuperar',
      builder: (context, state) =>
          const AccesoPage(pantalla: PantallaAcceso.recuperar),
    ),
    // URL de acción de los correos de Auth (consola de Firebase → Plantillas).
    GoRoute(
      path: '/auth/action',
      builder: (context, state) => AccesoPage(
        pantalla: PantallaAcceso.nuevaContrasena,
        consulta: state.uri.queryParameters,
      ),
    ),
    GoRoute(
      path: '/chat/:id',
      pageBuilder: (context, state) {
        final chatId = state.pathParameters['id']!;
        return CustomTransitionPage<void>(
          key: ValueKey(chatId),
          child: ChatWithToggleButton(
            key: ValueKey(chatId),
            chatId: chatId,
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/chats',
      pageBuilder: (context, state) {
        return CustomTransitionPage(
          key: state.pageKey,
          child: ChatsPage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/shareResults/:previousData',
      pageBuilder: (context, state) {
        final previousData = state.pathParameters['previousData']!;
        return CustomTransitionPage<void>(
          key: state.pageKey,
          child: ShareResultsPage(previousData: previousData,),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/shareResultsOrientator/:studentId',
      pageBuilder: (context, state) {
        final studentId = state.pathParameters['studentId']!;
        return CustomTransitionPage<void>(
          key: state.pageKey,
          child: ShareResultsOrientatorPage(studentId: studentId,),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/vocacionalDiagnosis',
      pageBuilder: (context, state) {
        return CustomTransitionPage(
          key: state.pageKey,
          child: const VocacionalDiagnosisPage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/vocacionalDiagnosisLoading',
      builder: (context, state) => const LoadingVocacionalDiagnosisPage(),
    ),
    GoRoute(
      path: '/vocacionalDiagnosisFinish',
      builder: (context, state) => const FinishVocacionalDiagnosisPage(),
    ),
    GoRoute(
      path: '/interests',
      builder: (context, state) => const InterestsPage(),
    ),
    GoRoute(
      path: '/identifications',
      builder: (context, state) => const IdentificationsPage(),
    ),
    GoRoute(
      path: '/vocacionalCategoriesDiagnosisResults/:previousData',
      pageBuilder: (context, state) {
        final previousData = state.pathParameters['previousData']!;
        return CustomTransitionPage<void>(
          key: state.pageKey,
          child: VocacionalCategoriesDiagnosisResultPage(previousData: previousData,),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/aboutMe',
      pageBuilder: (context, state) {
        return CustomTransitionPage(
          key: state.pageKey,
          child: const AboutMePage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final inAnimation = Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(animation);

            final outAnimation = Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(1.0, 0.0),
            ).animate(secondaryAnimation);

            return SlideTransition(
              position: outAnimation,
              child: SlideTransition(
                position: inAnimation,
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/support',
      builder: (context, state) => SupportPage(
        originPage: state.uri.queryParameters['from'],
      ),
    ),
    GoRoute(
      path: '/contactInside',
      builder: (context, state) => const ContactInsidePage(),
    ),
    GoRoute(
      path: '/finishContactInside',
      builder: (context, state) => const FinishContactInsidePage(),
    ),
    GoRoute(
      path: '/finishAboutMe',
      builder: (context, state) => const FinishAboutMePage(),
    ),
  ],
);