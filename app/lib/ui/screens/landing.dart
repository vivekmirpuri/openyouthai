import 'dart:async';
import 'package:app/constants/local_config.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/components/contact_form.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/custom_video_player.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:video_player/video_player.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';
import 'package:universal_html/js.dart' as js;

class LandingPage extends StatefulWidget {
  const LandingPage({Key? key}) : super(key: key);

  @override
  State<LandingPage> createState() => _LandingPageState();
}

enum ScrollDirection {left, right}

class _LandingPageState extends State<LandingPage> {
  int? selectedYouthCard;
  int? selectedOrientatorCard;

  final scrollController = ScrollController();
  final scrollAmount = 326;
  final GlobalKey homeSectionKey = GlobalKey();
  final GlobalKey youthSectionKey = GlobalKey();
  final GlobalKey orientatorSectionKey = GlobalKey();
  final GlobalKey contactSectionKey = GlobalKey();

  final cardHeight = 420.0;

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 1000;
    final isWideScreen = screenWidth > 1200;

    return Scaffold(
      backgroundColor: Colors.grey.shade200,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              key: homeSectionKey,
              width: double.infinity,
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/background_home.png'),
                  fit: BoxFit.cover,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: isDesktop? 200: 140,
                              child: getFlavor().name == 'dev'
                                  ? Image.asset('assets/dev/logo_youthai_header.png')
                                  : Image.asset('assets/prod/logo_youthai_header.png'),
                            ),
                            SizedBox(
                              height: 70,
                              width: 140,
                              child: CustomButtonOneColor(
                                text: Strings.access,
                                onTap: () => context.go('/login'),
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),
                        isDesktop
                            ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 40),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CustomTextTitle(
                                      text: Strings.landingHeader,
                                      fontSize: 40,
                                      maxLines: 4,
                                      textAlign: TextAlign.left,
                                    ),
                                    const SizedBox(height: 20),
                                    CustomTextSubTitle(
                                      text: Strings.landingSubtitle,
                                      fontSize: 22,
                                      maxLines: 4,
                                      textAlign: TextAlign.left,
                                    ),
                                    const SizedBox(height: 30),
                                    SizedBox(
                                      width: 280,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          CustomButton(
                                            text: Strings.exploreYouthAi,
                                            color: Colors.white,
                                            onTap: () => context.go('/login'),
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Image.asset(
                                'assets/image_home.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ],
                        )
                            : Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CustomTextTitle(
                              text: Strings.landingHeader,
                              fontSize: 32,
                              maxLines: 4,
                            ),
                            const SizedBox(height: 20),
                            CustomTextSubTitle(
                              text: Strings.landingSubtitle,
                              fontSize: 20,
                              maxLines: 4,
                            ),
                            const SizedBox(height: 20),
                            CustomButton(
                              text: Strings.exploreYouthAi,
                              color: Colors.white,
                              onTap: () => context.go('/login'),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (isDesktop)
              ...[
                const SizedBox(height: 120,),
                Center(
                    child: CustomVideoPlayer(
                      videoUrl: Strings.videoDesktopUrl,
                      thumbnailUrl: Strings.thumbnailDesktopUrl,
                      width: screenWidth > 1200? 1000: screenWidth * 0.9,
                    )
                ),
                const SizedBox(height: 120,),
              ],
            if (!isDesktop)
              ...[
                const SizedBox(height: 40,),
                Center(
                    child: CustomVideoPlayer(
                      videoUrl: Strings.videoMobileUrl,
                      thumbnailUrl: Strings.thumbnailMobileUrl,
                      height: 680,
                      width: screenWidth > 500? 450: screenWidth * 0.9,
                      showFullScreenButton: false,
                    )
                ),
                const SizedBox(height: 40,),
              ],
            isDesktop
                ? Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.orangeLightDegree,
                    AppColors.orangeForteDegree,
                  ],
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    children: [
                      CustomTextTitle(
                        key: youthSectionKey,
                        textAlign: TextAlign.center,
                        color: Colors.black,
                        text: Strings.forYouth,
                        fontSize: 28,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: cardHeight,
                        width: 1080,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: () => _scrollHorizontal(ScrollDirection.left),
                              child: Image.asset('assets/icon_arrow_left.png', width: 44,)
                            ),
                            Expanded(
                              child: ScrollConfiguration(
                                behavior: MyCustomScrollBehavior(),
                                child: SingleChildScrollView(
                                  controller: scrollController,
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  child: Row(
                                    children: List.generate(5, (index) {
                                      final titles = [
                                        Strings.formation,
                                        Strings.job,
                                        Strings.orientation,
                                        Strings.customSearch,
                                        Strings.dudes
                                      ];
                                      final descriptions = [
                                        Strings.formationDescription,
                                        Strings.jobDescription,
                                        Strings.orientationDescription,
                                        Strings.customSearchDescription,
                                        Strings.dudesDescription
                                      ];
                                      final images = [
                                        "assets/icon_jov_formacion.png",
                                        "assets/icon_jov_empleo.png",
                                        "assets/icon_jov_orientacion.png",
                                        "assets/icon_jov_personaliza.png",
                                        "assets/icon_jov_dudas.png"
                                      ];

                                      final isSelected = selectedYouthCard == index;
                                      return Padding(
                                        padding: EdgeInsets.only(
                                          left: index == 0 ? 24 : 12,
                                          right: index == 4 ? 24 : 12,
                                        ),
                                        child: MouseRegion(
                                          onEnter: (_) {
                                            setState(() {
                                              selectedYouthCard = index;
                                            });
                                          },
                                          onExit: (_) {
                                            setState(() {
                                              selectedYouthCard = null;
                                            });
                                          },
                                          child: AnimatedScale(
                                            duration: const Duration(milliseconds: 200),
                                            scale: 1.0,
                                            child: _SectionCard(
                                              title: titles[index],
                                              description: descriptions[index],
                                              isWhiteText: !isSelected,
                                              withBorder: true,
                                              backgroundColor: isSelected ? Colors.white : Colors.transparent,
                                              titleColor: isSelected ? Colors.black : Colors.white,
                                              descriptionColor: isSelected ? Colors.grey.shade800 : Colors.white,
                                              borderColor: Colors.white,
                                              assetImagePath: images[index],
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                              ),
                            ),
                            InkWell(
                                onTap: () => _scrollHorizontal(ScrollDirection.right),
                                child: Image.asset('assets/icon_arrow_right.png', width: 44,)
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (dotIndex) =>
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: selectedYouthCard == dotIndex
                                    ? Colors.blueAccent
                                    : Colors.grey.shade300,
                              ),
                            ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ) :
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.orangeLightDegree,
                    AppColors.orangeForteDegree,
                  ],
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    children: [
                      CustomTextTitle(
                        key: youthSectionKey,
                        textAlign: TextAlign.center,
                        color: isDesktop ? Colors.black : Colors.white,
                        text: Strings.forYouth,
                        fontSize: 28,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 20,
                        runSpacing: 20,
                        children: List.generate(5, (index) {
                          final titles = [
                            Strings.formation,
                            Strings.job,
                            Strings.orientation,
                            Strings.customSearch,
                            Strings.dudes
                          ];
                          final descriptions = [
                            Strings.formationDescription,
                            Strings.jobDescription,
                            Strings.orientationDescription,
                            Strings.customSearchDescription,
                            Strings.dudesDescription
                          ];
                          final images = [
                            "assets/icon_jov_formacion.png",
                            "assets/icon_jov_empleo.png",
                            "assets/icon_jov_orientacion.png",
                            "assets/icon_jov_personaliza.png",
                            "assets/icon_jov_dudas.png"
                          ];
                          return MouseRegion(
                            onEnter: (_) {
                              setState(() {
                                selectedYouthCard = index;
                              });
                            },
                            onExit: (_) {
                              setState(() {
                                selectedYouthCard = null;
                              });
                            },
                            child: SizedBox(
                              height: cardHeight,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 200),
                                scale: selectedYouthCard == index ? 1.05 : 1.0,
                                child: _SectionCard(
                                  title: titles[index],
                                  description: descriptions[index],
                                  isWhiteText: true,
                                  withBorder: isDesktop ? true : false,
                                  backgroundColor: selectedYouthCard == index ? Colors.white : Colors.transparent,
                                  titleColor: selectedYouthCard == index ? Colors.black : Colors.white,
                                  descriptionColor: selectedYouthCard == index ? Colors.grey.shade800 : Colors.white,
                                  assetImagePath: images[index],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: null,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.blueLightDegree,
                    AppColors.blueForteDegree,
                  ],
                ),
              ),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    children: [
                      CustomTextTitle(
                        key: orientatorSectionKey,
                        textAlign: TextAlign.center,
                        color: isDesktop ? Colors.black : Colors.white,
                        text: Strings.forOrientator,
                        fontSize: 28,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 20,
                        runSpacing: 20,
                        children: List.generate(2, (index) {
                          final titles = [
                            Strings.resourcesandsolutions,
                            Strings.orientationjob
                          ];
                          final descriptions = [
                            Strings.resourcesandsolutionsDescription,
                            Strings.orientationjobDescription
                          ];
                          final images = [
                            "assets/icon_ori_recursos.png",
                            "assets/icon_ori_orientacion.png"
                          ];
                          return MouseRegion(
                            onEnter: (_) {
                              setState(() {
                                selectedOrientatorCard = index;
                              });
                            },
                            onExit: (_) {
                              setState(() {
                                selectedOrientatorCard = null;
                              });
                            },
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 200),
                              scale: selectedOrientatorCard == index ? 1.05 : 1.0,
                              child: SizedBox(
                                height: cardHeight,
                                child: _SectionCard(
                                  title: titles[index],
                                  description: descriptions[index],
                                  isWhiteText: selectedOrientatorCard == index,
                                  withBorder: ((selectedOrientatorCard != index) && isDesktop) ? true : false,
                                  borderColor: isDesktop ? Colors.white : Colors.transparent,
                                  backgroundColor: selectedOrientatorCard == index ? Colors.white : Colors.transparent,
                                  titleColor: selectedOrientatorCard != index ? Colors.white : Colors.black,
                                  descriptionColor: selectedOrientatorCard != index ? Colors.white : Colors.grey.shade800,
                                  assetImagePath: images[index],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),

            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 0.0 : 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ContactForm(key: contactSectionKey),
                        const SizedBox(height: 48),
                        const CustomTextTitle(
                          text: Strings.aboutYouthAi,
                          fontSize: 24,
                          color: Colors.black,
                          textAlign: TextAlign.left,
                          maxLines: 4,
                        ),
                        const SizedBox(height: 12),
                        const CustomTextSubTitle(
                          text: Strings.aboutYouthAiDescription,
                          fontSize: 16,
                          textAlign: TextAlign.left,
                          height: 1.6,
                          maxLines: 20,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Image.asset(
                              'assets/logo_aea.png',
                              height: isDesktop ? 80 : 40,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 16),
                            Image.asset(
                              'assets/logo_sic.png',
                              height: isDesktop ? 80 : 40,
                              fit: BoxFit.contain,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _buildFooter(),
            _buildSubFooter(),
            // Descomentar si queremos mostrar el nº de versión
            /*Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              width: double.infinity,
              color: AppColors.blueLight,
              child: Center(
                child: CustomTextSmall(
                  fontSize: 12,
                  text: "Versión ${LocalConfig.currentVersion}",
                ),
              ),
            ),*/
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 1000;

    return Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white,
                  AppColors.blueForte,
                ],
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: isDesktop? 80.0: 40.0, horizontal: isDesktop ? 0.0 : 24.0),
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: isDesktop? 200: 140,
                        child: getFlavor().name == 'dev'
                            ? Image.asset('assets/dev/logo_youthai_header.png')
                            : Image.asset('assets/prod/logo_youthai_header.png'),
                      ),
                      const SizedBox(height: 20),
                      _buildFooterItem(text: Strings.home, sectionToGo: homeSectionKey),
                      const SizedBox(height: 20),
                      _buildFooterItem(text: Strings.forYouth, sectionToGo: youthSectionKey),
                      const SizedBox(height: 20),
                      _buildFooterItem(text: Strings.forOrientator, sectionToGo: orientatorSectionKey),
                      const SizedBox(height: 20),
                      InkWell(
                        onTap: () => context.go('/login'),
                        child: const CustomTextTitle(
                          fontSize: 14,
                          text: Strings.registerLogIn,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildFooterItem(text: Strings.contactInside, sectionToGo: contactSectionKey),
                      const SizedBox(height: 20),
                      InkWell(
                        onTap: () => context.push('/support?from=landing'),
                        child: const CustomTextTitle(
                          fontSize: 14,
                          text: Strings.supportTitle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          );
  }

  Widget _buildFooterItem({
    required GlobalKey sectionToGo,
    required String text
  }) {
    return InkWell(
      onTap: () {
        Scrollable.ensureVisible(
          sectionToGo.currentContext!,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
        },
      child: CustomTextTitle(
        fontSize: 14,
        text: text,
      ),
    );
  }

  Widget _buildSubFooter() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 1000;

    return Container(
        width: double.infinity,
        color: AppColors.blueLight,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Container(
              padding: EdgeInsets.symmetric(
                  vertical: 40.0, horizontal: isDesktop ? 0.0 : 24.0),
              width: double.infinity,
              child: isDesktop
                  ? Row(
                children: [
                  Expanded(
                    child: _buildCopyright(),
                  ),
                  _buildSubFooterLegalItems(),
                ],
              )
                  : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildSubFooterLegalItems(),
                  const SizedBox(height: 12,),
                  _buildCopyright(),
                ],
              ),
            ),
          ),
        ));
  }

  Widget _buildCopyright() {
    return CustomTextSubTitle(
      text: Strings.copyrightText,
      textAlign: TextAlign.start,
      fontSize: 14,
    );
  }

  Widget _buildSubFooterLegalItems() {
    return Wrap(
      children: [
        InkWell(
          onTap: () => js.context['Cookiebot'].callMethod('renew'),
          enableFeedback: true,
          child: const CustomTextTitle(
            text: Strings.cookiesPolicy,
            fontSize: 14,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.0),
          child: const CustomTextTitle(
            text: "|",
            fontSize: 14,
          ),
        ),
        InkWell(
          onTap: () => launchUrlString(Strings.privacyPolicyUrl),
          child: const CustomTextTitle(
            text: Strings.privacyPolicy,
            fontSize: 14,
          ),
        ),

      ],
    );
  }

  void _scrollHorizontal(ScrollDirection scrollDirection) {
    final double maxScroll = scrollController.position.maxScrollExtent;
    final double nextPosition = scrollDirection == ScrollDirection.right?
      scrollController.offset + scrollAmount
    : scrollController.offset - scrollAmount;

    scrollController.animateTo(
      nextPosition.clamp(0.0, maxScroll),
      duration: Duration(milliseconds: 500),
      curve: Curves.easeOut,
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String description;
  final bool isWhiteText;
  final bool withBorder;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? titleColor;
  final Color? descriptionColor;
  final String? assetImagePath; // <-- NUEVO parámetro para la imagen
  final Duration animationDuration;
  final Curve animationCurve;
  final List<BoxShadow>? boxShadow;

  const _SectionCard({
    Key? key,
    required this.title,
    required this.description,
    this.isWhiteText = false,
    this.withBorder = false,
    this.backgroundColor,
    this.borderColor,
    this.titleColor,
    this.descriptionColor,
    this.assetImagePath, // <-- NUEVO en constructor
    this.animationDuration = const Duration(milliseconds: 300),
    this.animationCurve = Curves.easeInOut,
    this.boxShadow,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final effectiveTitleColor = titleColor ?? (isWhiteText ? Colors.white : Colors.black);
    final effectiveDescriptionColor = descriptionColor ?? (isWhiteText ? Colors.white : Colors.black);
    final bgColor = backgroundColor ?? (isWhiteText ? Colors.transparent : Colors.white);
    final border = withBorder ? Border.all(color: borderColor ?? Colors.grey.shade300, width: 2) : null;

    return AnimatedContainer(
      duration: animationDuration,
      curve: animationCurve,
      width: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: border,
        boxShadow: boxShadow ??
            (bgColor == Colors.white
                ? [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ]
                : []),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          assetImagePath != null
              ? ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              assetImagePath!,
              width: 200,
              height: 100,
              fit: BoxFit.scaleDown,
            ),
          )
              : Container(
            width: double.infinity,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: effectiveTitleColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(
              fontSize: 14,
              color: effectiveDescriptionColor,
            ),
          ),
        ],
      ),
    );
  }
}



// ------------------------------
// VideoDialog con diseño flotante
// ------------------------------
class _VideoDialog extends StatefulWidget {
  final String videoUrl;

  const _VideoDialog({Key? key, required this.videoUrl}) : super(key: key);

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  late VideoPlayerController _controller;
  bool isFullScreen = false;
  bool showControls = false;
  bool isInitialized = false;
  Timer? _hideTimer;
  String? feedbackText;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.network(widget.videoUrl)
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            isInitialized = true;
          });
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          showControls = false;
        });
      }
    });
  }

  void _onPointerMove(_) {
    if (!showControls) {
      setState(() {
        showControls = true;
      });
    }
    _startHideTimer();
  }

  void _showFeedback(String text) {
    setState(() {
      feedbackText = text;
    });
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          feedbackText = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) {
        if (!isInitialized) return;
        final screenWidth = MediaQuery.of(context).size.width;
        if (details.globalPosition.dx < screenWidth / 2) {
          // Doble tap lado izquierdo
          final newPosition = _controller.value.position - const Duration(seconds: 10);
          _controller.seekTo(newPosition > Duration.zero ? newPosition : Duration.zero);
          _showFeedback('-10s');
        } else {
          // Doble tap lado derecho
          final maxPosition = _controller.value.duration;
          final newPosition = _controller.value.position + const Duration(seconds: 10);
          _controller.seekTo(newPosition < maxPosition ? newPosition : maxPosition);
          _showFeedback('+10s');
        }
      },
      child: Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: isFullScreen ? null : BorderRadius.circular(16),
            ),
            width: isFullScreen
                ? MediaQuery.of(context).size.width
                : MediaQuery.of(context).size.width * 0.8,
            height: isFullScreen
                ? MediaQuery.of(context).size.height
                : null,
            child: AspectRatio(
              aspectRatio: isInitialized ? _controller.value.aspectRatio : 16 / 9,
              child: MouseRegion(
                onEnter: (_) {
                  setState(() => showControls = true);
                  _startHideTimer();
                },
                onHover: _onPointerMove,
                onExit: (_) {
                  _hideTimer?.cancel();
                  setState(() => showControls = false);
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      opacity: isInitialized ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: isInitialized
                          ? VideoPlayer(_controller)
                          : const SizedBox(),
                    ),
                    if (!isInitialized)
                      const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                    if (feedbackText != null)
                      Positioned(
                        child: Text(
                          feedbackText!,
                          style: const TextStyle(
                            fontSize: 48,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    AnimatedOpacity(
                      opacity: showControls ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: _VideoControls(
                        controller: _controller,
                        onClose: () {
                          Navigator.of(context).pop();
                        },
                        isFullScreen: isFullScreen,
                        onToggleFullScreen: () {
                          setState(() {
                            isFullScreen = !isFullScreen;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    );
  }
}

// ------------------------------
// Controles de Play/Pause, Cerrar y Barra de progreso
// ------------------------------
class _VideoControls extends StatefulWidget {
  final VideoPlayerController controller;
  final VoidCallback onClose;
  final bool isFullScreen;
  final VoidCallback onToggleFullScreen;

  const _VideoControls({
    Key? key,
    required this.controller,
    required this.onClose,
    required this.isFullScreen,
    required this.onToggleFullScreen,
  }) : super(key: key);

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Botón cerrar
        Positioned(
          top: 8,
          right: 8,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 30),
            onPressed: widget.onClose,
          ),
        ),

        // Play/Pause
        Center(
          child: IconButton(
            icon: Icon(
              widget.controller.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
              color: Colors.white,
              size: 64,
            ),
            onPressed: () {
              setState(() {
                if (widget.controller.value.isPlaying) {
                  widget.controller.pause();
                } else {
                  widget.controller.play();
                }
              });
            },
          ),
        ),

        // Barra de progreso y botón expandir/restaurar
        Positioned(
          bottom: 10,
          left: 16,
          right: 16,
          child: Column(
            children: [
              VideoProgressIndicator(
                widget.controller,
                allowScrubbing: true,
                colors: VideoProgressColors(
                  playedColor: Colors.orange,
                  backgroundColor: Colors.grey.shade700,
                  bufferedColor: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(widget.controller.value.position),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  Row(
                    children: [
                      Text(
                        _formatDuration(widget.controller.value.duration),
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(
                          widget.isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                          color: Colors.white,
                          size: 24,
                        ),
                        onPressed: widget.onToggleFullScreen,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration position) {
    final twoDigits = (int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(position.inMinutes.remainder(60));
    final seconds = twoDigits(position.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}

// ------------------------------
// FadeRoute para transición suave
// ------------------------------
class _FadeRoute extends PageRouteBuilder {
  final Widget page;

  _FadeRoute({required this.page})
      : super(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: animation,
        child: child,
      );
    },
    transitionDuration: const Duration(milliseconds: 400),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    opaque: false,
    barrierDismissible: true,
  );
}

class HorizontalMouseScroll extends StatelessWidget {
  final Widget child;
  final ScrollController controller;

  const HorizontalMouseScroll({
    Key? key,
    required this.child,
    required this.controller,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: (ps) {
        if (ps is PointerScrollEvent) {
          // Suma ambos ejes para soportar rueda y touchpad
          final delta = ps.scrollDelta.dx != 0 ? ps.scrollDelta.dx : ps.scrollDelta.dy;
          final newOffset = controller.offset + delta * 2;
          // Clamp para no salir del rango
          if (newOffset < 0) {
            controller.jumpTo(0);
          } else if (newOffset > controller.position.maxScrollExtent) {
            controller.jumpTo(controller.position.maxScrollExtent);
          } else {
            controller.jumpTo(newOffset);
          }
        }
      },
      child: child,
    );
  }
}

class MyCustomScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown
  };
}


