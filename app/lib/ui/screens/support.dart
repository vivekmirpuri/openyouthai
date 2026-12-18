import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/components/contact_form.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/mobile_top_bar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

/// Contenido de Soporte Técnico (E001): título, subtítulo y tarjeta con
/// formulario. Reutilizado por la página standalone (móvil/público) y por el
/// shell de desktop (PANEL DE CONTROL, con la barra lateral mantenida).
class SupportContent extends StatelessWidget {
  const SupportContent({super.key, this.originPage});

  final String? originPage;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 1000;

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 0.0 : 24.0,
              vertical: isDesktop ? 48.0 : 24.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CustomTextTitle(
                  text: Strings.supportTitle,
                  fontSize: 32,
                  color: Colors.black,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const CustomTextSubTitle(
                  text: Strings.supportSubtitle,
                  fontSize: 16,
                  textAlign: TextAlign.center,
                  height: 1.6,
                  maxLines: 6,
                ),
                SizedBox(height: isDesktop ? 48 : 24),
                ContactForm(support: true, originPage: originPage),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Página standalone de Soporte Técnico, para móvil y accesos sin sesión
/// (landing, login, registro). [originPage] se registra en el ticket.
class SupportPage extends StatelessWidget {
  const SupportPage({super.key, this.originPage});

  final String? originPage;

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = FirebaseAuth.instance.currentUser != null;
    final isDesktop = MediaQuery.of(context).size.width > 1000;

    final logo = SizedBox(
      height: 26,
      child: getFlavor().name == 'dev'
          ? Image.asset('assets/dev/logo_youthai_header.png', fit: BoxFit.contain)
          : Image.asset('assets/prod/logo_youthai_header.png', fit: BoxFit.contain),
    );

    return Scaffold(
      backgroundColor: AppColors.backgroundChat,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              // Móvil sin sesión: logo + Acceder + X azul (frame MENU BURGER).
              // Móvil con sesión: top bar de la app (frame menu-perfil).
              // Desktop: flecha atrás + logo + avatar/Acceder.
              child: !isDesktop && isLoggedIn
                  ? MobileTopBar(
                      origin: 'support',
                      // En soporte, el logo vuelve atras
                      onLogoTap: () => _close(context),
                    )
                  : Row(
                      children: !isDesktop
                          ? [
                              InkWell(onTap: () => _close(context), child: logo),
                              const Spacer(),
                              _accederButton(context),
                              const SizedBox(width: 16),
                              InkWell(
                                onTap: () => _close(context),
                                child: Padding(
                                  padding: const EdgeInsets.all(6.0),
                                  child: SvgPicture.asset('assets/icon_close_blue.svg', width: 16),
                                ),
                              ),
                            ]
                          : [
                              IconButton(
                                icon: const Icon(Icons.arrow_back, color: AppColors.grayForte),
                                onPressed: () => _close(context),
                              ),
                              const SizedBox(width: 8),
                              logo,
                              const Spacer(),
                              isLoggedIn
                                  ? InkWell(
                                      onTap: () => context.go('/profile'),
                                      child: Image.asset('assets/icon_user.png', height: 30),
                                    )
                                  : _accederButton(context),
                            ],
                    ),
            ),
            // Flecha de volver bajo el logo, solo en movil
            if (!isDesktop)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppColors.grayForte),
                    onPressed: () => _close(context),
                  ),
                ),
              ),
            Expanded(
              child: SupportContent(originPage: originPage),
            ),
          ],
        ),
      ),
    );
  }

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  // Botón Acceder compacto del figma (gradiente, Rubik 15 w500, radio 25)
  Widget _accederButton(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(25),
      onTap: () => context.go('/login'),
      child: Container(
        height: 35,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(1.22, -0.30),
            end: Alignment(0.46, 0.51),
            colors: [Color(0xFFFFC658), Color(0xFFF87C56)],
          ),
          borderRadius: BorderRadius.circular(25),
        ),
        child: const Text(
          Strings.access,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontFamily: 'Rubik',
            // ponytail: figma pide w500 pero solo hay Rubik 400/600 empaquetadas;
            // 600 es el peso de todos los botones de la app. Si se quiere 500
            // exacto, añadir Rubik-Medium.ttf a pubspec.
            fontWeight: FontWeight.w600,
            letterSpacing: -0.23,
          ),
        ),
      ),
    );
  }
}
