import 'package:app/constants/colors.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

import '../../domain/user.dart' as domain;

/// Top bar móvil in-app (E001, frames menu-perfil de figma):
/// logo + avatar + auriculares (soporte) + hamburguesa (menú).
class MobileTopBar extends ConsumerStatefulWidget {
  const MobileTopBar({
    super.key,
    required this.origin,
    this.onMenuTap,
    this.onLogoTap,
  });

  /// Pantalla actual; viaja como ?from= al abrir soporte.
  final String origin;

  /// Acción de la hamburguesa; por defecto abre el menú (/chats).
  final VoidCallback? onMenuTap;

  /// Si se pasa, el logo se vuelve pulsable (p. ej. volver atrás en soporte).
  final VoidCallback? onLogoTap;

  @override
  ConsumerState<MobileTopBar> createState() => _MobileTopBarState();
}

class _MobileTopBarState extends ConsumerState<MobileTopBar> {
  // El stream se crea UNA vez. Creandolo dentro del build, cada reconstruccion
  // devolvia un Stream nuevo: el StreamBuilder cancelaba la suscripcion y
  // volvia a empezar, asi que el avatar parpadeaba al icono por defecto y se
  // quedaba colgada una suscripcion a Firestore por cada build.
  late final Stream<domain.User?> _userStream =
      ref.read(createUserScreenControllerProvider.notifier).watchUser();

  @override
  Widget build(BuildContext context) {
    final logo = SizedBox(
      height: 28,
      child: getFlavor().name == 'dev'
          ? Image.asset('assets/dev/logo_youthai_header.png', fit: BoxFit.contain)
          : Image.asset('assets/prod/logo_youthai_header.png', fit: BoxFit.contain),
    );

    return Row(
      children: [
        widget.onLogoTap != null ? InkWell(onTap: widget.onLogoTap, child: logo) : logo,
        const Spacer(),
        InkWell(
          onTap: () => context.go('/profile'),
          // En Mi perfil el avatar lleva anillo naranja (Figma PERFIL).
          child: Container(
            height: 30,
            width: 30,
            decoration: widget.origin == 'perfil'
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.jobAccent, width: 2))
                : null,
            // Misma fuente en todas las vistas: solo el avatar del perfil
            // (Firestore); sin foto de perfil, icono por defecto — nunca la
            // foto de la cuenta de Google
            child: StreamBuilder<domain.User?>(
              stream: _userStream,
              builder: (context, snapshot) {
                final url = snapshot.data?.avatar;
                if (url == null || url.isEmpty) {
                  return Image.asset('assets/icon_user.png', height: 30);
                }
                // foregroundImage con child de respaldo: si la URL falla
                // (CORS/red), se ve el icono estándar en vez de un círculo vacío
                return CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.transparent,
                  foregroundImage: NetworkImage(url),
                  child: Image.asset('assets/icon_user.png', height: 30),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: widget.origin == 'support' ? null : () => context.push('/support?from=${widget.origin}'),
          child: SvgPicture.asset('assets/icon_support.svg', height: 26),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: widget.onMenuTap ?? () => context.push('/chats?from=${widget.origin}'),
          child: SvgPicture.asset('assets/icon_menu_lines.svg', height: 26),
        ),
      ],
    );
  }
}
