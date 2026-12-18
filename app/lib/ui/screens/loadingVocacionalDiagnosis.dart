import 'package:app/constants/colors.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:loading_indicator/loading_indicator.dart';
import '../../constants/strings.dart';

class LoadingVocacionalDiagnosisPage extends StatefulWidget {
  const LoadingVocacionalDiagnosisPage({Key? key}) : super(key: key);

  @override
  State<LoadingVocacionalDiagnosisPage> createState() => _LoadingVocacionalDiagnosisPageState();
}

class _LoadingVocacionalDiagnosisPageState extends State<LoadingVocacionalDiagnosisPage> {

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 6), () {
      context.go('/vocacionalCategoriesDiagnosisResults/false');
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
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