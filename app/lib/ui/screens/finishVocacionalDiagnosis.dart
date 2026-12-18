import 'package:app/constants/colors.dart';
import 'package:app/domain/user.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../constants/strings.dart';
import '../../env/flavor.dart';
import 'create_user_screen_controller.dart';

class FinishVocacionalDiagnosisPage extends ConsumerStatefulWidget {
  const FinishVocacionalDiagnosisPage({Key? key}) : super(key: key);

  @override
  ConsumerState<FinishVocacionalDiagnosisPage> createState() => _FinishVocacionalDiagnosisPageState();
}

class _FinishVocacionalDiagnosisPageState extends ConsumerState<FinishVocacionalDiagnosisPage> {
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
                  CustomButton(
                    text: aboutMeCompleted? Strings.goChat: Strings.competencyDiagnosis,
                    onTap: () {
                      if (aboutMeCompleted) {
                        context.go('/chat/newFromVocacionalDiagnosis');
                      } else {
                        context.go('/aboutMe');
                      }
                    },
                    color: Colors.white,
                  ),
                  const SizedBox(height: 20),
                  CustomButtonTwo(
                    text: Strings.notNow,
                    onTap: () {
                      context.go('/onboarding/false');
                    },
                    color: AppColors.orange,
                    backgroundColor: Colors.white,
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