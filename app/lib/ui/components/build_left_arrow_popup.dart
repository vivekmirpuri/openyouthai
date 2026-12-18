import 'package:app/constants/colors.dart';
import 'package:app/ui/components/arrow_container.dart';
import 'package:flutter/material.dart';

OverlayEntry buildLeftArrowPopup({
  void Function()? outsideTap,
  required GlobalKey widgetToPointKey,
  required double width,
  required double height,
  required Widget child,
  double leftOffset = 0.0,
}) {
  // Obtener posición y tamaño del botón de Feedback
  final RenderBox renderBox = widgetToPointKey.currentContext!.findRenderObject() as RenderBox;
  final Size buttonSize = renderBox.size;
  final Offset buttonPosition = renderBox.localToGlobal(Offset.zero);

  return OverlayEntry(
    builder: (context) =>
        Stack(
          children: [
            // Fondo que bloquea toques fuera del popup
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: outsideTap,
              child: Container(
                color: Colors.black.withAlpha(50), // Semitransparente para oscurecer un poco el fondo
                width: MediaQuery.of(context).size.width,
                height: MediaQuery.of(context).size.height,
              ),
            ),
            Positioned(
              left: buttonPosition.dx + leftOffset,
              top: buttonPosition.dy - height - 8,
              width: width,
              height: height,
              child: Material(
                color: Colors.transparent,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  child: ArrowContainer(
                    padding: EdgeInsets.all(24),
                    backgroundColor: AppColors.blueLight,
                    borderColor: AppColors.grayForte,
                    strokeWidth: 0.4,
                    borderRadius: 20,
                    arrowPosition: ArrowPosition.left,
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
  );
}
