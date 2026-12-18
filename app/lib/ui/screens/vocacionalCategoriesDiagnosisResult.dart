import 'package:app/ui/components/user_vocacional_cards_notifiers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:universal_html/html.dart' as html;
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import '../components/custom_button.dart';

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import '../../domain/vocacionalCategory.dart';
import 'package:dots_indicator/dots_indicator.dart';


class VocacionalCategoriesDiagnosisResultPage extends ConsumerWidget {
  final String previousData;
  const VocacionalCategoriesDiagnosisResultPage({Key? key, required this.previousData}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(userVocacionalCardsNotifierProvider());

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
                        Colors.white,
                        Colors.white,
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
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
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 8.0),
                        child: Row(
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
                            const Expanded(
                              child: Text(
                                Strings.vocacionalResult,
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
                            const SizedBox(width: 40),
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
                        child: RadialBarChartVocacionalResults(
                          categories: user.vocacionalCategories,
                          previousData: previousData,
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
  const RadialBarChartVocacionalResults({Key? key, required this.categories, required this.previousData})
      : super(key: key);

  @override
  State<RadialBarChartVocacionalResults> createState() => _RadialBarChartVocacionalResultsState();
}

class _RadialBarChartVocacionalResultsState extends State<RadialBarChartVocacionalResults> {
  final GlobalKey _shareKey = GlobalKey();
  ui.Image? _cachedImage;  // Añadir cache para la imagen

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
      width: 400,  // Reducido de 500 a 400
      height: 400, // Reducido de 500 a 400
      color: Colors.white,
      padding: const EdgeInsets.all(16), // Reducido de 20 a 16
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

    return Stack(
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SfCircularChart(
                title: const ChartTitle(
                  text: Strings.vocacionalResultDescription,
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
                                  fontSize: 14,
                                  color: AppColors.grayForte,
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
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.4,
                  child: Wrap(
                    spacing: 16.0,
                    alignment: WrapAlignment.center,
                    children: icons.asMap().entries.map((entry) {
                      return GestureDetector(
                        onTap: () {
                          print(entry.value);
                          if (entry.value == 'assets/icon_share_voc.png') {
                            _captureAndShareWidget();
                          } else if (entry.value == 'assets/icon_download_voc.png') {
                            _captureAndDownloadWidget();
                          }
                        },
                        child: Image.asset(
                          entry.value,
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            widget.previousData == 'false' ? CustomButton(
              text: Strings.continueDiagnosis,
              onTap: () {
                context.go('/interests');
              },
              color: Colors.white,
            ) :  Column(
              children: [
                SizedBox(
                  width: 340,
                  child: CustomButton(
                    text: Strings.goToCustomizedChat,
                    onTap: () => context.go('/chat/newFromVocacionalDiagnosis'),
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 340,
                  child: CustomButtonTwo(
                    text: Strings.repeatDiagnosis,
                    onTap: () => context.go('/vocacionalDiagnosis'),
                    color: AppColors.orange,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ),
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