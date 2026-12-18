import 'package:app/domain/user.dart';
import 'package:app/ui/components/voice_record_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../constants/colors.dart';
import '../../constants/strings.dart';

class CustomComposer extends StatefulWidget {
  final void Function(String message) onSend;
  final bool showOrientatorButtons;
  final VoidCallback? onAddCode;
  final VoidCallback? onScanQR;
  final bool showCustomMode;
  final bool isCustomModeEnabled;
  final ValueChanged<bool>? onCustomModeChanged;
  final User user;
  final VoidCallback? onTapMoreAboutMe;

  const CustomComposer({
    super.key,
    required this.onSend,
    this.showOrientatorButtons = false,
    this.onAddCode,
    this.onScanQR,
    required this.showCustomMode,
    this.isCustomModeEnabled = true,
    this.onCustomModeChanged,
    required this.user,
    this.onTapMoreAboutMe,
  });

  @override
  State<CustomComposer> createState() => _CustomComposerState();
}

class _CustomComposerState extends State<CustomComposer> {
  final _controller = TextEditingController();
  bool _sendButtonVisible = false;
  late TapGestureRecognizer _professionalMatchRecognizer;
  late TapGestureRecognizer _aboutMeRecognizer;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTextControllerChange);
    _aboutMeRecognizer = TapGestureRecognizer()
      ..onTap = widget.onTapMoreAboutMe;
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTextControllerChange);
    _controller.dispose();
    _aboutMeRecognizer.dispose();
    super.dispose();
  }

  void _handleTextControllerChange() {
    setState(() {
      _sendButtonVisible = _controller.text.trim().isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final defaultStyle = Theme.of(context).textTheme.bodyMedium!;
    final linkStyle = defaultStyle.copyWith(
        //color: AppColors.orange,
        decoration: TextDecoration.underline,
        fontWeight: FontWeight.w600);

    // Escala tipografía, iconos y paddings según el ancho de pantalla,
    // para que la caja de mensaje no se vea diminuta en monitores grandes.
    final screenWidth = MediaQuery.of(context).size.width;
    final scale = (screenWidth / 1440).clamp(1.0, 1.5);
    final fontSize = 16.0 * scale;
    final sendIconSize = 24.0 * scale;
    final contentPadding =
        EdgeInsets.fromLTRB(16 * scale, 16 * scale, 56 * scale, 16 * scale);

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: InputDecorationTheme(
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(color: AppColors.orange, width: 1),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(color: AppColors.orange, width: 2),
          ),
          enabledBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(color: AppColors.orange, width: 1),
          ),
          filled: true,
          fillColor: Colors.white,
          hintStyle: TextStyle(color: AppColors.greyDark, fontSize: fontSize),
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: AppColors.black,
          selectionColor: AppColors.grayExtraLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16.0, left: 8, right: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: Stack(
                children: [
                  Focus(
                    onKeyEvent: _handleKeyEvent,
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      style:
                          TextStyle(color: AppColors.black, fontSize: fontSize),
                      decoration: InputDecoration(
                        hintText: Strings.inputMessageHint,
                        contentPadding: contentPadding,
                        border: const OutlineInputBorder(
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8 * scale,
                    bottom: 8 * scale,
                    child: _sendButtonVisible
                        ? InkWell(
                            onTap: _sendMessage,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.0 * scale,
                                  vertical: 8.0 * scale),
                              child: FaIcon(FontAwesomeIcons.paperPlane,
                                  color: AppColors.orange, size: sendIconSize),
                            ),
                          )
                        : VoiceRecordButton(
                            scale: scale,
                            onTextRecognized: (text) {
                              _controller.text = text;
                              _controller.selection = TextSelection.collapsed(
                                  offset: _controller.text.length);
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.showCustomMode)
            Padding(
              padding: const EdgeInsets.only(top: 8.0, left: 8.0, right: 8.0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12.0, 2.0, 4.0, 2.0),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF8ED),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
                        child: widget.user.hasAboutMeCompleted()
                            ? Text(
                                widget.isCustomModeEnabled
                                    ? Strings.personalizedModeActivated
                                    : Strings.personalizedModeDisabled,
                                style: const TextStyle(
                                  color: AppColors.greyDark,
                                  fontSize: 11,
                                ),
                              )
                            : Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                        text: 'Rellena el apartado de '),
                                    TextSpan(
                                        text: 'Cuéntanos más sobre ti',
                                        style: linkStyle,
                                        recognizer: _aboutMeRecognizer),
                                    const TextSpan(
                                        text:
                                            ' y personaliza tu búsqueda en este botón.'),
                                  ],
                                  style: defaultStyle.copyWith(fontSize: 11),
                                ),
                              ),
                      ),
                    ),
                    SizedBox(
                      width: 59 * 0.45,
                      height: 32 * 0.45,
                      child: FittedBox(
                        child: CupertinoSwitch(
                          value: widget.isCustomModeEnabled,
                          activeTrackColor: AppColors.orange,
                          onChanged: widget.onCustomModeChanged,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.showOrientatorButtons)
            Padding(
              padding: const EdgeInsets.only(left: 8.0, top: 24),
              child: Wrap(
                runAlignment: WrapAlignment.start,
                runSpacing: 10,
                spacing: 10,
                children: [
                  if (widget.onAddCode != null)
                    _addButton(widget.onAddCode!, Strings.writeCode),
                  if (widget.onScanQR != null)
                    _scanQRButton(widget.onScanQR!, Strings.scanQR),
                ],
              ),
            ),
          const SizedBox(height: 24.0),
        ],
      ),
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        _insertNewLine();
        return KeyEventResult.handled;
      }
      _sendMessage();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _insertNewLine() {
    final text = _controller.text;
    final selection = _controller.selection;
    final newText = text.replaceRange(selection.start, selection.end, '\n');
    final newOffset = selection.start + 1;
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }

  void _sendMessage() {
    final message = _controller.text.trim();
    if (message.isNotEmpty) {
      widget.onSend(message);
      _controller.clear();
    }
  }

  Widget _addButton(VoidCallback onTap, String title) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        side: const BorderSide(
          color: AppColors.grayForte,
          width: 1,
        ),
      ),
      child: SizedBox(
        width: 150,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.grayForte,
                fontWeight: FontWeight.w400,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(
              "assets/icon_code_gray.png",
              width: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanQRButton(VoidCallback onTap, String title) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        side: const BorderSide(
          color: AppColors.grayForte,
          width: 1,
        ),
      ),
      child: SizedBox(
        width: 100,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.grayForte,
                fontWeight: FontWeight.w400,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(
              "assets/icon_qr_gray.png",
              width: 16,
            ),
          ],
        ),
      ),
    );
  }

  bool _isAboutMeCompleted(User user) {
    return (user.educationalLevel != null &&
            user.educationalLevel!.isNotEmpty) &&
        (user.lastEducation != null && user.lastEducation!.isNotEmpty) &&
        (user.opportunities != null && user.opportunities!.isNotEmpty) &&
        (user.disability != null && user.disability!.isNotEmpty) &&
        (user.moveOutside != null && user.moveOutside!.isNotEmpty);
  }

  bool _isProfessionalMatchCompleted(User user) {
    return (user.vocacionalCategories != null &&
            user.vocacionalCategories!.isNotEmpty) &&
        (user.vocacionalCards != null && user.vocacionalCards!.isNotEmpty);
  }
}
