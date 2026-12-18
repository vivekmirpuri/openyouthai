import 'package:app/domain/community.dart';
import 'package:app/domain/user.dart';
import 'package:app/ui/components/communities_notifiers.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/about_me_notifiers.dart';
import 'package:app/ui/components/interests_notifiers.dart';
import 'package:app/ui/components/opportunities_notifiers.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:app/util/autocomplete_textfield.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';

class InterestsPage extends ConsumerStatefulWidget {
  const InterestsPage({super.key});

  @override
  ConsumerState<InterestsPage> createState() => _InterestsPageState();
}

class _InterestsPageState extends ConsumerState<InterestsPage> {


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
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.yellow,
                            Colors.white,
                            Colors.white,
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 32),
                        Container(
                          decoration: const BoxDecoration(
                            color: AppColors.backgroundChat,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(32),
                              topRight: Radius.circular(32),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16.0, vertical: 8.0),
                            child: Row(
                              children: [
                                InkWell(
                                  onTap: () {
                                    context.go('/vocacionalCategoriesDiagnosisResults/false');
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
                                const Expanded(
                                  child: Text(
                                    Strings.aboutMe,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontStyle: FontStyle.normal,
                                      decoration: TextDecoration.none,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.grayForte,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    context.go('/onboarding/false');
                                  },
                                  child: const SizedBox(
                                    height: 40,
                                    width: 40,
                                    child: FaIcon(
                                      FontAwesomeIcons.xmark,
                                      color: AppColors.grayForte,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.backgroundChat,
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                              child: interests.when(
                                data: (interests) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      const CustomTextMedium(
                                        text: Strings.opportunitiesQuestion,
                                        fontSize: 24,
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
                                      CustomButton(
                                        text: Strings.nextStep,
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

                                            context.go('/identifications');
                                          }
                                        },
                                        color: Colors.white,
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

