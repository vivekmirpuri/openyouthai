import 'package:flutter/material.dart';

import '../../constants/colors.dart';

class CustomTextSmallLink extends StatelessWidget {

  const CustomTextSmallLink({super.key,
    required this.text, this.height = 1.5,
    this.color = AppColors.greyAlt,
    this.maxLines = 2,
    this.fontSize = 15});
  final String text;
  final double height;
  final Color color;
  final int maxLines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
      style: textTheme.bodySmall?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
        decoration: TextDecoration.underline,
      ),
    );
  }
}

class CustomTextSmall extends StatelessWidget {

  const CustomTextSmall({super.key,
    required this.text, this.height = 1.5,
    this.color = AppColors.greyAlt,
    this.maxLines = 2,
    this.textAlign= TextAlign.left,
    this.fontSize = 15});
  final String text;
  final double height;
  final Color color;
  final int maxLines;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
      style: textTheme.bodySmall?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
      ),
      textAlign: textAlign,
    );
  }
}

class CustomTextSmallBold extends StatelessWidget {

  const CustomTextSmallBold({super.key,
    required this.text, this.height = 1.5,
    this.color = AppColors.greyAlt,
    this.fontSize = 15,
    this.textAlign = TextAlign.start,
  });
  final String text;
  final double height;
  final Color color;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      textAlign: textAlign,
      style: textTheme.titleSmall?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
      ),
    );
  }
}

class CustomTextSmallDescription extends StatelessWidget {
  const CustomTextSmallDescription({
    super.key,
    required this.text,
    this.height = 1.3,
    this.color = AppColors.grayForte,
    this.fontSize = 16,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final double height;
  final Color color;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      textAlign: textAlign,
      style: textTheme.bodySmall?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
      ),
    );
  }
}

class CustomTextSmallCenter extends StatelessWidget {

  const CustomTextSmallCenter({super.key,
    required this.text, this.height = 1.3,
    this.color = AppColors.greyAlt,
    this.fontSize = 16,
    this.fontWeight = FontWeight.normal});

  final String text;
  final double height;
  final Color color;
  final double fontSize;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: textTheme.bodySmall?.copyWith(
          color: color,
          height: height,
          fontSize: fontSize,
          fontWeight: fontWeight
      ),
    );
  }
}

class CustomText extends StatelessWidget {

  const CustomText({super.key,  required this.text, this.height = 1.5, this.color = AppColors.greyAlt, this.maxLines = 2});
  final String text;
  final double height;
  final Color color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    double fontSize = 12;
    TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      width: 65,
      height: 30,
      alignment: Alignment.bottomCenter,
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        maxLines: maxLines,
        style: textTheme.bodySmall?.copyWith(
          color: color,
          height: height,
          fontSize: fontSize,
        ),
      ),
    );
  }
}

class CustomTextMedium extends StatelessWidget {

  const CustomTextMedium({super.key,
    required this.text,
    this.textAlign = TextAlign.center,
    this.height = 1.3,
    this.color = AppColors.greyAlt,
    this.maxLines = 3,
    this.fontSize = 24});
  final String text;
  final TextAlign textAlign;
  final double height;
  final Color color;
  final int maxLines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
      textAlign: textAlign,
      style: textTheme.titleMedium?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class CustomTextLarge extends StatelessWidget {
  const CustomTextLarge({
    super.key,
    required this.text,
    this.height = 1.5,
    this.color = AppColors.black,
    this.maxLines = 1, // Fijar maxLines a 1 por defecto
  });

  final String text;
  final double height;
  final Color color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown, // Reduce el tamaño de la fuente si es necesario
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        maxLines: maxLines,
        style: TextStyle(
          color: color,
          height: height,
          fontSize: 32, // Tamaño inicial de la fuente
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class CustomTextTitle extends StatelessWidget {

  const CustomTextTitle({super.key,
    required this.text,
    this.textAlign = TextAlign.center,
    this.height = 1.3,
    this.color = Colors.black,
    this.maxLines = 3,
    this.fontSize = 24});
  final String text;
  final TextAlign textAlign;
  final double height;
  final Color color;
  final int maxLines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
      textAlign: textAlign,
      style: textTheme.titleLarge?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class CustomTextSubTitle extends StatelessWidget {

  const CustomTextSubTitle({super.key,
    required this.text,
    this.textAlign = TextAlign.center,
    this.height = 1.3,
    this.color = AppColors.grayForte,
    this.maxLines = 3,
    this.fontSize = 16});
  final String text;
  final TextAlign textAlign;
  final double height;
  final Color color;
  final int maxLines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
      textAlign: textAlign,
      style: textTheme.titleMedium?.copyWith(
        color: color,
        height: height,
        fontSize: fontSize,
      ),
    );
  }
}

