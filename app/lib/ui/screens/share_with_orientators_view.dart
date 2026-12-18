import 'dart:ui';

import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/domain/user.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/custom_text.dart';
import 'package:app/ui/screens/orientators_controller.dart';
import 'package:app/ui/screens/selected_orientator_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

class ShareWithOrientatorsView extends ConsumerStatefulWidget {
  final User user;
  final VoidCallback onBack;
  final bool isMobile;

  const ShareWithOrientatorsView({
    super.key,
    required this.user,
    required this.onBack,
    this.isMobile = true,
  });

  @override
  ConsumerState<ShareWithOrientatorsView> createState() => _ShareWithOrientatorsViewState();
}

class _ShareWithOrientatorsViewState extends ConsumerState<ShareWithOrientatorsView> {
  late final TextEditingController _searchController;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      final q = _searchController.text.trim().toLowerCase();
      //ref.read(orientatorsControllerProvider().notifier).filterByEmailOrName(q);
      ref.read(orientatorsControllerProvider(community: widget.user.place).notifier).filterByEmailOrName(q);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    //final orientatorsStream = ref.watch(orientatorsControllerProvider());
    final orientatorsStream = ref.watch(orientatorsControllerProvider(community: widget.user.place));

    return Padding(
      padding: const EdgeInsets.only(top: 24.0, right: 24.0, left: 24.0),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: widget.onBack,
                child: const Icon(
                  Icons.arrow_back,
                  color: AppColors.black,
                  size: 24.0,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                child: const Icon(
                  Icons.close,
                  color: AppColors.black,
                  size: 24.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          CustomRoundedContainer(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
            width: double.infinity,
            borderColor: AppColors.grayLight,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    cursorColor: AppColors.grayForte,
                    decoration: const InputDecoration(
                      hintText: Strings.orientatorsSearchBarHint,
                      hintStyle: TextStyle(color: AppColors.grayLight),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  ... [
                    const SizedBox(width: 8),
                    InkWell(
                        onTap: () => _searchController.clear(),
                        child: const Icon(
                          Icons.close,
                          color: AppColors.grayForte,
                          size: 20,
                        )
                    ),
                  ],
                const SizedBox(width: 8),
                SvgPicture.asset(
                  "assets/icon_search.svg",
                  semanticsLabel: 'Search Icon',
                  width: 16,
                )
              ],
            ),
          ),
          const SizedBox(height: 24),
          const CustomTextTitle(text: Strings.orientatorsList, fontSize: 18),
          const SizedBox(height: 12),
          Expanded(
            child: orientatorsStream.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.orange)),
              error: (err, stack) => Text('Error: $err'),
              data: (orientators) {
                final selectedOrientatorId = ref.watch(selectedOrientatorIdControllerProvider);

                return ListView.separated(
                  itemCount: orientators.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final orientator = orientators[i];
                    final isSelected = selectedOrientatorId == orientator.id;

                    return CustomRoundedContainer(
                      padding: EdgeInsets.zero,
                      backgroundColor: AppColors.blueLight,
                      borderColor: isSelected? AppColors.orange: Colors.transparent,
                      child: RadioListTile<String>(
                        value: orientator.id,
                        groupValue: selectedOrientatorId,
                        onChanged: ref.read(selectedOrientatorIdControllerProvider.notifier).select,
                        controlAffinity: ListTileControlAffinity.trailing, // Radio button a la derecha
                        activeColor: AppColors.orange,
                        selected: isSelected,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        tileColor: isSelected ? const Color(0xFFE0F3FF) : const Color(0xFFF0FAFF),
                        contentPadding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 32.0),
                        secondary:  Image.asset(
                          isSelected? 'assets/icon_orientador_on.png': 'assets/icon_orientador_off.png',
                          width: widget.isMobile? 30: 40,
                        ),
                        title: CustomTextMedium(
                          text: '${orientator.name} ${orientator.surnames}',
                          color: isSelected? AppColors.orange: Colors.black,
                          fontSize: widget.isMobile? 14: 16,
                          textAlign: TextAlign.start,
                        ),
                        subtitle: CustomTextSubTitle(
                          text: orientator.email,
                          fontSize: widget.isMobile? 12: 14,
                          textAlign: TextAlign.start,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: _buildSendButton(context),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSendButton(BuildContext context) {
    final selectedId = ref.watch(selectedOrientatorIdControllerProvider);
    final isDisabled = selectedId == null || _sending;

    return SizedBox(
      width: 180,
      child: CustomButton(
        text: _sending ? Strings.sending : Strings.send,
        color: Colors.white,
        onTap: isDisabled
            ? null
            : () async {
          setState(() => _sending = true);
          try {
            await Future.wait([
              ref.read(userRepositoryProvider).createMailRequest(
                requesterId: widget.user.id,
                orientatorId: selectedId,
                communityId: widget.user.place,
                template: Strings.shareQrTemplate,
              ),
              // Simular un retardo de envío para que se vea el "Enviando..."
              Future.delayed(const Duration(seconds: 2)),
            ]);

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(Strings.mailSentOk),
                behavior: SnackBarBehavior.floating,
              ),
            );

            Navigator.pop(context); // cierra el diálogo
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(Strings.mailSentError), // "Error al enviar"
                behavior: SnackBarBehavior.floating,
              ),
            );
          } finally {
            if (mounted) setState(() => _sending = false);
          }
        },
      ),
    );
  }
}