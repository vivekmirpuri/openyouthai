import 'package:app/ui/components/oportunidades.dart';
import 'dart:ui';

import 'package:app/data/chat_repository.dart';
import 'package:app/ui/components/build_left_arrow_popup.dart';
import 'package:app/ui/components/tarjeta_mis_oportunidades.dart';
import 'package:app/ui/components/chat_share.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/welcome_dialog.dart';
import 'package:app/ui/components/build_center_arrow_popup.dart';
import 'package:app/ui/screens/about_me_desktop.dart';
import 'package:app/ui/screens/chat_desktop.dart';
import 'package:app/ui/screens/onboarding_screen_controller.dart';
import 'package:app/ui/screens/share_results_desktop.dart';
import 'package:app/ui/screens/vocacional_diagnosis_desktop.dart';
import 'package:app/util/encryption.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_popup/flutter_popup.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/ui/screens/sidebar_shell.dart' show seccionDe;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slider_drawer_enhanced/flutter_slider_drawer.dart';
import 'package:app/ui/screens/support.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:universal_html/html.dart' as html;
import 'package:url_launcher/url_launcher.dart';

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../data/analytics_service.dart';
import '../../domain/chat.dart';
import '../../domain/user.dart';
import '../../env/flavor.dart';
import 'chats_screen_controller.dart';

enum PopupOptions { copy, share, delete }

class OnboardingPage extends ConsumerStatefulWidget {
  final String showCuentionary;

  OnboardingPage({Key? key, required this.showCuentionary}) : super(key: key);

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  OverlayEntry? _popupEntryMobile;
  final GlobalKey _buttonKey = GlobalKey();
  bool hasShownAlert = false;
  late final Stream<User?> userStream;

  @override
  void initState() {
    super.initState();

    final controller = ref.read(onboardingScreenControllerProvider.notifier);
    userStream = controller.watchUser();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      try {
        final user = await userStream.firstWhere((u) => u != null);

        ref.watch(seedInitializationProvider(user!.id));

        if (!mounted) return;

        print('DEBUG: User loaded: ${user!.id}');
        print('DEBUG: Role: ${user.role}');
        print('DEBUG: welcomeMessageCount: ${user.welcomeMessageCount}');
        print('DEBUG: dontShowWelcomeMessage: ${user.dontShowWelcomeMessage}');

        final shouldShow =
            !user.dontShowWelcomeMessage &&
                user.welcomeMessageCount < 5 &&
                html.window.sessionStorage['showWelcomeDialog'] != 'false';

        print('DEBUG: sessionStorage showWelcomeDialog: ${html.window.sessionStorage['showWelcomeDialog']}');
        print('DEBUG: Condition check: $shouldShow');

        if (!shouldShow) return;

        print('DEBUG: Showing welcome dialog from initState');
        _showWelcomeDialog(context, user);
      } catch (e) {
        print('DEBUG: Error esperando usuario para welcome dialog: $e');
      }
    });
  }


  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: userStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.hasError ||
            !snapshot.hasData ||
            snapshot.data == null) {
          return const Center(child: CircularProgressIndicator(color: AppColors.orange));
        }

        final user = snapshot.data!;
        final isWide = MediaQuery.of(context).size.width > 1000;

        if (isWide && kIsWeb) {
          return const DesktopOnboardingLayout();
        } else {
          return _scaffoldOnboarding(user.role == 'Orientador', context, user);
        }
      },
    );
  }

  Widget _scaffoldOnboarding(bool isOrientator, BuildContext context, User user) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white,
                  isOrientator ? AppColors.blue : AppColors.yellow,
                  isOrientator ? AppColors.blueForte : AppColors.orange,
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    height: 40,
                    width: 100,
                    child: getFlavor().name == 'dev'
                        ? Image.asset(
                      'assets/dev/logo_youthai_header.png',
                      height: 40,
                    )
                        : Image.asset(
                      'assets/prod/logo_youthai_header.png',
                      height: 40,
                    ),
                  ),
                  const Spacer(),
                  kIsWeb
                      ? Tooltip(
                    message: 'Mi Perfil',
                    child: InkWell(
                      onTap: () {
                        context.go('/profile');
                      },
                      child: SizedBox(
                        height: 30,
                        width: 30,
                        child: (user.avatar != null && user.avatar!.isNotEmpty)
                            ? CircleAvatar(
                          radius: 20,
                          backgroundImage: NetworkImage(user.avatar!),
                        )
                            : Image.asset(
                          'assets/icon_user.png',
                          height: 30,
                        ),
                      ),
                    ),
                  )
                      : InkWell(
                    onTap: () {
                      context.go('/profile');
                    },
                    child: SizedBox(
                      height: 30,
                      width: 30,
                      child: (user.avatar != null && user.avatar!.isNotEmpty)
                          ? CircleAvatar(
                        radius: 20,
                        backgroundImage: NetworkImage(user.avatar!),
                      )
                          : Image.asset(
                        'assets/icon_user.png',
                        height: 30,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: () => context.push('/support?from=home'),
                    child: SvgPicture.asset(
                      'assets/icon_support.svg',
                      height: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: () => context.push('/chats'),
                    child: SvgPicture.asset(
                      'assets/icon_menu_lines.svg',
                      height: 26,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            top: 200, // TODO: Ampliar (260 aprox) cuando haya chats si queremos que las cards queden con el Background redondeado a mitad
            child: Container(
                decoration: BoxDecoration(
                  color: isOrientator
                      ? AppColors.blueLight
                      : AppColors.backgroundChat,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                )
            ),
          ),
          Positioned.fill(
            top: 72,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 16, top: 24, bottom: 16),
                    child: CustomTextLarge(
                      text: '¡Hola ${user.name}!',
                    ),
                  ),
                  Align(
                    alignment: Alignment.center,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isMobile = constraints.maxWidth < 600;
                        return Container(
                          width: isMobile ? double.infinity : constraints.maxWidth * 0.65,
                          /*decoration: BoxDecoration(
                          color: isOrientator
                              ? AppColors.blueLight
                              : AppColors.backgroundChat,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                        ),*/
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final isMobile = constraints.maxWidth < 600;
                                return Container(
                                  width: isMobile ? double.infinity : constraints.maxWidth / 2,
                                  child: Consumer(
                                    builder: (context, ref, child) {
                                      final chatsAsync = ref.watch(
                                        chatsScreenControllerProvider(user.id),
                                      );
                                      return chatsAsync.when(
                                        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.orange)),
                                        error: (error, stackTrace) =>
                                        const Center(child: Text('Error chats')),
                                        data: (chats) {
                                          final userMessagesCount = chats.fold<int>(
                                            0,
                                                (sum, chat) => sum + chat.messages.where((m) => m.role == 'user').length,
                                          );

                                          if (user.role == 'Orientador') {
                                            return Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(
                                                        color: AppColors.blueForte, width: 1),
                                                  ),
                                                  padding: const EdgeInsets.all(16),
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const CustomTextMedium(
                                                          text: Strings.welcomeOrientator),
                                                      const SizedBox(height: 10),
                                                      const CustomTextSmallDescription(
                                                          text: Strings.welcomeSubtitleOrientator),
                                                      const SizedBox(height: 20),
                                                      CustomButtonWithImage(
                                                        text: Strings.createChat,
                                                        fontSize: 14,
                                                        imageAssetPath:
                                                        'assets/add_message.png',
                                                        onTap: () {
                                                          context.go('/chat/new');
                                                        },
                                                        color: Colors.white,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(height: 20),
                                                buildFeedbackWidgetMobile(
                                                  context: context,
                                                  isOrientator: isOrientator,
                                                ),
                                                const SizedBox(height: 20),
                                                UserChatsWidget(
                                                    userId: user.id, role: user.role),
                                              ],
                                            );
                                          } else if ((user.vocacionalCategories != null &&
                                              user.vocacionalCategories!.isNotEmpty) ||
                                              user.interests != null &&
                                                  user.interests!.isNotEmpty) {
                                            return Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (chats.isEmpty)
                                                  ...[
                                                    const SizedBox(height: 40),
                                                    CustomButtonWithImage(
                                                      text: Strings.createChat,
                                                      fontSize: 14,
                                                      imageAssetPath:
                                                      'assets/add_message.png',
                                                      onTap: () {
                                                        context.go('/chat/new');
                                                      },
                                                      color: Colors.white,
                                                    ),
                                                    const SizedBox(height: 20),
                                                  ],
                                                if (isMobile) ...[
                                                  const TarjetaMisOportunidades(),
                                                  const SizedBox(height: 16),
                                                ],
                                                IntrinsicHeight(
                                                  child: Row(
                                                    crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                    children: [
                                                      Expanded(
                                                        child: InkWell(
                                                          onTap: () {
                                                            if (user.vocacionalCategories !=
                                                                null &&
                                                                user.vocacionalCategories!
                                                                    .isNotEmpty) {
                                                              context.go(
                                                                  '/vocacionalCategoriesDiagnosisResults/true');
                                                            } else {
                                                              context.go(
                                                                  '/vocacionalDiagnosis');
                                                            }
                                                          },
                                                          child: Container(
                                                            decoration: BoxDecoration(
                                                              color: Colors.white,
                                                              borderRadius:
                                                              BorderRadius.circular(8),
                                                              border: Border.all(
                                                                  color: AppColors.orange,
                                                                  width: 1),
                                                            ),
                                                            padding:
                                                            const EdgeInsets.all(16),
                                                            child: Column(
                                                              mainAxisSize:
                                                              MainAxisSize.max,
                                                              mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                              crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  child: Image.asset(
                                                                    'assets/icon_diag_voc.png',
                                                                    color: AppColors
                                                                        .grayForte,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextMedium(
                                                                  color: AppColors.orange,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyVocacional,
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextSmallDescription(
                                                                  color:
                                                                  AppColors.grayForte,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyVocacionalSubtitle,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 16),
                                                      Expanded(
                                                        child: InkWell(
                                                          onTap: () =>
                                                              context.go('/aboutMe'),
                                                          child: Container(
                                                            decoration: BoxDecoration(
                                                              color: Colors.white,
                                                              borderRadius:
                                                              BorderRadius.circular(8),
                                                              border: Border.all(
                                                                  color: AppColors.orange,
                                                                  width: 1),
                                                            ),
                                                            padding:
                                                            const EdgeInsets.all(16),
                                                            child: Column(
                                                              mainAxisSize:
                                                              MainAxisSize.max,
                                                              crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  child: Image.asset(
                                                                    'assets/icon_diag_comp.png',
                                                                    color: AppColors
                                                                        .grayForte,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextMedium(
                                                                  color: AppColors.orange,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyDiagnosis,
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextSmallDescription(
                                                                  color:
                                                                  AppColors.grayForte,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyDiagnosisSubtitle,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                ((user.vocacionalCategories != null &&
                                                    user.vocacionalCategories!
                                                        .isNotEmpty) ||
                                                    user.interests != null &&
                                                        user.interests!.isNotEmpty)
                                                    ? const SizedBox(height: 20)
                                                    : Container(),
                                                ((user.vocacionalCategories != null &&
                                                    user.vocacionalCategories!
                                                        .isNotEmpty) ||
                                                    user.interests != null &&
                                                        user.interests!.isNotEmpty)
                                                    ? Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      vertical: 6.0,
                                                      horizontal: 0.0),
                                                  child: ResultsButton(
                                                    backgroundColor: AppColors.orangeLight,
                                                    text: Strings.downloadAndShareYourResults,
                                                    icon: Image.asset(
                                                      'assets/icon_qr_orange.png',
                                                      height: 30,
                                                      color: AppColors.orange,
                                                    ),
                                                    onTap: () {
                                                      context.go(
                                                          '/shareResults/true');
                                                    },
                                                    color: Colors.white,
                                                  ),
                                                )
                                                    : Container(),
                                                if (chats.isNotEmpty)
                                                  ...[
                                                    const SizedBox(height: 20),
                                                    CustomButtonWithImage(
                                                      text: Strings.createChat,
                                                      fontSize: 14,
                                                      imageAssetPath:
                                                      'assets/add_message.png',
                                                      onTap: () {
                                                        context.go('/chat/new');
                                                      },
                                                      color: Colors.white,
                                                    ),
                                                  ],
                                                const SizedBox(height: 20),
                                                buildFeedbackWidgetMobile(
                                                  context: context,
                                                  isOrientator: isOrientator,
                                                ),
                                                const SizedBox(height: 20),
                                                UserChatsWidget(
                                                    userId: user.id, role: user.role),
                                              ],
                                            );
                                          } else {
                                            return Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (chats.isEmpty)
                                                  ...[
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                        BorderRadius.circular(8),
                                                        border: Border.all(
                                                            color: AppColors.orange,
                                                            width: 1),
                                                      ),
                                                      padding:
                                                      const EdgeInsets.all(16),
                                                      child: Column(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          const Row(
                                                            mainAxisAlignment:
                                                            MainAxisAlignment.center,
                                                            children: [
                                                              CustomTextMedium(
                                                                  text: Strings.welcome),
                                                              Text(
                                                                Strings.welcomeIcon,
                                                                style: TextStyle(
                                                                  fontFamily: 'EmojiFont',
                                                                  fontSize: 26,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          const SizedBox(height: 10),
                                                          const CustomTextSmallDescription(
                                                              text: Strings
                                                                  .welcomeSubtitle),
                                                          const SizedBox(height: 20),
                                                          CustomButtonWithImage(
                                                            text: Strings.createChat,
                                                            fontSize: 14,
                                                            imageAssetPath:
                                                            'assets/add_message.png',
                                                            onTap: () {
                                                              context.go('/chat/new');
                                                            },
                                                            color: Colors.white,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(height: 20),
                                                  ],
                                                if (isMobile) ...[
                                                  const TarjetaMisOportunidades(),
                                                  const SizedBox(height: 16),
                                                ],
                                                IntrinsicHeight(
                                                  child: Row(
                                                    crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                    children: [
                                                      Expanded(
                                                        child: InkWell(
                                                          onTap: () {
                                                            if (user.vocacionalCategories !=
                                                                null &&
                                                                user.vocacionalCategories!
                                                                    .isNotEmpty) {
                                                              context.go(
                                                                  '/vocacionalCategoriesDiagnosisResults/true');
                                                            } else {
                                                              context.go(
                                                                  '/vocacionalDiagnosis');
                                                            }
                                                          },
                                                          child: Container(
                                                            decoration: BoxDecoration(
                                                              color: Colors.white,
                                                              borderRadius:
                                                              BorderRadius.circular(8),
                                                              border: Border.all(
                                                                  color: AppColors.orange,
                                                                  width: 1),
                                                            ),
                                                            padding:
                                                            const EdgeInsets.all(16),
                                                            child: Column(
                                                              mainAxisSize:
                                                              MainAxisSize.max,
                                                              mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                              crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  child: Image.asset(
                                                                    'assets/icon_diag_voc.png',
                                                                    color: AppColors
                                                                        .grayForte,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextMedium(
                                                                  color: AppColors.orange,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyVocacional,
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextSmallDescription(
                                                                  color:
                                                                  AppColors.grayForte,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyVocacionalSubtitle,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 16),
                                                      Expanded(
                                                        child: InkWell(
                                                          onTap: () =>
                                                              context.go('/aboutMe'),
                                                          child: Container(
                                                            decoration: BoxDecoration(
                                                              color: Colors.white,
                                                              borderRadius:
                                                              BorderRadius.circular(8),
                                                              border: Border.all(
                                                                  color: AppColors.orange,
                                                                  width: 1),
                                                            ),
                                                            padding:
                                                            const EdgeInsets.all(16),
                                                            child: Column(
                                                              mainAxisSize:
                                                              MainAxisSize.max,
                                                              crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  child: Image.asset(
                                                                    'assets/icon_diag_comp.png',
                                                                    color: AppColors
                                                                        .grayForte,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextMedium(
                                                                  color: AppColors.orange,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyDiagnosis,
                                                                ),
                                                                const SizedBox(
                                                                    height: 10),
                                                                const CustomTextSmallDescription(
                                                                  color:
                                                                  AppColors.grayForte,
                                                                  fontSize: 14,
                                                                  text: Strings
                                                                      .competencyDiagnosisSubtitle,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (chats.isNotEmpty)
                                                  ...[
                                                    const SizedBox(height: 20),
                                                    CustomButtonWithImage(
                                                      text: Strings.createChat,
                                                      fontSize: 14,
                                                      imageAssetPath:
                                                      'assets/add_message.png',
                                                      onTap: () {
                                                        context.go('/chat/new');
                                                      },
                                                      color: Colors.white,
                                                    ),
                                                  ],
                                                const SizedBox(height: 20),
                                                buildFeedbackWidgetMobile(
                                                  context: context,
                                                  isOrientator: isOrientator,
                                                ),
                                                const SizedBox(height: 20),
                                                UserChatsWidget(
                                                    userId: user.id, role: user.role),
                                              ],
                                            );
                                          }
                                        },
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildFeedbackWidgetMobile({
    required BuildContext context,
    required bool isOrientator,
  }) {
    return CustomRoundedContainer(
      borderRadius: BorderRadius.circular(8),
      borderColor: AppColors.blueForte,
      child: Column(
        children: [
          const CustomTextSmall(
            text: Strings.feedbackDescription,
            color: AppColors.grayForte,
            fontSize: 14,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6,),
          SizedBox(
            height: 80,
            width: double.infinity,
            child: CustomButtonOneColor(
              key: _buttonKey,
              text: Strings.feedbackButton,
              onTap: () => launchUrl(Uri.parse(isOrientator? Strings.feedbackOrientatorFormsUrl: Strings.feedbackYouthFormsUrl)),
              color: Colors.white,
              backgroundColor: AppColors.blueForte,
              textSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  void _showWelcomeDialog(BuildContext context, User user) {
    bool doNotShowAgain = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WelcomeDialog(
        role: user.role,
        onDismiss: () {
          Navigator.of(context).pop();
          html.window.sessionStorage['showWelcomeDialog'] = 'false';
          ref.read(onboardingScreenControllerProvider.notifier).updateWelcomeMessageStatus(
            userId: user.id,
            count: user.welcomeMessageCount + 1,
            dontShowAgain: doNotShowAgain,
          );
        },
        onDoNotShowAgain: (value) {
          doNotShowAgain = value;
        },
      ),
    );
  }
}

/// Contenido de escritorio de /onboarding: el chat, "Más sobre mí"… La
/// cabecera y la barra lateral las pone SidebarShell, la misma para "Mis
/// oportunidades", así que cambiar de sección no las recarga. La vista abierta
/// y si la barra está abierta llegan por estos avisadores, como selectedChat.
class DesktopOnboardingLayout extends StatefulWidget {
  static ValueNotifier<String> selectedChat = ValueNotifier("");

  /// La vista abierta: la clave de SliderMenu ('diagnosis', 'chat:<id>'…).
  static final vista = ValueNotifier<String>('none');

  /// La barra lateral abierta del todo: de ello depende el margen del chat.
  static final barraAbierta = ValueNotifier<bool>(false);

  const DesktopOnboardingLayout({super.key});

  @override
  State<DesktopOnboardingLayout> createState() => DesktopOnboardingLayoutState();
}

class DesktopOnboardingLayoutState extends State<DesktopOnboardingLayout> {
  String? _auxChatId;

  String get selectedView => DesktopOnboardingLayout.vista.value;

  @override
  void initState() {
    super.initState();

    // Si venimos de newFrom, la vista es 'none' (SidebarShell) y el chat se
    // crea con los datos del usuario. Variable auxiliar para pasarle el chatId
    // sólo la primera vez, para evitar bucles creando chats.
    final queryView = Uri.base.queryParameters['view'];
    if ({'newFromVocacionalDiagnosis', 'newFromAboutMe'}.contains(queryView)) {
      _auxChatId = queryView;
    }
  }

  void setSelectedView(String view) {
    if (!view.contains('chat')) {
      DesktopOnboardingLayout.selectedChat.value = "";
    }
    DesktopOnboardingLayout.vista.value = view;
  }

  Widget getSelectedViewContent() {
    final abierta = DesktopOnboardingLayout.barraAbierta.value;
    final targetPadding = EdgeInsets.only(left: 100, right: abierta ? 460 : 152);

    return AnimatedPadding(
      key: ValueKey(selectedView),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: targetPadding,
      child: _buildContentForSelectedView(),
    );
  }

  Widget _buildContentForSelectedView() {
    if (selectedView.startsWith('chat:')) {
      final chatId = selectedView.split(':')[1];
      return ChatDesktopPage(
        chatId: chatId,
        agentFirstName: "YoüthAI",
        agentImageUrl: Strings.logoYouthaiChatUrl,
        welcomeText: "",
        onTapAboutMe: () => setSelectedView('diagnosis'),
        onTapProfesionalMatch: () => setSelectedView('vocacional'),
        onChatDeleted: () => setSelectedView('none'),
      );
    }
    switch (selectedView) {
      case 'vocacional':
        return const Center(child: VocacionalDiagnosisDesktopPage());
      case 'diagnosis':
        return const Center(child: AboutMeDestktopPage());
      case 'results':
        return const Center(child: ShareResultsDesktopPage(previousData: 'true'));
      case 'finishAboutMe':
        return const Center(child: FinishAboutMeDesktopPage());
      case 'support':
        return const SupportContent(originPage: 'home');
      default:
        const agentFirstName = "YoüthAI";
        const agentImageUrl = Strings.logoYouthaiChatUrl;
        const welcomeText = Strings.chatWelcome;

        final chatId = _auxChatId ?? 'new';

        if (_auxChatId != null) {
          // Sólo entra aquí cuando entremos en algún chat newFrom, reseteamos _auxChatId pero evitar bucles de crear chats con datos del usuario
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _auxChatId = null);
          });
        }

        return ChatDesktopPage(
          chatId: chatId,
          agentFirstName: agentFirstName,
          agentImageUrl: agentImageUrl,
          welcomeText: welcomeText,
          onTapAboutMe: () => setSelectedView('diagnosis'),
          onTapProfesionalMatch: () => setSelectedView('vocacional'),
          onChatDeleted: () => setSelectedView('none'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(
        [DesktopOnboardingLayout.vista, DesktopOnboardingLayout.barraAbierta],
      ),
      builder: (context, _) => AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
            return Stack(
              alignment: Alignment.center,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            );
          },
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: getSelectedViewContent(),
        ),
      ),
    );
  }
}

class SliderMenu extends ConsumerStatefulWidget {
  final User user;
  final String selectedView;
  final void Function(String) onSelect;
  final void Function() onDeleteSelectedChat;
  final bool isDrawerOpen;
  OverlayEntry? popupEntry;
  final GlobalKey<SliderDrawerState> drawerKey;

  SliderMenu({
    Key? key,
    required this.user,
    required this.selectedView,
    required this.onSelect,
    required this.onDeleteSelectedChat,
    required this.isDrawerOpen,
    required this.popupEntry,
    required this.drawerKey,
  }) : super(key: key);

  @override
  ConsumerState<SliderMenu> createState() => _SliderMenuState();
}

class _SliderMenuState extends ConsumerState<SliderMenu> {
  bool isDrawerOpen = false;
  bool hasShownAlert = false;

  /// Oportunidades y Participantes del equipo: dentro del mismo shell. Desde
  /// el chat con push, para que «Volver» tenga a dónde volver.
  void _irA(BuildContext context, String destino) {
    final router = GoRouter.of(context);
    final ruta = router.routerDelegate.currentConfiguration.uri.path;
    if (ruta == destino) return;
    if (seccionDe(ruta) != null) {
      router.go(destino);
    } else {
      router.push(destino);
    }
  }

  void toggleDrawer() {
    setState(() {
      isDrawerOpen = !isDrawerOpen;
    });

    if (widget.drawerKey.currentState?.isDrawerOpen ?? false) {
      widget.drawerKey.currentState?.closeSlider();
    } else {
      widget.drawerKey.currentState?.openSlider();
    }
  }

  @override
  Widget build(BuildContext context) {

    final chatsAsync = ref.watch(chatsScreenControllerProvider(widget.user.id));

    return Row(
      children: [
        Expanded(
          child: Container(
            color: AppColors.backgroundDrawer,
            padding:
                const EdgeInsets.only(top: 0, bottom: 20, left: 8, right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _drawerItem(
                  Strings.closeDrawer,
                  isDrawerOpen
                      ? 'assets/icon_menu_on.png'
                      : 'assets/icon_menu_off.png',
                  toggleDrawer,
                  isSelected: false,
                ),
                if (widget.user.role != 'Orientador')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: MyOpportunitiesButton(
                      seleccionado: widget.selectedView == 'oportunidades',
                      onTap: () {
                        final router = GoRouter.of(context);
                        final ruta = router.routerDelegate.currentConfiguration.uri.path;
                        // Ya en la lista: el mismo botón no la vuelve a cargar
                        // (apilaba otra página y la barra se animaba de nuevo).
                        if (ruta == '/oportunidades') return;
                        // Desde un buscador o el formulario: a la lista, dentro
                        // del mismo shell.
                        if (ruta.startsWith('/oportunidades/')) {
                          router.go('/oportunidades');
                          return;
                        }
                        // push y no go: deja el shell (chat, vista seleccionada) vivo
                        // debajo, de modo que "Volver a Mis oportunidades" tenga a
                        // dónde volver.
                        router.push('/oportunidades');
                      },
                    ),
                  ),
                if (widget.user.role == 'Orientador') ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _itemBarra(
                      'Oportunidades',
                      (tam) => Icon(Icons.send_outlined,
                          size: tam,
                          color: widget.selectedView == 'oportunidades'
                              ? AppColors.jobAccent
                              : AppColors.orange),
                      () => _irA(context, '/orientacion'),
                      widget.selectedView == 'oportunidades',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _itemBarra(
                      'Participantes',
                      (tam) => Icon(Icons.groups_outlined,
                          size: tam,
                          color: widget.selectedView == 'participantes'
                              ? AppColors.jobAccent
                              : AppColors.orange),
                      () => _irA(context, '/participantes'),
                      widget.selectedView == 'participantes',
                      contador: ref.watch(pendientesProvider),
                    ),
                  ),
                ],
                _drawerItem(
                  Strings.createChat,
                  'assets/icon_crear_chat_off.png',
                  () => widget.onSelect('createChat'),
                  isSelected: widget.selectedView == 'createChat',
                ),
                widget.user.role != 'Orientador'
                    ? _drawerItem(
                        Strings.competencyVocacional,
                        'assets/icon_match_pro.png',
                        () => widget.onSelect('vocacional'),
                        isSelected: widget.selectedView == 'vocacional',
                      )
                    : Container(),
                widget.user.role != 'Orientador'
                    ? _drawerItem(
                        Strings.competencyDiagnosis,
                        'assets/icon_cuentame.png',
                        () => widget.onSelect('diagnosis'),
                        isSelected: widget.selectedView == 'diagnosis',
                      )
                    : Container(),
                widget.user.role != 'Orientador'
                    ? _drawerItem(
                        Strings.downloadAndShareYourResults,
                        'assets/icon_qr_orange.png',
                        () => widget.onSelect('results'),
                        isSelected: widget.selectedView == 'results',
                      )
                    : Container(),
                if (widget.isDrawerOpen) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 8.0),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: SizedBox(
                              width: constraints.maxWidth,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: Container(
                                  width: double.infinity,
                                  height: 2,
                                  color: AppColors.borderDrawer,
                                ),
                              )
                          ),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8.0),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: SizedBox(
                              width: constraints.maxWidth,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: UserChatsWidget(
                                  userId: widget.user.id,
                                  role: widget.user.role,
                                  resaltarSeleccionado: widget.selectedView != 'oportunidades',
                                  onSelect: (chatId) {
                                    widget.onSelect('chat:$chatId');
                                    //_drawerKey.currentState?.closeSlider();
                                  },
                                  onDeleteSelectedChat: () {
                                    widget.onDeleteSelectedChat();
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  )
                ],

                if (!widget.isDrawerOpen)
                  ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 12, left: 8),
                      child: Container(
                        width: 24,
                        height: 2,
                        color: AppColors.borderDrawer,
                      ),
                    ),
                    const SizedBox(height: 18,),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => toggleDrawer(),
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Image.asset('assets/icon_recent_conversations.png', width: 24,),
                        ),
                      ),
                    ),
                    const Spacer(),
                  ],
                // Pie «Mi perfil + Soporte Técnico», separado por una línea.
                const Divider(height: 13, thickness: 1, color: Color(0xFFC4C4C4)),
                _itemBarra(
                  'Mi perfil',
                  (tam) => SvgPicture.asset('assets/perfil/usuario.svg',
                      width: tam, height: tam),
                  () => _irA(context, '/profile'),
                  widget.selectedView == 'perfil',
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => widget.onSelect('support'),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            'assets/icon_support.svg',
                            width: 24,
                            colorFilter: const ColorFilter.mode(AppColors.blueForte, BlendMode.srcIn),
                          ),
                          if (widget.isDrawerOpen) ...[
                            const SizedBox(width: 8),
                            const CustomTextSmallLink(
                              text: Strings.supportTitle,
                              color: AppColors.blueForte,
                              fontSize: 14,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(color: AppColors.borderDrawer, width: 2,)
      ],
    );
  }

}

/// "Mis oportunidades" en la barra lateral (perfil alumno): va entre "Cerrar
/// barra lateral" y "Crea un nuevo chat" y, como el resto, solo lleva la
/// píldora naranja cuando es la sección abierta.
class MyOpportunitiesButton extends StatelessWidget {
  const MyOpportunitiesButton({super.key, required this.onTap, this.seleccionado = false});

  final VoidCallback onTap;
  final bool seleccionado;

  @override
  Widget build(BuildContext context) => _itemBarra(
        Strings.myOpportunities,
        (tam) => Icon(
          Icons.bookmarks_outlined,
          size: tam,
          color: seleccionado ? AppColors.jobAccent : AppColors.orange,
        ),
        onTap,
        seleccionado,
      );
}

Widget _drawerItem(String title, String assetPath, VoidCallback onTap, {bool isSelected = false}) =>
    _itemBarra(
      title,
      (tam) => Image.asset(assetPath, width: tam, height: tam, fit: BoxFit.contain),
      onTap,
      isSelected,
    );

/// Ítem de la barra lateral. El seleccionado es la píldora del Figma
/// ("MIS OPORTUNIDADES"): fondo jobAccent, icono en un círculo blanco y texto
/// blanco. Seleccionado o no mide lo mismo (48) y el texto empieza en la misma
/// x (48), así al cambiar de sección nada salta.
Widget _itemBarra(String title, Widget Function(double tam) icono, VoidCallback onTap, bool isSelected,
    {int contador = 0}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? AppColors.jobAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        padding: isSelected
            ? const EdgeInsets.fromLTRB(4, 8, 16, 8)
            : const EdgeInsets.fromLTRB(8, 12, 16, 12),
        child: Row(
          children: [
            if (isSelected)
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: icono(20),
              )
            else
              icono(24),
            SizedBox(width: isSelected ? 12 : 16),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? Colors.white : Colors.black,
                ),
              ),
            ),
            // «Participantes 2»: vinculaciones pendientes de validar (OS01).
            if (contador > 0) ...[
              const SizedBox(width: 8),
              ContadorPendientes(contador, invertido: isSelected),
            ],
          ],
        ),
      ),
    ),
  );
}

class UserChatsWidget extends ConsumerStatefulWidget {
  final String? userId;
  final String? role;
  final void Function(String chatId)? onSelect;
  final void Function()? onDeleteSelectedChat;

  /// En "Mis oportunidades" el chat abierto no se marca: solo una sección
  /// seleccionada a la vez en la barra.
  final bool resaltarSeleccionado;

  const UserChatsWidget({
    super.key,
    required this.userId,
    required this.role,
    this.resaltarSeleccionado = true,
    this.onSelect,
    this.onDeleteSelectedChat,
  });

  @override
  ConsumerState<UserChatsWidget> createState() => _UserChatsWidgetState();
}

class _UserChatsWidgetState extends ConsumerState<UserChatsWidget> {
  late TextEditingController _searchController;
  late ScrollController _scrollController;
  String _searchTerm = "";

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      setState(() {
        _searchTerm = _searchController.text.toLowerCase();
      });
    });
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _copyChatToClipboard(BuildContext context, Chat chat) async {
    final seed = ref.read(encryptionSeedProvider);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    final orderedMessages = [...chat.messages]
      ..sort((a, b) => a.date.compareTo(b.date));

    final buffer = StringBuffer()
      ..writeln(deobfuscate(seed, chat.title))
      ..writeln(dateFormat.format(chat.createdate))
      ..writeln();

    for (final message in orderedMessages) {
      final speaker = message.role == 'user' ? 'Usuario' : 'Asistente';
      buffer.writeln(
          '[${dateFormat.format(message.date)}] $speaker: ${deobfuscate(seed, message.content)}');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    ref.read(analyticsServiceProvider).logChatCopyConversation(chatId: chat.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.chatCopiedSuccess)),
    );
  }

  Future<String> _buildChatShareLink(Chat chat) {
    return shareChatAndTrack(
      chatId: chat.id,
      logShare: ({required chatId}) =>
          ref.read(analyticsServiceProvider).logChatShareConversation(chatId: chatId),
    );
  }

  void _openShareChatDialog(BuildContext context, Chat chat, {required bool isDesktop}) {
    if (isDesktop) {
      showDialog(
        context: context,
        builder: (_) => ShareChatDialog(linkFuture: _buildChatShareLink(chat)),
      );
    } else {
      showShareChatSheet(context, _buildChatShareLink(chat));
    }
  }

  void _confirmDeleteChat(BuildContext context, Chat chat) {
    showDeleteChatDialog(
        context: context,
        onConfirm: () async {
          try {
            final chatId = chat.id;
            await ref.read(chatRepositoryProvider).deleteChat(chatId: chatId);
            if (chatId == DesktopOnboardingLayout.selectedChat.value) {
              widget.onDeleteSelectedChat?.call();
            }
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(Strings.chatDeletedSuccess)),
            );
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(Strings.chatDeletedError)),
            );
          }
        });
  }

  void _showChatActionsSheet(BuildContext context, Chat chat) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.grayLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const CustomTextTitle(
                text: 'Chat',
                color: AppColors.orange,
                fontSize: 24,
              ),
              const SizedBox(height: 24),
              _ChatActionSheetButton(
                icon: Icons.copy,
                label: Strings.copyChatOption,
                color: AppColors.orange,
                backgroundColor: AppColors.orangeLight,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _copyChatToClipboard(context, chat);
                },
              ),
              const SizedBox(height: 12),
              _ChatActionSheetButton(
                icon: Icons.share,
                label: Strings.shareChatOption,
                color: AppColors.orange,
                backgroundColor: AppColors.orangeLight,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openShareChatDialog(context, chat, isDesktop: false);
                },
              ),
              const SizedBox(height: 12),
              _ChatActionSheetButton(
                icon: Icons.delete_outline,
                label: Strings.delete,
                color: Colors.red,
                backgroundColor: const Color(0xFFFFE3E3),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDeleteChat(context, chat);
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.grey100,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const CustomTextSmall(
                    text: 'Cancelar',
                    color: AppColors.grayForte,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatsAsync = ref.watch(chatsScreenControllerProvider(widget.userId!));

    return chatsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.orange)),
      error: (error, stackTrace) => Center(child: Text('Error cargando los chats')),
      data: (chats) {
        final isDesktop = kIsWeb && MediaQuery.of(context).size.width > 1000;

        final filteredChats = chats.where((chat) {
          /*  TODO: Si esto escala mucho y se realentiza:
                · Pensar una lógica de filtrado para sólo los últimos X mensajes
                · Probablemente poner el trigger en un botón en vez de cada vez que escribas en la caja de texto para que no se dispare tanto
          */
          final seed = ref.read(encryptionSeedProvider);
          final titleMatch = deobfuscate(seed, chat.title).toLowerCase().contains(_searchTerm.toLowerCase());

          final studentFullName = '${chat.studentName.toLowerCase()} ${chat.studentSurnames.toLowerCase()}';
          final studentMatch = studentFullName.contains(_searchTerm.toLowerCase());

          final anyMessageMatch = chat.messages.any(
                (msg) => deobfuscate(ref.read(encryptionSeedProvider), msg.content).toLowerCase().contains(_searchTerm.toLowerCase()),
          );

          return titleMatch || studentMatch || anyMessageMatch;
        }).toList();

        return kIsWeb
            ? Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            child: Padding(
              padding: const EdgeInsets.only(top: 6.0, bottom: 6.0, right: 14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomRoundedContainer(
                    padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                    width: double.infinity,
                    borderColor: AppColors.grayLight,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            cursorColor: AppColors.grayForte,
                            decoration: const InputDecoration(
                              hintText: Strings.chatsSearchBarHint,
                              hintStyle: TextStyle(color: AppColors.grayLight),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                        if (_searchController.text.isNotEmpty)
                          ... [
                            const SizedBox(width: 8),
                            InkWell(
                                onTap: () => setState(() {
                                  _searchController.clear();
                                }),
                                child: const Icon(
                                  Icons.close,
                                  color: AppColors.grayForte,
                                  size: 20,
                                )
                            ),
                          ],
                        const SizedBox(width: 8),
                        SvgPicture.asset(
                          "assets/icon_search.svg",
                          semanticsLabel: 'Search Icon',
                          width: 16,
                        )
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Image.asset('assets/icon_recent_conversations.png', width: 24),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: CustomTextSubTitle(
                            text: Strings.recentConversations,
                            textAlign: TextAlign.left,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (filteredChats.isEmpty)
                    const CustomTextSmall(
                      text: Strings.noChats,
                      color: AppColors.grayLight,
                    ),
                  if (filteredChats.isNotEmpty)
                    ...filteredChats.map((chat) {
                      return ValueListenableBuilder(
                        valueListenable: DesktopOnboardingLayout.selectedChat,
                        builder: (context, selectedChat, _) {
                          return Column(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: widget.resaltarSeleccionado && selectedChat == chat.id
                                          ? AppColors.jobAccent
                                          : AppColors.grayExtraLight),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 5,
                                      spreadRadius: 2,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: ListTile(
                                  leading: widget.role == 'Orientador'
                                      ? (chat.avatar != null && chat.avatar!.isNotEmpty)
                                      ? CircleAvatar(
                                    radius: 20,
                                    backgroundImage:
                                    NetworkImage(chat.avatar!),
                                  )
                                      : Image.asset(
                                    'assets/icon_user.png',
                                    height: 50,
                                  )
                                      : null,
                                  title: Consumer(
                                    builder: (context, ref, _) {
                                      final seed = ref.watch(encryptionSeedProvider);
                                      return CustomTextSmall(
                                        text: deobfuscate(seed, chat.title),
                                        maxLines: 1,
                                      );
                                    },
                                  ),
                                  subtitle: CustomTextSmall(
                                    text: _getTimeAgo(chat),
                                    fontSize: 12,
                                    color: AppColors.grayLight,
                                  ),
                                  trailing: isDesktop
                                      ? PopupMenuButton<PopupOptions>(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    color: Colors.white,
                                    onSelected: (PopupOptions option) {
                                      if (option == PopupOptions.copy) {
                                        _copyChatToClipboard(context, chat);
                                      }
                                      if (option == PopupOptions.share) {
                                        _openShareChatDialog(context, chat, isDesktop: true);
                                      }
                                      if (option == PopupOptions.delete) {
                                        _confirmDeleteChat(context, chat);
                                      }
                                    },
                                    itemBuilder: (BuildContext context) => <
                                        PopupMenuEntry<PopupOptions>>[
                                      PopupMenuItem<PopupOptions>(
                                          value: PopupOptions.copy,
                                          child: const Tooltip(
                                            message: 'Copiar conversación',
                                            child: ListTile(
                                                leading: Icon(
                                                  Icons.copy,
                                                  color: AppColors.grayForte,
                                                ),
                                                title: CustomTextSmall(
                                                  text: Strings.copyChatOption,
                                                  color: AppColors.grayForte,
                                                )),
                                          )),
                                      PopupMenuItem<PopupOptions>(
                                          value: PopupOptions.share,
                                          child: const Tooltip(
                                            message: 'Compartir conversación',
                                            child: ListTile(
                                                leading: Icon(
                                                  Icons.share,
                                                  color: AppColors.grayForte,
                                                ),
                                                title: CustomTextSmall(
                                                  text: Strings.shareChatOption,
                                                  color: AppColors.grayForte,
                                                )),
                                          )),
                                      PopupMenuItem<PopupOptions>(
                                          value: PopupOptions.delete,
                                          child: const Tooltip(
                                            message: 'Eliminar conversación',
                                            child: ListTile(
                                                leading: Icon(
                                                  Icons.delete,
                                                  color: Colors.red,
                                                ),
                                                title: CustomTextSmall(
                                                  text: Strings.delete,
                                                  color: Colors.red,
                                                )),
                                          ))
                                    ],
                                  )
                                      : IconButton(
                                    icon: const Icon(Icons.more_vert, color: AppColors.grayForte),
                                    onPressed: () => _showChatActionsSheet(context, chat),
                                  ),
                                  onTap: () {
                                    if (isDesktop && widget.onSelect != null) {
                                      widget.onSelect!(chat.id);
                                      DesktopOnboardingLayout.selectedChat.value =
                                          chat.id;
                                    } else {
                                      GoRouter.of(context).go('/chat/${chat.id}');
                                    }
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  tileColor: Colors.white,
                                  dense: true,
                                  visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                                  minVerticalPadding: 4,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10.0, vertical: 4.0),
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                          );
                        },
                      );
                    }).toList(),
                ],
              ),
            ),
          ),
        )
            : Expanded(
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: filteredChats.length,
            itemBuilder: (context, index) {
              final chat = filteredChats[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 3.0, horizontal: 12.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 5,
                        spreadRadius: 2,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListTile(
                    title: Consumer(
                      builder: (context, ref, _) {
                        final seed = ref.watch(encryptionSeedProvider);
                        return CustomTextSmall(
                          text: deobfuscate(seed, chat.title),
                          maxLines: 1,
                        );
                      },
                    ),
                    subtitle: CustomTextSmall(
                      text: _getTimeAgo(chat),
                      fontSize: 12,
                      color: AppColors.grayLight,
                    ),
                    onTap: () {
                      GoRouter.of(context).go('/chat/${chat.id}');
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    tileColor: Colors.white,
                    dense: true,
                    visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                    minVerticalPadding: 4,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10.0, vertical: 4.0),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

void showDeleteChatDialog({required BuildContext context, required void Function() onConfirm, }) {
  showDialog(context: context, builder:
      (context) => AlertDialog(
        title: const Text(
            style: TextStyle(
                fontSize: 18,
                color: AppColors.grayForte),
            Strings.removeChatQuestion
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.grayForte,
            ),

                    child: const Text(Strings.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              onConfirm();
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.orange,
            ),
            child: const Text(Strings.delete),
          ),
        ],
      ),
  );
}

String _getTimeAgo(Chat chat) {
  final now = DateTime.now();
  final difference = now.difference(chat.lastupdate);

  if (difference.inMinutes == 0) {
    return "Ahora";
  } else if (difference.inMinutes < 60) {
    return "Hace ${difference.inMinutes} minutos";
  } else if (difference.inHours < 24) {
    return difference.inHours == 1
        ? "Hace una hora"
        : "Hace ${difference.inHours} horas";
  } else if (difference.inDays == 1) {
    return "Ayer";
  } else if (difference.inDays <= 7) {
    return "Esta semana";
  } else {
    return "Hace más de una semana";
  }
}

class _ChatActionSheetButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;
  final VoidCallback onTap;

  const _ChatActionSheetButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            CustomTextSmallBold(text: label, color: color, fontSize: 17),
          ],
        ),
      ),
    );
  }
}
