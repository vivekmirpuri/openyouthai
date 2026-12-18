import 'package:app/data/vocacional_repository.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/gradient_container.dart';
import 'package:app/ui/screens/onboarding_screen_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../data/analytics_service.dart';
import '../components/custom_button.dart';
import '../components/vocacional_cards_notifiers.dart';
import 'create_user_screen_controller.dart';

class VocacionalDiagnosisPage extends ConsumerStatefulWidget {
  const VocacionalDiagnosisPage({Key? key}) : super(key: key);

  @override
  ConsumerState<VocacionalDiagnosisPage> createState() => _VocacionalDiagnosisPageState();
}

class _VocacionalDiagnosisPageState extends ConsumerState<VocacionalDiagnosisPage> {

  final CardSwiperController controller = CardSwiperController();

  bool _emojiWarmedUp = false;

  final vocacionalCategoriesProvider = FutureProvider((ref) async {
    final repo = ref.watch(vocacionalRepositoryProvider);
    return repo.fetchVocacionalCategories();
  });


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() => _emojiWarmedUp = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncCategories = ref.watch(vocacionalCategoriesProvider);

    return asyncCategories.when(
        data: (vocacionalCategories) =>Stack(
          children: [
            Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: Colors.white,
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () {
                              context.go('/onboarding/false');
                            },
                            child: const SizedBox(
                              height: 40,
                              width: 40,
                              child: FaIcon(
                                FontAwesomeIcons.arrowLeft,
                                color: AppColors.grayForte,
                                size: 14,
                              ),
                            ),
                          ),
                        ],),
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
                                      const SizedBox(height: 100),
                                      notifier.started ? Container(): const CustomTextTitle(text: Strings.vocacionalTitle),
                                      notifier.started ? Container(): const SizedBox(height: 10),
                                      notifier.started ? Container(): const CustomTextSubTitle(text: Strings.vocacionalSubtitle),
                                      notifier.started ? Container(): const SizedBox(height: 10),
                                      notifier.started ? Container(): CustomButton(
                                        text: Strings.startDiagnosis,
                                        onTap: () {
                                          notifier.setStarted();
                                        },
                                        color: Colors.white,
                                      ),
                                      notifier.started ? SizedBox(
                                        height: MediaQuery.of(context).size.height * 0.6,
                                        width: MediaQuery.of(context).size.width * 0.8,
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
                                                  context.go('/vocacionalDiagnosisLoading');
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
                                                              fontSize: 32,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                            softWrap: true,
                                                            textWidthBasis: TextWidthBasis.longestLine,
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
            ),
            // Precargamos los emojis usados para que no se vea un Placeholder en la primera carga
            if (!_emojiWarmedUp)
              const Offstage(
                child: Text(
                  '${Strings.allEmojis} ${Strings.commonEmojisFamilies}',
                  style: const TextStyle(fontSize: 80),
                  textDirection: TextDirection.ltr,
                ),
              ),
          ],
        ),
        loading: () => const CircularProgressIndicator(),
    error: (e, st) => Text('Error: $e'),
    );
  }
}

