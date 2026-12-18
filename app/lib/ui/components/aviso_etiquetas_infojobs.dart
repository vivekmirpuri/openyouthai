import 'package:app/constants/colors.dart';
import 'package:flutter/material.dart';

/// "Aviso · Etiquetas de Infojobs" del Figma, bajo las etiquetas de una oferta
/// de empleo. Quien lo coloca decide si se ve y qué hace la ✕.
class AvisoEtiquetasInfojobs extends StatelessWidget {
  const AvisoEtiquetasInfojobs({super.key, required this.onCerrar});
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.jobDeadlineBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.info_outline,
                size: 14, color: AppColors.jobDeadlineText),
          ),
          const Expanded(
            child: Text(
              'Las etiquetas las asigna la empresa en Infojobs y no siempre '
              'coinciden con la descripción. Te recomendamos leer la oferta '
              'completa.',
              style: TextStyle(
                  fontSize: 12, height: 1.5, color: AppColors.jobDeadlineText),
            ),
          ),
          Tooltip(
            message: 'Cerrar aviso',
            child: InkWell(
              onTap: onCerrar,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.close,
                    size: 14,
                    color: AppColors.jobDeadlineText,
                    semanticLabel: 'Cerrar aviso'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
