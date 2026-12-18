import 'package:app/constants/colors.dart';
import 'package:app/domain/user.dart';
import 'package:app/ui/components/about_me_notifiers.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../constants/strings.dart';
import '../../env/flavor.dart';

class FinishAboutMePage extends ConsumerStatefulWidget {
  const FinishAboutMePage({Key? key}) : super(key: key);

  @override
  ConsumerState<FinishAboutMePage> createState() => _FinishAboutMePageState();
}

class _FinishAboutMePageState extends ConsumerState<FinishAboutMePage> {
  late User _user;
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
    return userStream.when(
      data: (user) {
        if (user != null) {
          _user = user;
        }

        final notifier = ref.watch(aboutMeNotifierProvider.notifier);
        /*if (notifier.saveAboutMe == null) {
          notifier.setSaveAboutMe(_user.saveAnoutMe ?? "");
        }*/

        return Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  color: Colors.white,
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: MediaQuery.of(context).size.height/4),
                        child: SingleChildScrollView(
                          child: Column(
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
                              const CustomTextTitle(text: Strings.aboutMeOk),
                              const SizedBox(height: 10),
                              const CustomTextSubTitle(text: Strings.aboutMeOkSubtitle, maxLines: 6,),
                              const SizedBox(height: 40),
                              FormField<String>(
                                initialValue: notifier.saveAboutMe,
                                onSaved: (value) {
                                 notifier.setSaveAboutMe(value!);
                                },
                                builder: (FormFieldState<String> state) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      _buildRadioRow(Strings.yes, state),
                                      const SizedBox(height: 20),
                                      _buildRadioRow(Strings.saveInfoForFuture, state),
                                      const SizedBox(height: 20),
                                      _buildRadioRow(Strings.no, state),
                                      if (state.hasError)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 8.0),
                                          child: Text(
                                            state.errorText!,
                                            style: const TextStyle(color: Colors.red, fontSize: 12),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    CustomButton(
                      text: Strings.nextStep,
                      onTap: () {
                        // TODO: How we save this info? A boolean to check if the user wants to use this info in the chat?
                        /*final updatedUser = _user.copyWith(
                          checkAboutMe: true,
                        );
                        ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);*/

                        switch (notifier.saveAboutMe) {
                          case Strings.yes:
                            context.go('/chat/newFromAboutMe');
                            break;
                          case Strings.saveInfoForFuture:
                            context.go('/onboarding/false');
                            break;
                          case Strings.no:
                            context.go('/onboarding/false');
                            break;
                        }
                      },
                      color: Colors.white,
                    ),
                    const SizedBox(height: 40,),
                  ],
                ),
              ),
            ],
          ),
        );},
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );


  }

  Widget _buildRadioRow(String text, FormFieldState<String> state) {
    final isSelected = state.value == text;
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    return SizedBox(
      width: 400,
      child: Row(
        children: [
          Radio(
            value: text,
            groupValue: state.value,
            activeColor: AppColors.orange,
            onChanged: (_){
              state.didChange(text);
              notifier.setSaveAboutMe(text);
            },
          ),
          const SizedBox(width: 20,),
          Flexible(
            child: Text(
              text,
              maxLines: 6,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 16,
                color: isSelected ? AppColors.orange : AppColors.grayForte,
              ),
            ),
          ),
        ],
      ),
    );
  }
}