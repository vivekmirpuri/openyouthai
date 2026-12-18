import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/env/flavor.dart';
import 'package:flutter/material.dart';

class WelcomeDialog extends StatefulWidget {
  const WelcomeDialog({
    Key? key,
    required this.role,
    required this.onDismiss,
    required this.onDoNotShowAgain,
  }) : super(key: key);

  final String role;
  final VoidCallback onDismiss;
  final ValueChanged<bool> onDoNotShowAgain;

  @override
  State<WelcomeDialog> createState() => _WelcomeDialogState();
}

class _WelcomeDialogState extends State<WelcomeDialog> {
  bool _doNotShowAgain = false;

  @override
  Widget build(BuildContext context) {
    final isJoven = widget.role == 'Joven';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: const Color(0xFFEAF8FF), // Light blue background
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [ 
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        Image.asset('assets/image_home.png', height: 120), // Adjust height as needed
                        const SizedBox(height: 20),
                    
                        if (isJoven) ...[
                          const Text(
                            Strings.welcomeDialogJovenTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                          ),
                          const SizedBox(height: 16),
                          RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                              children: [
                                TextSpan(text: Strings.welcomeDialogJovenSubtitle1Part1),
                                TextSpan(
                                  text: Strings.welcomeDialogJovenSubtitle1Part2,
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                TextSpan(text: Strings.welcomeDialogJovenSubtitle1Part3),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                              children: [
                                TextSpan(text: Strings.welcomeDialogJovenSubtitle2Part1),
                                TextSpan(
                                  text: Strings.welcomeDialogJovenSubtitle2Part2,
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                TextSpan(
                                  text: Strings.welcomeDialogJovenSubtitle2Part3,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            Strings.welcomeDialogJovenSubtitle3,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                          ),
                        ] else ...[
                          const Text(
                            Strings.welcomeDialogOrientatorTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            Strings.welcomeDialogOrientatorSubtitle1,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            Strings.welcomeDialogOrientatorSubtitle2,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.grayForte, fontSize: 16),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _doNotShowAgain,
                      onChanged: (value) {
                        setState(() {
                          _doNotShowAgain = value ?? false;
                        });
                        widget.onDoNotShowAgain(_doNotShowAgain);
                      },
                      activeColor: AppColors.orange,
                    ),
                    const Text(
                      Strings.welcomeDialogDoNotShowAgain,
                      style: TextStyle(color: AppColors.grayLight, fontSize: 14),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            top: 8,
            child: IconButton(
              icon: const Icon(Icons.close, color: AppColors.grayLight),
              onPressed: widget.onDismiss,
            ),
          ),
        ],
      ),
    );
  }
}
