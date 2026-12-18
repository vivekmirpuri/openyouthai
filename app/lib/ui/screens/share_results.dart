import 'package:app/ui/components/user_vocacional_cards_notifiers.dart';
import 'package:app/ui/screens/share_with_orientators_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../domain/user.dart';
import '../../domain/vocacionalCategory.dart';
import 'package:dots_indicator/dots_indicator.dart';

import 'dart:html' as html;

import '../components/custom_rounded_container.dart';


class ShareResultsPage extends ConsumerWidget {
  final String previousData;
  static final GlobalKey _dialogKey = GlobalKey();
  const ShareResultsPage({Key? key, required this.previousData}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(userVocacionalCardsNotifierProvider());
    final notifier = ref.read(userVocacionalCardsNotifierProvider().notifier);
    final userInterests = notifier.interests;
    final userIdentifications = notifier.identifications;
    final educationLevels = notifier.educationLevels;
    final opportunities = notifier.opportunities;
    return userState.when(
      data: (user) {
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
                        AppColors.backgroundChat,
                        AppColors.backgroundChat,
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 32),
                      Container(
                        decoration: const BoxDecoration(
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(32),
                            topRight: Radius.circular(32),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              AppColors.blueForte,
                              AppColors.blueLight,
                            ],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16.0, vertical: 8.0),
                          child: Container(
                            decoration: const BoxDecoration(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Row(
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
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const Expanded(
                                      child: Text(
                                        Strings.downloadAndShareYourResults,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 40,
                                      width: 40,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                GestureDetector(
                                  onTap: () {
                                    _showQRDialog(context, user);
                                  },
                                  child: Image.asset(
                                    'assets/icon_qr.png',
                                    height: 100,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          )


                        ),
                      ),
                      Container(height: 20, color: AppColors.backgroundChat),
                      Container(
                        width: double.infinity,
                        color: AppColors.backgroundChat,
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
                        color: AppColors.backgroundChat,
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
                          color: AppColors.backgroundChat,
                        ),
                        padding: const EdgeInsets.all(16),
                        child: RadialBarChartVocacionalResults(
                          categories: user.vocacionalCategories,
                          previousData: previousData,
                        ),
                      ) : Container(),
                      (userInterests != null && userInterests.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: AppColors.backgroundChat,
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
                      (userInterests != null && userInterests.isNotEmpty) ? Container(height: 20, color: AppColors.backgroundChat) : Container(),
                      (userInterests != null && userInterests.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: AppColors.backgroundChat,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0,),
                          child: Center(
                            child: Wrap(
                              alignment: WrapAlignment.start,
                              spacing: 15,
                              runSpacing: 15,
                              children: userInterests.map((interest) =>
                                  _buildNotSelectableButton(
                                      text: interest.name,),
                              ).toList(),),
                          ),
                        ),
                      ) : Container(),
                      Container(height: 20, color: AppColors.backgroundChat),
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

                      //Container(height: 20, color: AppColors.backgroundChat),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty
                      || user.lastEducation != null && user.lastEducation!.isNotEmpty
                      || user.opportunities != null && user.opportunities!.isNotEmpty) ? Container(
                        width: double.infinity,
                        color: AppColors.backgroundChat,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 20),
                          child: Text(
                            Strings.moreAboutMe,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.grayForte,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty
                          || user.lastEducation != null && user.lastEducation!.isNotEmpty
                          || user.opportunities != null && user.opportunities!.isNotEmpty) ?
                      Container(height: 20, color: AppColors.backgroundChat) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) ?
                      Container(
                        color: AppColors.backgroundChat,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Container(
                            width: double.infinity,
                            color: AppColors.backgroundChat,
                            child: const Text(
                              Strings.studyLevelActual,
                              textAlign: TextAlign.left,
                              style: TextStyle(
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
                      Container(color: AppColors.backgroundChat, height: 10) : Container(),
                      (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) ?
                      Container(
                        color: AppColors.backgroundChat,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Consumer(builder: (context, ref, _) {
                            final educationLevel = educationLevels![0].name;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundChat,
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
                          color: AppColors.backgroundChat,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              Strings.lastEducation,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                              ),
                            ),
                          )) : Container(),
                      (user.lastEducation != null && user.lastEducation!.isNotEmpty) ?
                        Container(color: AppColors.backgroundChat, height: 10) : Container(),
                      (user.lastEducation != null && user.lastEducation!.isNotEmpty) ?
                      Container(
                        color: AppColors.backgroundChat,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Consumer(builder: (context, ref, _) {
                            final role = user.lastEducation;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundChat,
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
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          width: double.infinity,
                          color: AppColors.backgroundChat,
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
                      ) : Container(),
                      (opportunities != null && opportunities.isNotEmpty) ? Container(height: 20, color: AppColors.backgroundChat) : Container(),
                      (opportunities != null && opportunities.isNotEmpty) ?
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          width: double.infinity,
                          color: AppColors.backgroundChat,
                          child: Wrap(
                            alignment: WrapAlignment.start,
                            spacing: 15,
                            runSpacing: 15,
                            children: opportunities.map((opportunity) =>
                                _buildNotSelectableButton(
                                  text: opportunity.name,),
                            ).toList(),),
                        ),
                      ) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Container(height: 20, color: AppColors.backgroundChat) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          width: double.infinity,
                          color: AppColors.backgroundChat,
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
                      ) : Container(),
                      (user.moveOutside != null && user.moveOutside!.isNotEmpty) ?
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        child: _buildRadioRow(user.moveOutside!),
                      ) : Container(),
                      Container(height: 20, color: AppColors.backgroundChat),
                      Container(
                        decoration: const BoxDecoration(
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(0),
                            bottomRight: Radius.circular(0),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              AppColors.blueForte,
                              AppColors.blueLight,
                            ],
                          ),
                        ),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16.0, vertical: 8.0),
                            child: Container(
                              decoration: const BoxDecoration(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          Strings.downloadAndShareYourResults,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      const SizedBox(
                                        height: 40,
                                        width: 40,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  GestureDetector(
                                    onTap: () {
                                      _showQRDialog(context, user);
                                    },
                                    child: Image.asset(
                                      'assets/icon_qr.png',
                                      height: 100,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                            )


                        ),
                      ),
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
      error: (error, _) => Scaffold(
        body: Center(
          child: Text('Error: $error'),
        ),
      ),
    );
  }

  Future<void> _captureAndDownloadQR() async {
    try {
      RenderRepaintBoundary boundary = _dialogKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final blob = html.Blob([pngBytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);

      final anchor = html.AnchorElement(href: url)
        ..setAttribute("download", "qr_resultado.png")
        ..click();

      html.Url.revokeObjectUrl(url);
      const SnackBar(content: Text(Strings.imageSaved));
    } catch (e) {
      SnackBar(content: Text(Strings.imageSavedError + e.toString()));
    }
  }

  void _showQRDialog(BuildContext context, User user) {
    bool showShareView = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(24.0),
              child: RepaintBoundary(
                key: _dialogKey,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(
                      color: AppColors.orange,
                      width: 2.0,
                    ),
                  ),
                  height: 550,
                  width: MediaQuery.of(context).size.width * 0.8,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: KeyedSubtree(
                      key: ValueKey(showShareView),
                      child: showShareView ? ShareWithOrientatorsView(
                        user: user,
                        onBack: () => setState(() => showShareView = false),
                        isMobile: true,
                      ) : Column(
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
                            child: Column(
                              children: [
                                const Text(
                                  Strings.results,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.black,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  '${user.name} ${user.surnames}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.black,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (user.vocacionalCards != null && user.vocacionalCards!.isNotEmpty)
                                  const Text(
                                    Strings.matchProfesional,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.grayForte,
                                    ),
                                  ),
                                if (user.interests != null && user.interests!.isNotEmpty)
                                  const Text(
                                    Strings.moreAboutMe,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.grayForte,
                                      fontSize: 20,
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 20.0),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(16.0),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16.0),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Colors.black12,
                                            blurRadius: 10,
                                            offset: Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Image.network(
                                        user.qrImage ?? '',
                                        height: 240,
                                      ),
                                    ),
                                  ),
                                ),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  children: [
                                    Text(
                                      '${Strings.idCode}: ${user.idHash}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.grayForte,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: user.idHash));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text(Strings.copyCode)),
                                        );
                                      },
                                      child: const Icon(
                                        Icons.copy,
                                        size: 18,
                                        color: AppColors.grayForte,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () async {
                                        await _captureAndDownloadQR();
                                      },
                                      child: const Icon(
                                        Icons.download,
                                        size: 18,
                                        color: AppColors.grayForte,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () async {
                                        setState(() => showShareView = true);
                                      },
                                      child: const Icon(
                                        Icons.share,
                                        size: 18,
                                        color: AppColors.grayForte,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}



Widget _buildRadioRow(String text) {
  return Row(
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
  final String previousData;
  const RadialBarChartVocacionalResults({Key? key, required this.categories, required this.previousData})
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
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: EdgeInsets.only(left: MediaQuery.of(context).size.width * 0.2),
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
                backgroundColor: AppColors.backgroundChat,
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
                SizedBox(width: MediaQuery.of(context).size.width * 0.2),
                Expanded(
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
                          padding: const EdgeInsets.only(left: 24.0, top: 8.0, bottom: 8.0),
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
                width: MediaQuery.of(context).size.width * 0.8,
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