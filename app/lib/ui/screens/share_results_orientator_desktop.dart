import 'dart:io';

import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/user_vocacional_cards_notifiers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../domain/user.dart';
import '../../domain/vocacionalCategory.dart';
import 'package:dots_indicator/dots_indicator.dart';

import 'dart:html' as html;
import 'dart:ui' as ui;
import 'dart:typed_data';

import '../components/custom_rounded_container.dart';
import 'chat_screen_controller.dart';


class ShareResultsOrientatorDesktopPage extends ConsumerWidget {
  final String studentId;
  static final GlobalKey _dialogKey = GlobalKey();
  const ShareResultsOrientatorDesktopPage({super.key, required this.studentId});

  

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(userVocacionalCardsNotifierProvider(uid: studentId));
    final notifier = ref.read(userVocacionalCardsNotifierProvider(uid: studentId).notifier);
    final userInterests = notifier.interests;
    final userIdentifications = notifier.identifications;
    final educationLevels = notifier.educationLevels;
    final opportunities = notifier.opportunities;


    return userState.when(
      data: (user) {
        return Scaffold(
          backgroundColor: Colors.white,
          body: Stack(
            children: [
              Positioned.fill(
                child: Container(
                ),
              ),
              SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        color: Colors.white,
                        child: const Text(
                          Strings.results,
                          style: TextStyle(
                            fontSize: 24,
                            fontStyle: FontStyle.normal,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        color: Colors.white,
                        child: Text(
                          '${user.name} ${user.surnames}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontStyle: FontStyle.normal,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      (user.vocacionalCategories != null && user.vocacionalCategories!.isNotEmpty) ? Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                        ),
                        padding: const EdgeInsets.all(16),
                        child: RadialBarChartVocacionalResults(
                          categories: user.vocacionalCategories,
                        ),
                      ) : Container(),
                      (userInterests != null && userInterests.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: Colors.white,
                        child: const Text(
                          Strings.interestsArea,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontStyle: FontStyle.normal,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
                        ),
                      ) : Container(),
                      (userInterests != null && userInterests.isNotEmpty) ? Container(height: 20, color: Colors.white) : Container(),
                      (userInterests != null && userInterests.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 15,
                            runSpacing: 15,
                            children: userInterests.map((interest) =>
                                _buildNotSelectableButton(
                                    text: interest.name,),
                            ).toList(),),
                        ),
                      ) : Container(),
                      Container(height: 20, color: Colors.white),
                      (userIdentifications != null && userIdentifications.isNotEmpty) 
                        ? Container( 
                          color: AppColors.yellow,
                          child: Column(
                            children: [
                              Container(height: 20, color: AppColors.yellow),
                              Container(
                                width: double.infinity,
                                color: AppColors.yellow,
                                child: const Text(
                                  Strings.identicationsTraits,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontStyle: FontStyle.normal,
                                    decoration: TextDecoration.none,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                              Container(height: 20, color: AppColors.yellow),
                              Container(
                                width: double.infinity,
                                color: AppColors.yellow,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 15,
                                    runSpacing: 15,
                                    children: userIdentifications.map((identification) =>
                                        _buildNotSelectableButton(
                                            text: identification.name,),
                                    ).toList(),),
                                ),
                              ),
                              Container(height: 20, color: AppColors.yellow)
                            ],
                          ),
                        ) 
                        : Container(),

                      Container(height: 20, color: Colors.white),

                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty
                      || user.lastEducation != null && user.lastEducation!.isNotEmpty
                      || user.opportunities != null && user.opportunities!.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: Colors.white,
                        child: const Text(
                          Strings.moreAboutMe,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontStyle: FontStyle.normal,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                            color: AppColors.grayForte,
                          ),
                        ),
                      ) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty
                          || user.lastEducation != null && user.lastEducation!.isNotEmpty
                          || user.opportunities != null && user.opportunities!.isNotEmpty) ?
                      Container(height: 20, color: Colors.white) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Container(
                            width: double.infinity,
                            color: Colors.white,
                            child: const Text(
                              Strings.studyLevelActual,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                backgroundColor: Colors.white,
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                              ),
                            )),
                        ),
                      ) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) ?
                      Container(color: Colors.white, child: const SizedBox(height: 10)) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Consumer(builder: (context, ref, _) {
                            final educationLevel = educationLevels![0].name;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: AppColors.grayForte,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: TextFormField(
                                enabled: false,
                                autofocus: false,
                                controller: TextEditingController(text: educationLevel)
                                  ..selection =
                                  TextSelection.collapsed(offset: educationLevel.length ?? 0),
                                keyboardType: TextInputType.name,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(vertical: 16),
                                  border: InputBorder.none,
                                  hintText: Strings.role,
                                  hintStyle: TextStyle(color: AppColors.grayLight),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                                style: const TextStyle(
                                  color: AppColors.grayLight,
                                ),
                              ),

                            );
                          }),
                        ),
                      ) : Container(),
                      (user.lastEducation != null && user.lastEducation!.isNotEmpty) ?
                      Container(
                          width: double.infinity,
                          color: Colors.white,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              Strings.lastEducation,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                backgroundColor: Colors.white,
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                              ),
                            ),
                          )) : Container(),
                      (user.lastEducation != null && user.lastEducation!.isNotEmpty) ? Container(color: Colors.white, child: const SizedBox(height: 10)) : Container(),
                      (user.lastEducation != null && user.lastEducation!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Consumer(builder: (context, ref, _) {
                            final role = user.lastEducation;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: AppColors.grayForte,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: TextFormField(
                                enabled: false,
                                autofocus: false,
                                controller: TextEditingController(text: role)
                                  ..selection =
                                  TextSelection.collapsed(offset: role?.length ?? 0),
                                keyboardType: TextInputType.name,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(vertical: 16),
                                  border: InputBorder.none,
                                  hintText: Strings.role,
                                  hintStyle: TextStyle(color: AppColors.grayLight),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                                style: const TextStyle(
                                  color: AppColors.grayLight,
                                ),
                              ),

                            );
                          }),
                        ),
                      ) : Container(),
                      (user.opportunities != null && user.opportunities!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Container(
                            width: double.infinity,
                            color: Colors.white,
                            child: const Text(
                              Strings.moreInterest,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                              ),
                            ),
                          ),
                        ),
                      ) : Container(),
                      (opportunities != null && opportunities.isNotEmpty) ? Container(height: 20, color: Colors.white) : Container(),
                      (opportunities != null && opportunities.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Container(
                            width: double.infinity,
                            color: Colors.white,
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 15,
                              runSpacing: 15,
                              children: opportunities.map((opportunity) =>
                                  _buildNotSelectableButton(
                                    text: opportunity.name,),
                              ).toList(),),
                          ),
                        ),
                      ) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Container(height: 20, color: Colors.white) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Container(
                            width: double.infinity,
                            color: Colors.white,
                            child: const Text(
                              Strings.acceptTransfer,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                              ),
                            ),
                          ),
                        ),
                      ) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Container(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          child: _buildRadioRow(user.moveOutside!),
                        ),
                      ) : Container(),
                    ],
                  ),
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
      //TODO handle user not found
      error: (error, _) => Scaffold(
        body: Center(
          child: Text('Error: $error'),
        ),
      ),
    );
  }

}



Widget _buildRadioRow(String text) {
  return Container(
    color: Colors.white,
    child: Row(
      children: [
        Radio(
          value: text,
          groupValue: text,
          activeColor: AppColors.orange,
          onChanged: (_) {

          },
        ),
        const SizedBox(width: 20),
        Text(
          text,
          textAlign: TextAlign.start,
          style: const TextStyle(
            fontSize: 16,
            color: Colors.grey,
          ),
        ),
      ],
    ),
  );
}

Widget _buildNotSelectableButton({
  required String text,
}) {
  return GestureDetector(
    child: CustomRoundedContainer(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      borderColor: AppColors.orange ,
      backgroundColor: AppColors.orangeLight,
      child: Text(
        text,
        textAlign: TextAlign.start,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.orange,
        ),
      ),
    ),
  );
}


class RadialBarChartVocacionalResults extends StatefulWidget {
  final List<VocacionalCategory>? categories;
  const RadialBarChartVocacionalResults({Key? key, required this.categories})
      : super(key: key);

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

  Widget _buildShareWidget() {
    return Container(
      width: 400,
      height: 400,
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 400,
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
                        fontSize: 10,
                        color: AppColors.black,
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

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 300,
              child: SfCircularChart(
                title: const ChartTitle(
                  text: Strings.matchProfesional,
                  textStyle: TextStyle(
                    color: AppColors.grayForte,
                    height: 1.3,
                    fontSize: 16,
                  ),
                ),
                backgroundColor: Colors.white,
                legend: const Legend(
                  toggleSeriesVisibility: true,
                  isVisible: false,
                  position: LegendPosition.bottom,
                  overflowMode: LegendItemOverflowMode.wrap,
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
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.4,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: widget.categories!.length,
                    itemBuilder: (context, index) {
                      final category = widget.categories![index];
                      return GestureDetector(
                        onTap: () {
                          _showCategoryDialog(context, index);
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(
                              left: 24.0, top: 8.0, bottom: 8.0),
                          child: Row(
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
                                  fontSize: 10,
                                  color: AppColors.black,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
                width: MediaQuery.of(context).size.width * 0.5,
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
  Color _hexToColor(String hexColor) {
    hexColor = hexColor.replaceAll("#", "");
    if (hexColor.length == 6) {
      hexColor = "FF$hexColor";
    }
    return Color(int.parse(hexColor, radix: 16));
  }
}