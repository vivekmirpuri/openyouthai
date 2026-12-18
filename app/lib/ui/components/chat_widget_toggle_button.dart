import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../constants/strings.dart';
import '../screens/chat.dart';

class ChatWithToggleButton extends StatefulWidget {

  final String chatId;

  const ChatWithToggleButton({Key? key, required this.chatId}) : super(key: key);

  @override
  _ChatWithToggleButtonState createState() => _ChatWithToggleButtonState();
}

class _ChatWithToggleButtonState extends State<ChatWithToggleButton> {

  @override
  Widget build(BuildContext context) {
    return ChatPopUp(
      chatId: widget.chatId,
      agentFirstName: "YoüthAI",
      agentImageUrl: Strings.logoYouthaiChatUrl,
      welcomeText: Strings.chatWelcome,
    );
  }
}

class OpenChatButton extends StatelessWidget {
  const OpenChatButton({required this.onPressed,
    Key? key}) : super(key: key);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: ElevatedButton.icon(
        style: ButtonStyle(
          padding: MaterialStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
          ),
        ),
        onPressed: onPressed,
        icon: const FaIcon(FontAwesomeIcons.solidMessage),
        label: const Text(
          'Hola, ¿en qué puedo ayudarte?',
          style: TextStyle(
            fontSize: 18,
          ),
        ),
      ),
    );
  }
}

class ChatPopUp extends StatelessWidget {
  const ChatPopUp({
    required this.chatId,
    required this.agentFirstName,
    required this.agentImageUrl,
    required this.welcomeText,
    Key? key,
  }) : super(key: key);

  final String chatId;
  final String agentFirstName;
  final String agentImageUrl;
  final String welcomeText;

  @override
  Widget build(BuildContext context) {
    return ChatPage(
      chatId: chatId,
      agentFirstName: agentFirstName,
      agentImageUrl: agentImageUrl,
      welcomeText: welcomeText,
      onExit: () {
        context.go('/onboarding/true');
      },
      onChatDeleted: () {
        context.go('/onboarding/true');
      },
    );
  }
}
