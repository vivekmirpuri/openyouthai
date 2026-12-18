import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// HOME (móvil): acceso a Mis oportunidades bajo «Crea un nuevo chat»; en
/// escritorio ya está en la barra lateral.
class TarjetaMisOportunidades extends StatelessWidget {
  const TarjetaMisOportunidades({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.jobBorderSoft),
      ),
      child: InkWell(
        onTap: () => context.go('/oportunidades'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.bookmarks_outlined,
                    size: 18, color: AppColors.jobAccent),
              ),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Strings.myOpportunities,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black)),
                    Text('Tus oportunidades guardadas',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.jobTextMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.black),
            ],
          ),
        ),
      ),
    );
  }
}
