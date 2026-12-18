import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class GradientContainer extends StatelessWidget {
  const GradientContainer({
    super.key,
    this.padding,
    required this.color,
    required this.child,
  });

  final EdgeInsets? padding;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-1.2, -0.2),
              radius: 0.5,
              colors: [
                color.withAlpha(140),
                color.withAlpha(50),
              ],
              stops: const [0.2, 1],
            ),
            borderRadius: BorderRadius.circular(16),
          ),),
          Container(
              padding: padding,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.bottomRight,
                  radius: 1,
                  colors: [
                    color,
                    color.withAlpha(50),
                  ],
                  stops: const [0.0, 1],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: child
          )
        ],
      ),
    );
  }
}
