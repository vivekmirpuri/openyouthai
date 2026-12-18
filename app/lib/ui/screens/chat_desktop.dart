import 'dart:async';
import 'dart:math' as math;

import 'package:app/constants/colors.dart';
import 'package:app/domain/chat.dart' as Conversation;
import 'package:app/ui/components/about_me_notifiers.dart';
import 'package:app/ui/components/chat_share.dart';
import 'package:app/ui/components/communities_notifiers.dart';
import 'package:app/ui/components/custom_button.dart';
import 'package:app/ui/components/custom_chat_controller.dart';
import 'package:app/ui/components/custom_composer.dart';
import 'package:app/ui/components/custom_flyer_chat_text_message.dart';
import 'package:app/ui/components/custom_rounded_container.dart';
import 'package:app/ui/components/error_toast.dart';
import 'package:app/ui/components/interests_notifiers.dart';
import 'package:app/ui/components/opportunities_notifiers.dart';
import 'package:app/ui/components/text_to_speech_button.dart';
import 'package:app/ui/screens/onboarding.dart';
import 'package:app/ui/screens/share_results_orientator_desktop.dart';
import 'package:app/util/encryption.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:loading_indicator/loading_indicator.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';
import 'package:uuid/uuid.dart';
import 'dart:js' as js;
import '../../constants/strings.dart';
import '../../data/analytics_service.dart';
import '../../data/chat_repository.dart';
import '../../domain/user.dart' as domain_user;
import '../../domain/message.dart' as domain_message;
import '../components/custom_text.dart';
import 'chat_screen_controller.dart';
import 'package:flutter/services.dart';

class ChatDesktopPage extends ConsumerStatefulWidget {
  const ChatDesktopPage({
    required this.chatId,
    required this.agentFirstName,
    required this.agentImageUrl,
    required this.welcomeText,
    this.onExit,
    this.onTapAboutMe,
    this.onTapProfesionalMatch,
    this.onChatDeleted,
    Key? key,
  }) : super(key: key);

  final String chatId;
  final String agentFirstName;
  final String agentImageUrl;
  final String welcomeText;
  final VoidCallback? onExit,
      onTapAboutMe,
      onTapProfesionalMatch,
      onChatDeleted;

  @override
  ConsumerState<ChatDesktopPage> createState() => _ChatDesktopPageState();
}

class _ChatDesktopPageState extends ConsumerState<ChatDesktopPage> {
  String? _pendingMessageId;
  final Map<String, DateTime> _pendingMessageSentAt = {};
  bool loading = false;
  bool _isPersonalizedMode = true;
  late Conversation.Chat _currentChat = Conversation.Chat(
      id: '',
      studentId: '',
      studentName: '',
      studentSurnames: '',
      userId: '',
      createdate: DateTime.now(),
      lastupdate: DateTime.now(),
      title: '',
      messages: const [],
      avatar: '');
  domain_user.User? _student;
  late final User _agent;
  late User _user;
  domain_user.User? _completeUser;
  bool _errorCode = false;

  StreamSubscription? _chatSubscription;
  StreamSubscription? _userSubscription;

  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  Barcode? result;
  BuildContext? qrViewContext;

  final _chatController = CustomChatController();

  @override
  void initState() {
    super.initState();
    _agent = User(
      name: widget.agentFirstName,
      id: 'agent',
      imageSource: widget.agentImageUrl,
    );
    Future.microtask(() async {
      _completeUser =
          await ref.read(chatScreenControllerProvider.notifier).fetchUser();
      ref.watch(seedInitializationProvider(_completeUser!.id));
      setState(() {});
    });

    if (widget.chatId == 'new') {
      _user = User(
          name: 'You', id: 'uniqueUserId', imageSource: widget.agentImageUrl);
      _showWelcomeMessage();
    } else if (widget.chatId == 'newFromAboutMe') {
      _user = User(
          name: 'You', id: 'uniqueUserId', imageSource: widget.agentImageUrl);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startChatFromAboutMe();
      });
    } else if (widget.chatId == 'newFromVocacionalDiagnosis') {
      _user = User(
          name: 'You', id: 'uniqueUserId', imageSource: widget.agentImageUrl);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startChatFromVocacionalDiagnosis();
      });
    } else {
      Future.microtask(() {
        ref
            .read(chatScreenControllerProvider.notifier)
            .watchChat(chatId: widget.chatId)
            .listen((event) {
          if (event != null) {
            setState(() {
              _user = User(
                  name: 'You',
                  id: event.userId,
                  imageSource: widget.agentImageUrl);
              _currentChat = event;
              _getStudent(_currentChat.studentId);
            });

            if (_chatController.messages.isEmpty && event.messages.isNotEmpty) {
              final chatMessages = event.messages.map((message) {
                final seed = ref.watch(encryptionSeedProvider);
                final displayText = deobfuscate(seed, message.content);

                return TextMessage(
                    id: const Uuid().v4(),
                    authorId: message.role == 'user' ? _user.id : _agent.id,
                    text: displayText,
                    createdAt: message.date,
                    metadata: {
                      'quality': message.quality,
                    });
              }).toList();

              _chatController.setMessages(chatMessages);
              _listenResponses(_currentChat.id);
            }
          }
        });
      });
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    _chatSubscription?.cancel();
    _userSubscription?.cancel();
    super.dispose();
  }

  void _showWelcomeMessage() {
    _chatController.insertMessage(TextMessage(
      id: const Uuid().v4(),
      authorId: _agent.id,
      text: widget.welcomeText,
    ));
  }

  void _getStudent(String studentId) async {
    try {
      final student = await ref
          .read(chatScreenControllerProvider.notifier)
          .fetchStudent(studentId: studentId);

      if (mounted) {
        setState(() {
          _student = student;
        });
      }
    } catch (error) {
      print("Error fetching student: $error");
    }
  }

  void _listenResponses(Conversation.ChatID chatId) {
    final seed = ref.watch(encryptionSeedProvider);
    final chat = ref
        .read(chatScreenControllerProvider.notifier)
        .watchChat(chatId: chatId);
    _chatSubscription = chat.listen((event) {
      if (event != null && event.messages.isNotEmpty) {
        final message = event.messages.first;

        final displayText = deobfuscate(seed, message.content);

        final existingMessageIndex = _chatController.messages.indexWhere((m) =>
            m is TextMessage &&
            m.text.trim() == displayText.trim() &&
            m.authorId == (message.role == 'user' ? _user.id : _agent.id));

        final exists = existingMessageIndex != -1;

        if (!exists) {
          if (message.role == 'assistant') {
            _overwriteLastUserMessageDate(event.messages);
          }
          _chatController.insertMessage(TextMessage(
            id: const Uuid().v4(),
            authorId: message.role == 'user' ? _user.id : _agent.id,
            text: displayText,
            createdAt: message.date,
          ));

          if (message.role == 'assistant') {
            final sentAt = _pendingMessageId != null
                ? _pendingMessageSentAt.remove(_pendingMessageId)
                : null;
            if (sentAt != null) {
              ref.read(analyticsServiceProvider).logChatResponseReceived(
                    chatId: _currentChat.id,
                    latencyMs: DateTime.now().difference(sentAt).inMilliseconds,
                  );
            }
            setState(() {
              loading = false;
              _pendingMessageId = null;
            });
          }
        } else {
          final existing =
              _chatController.messages[existingMessageIndex] as TextMessage;

          final currentQuality = existing.metadata?['quality'];
          final newQuality = message.quality;

          if (currentQuality != newQuality) {
            final updatedMessage = existing.copyWith(
              metadata: {
                ...?existing.metadata,
                'quality': newQuality,
              },
            );

            _chatController.updateMessage(existing, updatedMessage);
          }
        }
      }
    });
  }

  void _overwriteLastUserMessageDate(List<dynamic> backendMessages) {
    domain_message.Message? lastBackendUserMessage;

    for (final m in backendMessages) {
      if (m.role == 'user') {
        lastBackendUserMessage = m;
        break;
      }
    }

    if (lastBackendUserMessage == null) return;

    final seed = ref.read(encryptionSeedProvider);
    final backendUserText =
        deobfuscate(seed, lastBackendUserMessage.content).trim();
    final backendDate = lastBackendUserMessage.date;

    final localMsgs = _chatController.messages;
    final localIdx = localMsgs.lastIndexWhere((m) {
      if (m is! TextMessage) return false;
      if (m.authorId != _user.id) return false;
      return m.text.trim() == backendUserText;
    });

    if (localIdx == -1) return;

    final localUser = localMsgs[localIdx] as TextMessage;

    if (localUser.text.trim() == backendUserText &&
        localUser.createdAt != backendDate) {
      final updated = localUser.copyWith(createdAt: backendDate);
      _chatController.updateMessage(localUser, updated);
    }
  }

  Future<void> _copyConversationToClipboard() async {
    final seed = ref.read(encryptionSeedProvider);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    final orderedMessages = [..._chatController.messages]..sort((a, b) =>
        (a.createdAt ?? DateTime.now())
            .compareTo(b.createdAt ?? DateTime.now()));

    final buffer = StringBuffer()
      ..writeln(deobfuscate(seed, _currentChat.title))
      ..writeln(dateFormat.format(_currentChat.createdate))
      ..writeln();

    for (final message in orderedMessages) {
      if (message is! TextMessage) continue;
      final speaker = message.authorId == _agent.id ? 'Asistente' : 'Usuario';
      final time = message.createdAt != null
          ? dateFormat.format(message.createdAt!)
          : '';
      buffer.writeln('[$time] $speaker: ${message.text}');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    ref
        .read(analyticsServiceProvider)
        .logChatCopyConversation(chatId: _currentChat.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.chatCopiedSuccess)),
    );
  }

  Future<String> _shareConversation() {
    return shareChatAndTrack(
      chatId: _currentChat.id,
      logShare: ({required chatId}) => ref
          .read(analyticsServiceProvider)
          .logChatShareConversation(chatId: chatId),
    );
  }

  void _openShareChatDialog() {
    showDialog(
      context: context,
      builder: (_) => ShareChatDialog(linkFuture: _shareConversation()),
    );
  }

  void _confirmDeleteCurrentChat() {
    showDeleteChatDialog(
      context: context,
      onConfirm: () async {
        try {
          final chatId = _currentChat.id;
          await ref.read(chatRepositoryProvider).deleteChat(chatId: chatId);
          if (chatId == DesktopOnboardingLayout.selectedChat.value) {
            widget.onChatDeleted?.call();
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(Strings.chatDeletedSuccess)),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(Strings.chatDeletedError)),
          );
        }
      },
    );
  }

  void _handleSendPressed(String message) {
    final seed = ref.watch(encryptionSeedProvider);
    setState(() {
      loading = true;
    });
    final textMessage = TextMessage(
      authorId: _user.id,
      id: const Uuid().v4(),
      text: message,
      createdAt: DateTime.now(),
    );

    _pendingMessageId = textMessage.id;
    _pendingMessageSentAt[textMessage.id] = DateTime.now();
    _chatController.insertMessage(textMessage);

    // Texto ofuscado para el backend
    final obf = obfuscate(seed, message);

    if (_currentChat.id.isEmpty) {
      _createChat(ref, obf, '');
    } else {
      _createMessage(ref, _currentChat.id, obf);
    }
    _startTimeoutForMessage(textMessage.id);
  }

  void _startTimeoutForMessage(String messageId) {
    Timer(const Duration(seconds: 60), () {
      if (_pendingMessageId == messageId) {
        ErrorToast.show(
          context,
          Strings.serverError,
        );
      }
    });
  }

  Future<String?> _createChat(
      WidgetRef ref, String message, String studentId) async {
    domain_user.User? user =
        await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    final seed = ref.watch(encryptionSeedProvider);
    String title = message;
    if (widget.chatId == 'newFromAboutMe' ||
        widget.chatId == 'newFromVocacionalDiagnosis') {
      title = 'Chat personalizado con tu información ${Strings.newChatIcon}';
    }
    String value = await ref
        .read(chatScreenControllerProvider.notifier)
        .submitChat(
            title: title,
            userId: user!.id,
            studentId: _student == null ? studentId : _student!.id,
            studentName: _student == null ? '' : _student!.name,
            studentSurnames: _student == null ? '' : _student!.surnames);
    if (value.isNotEmpty) {
      ref.read(analyticsServiceProvider).logConversationStart(chatId: value);
    }
    DesktopOnboardingLayout.selectedChat.value = value;
    setState(() {
      _currentChat = Conversation.Chat(
          id: value,
          userId: user.id,
          studentId: _student == null ? studentId : _student!.id,
          studentName: _student == null ? '' : _student!.name,
          studentSurnames: _student == null ? '' : _student!.surnames,
          title: deobfuscate(seed, title),
          createdate: DateTime.now(),
          lastupdate: DateTime.now(),
          messages: const [],
          avatar: '');
    });
    await ref.read(chatScreenControllerProvider.notifier).addChatTitle(
        chat: Conversation.Chat(
            id: value,
            userId: user.id,
            studentId: _student == null ? studentId : _student!.id,
            studentName: _student == null ? '' : _student!.name,
            studentSurnames: _student == null ? '' : _student!.surnames,
            title: title,
            createdate: DateTime.now(),
            lastupdate: DateTime.now(),
            messages: const [],
            avatar: ''),
        firstMessage: message);
    _currentChat.id.isNotEmpty ? _listenResponses(_currentChat.id) : null;
    await ref.read(chatScreenControllerProvider.notifier).submitMessage(
        chatId: value,
        role: 'user',
        content: message,
        customMode: _isPersonalizedMode || _student != null);
    return value;
  }

  Future<void> _createMessage(
      WidgetRef ref, String idChat, String content) async {
    await ref.read(chatScreenControllerProvider.notifier).submitMessage(
        chatId: idChat,
        role: 'user',
        content: content,
        customMode: _isPersonalizedMode || _student != null);
    await ref
        .read(chatScreenControllerProvider.notifier)
        .updateLastUpdate(chat: _currentChat);
  }

  @override
  Widget build(BuildContext context) {
    if (_errorCode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(Strings.writeCodeError),
          ),
        );
        setState(() {
          _errorCode = false;
        });
      });
    }

    if (_completeUser == null) {
      return const CircularProgressIndicator();
    }

    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width,
        child: Scaffold(
          backgroundColor: AppColors.backgroundChat,
          body: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: MediaQuery.of(context).size.width * 0.03,
                  right: _currentChat.id.isNotEmpty
                      ? math.max(
                          MediaQuery.of(context).size.width * 0.13, 260.0)
                      : MediaQuery.of(context).size.width * 0.13,
                  top: 8.0,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: ScrollConfiguration(
                        behavior:
                            const ScrollBehavior().copyWith(scrollbars: false),
                        child: SelectionArea(
                          child: Chat(
                            chatController: _chatController,
                            currentUserId: _user.id,
                            resolveUser: (id) async {
                              if (id == _user.id) return _user;
                              if (id == _agent.id) return _agent;
                              return User(id: id);
                            },
                            theme: ChatTheme(
                              colors: ChatColors(
                                primary: AppColors.orange,
                                onPrimary: Colors.white,
                                surface: AppColors.backgroundChat,
                                surfaceContainer: Colors.white,
                                onSurface:
                                    Theme.of(context).colorScheme.onSurface,
                                surfaceContainerLow: AppColors.backgroundChat,
                                surfaceContainerHigh: Colors.white,
                              ),
                              typography: ChatTypography.fromThemeData(
                                  Theme.of(context)),
                              shape: BorderRadius.zero,
                            ),
                            onMessageSend: _handleSendPressed,
                            builders: _buildBuilders(),
                          ),
                        ),
                      ),
                    ),
                    CustomComposer(
                      showCustomMode: _completeUser?.role != 'Orientador',
                      onSend: _handleSendPressed,
                      showOrientatorButtons:
                          _completeUser?.role == 'Orientador' &&
                              _currentChat.studentId.isEmpty,
                      onAddCode: _showEnterCodeDialog,
                      onScanQR: _showQRDialog,
                      isCustomModeEnabled: _isPersonalizedMode,
                      onCustomModeChanged: (value) {
                        setState(() {
                          _isPersonalizedMode = value;
                        });
                      },
                      user: _completeUser!,
                      onTapMoreAboutMe: widget.onTapAboutMe,
                    ),
                    (_student == null)
                        ? Container()
                        : ResultsButtonIntChat(
                            text:
                                'Resultados de ${_student!.name} ${_student!.surnames}',
                            avatar: (_student!.avatar != null &&
                                    _student!.avatar!.isNotEmpty)
                                ? _student!.avatar!
                                : '',
                            icon: Image.asset(
                              'assets/icon_descarga.png',
                              height: 36,
                              color: Colors.orange,
                            ),
                            onTap: () => _showResultsDialog(context, _student!),
                          ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8.0),
                      child: CustomTextSmall(
                        color: AppColors.jobTextMuted,
                        text: Strings.chatDisclaimer,
                        // 3 líneas en móvil (Figma); #5A616B y no #7A8089: contraste AA.
                        maxLines: 4,
                        fontSize: 12,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(
                      height: 12,
                    ),
                  ],
                ),
              ),
              if (_currentChat.id.isNotEmpty)
                Positioned(
                  top: 16,
                  right: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: 'Compartir conversación',
                        child: OutlinedButton.icon(
                          onPressed: _openShareChatDialog,
                          icon: const Icon(Icons.share,
                              size: 16, color: AppColors.grayForte),
                          label: const Text('Compartir',
                              style: TextStyle(color: AppColors.grayForte)),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.backgroundChat,
                            side: const BorderSide(color: AppColors.orange),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<PopupOptions>(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        color: Colors.white,
                        position: PopupMenuPosition.under,
                        offset: const Offset(0, 4),
                        icon: const Icon(Icons.more_horiz,
                            color: AppColors.grayForte),
                        onSelected: (PopupOptions option) {
                          if (option == PopupOptions.copy)
                            _copyConversationToClipboard();
                          if (option == PopupOptions.delete)
                            _confirmDeleteCurrentChat();
                        },
                        itemBuilder: (BuildContext context) =>
                            <PopupMenuEntry<PopupOptions>>[
                          PopupMenuItem<PopupOptions>(
                            value: PopupOptions.copy,
                            child: const Tooltip(
                              message: 'Copiar conversación',
                              child: ListTile(
                                leading: Icon(Icons.copy,
                                    color: AppColors.grayForte),
                                title: CustomTextSmall(
                                    text: Strings.copyChatOption,
                                    color: AppColors.grayForte),
                              ),
                            ),
                          ),
                          PopupMenuItem<PopupOptions>(
                            value: PopupOptions.delete,
                            child: const Tooltip(
                              message: 'Eliminar conversación',
                              child: ListTile(
                                leading: Icon(Icons.delete, color: Colors.red),
                                title: CustomTextSmall(
                                    text: Strings.delete, color: Colors.red),
                              ),
                            ),
                          ),
                        ],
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

  void _showResultsDialog(BuildContext context, domain_user.User student) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.backgroundChat,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width * 0.7,
                      height: MediaQuery.of(context).size.height * 0.8,
                      child: ShareResultsOrientatorDesktopPage(
                        studentId: student.id,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 16,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Icon(Icons.close, color: Colors.black),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEnterCodeDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogCtx) {
        String code = '';

        return Dialog(
          backgroundColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.all(10),
              color: Colors.white,
              child: SizedBox(
                width: 240,
                height: 140,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Builder(builder: (scaffoldContext) {
                      return PinCodeTextField(
                        appContext: context,
                        length: 6,
                        obscureText: false,
                        animationType: AnimationType.fade,
                        textStyle: const TextStyle(fontSize: 18),
                        pinTheme: PinTheme(
                          shape: PinCodeFieldShape.box,
                          borderRadius: BorderRadius.circular(6),
                          fieldHeight: 38,
                          fieldWidth: 28,
                          activeFillColor: Colors.white,
                          selectedColor: AppColors.orangeLight,
                          activeColor: AppColors.orange,
                          inactiveColor: AppColors.grayLight,
                        ),
                        animationDuration: const Duration(milliseconds: 200),
                        enableActiveFill: false,
                        onChanged: (value) {
                          code = value;
                        },
                        onCompleted: (code) {
                          _handleCheckUserCodeHash(code, scaffoldContext);
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  _showQRDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogCtx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Align(
              widthFactor: MediaQuery.of(context).size.width < 500 ? 1 : 0.5,
              heightFactor: 0.5,
              child: QRView(
                key: qrKey,
                onQRViewCreated: (controller) =>
                    _onQRViewCreated(controller, dialogCtx),
                overlay: QrScannerOverlayShape(
                  borderColor: AppColors.yellowQR,
                  borderRadius: 10,
                  borderLength: 30,
                  borderWidth: 10,
                  cutOutSize:
                      MediaQuery.of(context).size.width < 400 ? 150.0 : 300.0,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleCheckUserCodeHash(
      String code, BuildContext scaffoldContext) async {
    final student = await ref
        .read(chatScreenControllerProvider.notifier)
        .fetchStudentByHash(hash: code);

    if (student != null) {
      if (mounted) {
        _currentChat = _currentChat.copyWith(studentId: student.id);
        ref.read(chatScreenControllerProvider.notifier).updateStudentId(
            chat: _currentChat,
            studentId: student.id,
            studentName: student.name,
            studentSurnames: student.surnames);
      }

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      setState(() {
        _student = student;
        _currentChat = _currentChat.copyWith(studentId: student.id);
      });
    } else {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();

        setState(() {
          _errorCode = true;
        });
      }
    }
  }

  void _onQRViewCreated(
      QRViewController controller, BuildContext dialogContext) {
    this.controller = controller;

    try {
      controller.scannedDataStream.first.then((scanData) async {
        if (scanData.code != null) {
          final student = await ref
              .read(chatScreenControllerProvider.notifier)
              .fetchStudent(studentId: scanData.code!);
          print('scanData.code: ${scanData.code}');
          print('student: $student');

          if (student != null) {
            if (mounted) {
              _currentChat = _currentChat.copyWith(studentId: student.id);
              ref.read(chatScreenControllerProvider.notifier).updateStudentId(
                  chat: _currentChat,
                  studentId: student.id,
                  studentName: student.name,
                  studentSurnames: student.surnames);
            }

            if (mounted) {
              Navigator.of(context, rootNavigator: true).pop();
            }

            setState(() {
              _student = student;
              _currentChat = _currentChat.copyWith(studentId: student.id);
            });

            controller.dispose();
          } else {
            print('student is null');
            if (mounted) {
              Navigator.of(context, rootNavigator: true).pop();
              setState(() {
                print('student is null setState');
                _errorCode = true;
              });
              controller.dispose();
            }
          }
        }
      });
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        setState(() {
          _errorCode = true;
        });
        controller.dispose();
      }
    }
  }

  void _startChatFromAboutMe() async {
    final user =
        await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    final communities =
        await ref.read(communitiesNotifierProvider.notifier).fetchCommunities();
    final opportunities = await ref
        .read(opportunitiesNotifierProvider.notifier)
        .fetchOpportunities();
    final educations = await ref
        .read(aboutMeNotifierProvider.notifier)
        .fetchEducationalLevels();

    if (user != null) {
      String prompt = "";

      if (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) {
        final educationLevelName =
            educations.firstWhere((e) => e.id == user.educationalLevel).name;
        prompt += "Mi nivel de estudios actual es $educationLevelName.\n";
      }

      if (user.lastEducation != null && user.lastEducation!.isNotEmpty) {
        prompt +=
            "El nombre de mi última formación superada es ${user.lastEducation}\n";
      }

      if (user.checkDisability ?? false) {
        prompt += "Tengo una discapacidad reconocida \n";
      }

      if (user.moveOutside == Strings.yesAdjacent) {
        prompt +=
            "Tengo disponibilidad para desplazarme a las Comunidades Autónomas adyacentes a ${user.place}\n";
      }
      if (user.moveOutside == Strings.yesEverywhere) {
        if (user.communitiesToMove != null &&
            user.communitiesToMove!.isNotEmpty) {
          final communitiesNames = user.communitiesToMove?.map((communityId) =>
              communities.firstWhere((c) => c.id == communityId).name);
          prompt +=
              "Tengo disponibilidad para desplazarme a las siguientes comunidades autónomas de España: $communitiesNames\n";
        } else {
          prompt +=
              "Tengo disponibilidad para desplazarme a cualquier Comunidad Autónoma de España\n";
        }
      }

      if (user.opportunities != null && user.opportunities!.isNotEmpty) {
        final opportunitiesNames = user.opportunities?.map((opportunityId) =>
            opportunities.firstWhere((o) => o.id == opportunityId).name);
        prompt +=
            "Teniendo todo esto en cuenta, ¿podrías proporcionarme recursos de $opportunitiesNames?";
      } else {
        prompt +=
            "Teniendo todo esto en cuenta, ¿podrías proporcionarme Ofertas Laborales y/o recursos de Formación?";
      }

      _handleSendPressed(prompt);
    }
  }

  void _startChatFromVocacionalDiagnosis() async {
    final user =
        await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    final interests =
        await ref.read(interestsNotifierProvider.notifier).fetchInterests();

    if (user != null) {
      String prompt = "";

      if (user.vocacionalCategories != null &&
          user.vocacionalCategories!.isNotEmpty) {
        final vocacionalText = user.vocacionalCategories
            ?.map((vc) => '${vc.percentage}% ${vc.category}');
        prompt +=
            "Soy una persona con las siguientes vocaciones: $vocacionalText\n";
      }

      if (user.interests != null && user.interests!.isNotEmpty) {
        final interestsNames = user.interests?.map((interestId) =>
            interests.firstWhere((i) => i.id == interestId).name);
        prompt +=
            "Además, tengo interés en las siguientes áreas: $interestsNames\n";
      }

      prompt +=
          "Teniendo todo esto en cuenta, ¿podrías proporcionarme Ofertas Laborales y/o recursos de Formación?";

      _handleSendPressed(prompt);
    }
  }

  bool isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Builders _buildBuilders() {
    return Builders(
        chatAnimatedListBuilder: (context, itemBuilder) {
          return ChatAnimatedListReversed(
            itemBuilder: itemBuilder,
          );
        },
        chatMessageBuilder: (
          context,
          message,
          index,
          animation,
          child, {
          bool? isRemoved,
          required bool isSentByMe,
          MessageGroupStatus? groupStatus,
        }) {
          final isLastMessage = _chatController.messages.isNotEmpty &&
              _chatController.messages.last.id == message.id;
          final isFirstMessageOfTheDay = message.createdAt != null &&
              (index == 0 ||
                  !isSameDay(message.createdAt,
                      _chatController.messages[index - 1].createdAt));

          final actionsRow = message.authorId == _agent.id
              ? Row(
                  children: [
                    const SizedBox(width: 40),
                    LikeDislikeButtons(
                      chatId: _currentChat.id,
                      messageIndex: widget.chatId == 'new' ? index - 1 : index,
                      quality: (message is TextMessage &&
                              message.metadata?['quality'] != null)
                          ? message.metadata!['quality']
                          : null,
                    ),
                    const SizedBox(width: 16),
                    CopyButton(
                        textToCopy: (message as TextMessage).text,
                        chatId: _currentChat.id),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Leer en voz alta',
                      child: TextToSpeechButton(
                          text: message.text, chatId: _currentChat.id),
                    )
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    CopyButton(
                        textToCopy: (message as TextMessage).text,
                        chatId: _currentChat.id),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Leer en voz alta',
                      child: TextToSpeechButton(
                          text: message.text, chatId: _currentChat.id),
                    )
                  ],
                );

          return _MessageHoverRegion(
            alwaysVisible: isLastMessage,
            builder: (actionsVisible) => ChatMessage(
              topWidget: isFirstMessageOfTheDay
                  ? Align(
                      alignment: Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 32.0, bottom: 16.0),
                        child: CustomTextTitle(
                          text: DateFormat("d 'de' MMMM", 'es_ES')
                              .format(message.createdAt!),
                          fontSize: 14,
                          color: AppColors.chatDarkGray,
                        ),
                      ))
                  : null,
              message: message,
              index: index,
              animation: animation,
              isRemoved: isRemoved,
              groupStatus: groupStatus,
              bottomWidget:
                  loading && isLastMessage && message.authorId == _user.id
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12.0),
                          child: _buildAssistantLoadingMessage(),
                        )
                      : Column(
                          children: [
                            const SizedBox(
                              height: 16.0,
                            ),
                            AnimatedOpacity(
                              opacity: actionsVisible ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeInOut,
                              child: actionsRow,
                            ),
                          ],
                        ),
              child: child,
            ),
          );
        },
        textMessageBuilder: (
          context,
          message,
          index, {
          required bool isSentByMe,
          MessageGroupStatus? groupStatus,
        }) {
          final flyerMessage = CustomFlyerChatTextMessage(
            message: message,
            index: index,
            showStatus: false,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft:
                  Radius.circular(message.authorId == _agent.id ? 0 : 20),
              bottomRight:
                  Radius.circular(message.authorId == _agent.id ? 20 : 0),
            ),
            receivedLinksColor: AppColors.orange,
            sentLinksColor: Colors.white,
            // onLinkTap vacío porque lo manejamos internamente en el CustomFlyerChatMessage (probablemente lo arreglen en la librería en algún momento)
            onLinkTap: (_, __) {},
          );

          if (message.authorId == _agent.id) {
            return Row(
              mainAxisAlignment: message.authorId == _agent.id
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundImage: NetworkImage(_agent.imageSource!),
                ),
                const SizedBox(width: 8),
                Flexible(
                  //SizedBox(
                  //width: MediaQuery.of(context).size.width * 0.2,
                  child: flyerMessage,
                ),
              ],
            );
          }

          return flyerMessage;
        },
        // Por ahora borramos el Composer de aquí y lo añadimos a mano en el Scaffold debajo del Chat
        // para que no se comporte raro el Layout al modificar el Composer por defecto
        composerBuilder: (context) => SizedBox.shrink(),
        emptyChatListBuilder: (context) => widget.chatId == 'newFromAboutMe' ||
                widget.chatId == 'newFromVocacionalDiagnosis'
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.orange,
                ),
              )
            : Container());
  }

  Widget _buildAssistantLoadingMessage() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundImage: NetworkImage(_agent.imageSource!),
        ),
        const SizedBox(width: 8),
        const CustomRoundedContainer(
          borderColor: Colors.transparent,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          child: SizedBox(
            width: 20,
            child: LoadingIndicator(
              indicatorType: Indicator.ballPulseSync,
              colors: [AppColors.orange],
            ),
          ),
        )
      ],
    );
  }
}

class LikeDislikeButtons extends ConsumerStatefulWidget {
  final String chatId;
  final int messageIndex;
  final String? quality;

  const LikeDislikeButtons({
    super.key,
    required this.chatId,
    required this.messageIndex,
    this.quality,
  });

  @override
  ConsumerState<LikeDislikeButtons> createState() => _LikeDislikeButtonsState();
}

class _LikeDislikeButtonsState extends ConsumerState<LikeDislikeButtons> {
  bool _isLiked = false;
  bool _isDisliked = false;

  @override
  void initState() {
    super.initState();
    if (widget.quality == 'like') {
      _isLiked = true;
    } else if (widget.quality == 'dislike') {
      _isDisliked = true;
    }
  }

  void _setQuality(String quality) async {
    await ref.read(chatRepositoryProvider).updateMessageQuality(
          chatId: widget.chatId,
          messageIndex: widget.messageIndex,
          quality: quality,
        );
  }

  void _toggleLike() {
    setState(() {
      _isLiked = !_isLiked;
      if (_isLiked) {
        _isDisliked = false;
        _setQuality('like');
        ref
            .read(analyticsServiceProvider)
            .logChatThumbsUp(chatId: widget.chatId);
      } else {
        _setQuality('');
      }
    });
  }

  void _toggleDislike() {
    setState(() {
      _isDisliked = !_isDisliked;
      if (_isDisliked) {
        _isLiked = false;
        _setQuality('dislike');
        ref
            .read(analyticsServiceProvider)
            .logChatThumbsDown(chatId: widget.chatId);
      } else {
        _setQuality('');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Tooltip(
          message: 'Respuesta correcta',
          child: GestureDetector(
            onTap: _toggleLike,
            child: Image.asset(
              _isLiked
                  ? 'assets/icon_like_chat_on.png'
                  : 'assets/icon_like_chat.png',
              width: 18,
              height: 18,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Respuesta incorrecta',
          child: GestureDetector(
            onTap: _toggleDislike,
            child: Image.asset(
              _isDisliked
                  ? 'assets/icon_dislike_chat_on.png'
                  : 'assets/icon_dislike_chat.png',
              width: 18,
              height: 18,
            ),
          ),
        ),
      ],
    );
  }
}

class CopyButton extends ConsumerStatefulWidget {
  final String textToCopy;
  final String chatId;

  const CopyButton({super.key, required this.textToCopy, required this.chatId});

  @override
  ConsumerState<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends ConsumerState<CopyButton> {
  bool _copied = false;

  void _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: widget.textToCopy));
    ref.read(analyticsServiceProvider).logChatCopyText(
          chatId: widget.chatId,
          copiedText: widget.textToCopy,
        );
    setState(() {
      _copied = true;
    });
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() {
        _copied = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Copiar',
      child: GestureDetector(
        onTap: _handleCopy,
        child: Image.asset(
          _copied ? 'assets/icon_copy_on.png' : 'assets/icon_copy_chat.png',
          width: 18,
          height: 18,
        ),
      ),
    );
  }
}

/// Keeps a message's action row hidden until the mouse hovers over it,
/// unless [alwaysVisible] forces it to stay shown (the last message in chat).
class _MessageHoverRegion extends StatefulWidget {
  final bool alwaysVisible;
  final Widget Function(bool actionsVisible) builder;

  const _MessageHoverRegion({
    required this.alwaysVisible,
    required this.builder,
  });

  @override
  State<_MessageHoverRegion> createState() => _MessageHoverRegionState();
}

class _MessageHoverRegionState extends State<_MessageHoverRegion> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: widget.builder(widget.alwaysVisible || _hovering),
    );
  }
}
