import 'package:app/domain/community.dart';
import 'package:app/domain/user.dart';
import 'package:app/ui/components/communities_notifiers.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/components/about_me_notifiers.dart';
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

class AboutMePage extends ConsumerStatefulWidget {
  const AboutMePage({super.key});

  @override
  ConsumerState<AboutMePage> createState() => _AboutMePageState();
}

class _AboutMePageState extends ConsumerState<AboutMePage> {


  late User _user;
  late List<Widget> pages;
  int activeStep = 0;
  bool _isStudiesLevelExpanded = false;
  TextEditingController textController = TextEditingController();
  final _communityKey = GlobalKey<AutoCompleteTextFieldState<Community>>();
  final _communityController = TextEditingController();

  @override
  void dispose() {
    textController.dispose();
    _communityController.dispose();
    super.dispose();
  }
  bool _hasInitializedText = false;

  @override
  void initState() {
    super.initState();
    final notifier = ref.read(aboutMeNotifierProvider.notifier);
    final user = ref.read(createUserScreenControllerProvider).asData?.value;
    if (user != null && notifier.lastEducation == null) {
      notifier.setLastEducation(user.lastEducation ?? "");
      setState(() {
        textController.text = user.lastEducation ?? "";
      });

    }
  }

  @override
  Widget build(BuildContext context) {

    final userStream = ref.watch(createUserScreenControllerProvider);
    return userStream.when(
      data: (user) {
        if (user != null) {
          _user = user;
          if (!_hasInitializedText) {
            final notifier = ref.read(aboutMeNotifierProvider.notifier);
            notifier.setLastEducation(user.lastEducation ?? "");
            textController.text = user.lastEducation ?? "";
            _hasInitializedText = true;
          }
          pages = [
            _buildPage1(),
            _buildPage2(),
            _buildPage3(),
            _buildPage4(),
            _buildPage5()
          ];
        }

        return Scaffold(
          resizeToAvoidBottomInset: true,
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
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: constraints.maxHeight),
                        child: IntrinsicHeight(
                          child: Column(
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
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                                  child: Row(
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          if (activeStep == 0) {
                                            _buildLoseDataAlertDialog(context);
                                          } else {
                                            setState(() {
                                              if (activeStep == 1) {
                                                ref.read(aboutMeNotifierProvider.notifier).setLastEducation(textController.text);
                                              }
                                              activeStep--;
                                            });
                                          }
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
                                          _buildLoseDataAlertDialog(context);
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
                                  child: SingleChildScrollView(
                                    child: Column(
                                      children: [
                                        EasyStepper(
                                          enableStepTapping: false,
                                          activeStep: activeStep,
                                          lineStyle: const LineStyle(
                                            lineLength: 50,
                                            lineSpace: 3,
                                            lineType: LineType.dashed,
                                            lineThickness: 1,
                                            defaultLineColor: AppColors.grayForte,
                                            finishedLineColor: AppColors.orange,
                                          ),
                                          internalPadding: 0,
                                          showLoadingAnimation: false,
                                          stepRadius: 10,
                                          borderThickness: 2,
                                          activeStepIconColor: Colors.white,
                                          activeStepBackgroundColor: AppColors.orange,
                                          activeStepBorderColor: AppColors.orange,
                                          finishedStepBorderColor: AppColors.orange,
                                          finishedStepIconColor: Colors.white,
                                          finishedStepBackgroundColor: AppColors.orange,
                                          unreachedStepBorderColor: AppColors.grayForte,
                                          steps: List.generate(
                                            5,
                                                (_) => const EasyStep(
                                              activeIcon: Icon(Icons.circle),
                                              finishIcon: Icon(Icons.check),
                                              icon: Icon(null),
                                            ),
                                          ),
                                          onStepReached: (index) => setState(() => activeStep = index),
                                        ),
                                        const SizedBox(height: 20),
                                        pages[activeStep],
                                        const SizedBox(height: 40),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );;},
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );

  }

  Future<dynamic> _buildLoseDataAlertDialog(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          Strings.loseDataAlert,
          style: TextStyle(fontSize: 18, color: AppColors.grayForte),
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
              context.go('/onboarding/false');
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.orange,
            ),
            child: const Text(Strings.exit),
          ),
        ],
      ),
    );
  }

  Widget _buildPage1() {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SingleChildScrollView(
          child: Column(
            children: [
              const CustomTextMedium(
                text: Strings.studiesLevelQuestion,
                //color: AppColors.grayForte,
                fontSize: 24,
              ),
              const SizedBox(height: 20),
              _buildStudiesLevelButton(),
            ],
          ),
        ),
        const SizedBox(height: 20),
        CustomButton(
          text: Strings.nextStep,
          onTap: () {
            if (ref.read(aboutMeNotifierProvider.notifier).educationalLevelIsEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(Strings.studiesLevelError),),
              );
            } else {
              setState(() {
                activeStep++;
              });
            }
          },
          color: Colors.white,
        ),

      ],
    );
  }

  Widget _buildPage2() {
    final double screenWidth = MediaQuery.of(context).size.width;
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    if (notifier.lastEducation == null) {
      notifier.setLastEducation(_user.lastEducation ?? "");
    }

    //textController = TextEditingController(text: notifier.lastEducation);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SingleChildScrollView(
          child: Column(
            children: [
              const CustomTextMedium(
                text: Strings.lastEducationQuestion,
                fontSize: 24,
              ),
              const SizedBox(height: 20),
              CustomRoundedContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 4.0),
                  width: screenWidth * 0.9,
                  child: TextFormField(
                    controller: textController,
                    decoration: const InputDecoration(
                      hintText: Strings.yourAnswerHint,
                      hintStyle: TextStyle(color: AppColors.grayLight),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.grayForte
                    ),
                  )
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        CustomButton(
          text: Strings.nextStep,
          onTap: () {
            if (textController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(Strings.lastEducationError),),
              );
            } else {
              setState(() {
                notifier.setLastEducation(textController.text);
                activeStep++;
              });
            }
          },
          color: Colors.white,
        ),
      ],
    );
  }

  Widget _buildPage3() {
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    if (notifier.disability == null) {
      notifier.setDisability(_user.disability ?? "");
    }

    if (notifier.checkDisability == null) {
      notifier.setCheckDisability(_user.checkDisability ?? false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const CustomTextMedium(
                text: Strings.recognizeDisabilityQuestion,
                fontSize: 24,
              ),
              const SizedBox(height: 20),
              FormField<String>(
                initialValue: notifier.disability,
                builder: (FormFieldState<String> state) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildRoundedButton(Strings.yes, state),
                      const SizedBox(height: 20),
                      if (state.value == Strings.yes)
                        SizedBox(
                          width: 400,
                          child: Row(
                            children: [
                              Checkbox(
                                  activeColor: AppColors.orange,
                                  side: const BorderSide(color: AppColors.grayForte),
                                  value: notifier.checkDisability,
                                  onChanged: (value) => setState(() {
                                    notifier.setCheckDisability(value?? false);
                                  })),
                              const SizedBox(width: 16),
                              const Expanded(child: Text(
                                Strings.disabilityCheckText,
                                style: TextStyle(color: AppColors.grayForte),
                              )),
                            ],
                          ),
                        ),
                      if (state.value == Strings.yes)
                        const SizedBox(height: 40),
                      _buildRoundedButton(Strings.no, state),
                      const SizedBox(height: 20),
                      _buildRoundedButton(Strings.dontWantToAnswer, state),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        CustomButton(
          text: Strings.nextStep,
          onTap: () {
            if (notifier.disabilityIsEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(Strings.selectOptionError),),
              );
            } else {
              setState(() {
                activeStep++;
              });
            }
          },
          color: Colors.white,
        ),
      ],
    );
  }

  Widget _buildPage4() {
    final opportunities = ref.watch(opportunitiesNotifierProvider);
    final notifier = ref.watch(opportunitiesNotifierProvider.notifier);

    return opportunities.when(
        data: (opportunities) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const CustomTextMedium(
                      text: Strings.opportunitiesQuestion,
                      fontSize: 24,
                    ),
                    const SizedBox(height: 20),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: opportunities.map((o) => Column(
                        children: [
                          _buildSelectableButton(
                              text: o.name,
                              isSelected: o.isSelected,
                              onTap: () {
                                notifier.selectOpportunity(o);
                              }),
                          const SizedBox(height: 20),
                        ],
                      )).toList(),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: Strings.nextStep,
                onTap: () {
                  if (opportunities.where((o) => o.isSelected).isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(Strings.selectMultiOptionError),),
                    );
                  } else {
                    setState(() {
                      activeStep++;
                    });
                  }
                },
                color: Colors.white,
              ),
            ],
          );
        },
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );
  }

  Widget _buildPage5() {
    final aboutMeNotifier = ref.watch(aboutMeNotifierProvider.notifier);
    if (aboutMeNotifier.moveOutside == null) {
      aboutMeNotifier.setMoveOutside(_user.moveOutside ?? "");
    }

    final communities = ref.watch(communitiesNotifierProvider);
    final communitiesNotifier = ref.watch(communitiesNotifierProvider.notifier);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const CustomTextMedium(
            text: Strings.moveOutsideQuestion,
            fontSize: 24,
          ),
          const SizedBox(height: 20),
          FormField<String>(
            initialValue: aboutMeNotifier.moveOutside,
            onSaved: (value) {
              aboutMeNotifier.setMoveOutside(value!);
            },
            builder: (FormFieldState<String> state) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildRadioRow(Strings.yesAdjacent, state),
                  const SizedBox(height: 20),
                  _buildRadioRow(Strings.yesEverywhere, state),
                  const SizedBox(height: 20),
                  if (state.value == Strings.yesEverywhere)
                    communities.when(
                      data: (communities) {
                        return SizedBox(
                          width: 320.0,
                          child: Column(
                            children: [
                              CustomRoundedContainer(
                                padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 4.0),
                                child: Row(
                                  children: [
                                    const Icon(Icons.search, color: AppColors.grayForte),
                                    const SizedBox(width: 10.0),
                                    Expanded(
                                      child: AutoCompleteTextField<Community>(
                                        key: _communityKey,
                                        decoration: const InputDecoration(
                                          hintText: Strings.writeLocation,
                                          hintStyle: TextStyle(color: AppColors.grayLight),
                                          border: InputBorder.none,
                                        ),
                                        controller: _communityController,
                                        suggestions: communities.where((c) => !c.isSelected).toList(),
                                        clearOnSubmit: true,
                                        textSubmitted: (communityName) => setState(() {
                                          if (communityName != "") {
                                            communitiesNotifier.selectCommunity(Community(id: "", name: communityName));
                                          }
                                        }),
                                        itemSubmitted: (Community community) =>
                                            communitiesNotifier.selectCommunity(community),
                                        itemBuilder: (BuildContext context, Community community) {
                                          return Padding(
                                            padding: const EdgeInsets.all(8.0),
                                            child: Text(
                                              community.name,
                                              style: const TextStyle(color: AppColors.grayForte),
                                            ),
                                          );
                                        },
                                        itemSorter: (Community a, Community b) => a.name.compareTo(b.name),
                                        itemFilter: (Community community, String query) =>
                                            community.name.toLowerCase().contains(query.toLowerCase()),
                                      ),
                                    ),
                                    const SizedBox(width: 10.0),
                                    InkWell(
                                        onTap: () => setState(() {
                                        _communityController.clear();
                                      }),
                                      child: const Icon(Icons.close, color: AppColors.grayForte),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              Column(
                                children: communities
                                    .where((c) => c.isSelected)
                                    .map(
                                      (c) => Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Row(
                                      children: [
                                        Text(
                                          c.name,
                                          style: const TextStyle(color: AppColors.grayForte),
                                        ),
                                        const SizedBox(width: 20),
                                        InkWell(
                                          onTap: () => setState(() {
                                            communitiesNotifier.unselectCommunity(c);
                                          }),
                                          child: const Icon(
                                            Icons.delete_outline_outlined,
                                            color: AppColors.grayForte,
                                            size: 20.0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                    .toList(),
                              ),
                              const SizedBox(height: 20),
                            ],
                          ),
                        );
                      },
                      loading: () => const CircularProgressIndicator(),
                      error: (err, stack) => Text('Error: $err'),
                    ),
                  _buildRadioRow(Strings.no, state),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: Strings.nextStep,
            onTap: () {
              if (aboutMeNotifier.moveOutsideIsEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(Strings.selectOptionError)),
                );
              } else {
                final updatedUser = _user.copyWith(
                  educationalLevel:
                  ref.read(aboutMeNotifierProvider.notifier).currentEducationalLevel?.id,
                  lastEducation: aboutMeNotifier.lastEducation,
                  disability: aboutMeNotifier.disability,
                  checkDisability: aboutMeNotifier.checkDisability,
                  opportunities: ref
                      .read(opportunitiesNotifierProvider.notifier)
                      .getOpportunities()
                      .where((o) => o.isSelected)
                      .map((o) => o.id)
                      .toList(),
                  moveOutside: aboutMeNotifier.moveOutside,
                  communitiesToMove: ref
                      .read(communitiesNotifierProvider.notifier)
                      .getCommunities()
                      .where((c) => c.isSelected)
                      .map((c) => c.id)
                      .toList(),
                );
                ref.read(createUserScreenControllerProvider.notifier).updateUser(updatedUser);

                context.go('/finishAboutMe');
              }
            },
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildStudiesLevelButton() {
    final double screenWidth = MediaQuery.of(context).size.width;
    final educationalLevels = ref.watch(aboutMeNotifierProvider);
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    return educationalLevels.when(
        data: (educationalLevels) {

          if (notifier.currentEducationalLevel == null && _user.educationalLevel!.isNotEmpty) {
            notifier.selectEducationalLevel(educationalLevels.firstWhere((el)=> el.id == _user.educationalLevel));
          }

          return Container(
            width: screenWidth * 0.9,
            decoration: BoxDecoration(
              color: /*notifier.currentEducationalLevel != null? AppColors.orangeLight : */Colors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: notifier.currentEducationalLevel != null? AppColors.orange : AppColors.grayForte),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      _isStudiesLevelExpanded = !_isStudiesLevelExpanded;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      children: [
                        const SizedBox(width: 32),
                        Expanded(
                          child: Text(
                            notifier.currentEducationalLevel?.name?? Strings.selectLevel,
                            textAlign: TextAlign.start,
                            style: TextStyle(
                              fontSize: 16,
                              color: notifier.currentEducationalLevel != null? AppColors.orange : AppColors.grayForte,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 16.0),
                          child: Icon(
                            _isStudiesLevelExpanded ? Icons.arrow_drop_up : Icons.arrow_drop_down ,
                            color: AppColors.grayForte,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _isStudiesLevelExpanded ? Center(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(left: 32, right: 32, bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: educationalLevels.map((e) => GestureDetector(
                          onTap: () {
                            notifier.selectEducationalLevel(e);
                            setState(() {
                              _isStudiesLevelExpanded = !_isStudiesLevelExpanded;
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: CustomTextSmall(text: e.name),
                          )
                      )).toList()
                    ),
                  ),
                ) : Container(),
              ],
            ),
        );},
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );
  }

  Widget _buildRoundedButton(String text, FormFieldState<String> state) {
    final isSelected = state.value == text;
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    return GestureDetector(
      onTap: () {
        state.didChange(text);
        notifier.setDisability(text);
        if (text != Strings.yes) {
          notifier.setCheckDisability(false);
        }
      },
      child: CustomRoundedContainer(
        borderColor: isSelected ? AppColors.orange : AppColors.grayForte,
        backgroundColor: isSelected ? AppColors.orangeLight : Colors.white,
        child: Padding(
          padding: text == Strings.yes || text == Strings.no? const EdgeInsets.symmetric(horizontal: 32.0): EdgeInsets.zero,
          child: Text(
            text,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 16,
              color: isSelected ? AppColors.orange : AppColors.grayForte,
            ),
          ),
        ),
      ),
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

  Widget _buildRadioRow(String text, FormFieldState<String> state) {
    final isSelected = state.value == text;
    final notifier = ref.watch(aboutMeNotifierProvider.notifier);

    return SizedBox(
      width: 320,
      child: Row(
        children: [
          Radio(
            value: text,
            groupValue: state.value,
            activeColor: AppColors.orange,
            onChanged: (_){
              state.didChange(text);
              notifier.setMoveOutside(text);
            },
          ),
          const SizedBox(width: 20,),
          Text(
            text,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 16,
              color: isSelected ? AppColors.orange : AppColors.grayForte,
            ),
          ),
        ],
      ),
    );
  }
}
