import 'package:flutter/material.dart';

enum ArrowPosition {left, center, right}

class ArrowContainer extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final double arrowHeight;
  final double arrowWidth;
  final double strokeWidth;
  final EdgeInsets padding;
  final ArrowPosition arrowPosition;

  const ArrowContainer({
    super.key,
    required this.child,
    this.backgroundColor = Colors.transparent,
    this.borderColor = Colors.black,
    this.borderRadius = 8,
    this.arrowHeight = 12,
    this.arrowWidth = 12,
    this.strokeWidth = 0.5,
    this.padding = const EdgeInsets.all(12),
    this.arrowPosition = ArrowPosition.center,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ArrowPainter(
          backgroundColor: backgroundColor,
          borderColor: borderColor,
          borderRadius: borderRadius,
          arrowHeight: arrowHeight,
          arrowWidth: arrowWidth,
          strokeWidth: strokeWidth,
          arrowPosition: arrowPosition,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          top: padding.top,
          left: padding.left,
          right: padding.right,
          bottom: padding.bottom  + arrowHeight, // dejar espacio para la flecha
        ),
        child: child,
      ),
    );
  }
}

class ArrowPainter extends CustomPainter {
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final double arrowHeight;
  final double arrowWidth;
  final double strokeWidth;
  final ArrowPosition arrowPosition;

  ArrowPainter({
    required this.backgroundColor,
    required this.borderColor,
    required this.borderRadius,
    required this.arrowHeight,
    required this.arrowWidth,
    required this.strokeWidth,
    required this.arrowPosition,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final leftX = borderRadius + arrowWidth / 2;
    final rightX = size.width - borderRadius - arrowWidth / 2;
    final centerX = size.width / 2;

    double arrowX;
    switch (arrowPosition) {
      case ArrowPosition.left:
        arrowX = leftX;
        break;
      case ArrowPosition.right:
        arrowX = rightX;
        break;
      case ArrowPosition.center:
      default:
        arrowX = centerX;
    }

    // Comenzamos desde la esquina superior izquierda
    path.moveTo(borderRadius, 0);
    path.lineTo(size.width - borderRadius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, borderRadius);
    path.lineTo(size.width, size.height - arrowHeight - borderRadius);
    switch (arrowPosition) {
      case ArrowPosition.left:
        path.quadraticBezierTo(size.width, size.height - arrowHeight,
            size.width - borderRadius, size.height - arrowHeight);
        path.lineTo(borderRadius, size.height - arrowHeight);
        path.lineTo(0, size.height); // punta de la flecha
        break;
      // TODO: Este caso no se está usando, habría que hacer un build_right_arrow_popup.dart y posicionarlo a la izquierda del widget al que apunta
      case ArrowPosition.right:
        path.quadraticBezierTo(size.width, size.height - arrowHeight,
            size.width, size.height - arrowHeight);
        path.lineTo(size.width, size.height); // punta de la flecha
        path.lineTo(arrowX - arrowWidth / 2, size.height - arrowHeight);
        path.lineTo(borderRadius, size.height - arrowHeight);
        break;
      case ArrowPosition.center:
        path.quadraticBezierTo(size.width, size.height - arrowHeight,
            size.width - borderRadius, size.height - arrowHeight);
        path.lineTo(arrowX + arrowWidth / 2, size.height - arrowHeight);
        path.lineTo(arrowX, size.height); // punta de la flecha
        path.lineTo(arrowX - arrowWidth / 2, size.height - arrowHeight);
        path.lineTo(borderRadius, size.height - arrowHeight);
        break;
    }
    path.quadraticBezierTo(0, size.height - arrowHeight, 0,
        size.height - arrowHeight - borderRadius);
    path.lineTo(0, borderRadius);
    path.quadraticBezierTo(0, 0, borderRadius, 0);
    path.close();

    final fillPaint = Paint()..color = backgroundColor;
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, borderPaint);
  }



  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}