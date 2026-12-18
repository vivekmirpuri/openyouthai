import 'package:app/ui/components/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../constants/strings.dart';
import '../../data/auth_repository.dart';
import '../../env/flavor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FinishContactInsidePage extends ConsumerStatefulWidget {
  const FinishContactInsidePage({Key? key}) : super(key: key);

  @override
  ConsumerState<FinishContactInsidePage> createState() => _FinishContactInsidePageState();
}

class _FinishContactInsidePageState extends ConsumerState<FinishContactInsidePage> {

  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(seconds: 5), () async {
      if (mounted) context.go('/profile');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Container(color: Colors.white)),
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(height: 60, width: 60, child: Image(image: AssetImage('assets/icon_check.png'))),
                  SizedBox(height: 20),
                  CustomTextTitle(text: Strings.contactInsideSentTitle),
                  SizedBox(height: 10),
                  CustomTextSubTitle(text: Strings.contactInsideSentSubTitle),
                ],
              ),
            ),
          ),
          SafeArea(
            child: InkWell(
              onTap: () => context.go('/profile'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      height: 40, width: 100,
                      child: getFlavor().name == 'dev'
                          ? Image.asset('assets/dev/logo_youthai_header.png', height: 40)
                          : Image.asset('assets/prod/logo_youthai_header.png', height: 40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
