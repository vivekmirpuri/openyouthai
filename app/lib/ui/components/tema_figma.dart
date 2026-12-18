import 'package:flutter/material.dart';

/// Los diseños nuevos del Figma (LOGIN v2, Mis oportunidades) van en Open
/// Sans, sin el espaciado entre letras que Material 3 pone en botones, campos
/// y textos, y con la densidad estándar también en escritorio (en Mac y
/// Windows Flutter compacta los botones).
ThemeData temaFigma(ThemeData tema) {
  const sinEspaciado = TextStyle(letterSpacing: 0);
  return tema.copyWith(
    visualDensity: VisualDensity.standard,
    textTheme: tema.textTheme
        .merge(const TextTheme(
            bodyLarge: sinEspaciado,
            bodyMedium: sinEspaciado,
            titleMedium: sinEspaciado,
            labelLarge: sinEspaciado))
        .apply(fontFamily: 'OpenSans'),
  );
}
