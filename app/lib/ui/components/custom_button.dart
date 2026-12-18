import 'package:avatar_better_pro/avatar_better_pro.dart';
import 'package:flutter/material.dart';

import '../../constants/colors.dart';
import '../../constants/strings.dart';
import 'custom_text.dart';

class CustomButtonWithImage extends StatelessWidget {
  final String text;
  final double fontSize;
  final String imageAssetPath;
  final VoidCallback onTap;
  final Color color;
  final Color backgroundColor;
  final Widget? child;

  const CustomButtonWithImage({
    Key? key,
    required this.text,
    this.fontSize = 14,
    required this.imageAssetPath,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orange,
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 0),
        width: screenWidth * 0.6,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [backgroundColor, AppColors.yellow],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(50),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.all(0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              onPressed: onTap,
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (child != null) ...[
                      child!,
                      const SizedBox(width: 8),
                    ],
                    Text(
                      text,
                      style: TextStyle(
                        color: color,
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(
              imageAssetPath,
              height: 32,
              width: 32,
              fit: BoxFit.contain,
            ),
          ],
        ),
      ),
    );
  }
}

class CustomButtonWithIcon extends StatelessWidget {
  final String text;
  final Icon icon;
  final VoidCallback onTap;
  final Color color;
  final Color backgroundColor;
  final Widget? child;

  const CustomButtonWithIcon({
    Key? key,
    required this.text,
    required this.icon,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orange,
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 0),
        width: screenWidth * 0.6,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [backgroundColor, AppColors.yellow],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(50),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.all(0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              onPressed: onTap,
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (child != null) ...[
                      child!,
                      const SizedBox(width: 8),
                    ],
                    Text(
                      text,
                      style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            icon,
          ],
        ),
      ),
    );
  }
}

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final Color backgroundColor;
  final EdgeInsets margin;
  final Widget? child;

  const CustomButton({
    Key? key,
    required this.text,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orange,
    this.margin = const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return Container(
      margin: margin,
      width: screenWidth * 0.9,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [backgroundColor, AppColors.yellow],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(50),
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.all(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        onPressed: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null) ...[
                child!,
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomButtonTwo extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;
  final Widget? child;

  const CustomButtonTwo({
    Key? key,
    required this.text,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orangeLight,
    this.borderColor = AppColors.orange,
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
      width: screenWidth * 0.9,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [backgroundColor, backgroundColor],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: AppColors.orange)
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.all(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        onPressed: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null) ...[
                child!,
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomButtonOneColor extends StatelessWidget {
  final String text;
  final double textSize;
  final VoidCallback onTap;
  final Color color;
  final Color backgroundColor;
  final Widget? child;

  const CustomButtonOneColor({
    Key? key,
    required this.text,
    this.textSize = 18,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orange,
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      width: screenWidth * 0.6,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [backgroundColor, backgroundColor],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(50),
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.all(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
        ),
        onPressed: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null) ...[
                child!,
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: textSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GoogleButton extends StatelessWidget {
  final VoidCallback onTap;
  final Widget? child;
  final bool register;

  const GoogleButton({
    Key? key,
    required this.onTap,
    this.child,
    required this.register
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
      width: MediaQuery.of(context).size.width,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Colors.white],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(50),
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.transparent,
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          disabledForegroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
            side: const BorderSide(color: AppColors.grayForte),
          ),
        ),
        onPressed: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 2.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                'assets/logo_google.png', // Ruta del ícono de Google en tus assets
                height: 18,
                width: 18,
              ),
              const SizedBox(width: 10),
              CustomTextSmall(
                text: register ? Strings.registerWithGoogle : Strings.loginSessionGoogle,
                color: AppColors.grayForte,
                fontSize: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class ResultsButton extends StatelessWidget {
  final String text;
  final Image icon;
  final VoidCallback onTap;
  final Color color;
  final Color backgroundColor;
  final Widget? child;

  const ResultsButton({
    Key? key,
    required this.text,
    required this.icon,
    required this.onTap,
    required this.color,
    this.backgroundColor = AppColors.orangeLight,
    this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: screenWidth,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [backgroundColor, backgroundColor],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          color: Colors.orange,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: Colors.orange,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.orange,
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.all(0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              onPressed: onTap,
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (child != null) ...[
                      child!,
                      const SizedBox(width: 8),
                    ],
                    CustomTextMedium(
                      color: AppColors.orange,
                      fontSize: 14,
                      text: text,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            icon,
          ],
        ),
      ),
    );
  }
}

class ResultsButtonIntChat extends StatelessWidget {
  final String text;
  final Image icon;
  final String avatar;
  final VoidCallback onTap;

  const ResultsButtonIntChat({
    Key? key,
    required this.text,
    required this.icon,
    required this.avatar,
    required this.onTap,
  }) : super(key: key);

  static const double buttonHeight = 56; // Altura deseada para el botón y el avatar

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    return Container(
      width: screenWidth,
      color: AppColors.backgroundChat,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                height: buttonHeight,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.orange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    // Icono dentro de recuadro blanco
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: icon,
                    ),
                    const SizedBox(width: 12),
                    // Texto
                    Expanded(
                      child: Text(
                        text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: buttonHeight,
              height: buttonHeight,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              child: avatar.isNotEmpty
                  ? Image.network(avatar, fit: BoxFit.cover)
                  : Image.asset('assets/icon_user.png', fit: BoxFit.cover),
            ),
          ),
        ],
      ),
    );
  }
}