import 'dart:async';

import 'package:app/constants/colors.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
import 'package:app/util/encryption.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:loading_indicator/loading_indicator.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';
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

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({
    required this.chatId,
    required this.agentFirstName,
    required this.agentImageUrl,
    required this.welcomeText,
    this.onExit,
    this.onChatDeleted,
    Key? key,
  }) : super(key: key);

  final String chatId;
  final String agentFirstName;
  final String agentImageUrl;
  final String welcomeText;
  final VoidCallback? onExit;
  final VoidCallback? onChatDeleted;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

final composerHeightNotifierProvider = ChangeNotifierProvider(
      (ref) => ComposerHeightNotifier(),
);

class _ChatPageState extends ConsumerState<ChatPage> {
  String? _pendingMessageId;
  final Map<String, DateTime> _pendingMessageSentAt = {};
  bool loading = false;
  bool _isPersonalizedMode = true;
  late Conversation.Chat _currentChat = Conversation.Chat(id: '', studentId: '',
      studentName: '', studentSurnames: '',
      userId: '', createdate: DateTime.now(), lastupdate: DateTime.now(), title: '',
      messages: const [], avatar: '');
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
    Future.microtask(() async{
      _completeUser = await ref.read(chatScreenControllerProvider.notifier).fetchUser();
      if (_completeUser != null) {
        ref.read(seedInitializationProvider(_completeUser!.id));
      }
      setState(() {});
    });

    if (widget.chatId == 'new') {
      _user = User(
          name: 'You',
          id: 'uniqueUserId',
          imageSource: widget.agentImageUrl);
      _showWelcomeMessage();
    } else if (widget.chatId == 'newFromAboutMe') {
      _user = User(
          name: 'You',
          id: 'uniqueUserId',
          imageSource: widget.agentImageUrl);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startChatFromAboutMe();
      });
    } else if (widget.chatId == 'newFromVocacionalDiagnosis') {
      _user = User(
          name: 'You',
          id: 'uniqueUserId',
          imageSource: widget.agentImageUrl);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startChatFromVocacionalDiagnosis();
      });
    } else {
      Future.microtask(() {
        ref.read(chatScreenControllerProvider.notifier).watchChat(chatId: widget.chatId).listen((event) {
          if (event != null) {
            setState(() {
              _user = User(name: 'You', id: event.userId, imageSource: widget.agentImageUrl);
              _currentChat = event;
              _getStudent(_currentChat.studentId);
            });

            if (_chatController.messages.isEmpty && event.messages.isNotEmpty) {
              final chatMessages = event.messages.map((message) {
                final seed = ref.read(encryptionSeedProvider);
                final displayText = deobfuscate(seed, message.content);

                return TextMessage(
                    id: const Uuid().v4(),
                    authorId: message.role == 'user' ? _user.id : _agent.id,
                    text: displayText,
                    createdAt: message.date,
                    metadata: {
                      'quality': message.quality,
                    }
                );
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
    final chat = ref.read(chatScreenControllerProvider.notifier).watchChat(chatId: chatId);
    _chatSubscription = chat.listen((event) {
      if (event != null && event.messages.isNotEmpty) {
        final message = event.messages.first;

        final seed = ref.read(encryptionSeedProvider);
        final displayText = deobfuscate(seed, message.content);

        final existingMessageIndex = _chatController.messages.indexWhere((m) =>
        m is TextMessage &&
            m.text.trim() == displayText.trim() &&
            m.authorId == (message.role == 'user' ? _user.id : _agent.id)
        );

        final exists = existingMessageIndex != -1;

        if (!exists) {
          if(message.role == 'assistant') {
            _overwriteLastUserMessageDate(event.messages);
          }
          _chatController.insertMessage(TextMessage(
            id: const Uuid().v4(),
            authorId: message.role == 'user' ? _user.id : _agent.id,
            text: displayText,
            createdAt: message.date,
          ));

          if (message.role == 'assistant') {
            final sentAt = _pendingMessageId != null ? _pendingMessageSentAt.remove(_pendingMessageId) : null;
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
          final existing = _chatController.messages[existingMessageIndex] as TextMessage;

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
    final backendUserText = deobfuscate(seed, lastBackendUserMessage.content).trim();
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

    final orderedMessages = [..._chatController.messages]
      ..sort((a, b) => (a.createdAt ?? DateTime.now())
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
    ref.read(analyticsServiceProvider).logChatCopyConversation(chatId: _currentChat.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(Strings.chatCopiedSuccess)),
    );
  }

  Future<String> _shareConversation() {
    return shareChatAndTrack(
      chatId: _currentChat.id,
      logShare: ({required chatId}) =>
          ref.read(analyticsServiceProvider).logChatShareConversation(chatId: chatId),
    );
  }

  void _openShareChatSheet() {
    if (_currentChat.id.isEmpty) return;
    showShareChatSheet(context, _shareConversation());
  }

  void _confirmDeleteCurrentChat() {
    if (_currentChat.id.isEmpty) return;
    showDeleteChatDialog(
      context: context,
      onConfirm: () async {
        try {
          final chatId = _currentChat.id;
          await ref.read(chatRepositoryProvider).deleteChat(chatId: chatId);
          widget.onChatDeleted?.call();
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

  final GlobalKey _chatMenuKey = GlobalKey();

  // Menú anclado justo debajo del botón "...", con borde naranja como en figma
  void _showChatMenu() {
    final box = _chatMenuKey.currentContext!.findRenderObject() as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset(0, box.size.height + 4), ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(const Offset(0, 4)), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    Widget item(Widget leading, String text, Color color) {
      return Row(
        children: [
          leading,
          const SizedBox(width: 12),
          CustomTextSmall(text: text, color: color),
        ],
      );
    }

    showMenu<void>(
      context: context,
      position: position,
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.orange),
      ),
      items: [
        PopupMenuItem<void>(
          onTap: _copyConversationToClipboard,
          child: item(
            const Icon(Icons.copy, color: AppColors.grayForte),
            Strings.copyChatOption,
            AppColors.grayForte,
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => context.push('/support?from=chat'),
          child: item(
            SvgPicture.asset(
              'assets/icon_support.svg',
              width: 24,
              height: 24,
              colorFilter: const ColorFilter.mode(AppColors.grayForte, BlendMode.srcIn),
            ),
            Strings.supportTitle,
            AppColors.grayForte,
          ),
        ),
        PopupMenuItem<void>(
          onTap: _confirmDeleteCurrentChat,
          child: item(
            const Icon(Icons.delete, color: Colors.red),
            Strings.delete,
            Colors.red,
          ),
        ),
      ],
    );
  }

  void _handleSendPressed(String message) {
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
    final seed = ref.read(encryptionSeedProvider);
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

  Future<String?> _createChat(WidgetRef ref, String message, String studentId) async {
    domain_user.User? user = await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    String title = message;
    if (widget.chatId == 'newFromAboutMe' || widget.chatId == 'newFromVocacionalDiagnosis') {
      title = 'Chat personalizado con tu información ${Strings.newChatIcon}';
    }
    String value = await ref.read(chatScreenControllerProvider.notifier).submitChat(title: title,
        userId: user!.id, studentId: _student == null ? studentId : _student!.id,
        studentName: _student == null ? '' : _student!.name,
        studentSurnames: _student == null ? '' : _student!.surnames);
    if (value.isNotEmpty) {
      ref.read(analyticsServiceProvider).logConversationStart(chatId: value);
    }
    setState(() {
      _currentChat = Conversation.Chat(id: value, userId: user.id,
          studentId: _student == null ? studentId : _student!.id,
          studentName: _student == null ? '' : _student!.name,
          studentSurnames: _student == null ? '' : _student!.surnames,
          title: deobfuscate(ref.read(encryptionSeedProvider), title),
          createdate: DateTime.now(), lastupdate: DateTime.now(),
          messages: const [], avatar: '');
    });
    await ref.read(chatScreenControllerProvider.notifier).addChatTitle(
        chat: Conversation.Chat(id: value, userId: user.id,
            studentId: _student == null ? studentId : _student!.id,
            studentName: _student == null ? '' : _student!.name,
            studentSurnames: _student == null ? '' : _student!.surnames,
            title: title,
            createdate: DateTime.now(), lastupdate: DateTime.now(),
            messages: const [], avatar: ''),
        firstMessage: message);
    _currentChat.id.isNotEmpty ? _listenResponses(_currentChat.id) : null;
    await ref.read(chatScreenControllerProvider.notifier).submitMessage(
        chatId: value, role: 'user', content: message, customMode: _isPersonalizedMode || _student != null);
    return value;
  }

  Future<void> _createMessage(WidgetRef ref, String idChat, String content) async {
    await ref.read(chatScreenControllerProvider.notifier).submitMessage(
        chatId: idChat, role: 'user', content: content, customMode: _isPersonalizedMode || _student != null);
    await ref.read(chatScreenControllerProvider.notifier).updateLastUpdate(chat: _currentChat);
  }

  @override
  Widget build(BuildContext context) {

    if (_errorCode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(Strings.writeCodeError),),
        );
        setState(() {
          _errorCode = false;
        });
      });
    }

    if (_completeUser == null){
      return const CircularProgressIndicator();
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundChat,
      body: Column(
        children: [
          if (!kIsWeb)
            Container(
              color: Colors.white,
              height: 32,
            ),
          Container(
            color: Colors.white,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.backgroundChat,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  InkWell(
                    onTap: widget.onExit,
                    borderRadius: BorderRadius.circular(20),
                    child: const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: FaIcon(
                        FontAwesomeIcons.arrowLeft,
                        color: AppColors.grayForte,
                        size: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0,),
                  Expanded(
                    child: _currentChat.title.isNotEmpty
                        ? Consumer(
                          builder: (context, ref, _) {
                            final seed = ref.watch(encryptionSeedProvider);
                            return Text(
                              deobfuscate(seed, _currentChat.title),
                              style: const TextStyle(
                                fontSize: 16,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                                fontWeight: FontWeight.bold,
                                color: AppColors.grayForte,
                                overflow: TextOverflow.ellipsis,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                            );
                          },
                        )
                        : (widget.chatId == 'newFromAboutMe' || widget.chatId == 'newFromVocacionalDiagnosis')
                        ? const Center(child: CircularProgressIndicator(color: AppColors.grayForte))
                        : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          Strings.newChat,
                          style: TextStyle(
                            fontSize: 16,
                            fontStyle: FontStyle.normal,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                            color: AppColors.grayForte,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          Strings.newChatIcon,
                          style: TextStyle(
                            fontFamily: 'EmojiFont',
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Siempre visibles aunque el chat aún no exista; las acciones
                  // que requieren chat hacen guard sobre el id vacío.
                  IconButton(
                    onPressed: _openShareChatSheet,
                    icon: const Icon(Icons.share_outlined, color: AppColors.grayForte),
                    tooltip: 'Compartir conversación',
                  ),
                  IconButton(
                    key: _chatMenuKey,
                    onPressed: _showChatMenu,
                    icon: const Icon(Icons.more_vert, color: AppColors.grayForte),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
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
                        onSurface: Theme.of(context).colorScheme.onSurface,
                        surfaceContainerLow: AppColors.backgroundChat,
                        surfaceContainerHigh: Colors.white,
                      ),
                      typography: ChatTypography.fromThemeData(Theme.of(context)),
                      shape: BorderRadius.zero,
                    ),
                    onMessageSend: _handleSendPressed,
                    builders: _buildBuilders(),
                  ),
                  ),
                ),
                Container(
                  height: 32,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.backgroundChat,
                        AppColors.backgroundChat.withAlpha(0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: CustomComposer(
              showCustomMode: _completeUser?.role != 'Orientador',
              onSend: _handleSendPressed,
              showOrientatorButtons: _completeUser?.role == 'Orientador' && _currentChat.studentId.isEmpty,
              onAddCode: _showEnterCodeDialog,
              onScanQR: _showQRDialog,
              isCustomModeEnabled: _isPersonalizedMode,
              onCustomModeChanged: (value) {
                setState(() {
                  _isPersonalizedMode = value;
                });
              },
              user: _completeUser!,
              onTapMoreAboutMe: () => context.go('/aboutMe'),
            ),
          ),
          (_student == null) ? Container() :
              ResultsButtonIntChat(
                  text: 'Resultados de ${_student!.name} ${_student!.surnames}',
                  avatar: (_student!.avatar != null && _student!.avatar!.isNotEmpty) ? _student!.avatar! : '',
                  icon: Image.asset(
                    'assets/icon_descarga.png',
                    height: 36,
                    color: Colors.orange,
                  ), onTap: () => context.push('/shareResultsOrientator/${_student!.id}')),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.all(20),
              color: Colors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 20),
                  Builder(
                    builder: (scaffoldContext) {
                      return PinCodeTextField(
                        appContext: context,
                        length: 6,
                        obscureText: false,
                        animationType: AnimationType.fade,
                        textStyle: const TextStyle(fontSize: 20),
                        pinTheme: PinTheme(
                          shape: PinCodeFieldShape.box,
                          borderRadius: BorderRadius.circular(8),
                          fieldHeight: 50,
                          fieldWidth: 40,
                          activeFillColor: Colors.white,
                          selectedColor: AppColors.orangeLight,
                          activeColor: AppColors.orange,
                          inactiveColor: AppColors.grayLight,
                        ),
                        animationDuration: const Duration(milliseconds: 300),
                        enableActiveFill: false,
                        onChanged: (value) {
                          code = value;
                        },
                        onCompleted: (code) {
                          _handleCheckUserCodeHash(code, scaffoldContext);
                        },
                      );
                    }
                  ),
                  const SizedBox(height: 20),

                ],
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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
                  cutOutSize: MediaQuery.of(context).size.width < 400 ? 150.0 : 300.0,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleCheckUserCodeHash(String code, BuildContext scaffoldContext) async {
    final student = await ref
        .read(chatScreenControllerProvider.notifier)
        .fetchStudentByHash(hash: code);

    if (student != null) {
      if (mounted) {
        _currentChat = _currentChat.copyWith(studentId: student.id, ); //Aqui hay que meter name y surname
        ref.read(chatScreenControllerProvider.notifier).updateStudentId(
            chat: _currentChat, studentId: student.id, studentName: student.name,
            studentSurnames: student.surnames);
      }

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          context.go('/shareResultsOrientator/${student.id}');
        }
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


  void _onQRViewCreated(QRViewController controller, BuildContext dialogContext) {
    this.controller = controller;

    try
    {
      controller.scannedDataStream.first.then((scanData) async {
        if (scanData.code != null) {
          final student = await ref.read(chatScreenControllerProvider.notifier).fetchStudent(studentId: scanData.code!);
          print('scanData.code: ${scanData.code}');
          print('student: $student');


          if (student != null) {
            if (mounted) {
              _currentChat = _currentChat.copyWith(studentId: student.id);
              ref.read(chatScreenControllerProvider.notifier).updateStudentId(
                  chat: _currentChat, studentId: student.id, studentName: student.name,
                  studentSurnames: student.surnames);
            }

            if (mounted) {
              Navigator.of(context, rootNavigator: true).pop();
            }

            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                context.go('/shareResultsOrientator/${student.id}');
              }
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
    final user = await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    final communities = await ref.read(communitiesNotifierProvider.notifier).fetchCommunities();
    final opportunities = await ref.read(opportunitiesNotifierProvider.notifier).fetchOpportunities();
    final educations = await ref.read(aboutMeNotifierProvider.notifier).fetchEducationalLevels();

    if (user != null) {
      String prompt = "";

      if (user.educationalLevel != null && user.educationalLevel!.isNotEmpty) {
        final educationLevelName = educations.firstWhere((e) => e.id == user.educationalLevel).name;
        prompt += "Mi nivel de estudios actual es $educationLevelName.\n";
      }

      if (user.lastEducation != null && user.lastEducation!.isNotEmpty) {
        prompt += "El nombre de mi última formación superada es ${user.lastEducation}\n";
      }

      if (user.checkDisability ?? false) {
        prompt += "Tengo una discapacidad reconocida \n";
      }

      if (user.moveOutside == Strings.yesAdjacent) {
        prompt += "Tengo disponibilidad para desplazarme a las Comunidades Autónomas adyacentes a ${user.place}\n";
      }
      if (user.moveOutside == Strings.yesEverywhere) {
        if (user.communitiesToMove != null && user.communitiesToMove!.isNotEmpty) {
          final communitiesNames = user.communitiesToMove?.map((communityId) => communities.firstWhere((c) => c.id == communityId).name);
          prompt += "Tengo disponibilidad para desplazarme a las siguientes comunidades autónomas de España: $communitiesNames\n";
        } else {
          prompt += "Tengo disponibilidad para desplazarme a cualquier Comunidad Autónoma de España\n";
        }
      }

      if (user.opportunities != null && user.opportunities!.isNotEmpty) {
        final opportunitiesNames = user.opportunities?.map((opportunityId) => opportunities.firstWhere((o) => o.id == opportunityId).name);
        prompt += "Teniendo todo esto en cuenta, ¿podrías proporcionarme recursos de $opportunitiesNames?";
      } else {
        prompt += "Teniendo todo esto en cuenta, ¿podrías proporcionarme Ofertas Laborales y/o recursos de Formación?";
      }

      _handleSendPressed(prompt);
    }
  }

  void _startChatFromVocacionalDiagnosis() async {
    final user = await ref.read(chatScreenControllerProvider.notifier).fetchUser();
    final interests = await ref.read(interestsNotifierProvider.notifier).fetchInterests();

    if (user != null) {
      String prompt = "";

      if (user.vocacionalCategories != null && user.vocacionalCategories!.isNotEmpty) {
        final vocacionalText = user.vocacionalCategories?.map((vc) => '${vc.percentage}% ${vc.category}');
        prompt += "Soy una persona con las siguientes vocaciones: $vocacionalText\n";
      }

      if (user.interests != null && user.interests!.isNotEmpty) {
        final interestsNames = user.interests?.map((interestId) => interests.firstWhere((i) => i.id == interestId).name);
        prompt += "Además, tengo interés en las siguientes áreas: $interestsNames\n";
      }

      prompt += "Teniendo todo esto en cuenta, ¿podrías proporcionarme Ofertas Laborales y/o recursos de Formación?";

      _handleSendPressed(prompt);
    }
  }

  bool isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _handleBubbleLongPressCopy(TextMessage message) async {
    await Clipboard.setData(ClipboardData(text: message.text));
    ref.read(analyticsServiceProvider).logChatCopyText(
      chatId: _currentChat.id,
      copiedText: message.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(Strings.messageCopiedSuccess),
        duration: Duration(seconds: 2),
      ),
    );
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
        final isLastMessage = _chatController.messages.isNotEmpty && _chatController.messages.last.id == message.id;
        final isFirstMessageOfTheDay = message.createdAt != null &&
            (index == 0 || !isSameDay(message.createdAt, _chatController.messages[index - 1].createdAt));

        return ChatMessage(
          topWidget: isFirstMessageOfTheDay ? Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.only(top: 32.0, bottom: 16.0),
                child: CustomTextTitle(
                  text: DateFormat("d 'de' MMMM", 'es_ES').format(message.createdAt!),
                  fontSize: 14,
                  color: AppColors.chatDarkGray,
                ),
              )
          ): null,
          message: message,
          index: index,
          animation: animation,
          isRemoved: isRemoved,
          groupStatus: groupStatus,
          bottomWidget: loading && isLastMessage && message.authorId == _user.id
              ? Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: _buildAssistantLoadingMessage(),
              )
              : Column(
            children: [
              const SizedBox(height: 16.0,),
              message.authorId == _agent.id
                  ? Row(
                children: [
                  const SizedBox(width: 40),
                  LikeDislikeButtons(
                    chatId: _currentChat.id,
                    messageIndex: widget.chatId == 'new'? index - 1: index,
                    quality: (message is TextMessage && message.metadata?['quality'] != null)
                        ? message.metadata!['quality']
                        : null,
                  ),
                  const SizedBox(width: 16),
                  CopyButton(textToCopy: (message as TextMessage).text, chatId: _currentChat.id),
                  const SizedBox(width: 8),
                  TextToSpeechButton(text: message.text, chatId: _currentChat.id)
                ],
              )
                  : Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CopyButton(textToCopy: (message as TextMessage).text, chatId: _currentChat.id),
                  const SizedBox(width: 8),
                  TextToSpeechButton(text: message.text, chatId: _currentChat.id)
                ],
              ),
            ],
          ),
          child: child,
        );
      },
      textMessageBuilder: (context, message, index, {
        required bool isSentByMe,
        MessageGroupStatus? groupStatus,
      }) {
        final flyerMessage = GestureDetector(
          onLongPress: () => _handleBubbleLongPressCopy(message as TextMessage),
          child: CustomFlyerChatTextMessage(
            message: message,
            index: index,
            showStatus: false,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(message.authorId == _agent.id ? 0: 20),
              bottomRight: Radius.circular(message.authorId == _agent.id ? 20: 0),
            ),
            onLinkTap: (url, _) => launchUrlString(url),
          ),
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
              Flexible(//SizedBox(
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
      composerBuilder: (context) => const SizedBox.shrink(),
      emptyChatListBuilder: (context) => widget.chatId == 'newFromAboutMe' || widget.chatId == 'newFromVocacionalDiagnosis'
          ? const Center(child: CircularProgressIndicator(color: AppColors.orange,),)
          : Container()
    );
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
        ref.read(analyticsServiceProvider).logChatThumbsUp(chatId: widget.chatId);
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
        ref.read(analyticsServiceProvider).logChatThumbsDown(chatId: widget.chatId);
      } else {
        _setQuality('');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: _toggleLike,
          child: Image.asset(
            _isLiked
                ? 'assets/icon_like_chat_on.png'
                : 'assets/icon_like_chat.png',
            width: 18,
            height: 18,
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _toggleDislike,
          child: Image.asset(
            _isDisliked
                ? 'assets/icon_dislike_chat_on.png'
                : 'assets/icon_dislike_chat.png',
            width: 18,
            height: 18,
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
    return GestureDetector(
      onTap: _handleCopy,
      child: Image.asset(
        _copied
            ? 'assets/icon_copy_on.png'
            : 'assets/icon_copy_chat.png',
        width: 18,
        height: 18,
      ),
    );
  }
}