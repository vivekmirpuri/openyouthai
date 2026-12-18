import 'package:app/domain/user.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/identifications_notifier.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../constants/colors.dart';
import '../../constants/strings.dart';

class IdentificationsPage extends ConsumerStatefulWidget {
  const IdentificationsPage({super.key});

  @override
  ConsumerState<IdentificationsPage> createState() => _IdentificationsPageState();
}

class _IdentificationsPageState extends ConsumerState<IdentificationsPage> {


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
                                    context.go('/interests');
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
                              child: identifications.when(
                                data: (identifications) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      const CustomTextMedium(
                                        text: Strings.identificationSelection,
                                        fontSize: 24,
                                      ),
                                      const SizedBox(
                                        height: 15,
                                      ),
                                      const CustomTextMedium(
                                        text: Strings.identificationSelectionSubText,
                                        fontSize: 14,
                                      ),
                                      const SizedBox(height: 20),
                                      Expanded(
                                        child: SingleChildScrollView(
                                          child: Column(
                                            crossAxisAlignment: isMobile? CrossAxisAlignment.stretch: CrossAxisAlignment.center,
                                              children: [
                                                Wrap(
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
                                      CustomButton(
                                        text: Strings.nextStep,
                                        onTap: () {
                                          /*if (identifications.where((i) => i.isSelected).isEmpty) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text(Strings.selectMultiOptionError),),
                                            );
                                          } else {*/
                                            final updatedUser = _user.copyWith(
                                              identifications: ref.read(identificationsNotifierProvider.notifier).getIdentifications().where((i) => i.isSelected).map((i) => i.id).toList(),
                                            );
                                            ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);

                                            context.go('/vocacionalDiagnosisFinish');
                                          //}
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

