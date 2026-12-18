import 'package:app/data/orientacion_repository.dart';

import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/oportunidades.dart';
import 'package:app/ui/components/mobile_top_bar.dart';
import 'package:app/util/encryption.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../domain/chat.dart';
import '../../domain/user.dart';
import 'chats_screen_controller.dart';
import 'create_user_screen_controller.dart';


class ChatsPage extends ConsumerStatefulWidget {

  @override
  ConsumerState<ChatsPage> createState() => _ChatsPageState();

}

class _ChatsPageState extends ConsumerState<ChatsPage> {

  // El stream se crea UNA vez: en el build devolvia uno nuevo por reconstruccion,
  // el StreamBuilder se resuscribia y la lista de chats volvia al spinner.
  late final Stream<User?> _userStream =
      ref.read(createUserScreenControllerProvider.notifier).watchUser();

  @override
  Widget build(BuildContext context) {

    // El scaffold y el top bar se pintan al instante; solo la lista espera
    // al usuario y al seed de cifrado.
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: MobileTopBar(
                origin: 'chats',
                // La hamburguesa cierra el menú y vuelve al home, como en figma
                onMenuTap: () => context.go('/onboarding/false'),
              ),
            ),
            Expanded(
              child: StreamBuilder<User?>(
                stream: _userStream,
                builder: (context, snapshot) {
                  final user = snapshot.data;
                  if (user == null) {
                    return const Center(child: CircularProgressIndicator(color: AppColors.orange,));
                  }
                  final seedAsync = ref.watch(seedInitializationProvider(user.id));
                  return seedAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator(color: AppColors.orange,)),
                    error: (err, stack) => Center(child: Text('Error initializing encryption: $err')),
                    data: (seed) => UserChatsWidget(
                      user: user,
                      desde: GoRouterState.of(context).uri.queryParameters['from'],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UserChatsWidget extends ConsumerWidget {
  final User user;

  /// Sección desde la que se abrió el menú ('oportunidades', 'participantes'):
  /// es la actual y lleva la píldora naranja; las demás son una opción más,
  /// como en la barra de escritorio (M00, MO00).
  final String? desde;

  bool get desdeOportunidades => desde == 'oportunidades';

  const UserChatsWidget({super.key, required this.user, this.desde});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatsAsync = ref.watch(chatsScreenControllerProvider(user.id));

    return chatsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.orange)),
      error: (error, stackTrace) => Center(
        child: Text('Error cargando los chats: $error'),
      ),
      data: (chats) {
        final groupedChats = _groupChatsByTime(chats);

        return Consumer(
          builder: (context, ref, _) {
            final seed = ref.watch(encryptionSeedProvider);

            Widget menuItem(String text, VoidCallback onTap) {
              return Padding(
                padding: const EdgeInsets.all(16.0),
                child: GestureDetector(
                  onTap: onTap,
                  child: CustomTextSmall(text: text),
                ),
              );
            }

            return ListView(
              children: [
                if (user.role != 'Orientador')
                  desdeOportunidades
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            // Ya estás ahí: vuelve a la lista tal como estaba.
                            child: _BotonMisOportunidades(
                              onTap: () => context.pop(),
                            ),
                          ),
                        )
                      : menuItem(Strings.myOpportunities,
                          () => GoRouter.of(context).go('/oportunidades')),
                // MO00: Oportunidades y Participantes (con las pendientes).
                if (user.role == 'Orientador') ...[
                  desde == 'oportunidades'
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _BotonMisOportunidades(
                              texto: 'Oportunidades',
                              icono: Icons.send_outlined,
                              onTap: () => context.pop(),
                            ),
                          ),
                        )
                      : menuItem('Oportunidades',
                          () => GoRouter.of(context).go('/orientacion')),
                  desde == 'participantes'
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _BotonMisOportunidades(
                              texto: 'Participantes',
                              icono: Icons.groups_outlined,
                              contador: ref.watch(pendientesProvider),
                              onTap: () => context.pop(),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: GestureDetector(
                            onTap: () => GoRouter.of(context).go('/participantes'),
                            child: Row(
                              spacing: 10,
                              children: [
                                const CustomTextSmall(text: 'Participantes'),
                                if (ref.watch(pendientesProvider) > 0)
                                  ContadorPendientes(ref.watch(pendientesProvider)),
                              ],
                            ),
                          ),
                        ),
                ],
                menuItem(Strings.createChat, () => GoRouter.of(context).go('/chat/new')),
                if (user.role != 'Orientador') ...[
                  menuItem(Strings.matchProfesional, () {
                    if (user.vocacionalCategories != null && user.vocacionalCategories!.isNotEmpty) {
                      GoRouter.of(context).go('/vocacionalCategoriesDiagnosisResults/true');
                    } else {
                      GoRouter.of(context).go('/vocacionalDiagnosis');
                    }
                  }),
                  menuItem(Strings.moreAboutMe, () => GoRouter.of(context).go('/aboutMe')),
                  menuItem(Strings.downloadAndShareYourResults, () => GoRouter.of(context).go('/shareResults/true')),
                ],
                if (seed.isNotEmpty)
                  ...groupedChats.entries.expand((entry) => [
                        const Divider(
                          color: AppColors.grayLight,
                          thickness: 1,
                          indent: 16,
                          endIndent: 16,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: CustomTextSmall(
                            color: AppColors.grayLight,
                            text: entry.key,
                          ),
                        ),
                        ...entry.value.map((chat) => ListTile(
                              title: CustomTextSmall(text: deobfuscate(seed, chat.title)),
                              onTap: () => GoRouter.of(context).go('/chat/${chat.id}'),
                            )),
                      ]),
              ],
            );
          },
        );
      },
    );
  }

  Map<String, List<Chat>> _groupChatsByTime(List<Chat> chats) {
    final now = DateTime.now();

    final Map<String, List<Chat>> grouped = {
      "Hoy": [],
      "Ayer": [],
      "Esta semana": [],
      "Hace más de una semana": [],
    };

    for (final chat in chats) {
      final difference = now.difference(chat.lastupdate);

      if (difference.inDays == 0) {
        grouped["Hoy"]!.add(chat);
      } else if (difference.inDays == 1) {
        grouped["Ayer"]!.add(chat);
      } else if (difference.inDays <= 7) {
        grouped["Esta semana"]!.add(chat);
      } else {
        grouped["Hace más de una semana"]!.add(chat);
      }
    }

    // Filtrar grupos vacíos
    grouped.removeWhere((key, value) => value.isEmpty);

    return grouped;
  }
}

/// "M00 · MENÚ — Acceso a Mis oportunidades": píldora naranja arriba del menú
/// móvil, como el botón destacado de la barra lateral en escritorio.
class _BotonMisOportunidades extends StatelessWidget {
  const _BotonMisOportunidades({
    required this.onTap,
    this.texto = Strings.myOpportunities,
    this.icono = Icons.bookmarks_outlined,
    this.contador = 0,
  });
  final VoidCallback onTap;
  final String texto;
  final IconData icono;
  final int contador;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.jobAccent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Icon(icono, size: 18, color: Colors.white),
              Text(
                texto,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              if (contador > 0) ContadorPendientes(contador, invertido: true),
            ],
          ),
        ),
      ),
    );
  }
}
