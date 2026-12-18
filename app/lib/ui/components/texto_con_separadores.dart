import 'package:flutter/widgets.dart';

/// "Presencial · Turno de mañana" con el separador del Figma: más aire, para
/// que se lea como una lista y no como una sola frase. Del color del texto: el
/// ámbar queda solo para plazos (Figma "SISTEMA DE COLOR · Por función").
TextSpan conSeparadores(String valor) {
  final partes = valor.split(' · ');
  return TextSpan(children: [
    for (var i = 0; i < partes.length; i++) ...[
      if (i > 0)
        const TextSpan(text: '  ·  '),
      TextSpan(text: partes[i]),
    ],
  ]);
}
