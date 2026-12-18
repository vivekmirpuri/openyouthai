import 'package:app/constants/strings.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Aviso de IA bajo la caja del chat (art. 50 RIA): entero, sin «…», en 320 px.
  // La fuente real (main.dart): con la de prueba cada letra es un cuadrado. Se carga
  // fuera del test: cargarla dentro deja pendiente el aviso de fuentes nuevas y el
  // test falla en CI con «A Timer is still running».
  setUpAll(() => (FontLoader('Rubik')
        ..addFont(rootBundle.load('assets/fonts/Rubik-Regular.ttf')))
      .load());

  testWidgets('el aviso del chat cabe sin cortarse en un móvil estrecho', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Rubik'),
      home: const Center(
        child: SizedBox(
          width: 304,
          child: CustomTextSmall(
              text: Strings.chatDisclaimer,
              maxLines: 4,
              fontSize: 12,
              textAlign: TextAlign.center),
        ),
      ),
    ));
    expect(t.renderObject<RenderParagraph>(find.byType(RichText)).didExceedMaxLines, isFalse);
  });
}
