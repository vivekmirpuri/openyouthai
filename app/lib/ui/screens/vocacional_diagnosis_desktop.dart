import 'package:app/data/vocacional_repository.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/gradient_container.dart';
import 'package:app/ui/screens/onboarding_screen_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:loading_indicator/loading_indicator.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../data/analytics_service.dart';
import '../../domain/user.dart';
import '../../domain/vocacionalCategory.dart';
import '../components/custom_button.dart';
import '../components/custom_rounded_container.dart';
import '../components/identifications_notifier.dart';
import '../components/interests_notifiers.dart';
import '../components/user_vocacional_cards_notifiers.dart';
import '../components/vocacional_cards_notifiers.dart';
import 'create_user_screen_controller.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:universal_html/html.dart' as html;
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'package:dots_indicator/dots_indicator.dart';

import 'onboarding.dart';

class VocacionalDiagnosisDesktopPage extends ConsumerStatefulWidget {
  const VocacionalDiagnosisDesktopPage({Key? key}) : super(key: key);

  @override
  ConsumerState<VocacionalDiagnosisDesktopPage> createState() => _VocacionalDiagnosisDesktopPageState();
}

class _VocacionalDiagnosisDesktopPageState extends ConsumerState<VocacionalDiagnosisDesktopPage> {

  final CardSwiperController controller = CardSwiperController();
  bool _showLoadingPage = false;
  bool _showResultsPage = false;
  bool _showInterestsPage = false;
  bool _showIdentificationsPage = false;
  bool _showFinishPage = false;
  bool _previousData = false;
  bool _emojiWarmedUp = false;

  final vocacionalCategoriesProvider = FutureProvider((ref) async {
    final repo = ref.watch(vocacionalRepositoryProvider);
    return repo.fetchVocacionalCategories();
  });

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userAsync = ref.read(onboardingScreenControllerProvider.notifier).fetchUser();

      userAsync.then((user) {
        if (user != null) {
          if ((user.vocacionalCategories??[]).isNotEmpty) {
            setState(() {
              _showResultsPage = true;
              _previousData = true;
            });
          }
        }
      });

      setState(() => _emojiWarmedUp = true);
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
              body: _showLoadingPage
                  ? LoadingVocacionalDiagnosisDesktopPage(onFinished: () {
                setState(() {
                  _showLoadingPage = false;
                  _showResultsPage = true;
                });
              })
                  : _showFinishPage
                  ? FinishVocacionalDiagnosisDesktopPage()
                  : _showIdentificationsPage
                  ? IdentificationsDesktopPage(onFinished: () {
                setState(() {
                  _showIdentificationsPage = false;
                  _showFinishPage = true;
                });
              })
                  : _showInterestsPage
                  ? InterestsDesktopPage(onContinue: () {
                setState(() {
                  _showResultsPage = false;
                  _showInterestsPage = false;
                  _showIdentificationsPage = true;
                });
              })
                  : _showResultsPage
                  ? VocacionalCategoriesDiagnosisResultDesktopPage(
                previousData: _previousData? 'true': 'false',
                onContinue: () {
                  setState(() {
                    _showResultsPage = false;
                    _showInterestsPage = true;
                  });
                },
                onRepeatDiagnosis: () {
                  setState(() {
                    _showResultsPage = false;
                    _previousData = false;
                  });
                },
              )
                  : _buildDiagnosisContent(),
            ),
        // Precargamos los emojis usados para que no se vea un Placeholder en la primera carga
        if (!_emojiWarmedUp)
          const Offstage(
            child: Text(
              '${Strings.allEmojis} ${Strings.commonEmojisFamilies}',
              style: const TextStyle(fontSize: 160),
              textDirection: TextDirection.ltr,
            ),
          ),
      ],
    );
  }

  Widget _buildDiagnosisContent() {
    final asyncCategories = ref.watch(vocacionalCategoriesProvider);

    return asyncCategories.when(
        data: (vocacionalCategories) => Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: AppColors.backgroundChat,
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [

                    Consumer(
                      builder: (context, ref, child) {
                        final vocacionalCards = ref.watch(vocacionalCardsNotifierProvider);
                        final notifier = ref.read(vocacionalCardsNotifierProvider.notifier);
                        return vocacionalCards.when(
                          data: (cards) {
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const SizedBox(height: 20),
                                notifier.started ? Container(): Padding(
                                  padding: EdgeInsets.symmetric(horizontal: MediaQuery.of(context).size.width * 0.1),
                                  child: const CustomTextTitle(text: Strings.vocacionalTitle),
                                ),
                                notifier.started ? Container(): const SizedBox(height: 30),
                                notifier.started ? Container(): Padding(
                                  padding: EdgeInsets.symmetric(horizontal: MediaQuery.of(context).size.width * 0.1),
                                  child: const CustomTextSubTitle(text: Strings.vocacionalSubtitle),
                                ),
                                notifier.started ? Container(): const SizedBox(height: 150),
                                notifier.started ? Container(): Container(
                                  width: 400,
                                  child: CustomButton(
                                    text: Strings.startDiagnosis,
                                    onTap: () {
                                      notifier.setStarted();
                                    },
                                    color: Colors.white,
                                  ),
                                ),
                                notifier.started ? LayoutBuilder(
                                  builder: (context, constraints) {
                                    final maxWidth = constraints.maxWidth;
                                    return SizedBox(
                                      height: MediaQuery.of(context).size.height * 0.7,
                                      width: maxWidth < 800? MediaQuery.of(context).size.width * 0.4: MediaQuery.of(context).size.width * 0.3,
                                      child: CardSwiper(
                                        controller: controller,
                                        isLoop: false,
                                        allowedSwipeDirection: const AllowedSwipeDirection.only(
                                          right: true,
                                          left: true,
                                        ),
                                        onSwipeDirectionChange: (directionX, directionY) {
                                          final card = notifier.currentCard;
                                          if (directionX == CardSwiperDirection.right) {
                                            notifier.updateSwipeDirection(card, 'right');
                                          } else if (directionX == CardSwiperDirection.left) {
                                            notifier.updateSwipeDirection(card, 'left');
                                          } else {
                                            notifier.updateSwipeDirection(card, '');
                                          }
                                        },
                                        onSwipe: (previousIndex, currentIndex, direction) {
                                          try {
                                            notifier.setCurrentCardIndex(currentIndex!);
                                            notifier.resetSwipeDirection(cards[currentIndex]);
                                            if (direction == CardSwiperDirection.right) {
                                              notifier.selectCard(cards[previousIndex]);
                                            }

                                          } catch (e) {
                                            final user = ref.read(onboardingScreenControllerProvider.notifier).fetchUser();
                                            user.then((value) {
                                              if (value != null) {
                                                final updatedUser = value.copyWith(
                                                  vocacionalCards: cards,
                                                );
                                                ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);
                                                ref.read(analyticsServiceProvider).logVocacionalMatchCompleted();
                                                setState(() {
                                                  _showLoadingPage = true;
                                                });
                                              }
                                            });
                                          }
                                          return true;
                                        },
                                        onEnd: () {

                                        },
                                        cardsCount: cards.length,
                                        numberOfCardsDisplayed: 3,
                                        cardBuilder: (context, index, percentThresholdX, percentThresholdY) {
                                          final card = cards[index];

                                          final vocacionalCategory = vocacionalCategories.firstWhere((vc) => vc.id == card.vocacionalCategory);
                                          final hexColor = "FF${vocacionalCategory.color.replaceAll("#", "")}";
                                          final categoryColor = Color(int.parse("0x$hexColor"));

                                          final screenWidth = MediaQuery.of(context).size.width;
                                          return Center(
                                            child: SizedBox(
                                              width: MediaQuery.of(context).size.width * 0.8,
                                              height: MediaQuery.of(context).size.height * 0.6,
                                              child: Stack(
                                                children: [
                                                  GradientContainer(
                                                    padding: const EdgeInsets.all(16),
                                                    color: categoryColor,
                                                    child: Column(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      crossAxisAlignment: CrossAxisAlignment.center,
                                                      children: [
                                                        Row(
                                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                          children: [
                                                            card.swipeDirection == 'left'
                                                                ? SizedBox(
                                                              width: 64,
                                                              height: 64,
                                                              child: Image.asset(
                                                                'assets/icon_no.png',
                                                                fit: BoxFit.contain,
                                                              ),
                                                            )
                                                                : Container(),
                                                            card.swipeDirection == 'right'
                                                                ? SizedBox(
                                                              width: 50,
                                                              height: 50,
                                                              child: Image.asset(
                                                                'assets/icon_si.png',
                                                                fit: BoxFit.contain,
                                                              ),
                                                            )
                                                                : Container(),
                                                          ],
                                                        ),
                                                        Text(
                                                          card.tagName,
                                                          textAlign: TextAlign.center,
                                                          style: const TextStyle(
                                                            fontSize: 48,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  notifier.currentCard == cards[index] ?
                                                  Positioned(
                                                    bottom: 0,
                                                    left: 0,
                                                    right: 0,
                                                    child: Container(
                                                      height: MediaQuery.of(context).size.height * 0.1,
                                                      decoration: const BoxDecoration(
                                                        color: Colors.transparent,
                                                        borderRadius: BorderRadius.only(
                                                          bottomLeft: Radius.circular(16),
                                                          bottomRight: Radius.circular(16),
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.center,
                                                        children: [
                                                          GestureDetector(
                                                            onTap: () {
                                                              notifier.updateSwipeDirection(card, 'left');
                                                              controller.swipe(CardSwiperDirection.left);
                                                            },
                                                            child: SizedBox(
                                                              width: 50,
                                                              height: 50,
                                                              child: Image.asset(
                                                                'assets/icon_unlike.png',
                                                                fit: BoxFit.contain,
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(width: 20),
                                                          GestureDetector(
                                                            onTap: () {
                                                              notifier.updateSwipeDirection(card, 'right');
                                                              notifier.selectCard(card);
                                                              controller.swipe(CardSwiperDirection.right);
                                                            },
                                                            child: SizedBox(
                                                              width: 50,
                                                              height: 50,
                                                              child: Image.asset(
                                                                'assets/icon_like.png',
                                                                fit: BoxFit.contain,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ) : Container(),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                        scale: 0.9,
                                        padding: const EdgeInsets.symmetric(horizontal: 24),
                                      ),
                                    );
                                  }
                                ) : Container(),
                              ],
                            );
                          },
                          loading: () => const CircularProgressIndicator(),
                          error: (err, stack) => Text('Error: $err'),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        loading: () => const CircularProgressIndicator(),
        error: (e, st) => Text('Error: $e'),
    );
  }
}



class LoadingVocacionalDiagnosisDesktopPage extends StatelessWidget {
  final VoidCallback onFinished;
  const LoadingVocacionalDiagnosisDesktopPage({super.key, required this.onFinished});

  @override
  Widget build(BuildContext context) {
    Future.delayed(const Duration(seconds: 6), onFinished);
    return const Scaffold(
        backgroundColor: AppColors.backgroundChat,
        body: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 100,
                  child: LoadingIndicator(
                    indicatorType: Indicator.ballSpinFadeLoader,
                    colors: [AppColors.blue],
                  ),
                ),
                SizedBox(height: 60),
                CustomTextSubTitle(
                  text: Strings.vocacionalDiagnosisLoading,
                  maxLines: 8,
                ),
                SizedBox(height: 40),
              ],
            ),
          ),
        )
    );
  }
}


class VocacionalCategoriesDiagnosisResultDesktopPage extends ConsumerWidget {

  final String previousData;
  final VoidCallback onContinue;
  final VoidCallback? onRepeatDiagnosis;

  const VocacionalCategoriesDiagnosisResultDesktopPage({Key? key, required this.previousData,
    required this.onContinue, this.onRepeatDiagnosis,}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(userVocacionalCardsNotifierProvider());

    return userState.when(
      data: (user) {
        return Scaffold(
          body: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    Container(
                      color: AppColors.backgroundChat,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                Strings.vocacionalResult,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontStyle: FontStyle.normal,
                                  decoration: TextDecoration.none,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.grayForte,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      color: AppColors.backgroundChat,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                Strings.vocacionalResultDescription,
                                    style: TextStyle(
                                  fontSize: 20,
                                  fontStyle: FontStyle.normal,
                                  decoration: TextDecoration.none,
                                  color: AppColors.grayForte,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        color: AppColors.backgroundChat,
                        child: RadialBarChartVocacionalResults(
                          categories: user.vocacionalCategories,
                          previousData: previousData,
                          onContinue: onContinue,
                          onRepeatDiagnosis: onRepeatDiagnosis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, _) => Scaffold(
        body: Center(
          child: Text('Error: $error'),
        ),
      ),
    );
  }
}


class RadialBarChartVocacionalResults extends StatefulWidget {
  final List<VocacionalCategory>? categories;
  final String previousData;
  final VoidCallback? onContinue;
  final VoidCallback? onRepeatDiagnosis;
  const RadialBarChartVocacionalResults({Key? key, required this.categories,
    required this.previousData, required this.onContinue, this.onRepeatDiagnosis}) : super(key: key);

  @override
  State<RadialBarChartVocacionalResults> createState() => _RadialBarChartVocacionalResultsState();
}

class _RadialBarChartVocacionalResultsState extends State<RadialBarChartVocacionalResults> {
  final GlobalKey _shareKey = GlobalKey();
  ui.Image? _cachedImage;

  @override
  void dispose() {
    _cachedImage?.dispose();
    super.dispose();
  }

  Future<ui.Image> _getImage() async {
    if (_cachedImage != null) return _cachedImage!;

    final boundary = _shareKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0); // Reducido de 3.0 a 2.0
    _cachedImage = image;
    return image;
  }

  Widget _buildShareWidget() {
    return Container(
      width: 400,
      height: 400,
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SfCircularChart(
              backgroundColor: Colors.white,
              legend: const Legend(
                isVisible: false,
              ),
              series: <RadialBarSeries<VocacionalCategory, String>>[
                RadialBarSeries<VocacionalCategory, String>(
                  dataSource: widget.categories!,
                  xValueMapper: (VocacionalCategory data, _) => data.category,
                  yValueMapper: (VocacionalCategory data, _) => data.percentage.toInt(),
                  pointColorMapper: (VocacionalCategory data, _) => _hexToColor(data.color),
                  maximumValue: 100,
                  radius: '100%',
                  innerRadius: '40%',
                  cornerStyle: CornerStyle.bothCurve,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.categories!.map((category) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _hexToColor(category.color),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${category.category} (${category.percentage.toInt()}%)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.grayForte,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              )).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _captureAndShareWidget() async {
    try {
      final categoriesText = widget.categories!
          .map((c) => '${c.category}: ${c.percentage.toInt()}%')
          .join('\n');

      final shareText = 'Mi diagnóstico vocacional:\n\n$categoriesText';

      // Intento directo de Web Share con fallback a portapapeles: el sniffing
      // de user-agent fallaba en iPad (UA de Mac) y en modo PWA instalada.
      try {
        await html.window.navigator.share({
          'title': 'Mi diagnóstico vocacional',
          'text': shareText,
        });
      } catch (_) {
        await _copyToClipboard(shareText);
      }
    } catch (e) {
      print('Error al compartir: $e');
    }
  }

  Future<void> _copyToClipboard(String text) async {
    try {
      await html.window.navigator.clipboard?.writeText(text);
      // Mostrar un snackbar o tooltip indicando que se copió al portapapeles
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Resultados copiados al portapapeles'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error al copiar al portapapeles: $e');
    }
  }

  Future<void> _captureAndDownloadWidget() async {
    try {
      final image = await _getImage();
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (!mounted) return;

      final pngBytes = byteData!.buffer.asUint8List();
      final blob = html.Blob([pngBytes], 'image/png');
      final url = html.Url.createObjectUrlFromBlob(blob);

      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'vocacional_diagnosis_share.png')
        ..click();

      // Retrasar la revocación del URL para asegurar que la descarga comience
      Future.delayed(const Duration(seconds: 1), () {
        html.Url.revokeObjectUrl(url);
      });
    } catch (e) {
      print('Error al descargar la imagen: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> icons = [
      'assets/icon_share_voc.png',
      'assets/icon_download_voc.png',
    ];

    if (widget.categories == null || widget.categories!.isEmpty) {
      return const Center(child: Text("Sin resultados para mostrar"));
    }

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: SfCircularChart(
                        backgroundColor: AppColors.backgroundChat,
                        legend: const Legend(
                          isVisible: false,
                        ),
                        tooltipBehavior: TooltipBehavior(
                          enable: true,
                          color: Colors.white,
                          textStyle: const TextStyle(
                            color: Colors.black,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          borderColor: Colors.black,
                          borderWidth: 1,
                          elevation: 5,
                          format: 'point.x : point.y%',
                        ),
                        series: <RadialBarSeries<VocacionalCategory, String>>[
                          RadialBarSeries<VocacionalCategory, String>(
                            dataSource: widget.categories!,
                            xValueMapper: (VocacionalCategory data, _) => data.category,
                            yValueMapper: (VocacionalCategory data, _) =>
                                data.percentage.toInt(),
                            pointColorMapper: (VocacionalCategory data, _) =>
                                _hexToColor(data.color),
                            maximumValue: 100,
                            radius: '100%',
                            innerRadius: '40%',
                            cornerStyle: CornerStyle.bothCurve,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Container(
                      color: AppColors.backgroundChat,
                      padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 8.0),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: widget.categories!.map((category) {
                            return GestureDetector(
                              onTap: () => _showCategoryDialog(context, widget.categories!.indexOf(category)),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: _hexToColor(category.color),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${category.category} (${category.percentage.toInt()}%)',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppColors.grayForte,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),

                ],
              ),
            ),

            // Botón inferior
            const SizedBox(height: 16),
            widget.previousData == 'false'
                ? SizedBox(
              width: 300,
              child: CustomButton(
                text: Strings.continueDiagnosis,
                onTap: () {
                  if (widget.onContinue != null) {
                    widget.onContinue!();
                  }
                },
                color: Colors.white,
              ),
            ) :
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: 340,
                        child: CustomButton(
                          text: Strings.goToCustomizedChat,
                          onTap: () {
                            html.window.location.href = '/onboarding/false?view=newFromVocacionalDiagnosis';
                          },
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(
                        width: 340,
                        child: CustomButtonTwo(
                          text: Strings.repeatDiagnosis,
                          onTap: widget.onRepeatDiagnosis?? (){},
                          color: AppColors.orange,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
            const SizedBox(height: 32),
          ],
        ),
        Positioned(
          left: -10000,
          child: RepaintBoundary(
            key: _shareKey,
            child: _buildShareWidget(),
          ),
        ),
      ],
    );
  }

  void _showCategoryDialog(BuildContext context, int initialPage) {
    int currentPage = initialPage;
    PageController _controller = PageController(initialPage: initialPage);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0),
              ),
              child: SizedBox(
                height: 400,
                width: MediaQuery.of(context).size.width * 0.4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 24.0, right: 24.0),
                      child: Align(
                        alignment: Alignment.topRight,
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: const Icon(
                            Icons.close,
                            color: AppColors.black,
                            size: 24.0,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: widget.categories!.length,
                        onPageChanged: (index) {
                          setState(() {
                            currentPage = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          final category = widget.categories![index];
                          return Padding(
                            padding: const EdgeInsets.only(left: 24.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: _hexToColor(category.color),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      "${category.percentage.toInt()}%",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  category.category,
                                  textAlign: TextAlign.left,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.black,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  "${category.text1} \n\n${category.text2} \n\n${category.text3}",
                                  textAlign: TextAlign.left,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.grayForte,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Center(
                        child: DotsIndicator(
                          dotsCount: widget.categories!.length,
                          position: currentPage.toDouble(),
                          decorator: DotsDecorator(
                            activeColor: AppColors.black,
                            size: const Size.square(8.0),
                            activeSize: const Size(14.0, 14.0),
                            activeShape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                          ),
                          onTap: (position) {
                            _controller.animateToPage(
                              position.toInt(),
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Convierte un color en formato hex (#RRGGBB o #AARRGGBB) en un objeto Color de Flutter.
  Color _hexToColor(String? hexColor) {
    if (hexColor == null || hexColor.isEmpty) {
      return Colors.grey; // o un color por defecto
    }

    hexColor = hexColor.replaceAll("#", "");
    if (hexColor.length == 6) {
      hexColor = "FF$hexColor";
    }
    return Color(int.parse(hexColor, radix: 16));
  }
}


class InterestsDesktopPage extends ConsumerStatefulWidget {
  final VoidCallback? onContinue;
  const InterestsDesktopPage({super.key, this.onContinue});

  @override
  ConsumerState<InterestsDesktopPage> createState() => _InterestsDesktopPageState();
}

class _InterestsDesktopPageState extends ConsumerState<InterestsDesktopPage> {


  late User _user;

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final userStream = ref.watch(createUserScreenControllerProvider);

    return userStream.when(
      data: (user) {
        if (user != null) {
          _user = user;
        }

        final interests = ref.watch(interestsNotifierProvider);
        final notifier = ref.watch(interestsNotifierProvider.notifier);

        return LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 600;

              return Scaffold(
                body: Stack(
                  children: [
                    SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Container(
                              color: AppColors.backgroundChat,
                              padding: const EdgeInsets.all(16),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                                child: interests.when(
                                  data: (interests) {
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        const CustomTextMedium(
                                          text: Strings.vocacionalResult,
                                          fontSize: 24,
                                        ),
                                        const SizedBox(height: 10),
                                        const Text(
                                          Strings.opportunitiesQuestion,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontStyle: FontStyle.normal,
                                            decoration: TextDecoration.none,
                                            color: AppColors.grayForte,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 20),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            child: Column(
                                              crossAxisAlignment: isMobile? CrossAxisAlignment.stretch: CrossAxisAlignment.center,
                                              children: notifier.getInterestsCategories().map((category) => Column(
                                                crossAxisAlignment: isMobile? CrossAxisAlignment.start: CrossAxisAlignment.center,
                                                children: [
                                                  CustomTextTitle(
                                                    text: '${category.name.toUpperCase()} ${category.emoji}',
                                                    color: AppColors.orange,
                                                    textAlign: TextAlign.start,
                                                  ),
                                                  const SizedBox(height: 20),
                                                  Wrap(
                                                    spacing: 15,
                                                    runSpacing: 15,
                                                    children: interests.where((i) => i.categoryId == category.id).map((interest) =>
                                                        _buildSelectableButton(
                                                            text: interest.name,
                                                            isSelected: interest.isSelected,
                                                            onTap: () {
                                                              notifier.selectInterest(interest);
                                                            }),
                                                    ).toList(),),
                                                  const SizedBox(height: 20),
                                                ],
                                              )).toList(),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        Container(
                                          width: 300,
                                          child: CustomButton(
                                            text: Strings.next,
                                            onTap: () {
                                              if (interests.where((i) => i.isSelected).isEmpty) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text(Strings.selectMultiOptionError),),
                                                );
                                              } else {
                                                final updatedUser = _user.copyWith(
                                                  interests: ref.read(interestsNotifierProvider.notifier).getInterests().where((i) => i.isSelected).map((i) => i.id).toList(),
                                                );
                                                ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);

                                                widget.onContinue?.call();
                                              }
                                            },
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                  loading: () => const Center(child: CircularProgressIndicator()),
                                  error: (err, stack) => Text('Error: $err'),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
        );},
      loading: () => Container(child: const Center(child: CircularProgressIndicator())),
      error: (err, stack) => Text('Error: $err'),
    );

  }

  Widget _buildSelectableButton({
    required String text,
    required bool isSelected,
    void Function()? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: CustomRoundedContainer(
        borderColor: isSelected ? AppColors.orange : AppColors.grayForte,
        backgroundColor: isSelected ? AppColors.orangeLight : Colors.white,
        child: Text(
          text,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontSize: 16,
            color: isSelected ? AppColors.orange : AppColors.grayForte,
          ),
        ),
      ),
    );
  }
}

class IdentificationsDesktopPage extends ConsumerStatefulWidget {
  final VoidCallback? onFinished;

  const IdentificationsDesktopPage({super.key, this.onFinished});

  @override
  ConsumerState<IdentificationsDesktopPage> createState() => _IdentificationsDesktopPageState();
}

class _IdentificationsDesktopPageState extends ConsumerState<IdentificationsDesktopPage> {

  late User _user;

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final userStream = ref.watch(createUserScreenControllerProvider);

    return userStream.when(
      data: (user) {
        if (user != null) {
          _user = user;
        }

        final identifications = ref.watch(identificationsNotifierProvider);
        final notifier = ref.watch(identificationsNotifierProvider.notifier);

        return LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 600;

              return Scaffold(
                body: Stack(
                  children: [
                    SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Container(
                              decoration: const BoxDecoration(
                                color: AppColors.backgroundChat,
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                                child: identifications.when(
                                  data: (identifications) {
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [

                                        const CustomTextTitle(text: Strings.vocacionalResult, textAlign: TextAlign.center,),
                                        const SizedBox(height: 30,),
                                        const CustomTextSubTitle(text: Strings.identificationSelection,),
                                        const SizedBox(height: 15,),
                                        const CustomTextSubTitle(text: Strings.identificationSelectionSubText,),
                                        const SizedBox(height: 30),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            child: Column(
                                              crossAxisAlignment: isMobile? CrossAxisAlignment.stretch: CrossAxisAlignment.center,
                                              children: [
                                                Wrap(
                                                  alignment: WrapAlignment.center,
                                                  spacing: 15,
                                                  runSpacing: 15,
                                                  children: identifications.map((identification) =>
                                                      _buildSelectableButton(
                                                          text: identification.name,
                                                          isSelected: identification.isSelected,
                                                          onTap: () {
                                                            int numberSelected = identifications.where((i) => i.isSelected == true).toList().length;
                                                            if((numberSelected == 3) & !identification.isSelected){
                                                              return;
                                                            }else{
                                                              notifier.selectIdentifications(identification);
                                                            }
                                                          }),
                                                  ).toList(),),
                                                const SizedBox(height: 20),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        Container(
                                          width: 300,
                                          child: CustomButton(
                                            text: Strings.finish,
                                            onTap: () {
                                              final updatedUser = _user.copyWith(
                                                identifications: ref.read(identificationsNotifierProvider.notifier).getIdentifications().where((i) => i.isSelected).map((i) => i.id).toList(),
                                              );
                                              ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);

                                              widget.onFinished?.call();
                                              //}
                                            },
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                  loading: () => const Center(child: CircularProgressIndicator()),
                                  error: (err, stack) => Text('Error: $err'),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
        );},
      loading: () => Container(child: const Center(child: CircularProgressIndicator())),
      error: (err, stack) => Text('Error: $err'),
    );

  }

  Widget _buildSelectableButton({
    required String text,
    required bool isSelected,
    void Function()? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: CustomRoundedContainer(
        borderColor: isSelected ? AppColors.orange : AppColors.grayForte,
        backgroundColor: isSelected ? AppColors.orangeLight : Colors.white,
        child: Text(
          text,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontSize: 16,
            color: isSelected ? AppColors.orange : AppColors.grayForte,
          ),
        ),
      ),
    );
  }
}


class FinishVocacionalDiagnosisDesktopPage extends ConsumerStatefulWidget {

  const FinishVocacionalDiagnosisDesktopPage({super.key});

  @override
  ConsumerState<FinishVocacionalDiagnosisDesktopPage> createState() => _FinishVocacionalDiagnosisDesktopPageState();
}

class _FinishVocacionalDiagnosisDesktopPageState extends ConsumerState<FinishVocacionalDiagnosisDesktopPage> {
  bool _showConfetti = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 500), () {
      setState(() {
        _showConfetti = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final userStream = ref.watch(createUserScreenControllerProvider);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: AppColors.backgroundChat,
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(seconds: 1),
            curve: Curves.easeOut,
            top: _showConfetti ? 0 : -MediaQuery.of(context).size.height,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height/2,
            child: Image.asset(
              'assets/confetti.png',
              fit: BoxFit.cover,
            ),
          ),
          const SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    height: 40,
                    width: 100,
                  ),
                ],
              ),
            ),
          ),
          userStream.when(
            data: (user) {
              final aboutMeCompleted = user?.educationalLevel != null && user!.educationalLevel!.isNotEmpty;

              return Column(
                children: [
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 60,
                              width: 60,
                              child: Image.asset(
                                'assets/icon_check.png',
                                height: 60,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const CustomTextTitle(text: Strings.vocacionalDiagnosisOk),
                            const SizedBox(height: 10),
                            const CustomTextSubTitle(text: Strings.vocacionalDiagnosisOkSubtitle, maxLines: 6,),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 300,
                    child: CustomButton(
                      text: aboutMeCompleted? Strings.goChat: Strings.competencyDiagnosis,
                      onTap: () {
                        if (aboutMeCompleted) {
                          html.window.location.href = '/onboarding/false?view=newFromVocacionalDiagnosis';
                        } else {
                          html.window.location.href = '/onboarding/false?view=diagnosis';
                        }
                      },
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: 300,
                    child: CustomButtonTwo(
                      text: Strings.notNow,
                      onTap: () {
                        html.window.location.href = '/onboarding/false';
                      },
                      color: AppColors.orange,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              );},
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Text('Error: $err'),
          ),
        ],
      ),
    );
  }
}



