import 'package:flutter/material.dart';

import '../../constants/colors.dart';

/// Ilustración de marca del login y el alta (Figma LOGIN v2 · "Ilustración"):
/// columna fija de 720, como en el Figma (el formulario ocupa el resto), con el
/// degradado, la «ü» y los textos a las posiciones del frame de 720 × 740,
/// centrado en vertical (en pantallas más altas queda blanco arriba y abajo).
class LeftDescriptionPanel extends StatelessWidget {
  const LeftDescriptionPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 720,
      child: ClipRect(
        child: OverflowBox(
          minWidth: 720,
          maxWidth: 720,
          minHeight: 740,
          maxHeight: 740,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Exportados del Figma con el desenfoque y el brillo incluidos, en
              // la posición de su exportación (mayor que el grupo).
              Positioned(
                left: -186,
                top: -180,
                width: 1095,
                height: 1098,
                child: Image(
                    image: AssetImage('assets/login/marca_fondo.webp'),
                    fit: BoxFit.fill),
              ),
              Positioned(
                left: 217.38,
                top: 31.23,
                width: 291,
                height: 327.5,
                child: Image(
                    image: AssetImage('assets/login/marca_u.webp'),
                    fit: BoxFit.fill),
              ),
              Positioned(
                left: 173,
                top: 363,
                width: 375,
                child: Column(
                  spacing: 4,
                  children: [
                    Text(
                      'Tu futuro comienza aquí\n¡Descubre todo lo que\npodemos hacer!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'Rubik',
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          height: 1.125,
                          letterSpacing: -0.48,
                          color: AppColors.black),
                    ),
                    Text(
                      'Conseguirás todo aquello que te propongas\ny estaremos aquí para acompañarte.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.361,
                          letterSpacing: 0.7,
                          color: AppColors.black),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
