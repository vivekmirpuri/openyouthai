/*import 'package:app/constants/colors.dart';
import 'package:app/constants/strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';

/* TODO: Clase copiada de la librería FLUTTER_CHAT_UI para modificar el Input():
          · Se le puso el Theme que está definido en chat_desktop.dart en DefaultChatTheme
          · Se le cambió el alto (minLines = 3)

   TODO: En el futuro habrá que migrar a la nueva versión de la librería y probablemente
          ya tenga estas funcionalidades y podamos eliminar esta clase
*/

/// A class that represents bottom bar widget with a text field, attachment and
/// send buttons inside. By default hides send button when text field is empty.
class CustomInput extends StatefulWidget {
  /// Creates [Input] widget.
  const CustomInput({
    super.key,
    this.isAttachmentUploading,
    this.onAttachmentPressed,
    required this.onSendPressed,
    this.options = const InputOptions(),
  });

  /// Whether attachment is uploading. Will replace attachment button with a
  /// [CircularProgressIndicator]. Since we don't have libraries for
  /// managing media in dependencies we have no way of knowing if
  /// something is uploading so you need to set this manually.
  final bool? isAttachmentUploading;

  /// See [AttachmentButton.onPressed].
  final VoidCallback? onAttachmentPressed;

  /// Will be called on [SendButton] tap. Has [types.PartialText] which can
  /// be transformed to [types.TextMessage] and added to the messages list.
  final void Function(types.PartialText) onSendPressed;

  /// Customisation options for the [Input].
  final InputOptions options;

  @override
  State<CustomInput> createState() => _InputState();
}

/// [CustomInput] widget state.
class _InputState extends State<CustomInput> {
  late final _inputFocusNode = FocusNode(
    onKeyEvent: (node, event) {
      if (event.physicalKey == PhysicalKeyboardKey.enter &&
          !HardwareKeyboard.instance.physicalKeysPressed.any(
                (el) => <PhysicalKeyboardKey>{
              PhysicalKeyboardKey.shiftLeft,
              PhysicalKeyboardKey.shiftRight,
            }.contains(el),
          )) {
        if (kIsWeb && _textController.value.isComposingRangeValid) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) {
          _handleSendPressed();
        }
        return KeyEventResult.handled;
      } else {
        return KeyEventResult.ignored;
      }
    },
  );

  bool _sendButtonVisible = false;
  late TextEditingController _textController;

  final isMobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  
  @override
  void initState() {
    super.initState();

    _textController = widget.options.textEditingController ?? InputTextFieldController();
    _handleSendButtonVisibilityModeChange();
  }

  void _handleSendButtonVisibilityModeChange() {
    _textController.removeListener(_handleTextControllerChange);
    if (widget.options.sendButtonVisibilityMode ==
        SendButtonVisibilityMode.hidden) {
      _sendButtonVisible = false;
    } else if (widget.options.sendButtonVisibilityMode ==
        SendButtonVisibilityMode.editing) {
      _sendButtonVisible = _textController.text.trim() != '';
      _textController.addListener(_handleTextControllerChange);
    } else {
      _sendButtonVisible = true;
    }
  }

  void _handleSendPressed() {
    final trimmedText = _textController.text.trim();
    if (trimmedText != '') {
      final partialText = types.PartialText(text: trimmedText);
      widget.onSendPressed(partialText);

      if (widget.options.inputClearMode == InputClearMode.always) {
        _textController.clear();
      }
    }
  }

  void _handleTextControllerChange() {
    setState(() {
      _sendButtonVisible = _textController.text.trim() != '';
    });
  }

  Widget _inputBuilder() {
    final query = MediaQuery.of(context);
    final buttonPadding = const DefaultChatTheme()
        .inputPadding
        .copyWith(left: 16, right: 16);
    final safeAreaInsets = widget.options.usesSafeArea && isMobile
        ? EdgeInsets.fromLTRB(
      query.padding.left,
      0,
      query.padding.right,
      query.viewInsets.bottom + query.padding.bottom,
    )
        : EdgeInsets.zero;
    final textPadding = const DefaultChatTheme()
        .inputPadding
        .copyWith(left: 0, right: 0)
        .add(
      EdgeInsets.fromLTRB(
        widget.onAttachmentPressed != null ? 0 : 24,
        0,
        _sendButtonVisible ? 0 : 24,
        0,
      ),
    );

    return Stack(
      children: [
        Focus(
          autofocus: !widget.options.autofocus,
          child: Padding(
            padding: const DefaultChatTheme().inputMargin,
            child: Material(
              borderRadius: BorderRadius.circular(0),
              color: AppColors.backgroundChat,
              surfaceTintColor:
              const DefaultChatTheme().inputSurfaceTintColor,
              elevation: const DefaultChatTheme().inputElevation,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.backgroundChat,
                  borderRadius: BorderRadius.circular(0),
                ),
                padding: safeAreaInsets,
                child: Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    if (widget.onAttachmentPressed != null)
                      AttachmentButton(
                        isLoading: widget.isAttachmentUploading ?? false,
                        onPressed: widget.onAttachmentPressed,
                        padding: buttonPadding,
                      ),
                    Expanded(
                      child: Padding(
                        padding: textPadding,
                        child: TextField(
                          enabled: widget.options.enabled,
                          autocorrect: widget.options.autocorrect,
                          autofocus: widget.options.autofocus,
                          enableSuggestions: widget.options.enableSuggestions,
                          controller: _textController,
                          cursorColor: AppColors.black,
                          decoration: InputDecoration(
                            alignLabelWithHint: true,
                            labelStyle: const TextStyle(color: AppColors.greyDark),
                            isDense: true,
                            labelText: Strings.inputMessageHint,
                            hintStyle: const TextStyle(color: Colors.transparent,),
                            hintText: Strings.inputMessageHint,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: AppColors.orange, width: 1),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: AppColors.orange, width: 1),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: AppColors.orange, width: 1),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          )
                              .copyWith(
                            hintStyle: const DefaultChatTheme()
                                .inputTextStyle
                                .copyWith(
                              color: AppColors.black
                                  .withOpacity(0.5),
                            ),
                            hintText: const ChatL10nEs().inputPlaceholder,
                          ),
                          focusNode: _inputFocusNode,
                          keyboardType: widget.options.keyboardType,
                          maxLines: 5,
                          minLines: 3,
                          textAlign: TextAlign.start,
                          onChanged: widget.options.onTextChanged,
                          onTap: widget.options.onTextFieldTap,
                          style: const DefaultChatTheme()
                              .inputTextStyle
                              .copyWith(
                            color: AppColors.black,
                          ),
                          textCapitalization: TextCapitalization.sentences,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: buttonPadding.bottom + buttonPadding.top + 24,
                      ),
                      child: Visibility(
                        visible: _sendButtonVisible,
                        child: SendButton(
                          onPressed: _handleSendPressed,
                          padding: buttonPadding,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }


  @override
  void didUpdateWidget(covariant CustomInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.options.sendButtonVisibilityMode !=
        oldWidget.options.sendButtonVisibilityMode) {
      _handleSendButtonVisibilityModeChange();
    }
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => _inputFocusNode.requestFocus(),
    child: _inputBuilder(),
  );
}

@immutable
class InputOptions {
  const InputOptions({
    this.inputClearMode = InputClearMode.always,
    this.keyboardType = TextInputType.multiline,
    this.onTextChanged,
    this.onTextFieldTap,
    this.sendButtonVisibilityMode = SendButtonVisibilityMode.editing,
    this.textEditingController,
    this.autocorrect = true,
    this.autofocus = false,
    this.enableSuggestions = true,
    this.enabled = true,
    this.usesSafeArea = true,
  });

  /// Controls the [Input] clear behavior. Defaults to [InputClearMode.always].
  final InputClearMode inputClearMode;

  /// Controls the [Input] keyboard type. Defaults to [TextInputType.multiline].
  final TextInputType keyboardType;

  /// Will be called whenever the text inside [TextField] changes.
  final void Function(String)? onTextChanged;

  /// Will be called on [TextField] tap.
  final VoidCallback? onTextFieldTap;

  /// Controls the visibility behavior of the [SendButton] based on the
  /// [TextField] state inside the [Input] widget.
  /// Defaults to [SendButtonVisibilityMode.editing].
  final SendButtonVisibilityMode sendButtonVisibilityMode;

  /// Custom [TextEditingController]. If not provided, defaults to the
  /// [InputTextFieldController], which extends [TextEditingController] and has
  /// additional fatures like markdown support. If you want to keep additional
  /// features but still need some methods from the default [TextEditingController],
  /// you can create your own [InputTextFieldController] (imported from this lib)
  /// and pass it here.
  final TextEditingController? textEditingController;

  /// Controls the [TextInput] autocorrect behavior. Defaults to [true].
  final bool autocorrect;

  /// Whether [TextInput] should have focus. Defaults to [false].
  final bool autofocus;

  /// Controls the [TextInput] enableSuggestions behavior. Defaults to [true].
  final bool enableSuggestions;

  /// Controls the [TextInput] enabled behavior. Defaults to [true].
  final bool enabled;

  /// Controls the [Input] usesSafeArea behavior. Defaults to [true].
  final bool usesSafeArea;
}*/
