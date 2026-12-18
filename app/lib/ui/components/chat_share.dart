import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/colors.dart';
import 'custom_text.dart';

/// Calls the backend `createOrRefreshChatShare` callable and returns the
/// raw response map (e.g. `{'url': 'https://.../shared/{chatId}'}`).
///
/// Injected as a parameter (default: the real Firebase callable) so
/// [createChatShareLink] and [shareChatAndTrack] are unit-testable without
/// a live Firebase backend.
typedef ChatShareCallable = Future<Map<String, dynamic>> Function(
    String chatId);

Future<Map<String, dynamic>> _defaultChatShareCallable(String chatId) async {
  final functions = FirebaseFunctions.instanceFor(region: 'us-central1');
  final callable = functions.httpsCallable('createOrRefreshChatShare');
  final result = await callable.call<Map<String, dynamic>>({'chatId': chatId});
  return Map<String, dynamic>.from(result.data as Map);
}

/// Requests a live, server-rendered, expiring share link for [chatId] via
/// the `createOrRefreshChatShare` callable. Re-invoking for the same
/// [chatId] refreshes expiry/view-count server-side and returns the SAME
/// URL — no client-side logic needed to enforce that guarantee.
Future<String> createChatShareLink(
  String chatId, {
  ChatShareCallable callable = _defaultChatShareCallable,
}) async {
  final data = await callable(chatId);
  final url = data['url'] as String?;
  if (url == null || url.isEmpty) {
    throw StateError('createOrRefreshChatShare returned no url for $chatId');
  }
  return url;
}

/// Creates/refreshes the share link for [chatId] and, only on success,
/// reports the share via [logShare]. Analytics MUST NOT fire when the
/// share callable fails.
Future<String> shareChatAndTrack({
  required String chatId,
  required Future<void> Function({required String chatId}) logShare,
  ChatShareCallable callable = _defaultChatShareCallable,
}) async {
  final link = await createChatShareLink(chatId, callable: callable);
  await logShare(chatId: chatId);
  return link;
}

class ShareChatDialog extends StatelessWidget {
  final Future<String> linkFuture;

  const ShareChatDialog({super.key, required this.linkFuture});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const CustomTextTitle(
                    text: 'Compartir Chat',
                    color: AppColors.orange,
                    fontSize: 18,
                    textAlign: TextAlign.left,
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.close, size: 18, color: AppColors.grayForte),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FutureBuilder<String>(
                future: linkFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: AppColors.orange),
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return const CustomTextSmall(
                      text: 'No se pudo generar el enlace. Inténtalo de nuevo.',
                      color: AppColors.grayForte,
                      textAlign: TextAlign.center,
                    );
                  }

                  final link = snapshot.data!;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                    decoration: BoxDecoration(
                      color: AppColors.orangeLight,
                      border: Border.all(color: AppColors.orange),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.link, color: AppColors.orange, size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                          child: SelectableText(
                            link,
                            maxLines: 2,
                            style: const TextStyle(color: AppColors.orange, fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => Clipboard.setData(ClipboardData(text: link)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: const Text(
                              'Copiar',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              const CustomTextSmall(
                text: 'El enlace caducará 15 días después de su creación o tras alcanzar 25 visualizaciones.',
                color: AppColors.grayForte,
                textAlign: TextAlign.center,
                fontSize: 12,
                maxLines: 3,
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const CustomTextSmall(text: 'Cancelar', color: AppColors.grayForte),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showShareChatSheet(BuildContext context, Future<String> linkFuture) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.grayLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const CustomTextTitle(
              text: 'Compartir Chat',
              color: AppColors.orange,
              fontSize: 26,
            ),
            const SizedBox(height: 24),
            FutureBuilder<String>(
              future: linkFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.0),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(color: AppColors.orange),
                      ),
                    ),
                  );
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return const CustomTextSmall(
                    text: 'No se pudo generar el enlace. Inténtalo de nuevo.',
                    color: AppColors.grayForte,
                    textAlign: TextAlign.center,
                  );
                }

                final link = snapshot.data!;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                  decoration: BoxDecoration(
                    color: AppColors.orangeLight,
                    border: Border.all(color: AppColors.orange),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.link, color: AppColors.orange, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          link,
                          maxLines: 3,
                          style: const TextStyle(color: AppColors.orange, fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Clipboard.setData(ClipboardData(text: link)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Copiar',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            const CustomTextSmall(
              text: 'El enlace caducará 15 días después de su creación o tras alcanzar 25 visualizaciones.',
              color: AppColors.grayForte,
              textAlign: TextAlign.center,
              fontSize: 13,
              maxLines: 3,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.grey100,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const CustomTextSmall(
                  text: 'Cancelar',
                  color: AppColors.grayForte,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
