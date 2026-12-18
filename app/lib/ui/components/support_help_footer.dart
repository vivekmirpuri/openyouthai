import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Línea "¿Necesitas ayuda? Accede al Soporte Técnico" (E001).
/// En móvil se ancla abajo del todo vía Scaffold.bottomNavigationBar;
/// en desktop se usa inline bajo el formulario.
class SupportHelpFooter extends StatelessWidget {
  const SupportHelpFooter({
    super.key,
    required this.originPage,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  final String originPage;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1, thickness: 1, color: AppColors.jobBorderSoft),
            const SizedBox(height: 12),
            TextoConEnlace(
              antes: '${Strings.needHelp} ',
              enlace: Strings.supportTitle,
              onTap: () => GoRouter.of(context).push('/support?from=$originPage'),
              estilo: const TextStyle(
                  fontSize: 12, height: 1.361, color: AppColors.jobTextMuted),
              alineacion: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
