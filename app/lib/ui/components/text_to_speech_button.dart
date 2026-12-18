import 'package:app/constants/colors.dart';
import 'package:app/data/analytics_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:html' as html;

/// IMPORTANTE: Si no está funcionando este botón en mobile, hay que hacer un "flutter clean" y un "flutter pub get"
/// La primera vez que implementamos estos cambios hay que resetear el caché así, porque si no no funciona em móvil
class TextToSpeechButton extends ConsumerStatefulWidget {
  final String text;
  final String chatId;

  const TextToSpeechButton({super.key, required this.text, required this.chatId});

  @override
  ConsumerState<TextToSpeechButton> createState() => _TextToSpeechButtonState();
}

class _TextToSpeechButtonState extends ConsumerState<TextToSpeechButton> with SingleTickerProviderStateMixin {
  final  double _mainPadding = 8.0;
  final double _iconSize = 24.0;

  // flutter_tts routes platform events through a single static MethodChannel,
  // so only the most recently constructed FlutterTts() instance receives
  // callbacks. Sharing one instance and dispatching to whichever button is
  // active avoids other buttons getting stuck in a loading state forever.
  static final FlutterTts _tts = FlutterTts();
  static _TextToSpeechButtonState? _activeState;
  static bool _handlersInitialized = false;

  bool _isSpeaking = false;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _circleAnimation;

  html.EventListener? _beforeUnloadListener;

  @override
  void initState() {
    super.initState();
    _setupTts();
    _setupWebGuards();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _circleAnimation = Tween<double>(begin: 2.0, end: _mainPadding).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _animationController.repeat(reverse: true);
  }

  Future<void> _setupTts() async {
    if (_handlersInitialized) return;
    _handlersInitialized = true;
    _tts.setStartHandler(() => _activeState?._updatePlaybackState(
      isSpeaking: true,
      isLoading: false,
    ));
    _tts.setCompletionHandler(() => _activeState?._updatePlaybackState(
      isSpeaking: false,
      isLoading: false,
    ));
    _tts.setCancelHandler(() => _activeState?._updatePlaybackState(
      isSpeaking: false,
      isLoading: false,
    ));
    _tts.setErrorHandler((msg) {
      debugPrint("TTS error: $msg");
      _activeState?._updatePlaybackState(isSpeaking: false, isLoading: false);
    });
  }

  void _updatePlaybackState({required bool isSpeaking, required bool isLoading}) {
    if (!mounted) return;
    setState(() {
      _isSpeaking = isSpeaking;
      _isLoading = isLoading;
    });
  }

  void _setupWebGuards() {
    if (!kIsWeb) return;

    _beforeUnloadListener = (event) {
      _tts.stop();
    };
    html.window.addEventListener('beforeunload', _beforeUnloadListener!, true);
  }

  Future<void> _toggleSpeak() async {
    if (_isSpeaking && _activeState == this) {
      await _tts.stop();
      return;
    }
    _activeState?._updatePlaybackState(isSpeaking: false, isLoading: false);
    _activeState = this;
    ref.read(analyticsServiceProvider).logChatAudioText(
      chatId: widget.chatId,
      spokenText: widget.text,
    );
    await _tts.stop();
    await _tts.speak(widget.text);
  }

  @override
  void dispose() {
    if (_activeState == this) {
      _tts.stop();
      _activeState = null;
    }
    _animationController.dispose();
    if (kIsWeb) {
      if (_beforeUnloadListener != null) {
        html.window.removeEventListener('beforeunload', _beforeUnloadListener!, true);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        setState(() {
          _isLoading = true;
        });
        _toggleSpeak();
      },
      child: Row(
        children: [
          _isLoading? Padding(
            padding: EdgeInsets.all(_mainPadding),
            child: SizedBox(width: _iconSize, height: _iconSize, child: CircularProgressIndicator(color: AppColors.orange)),
          ):
          _isSpeaking
              ? AnimatedBuilder(
            animation: _circleAnimation,
            builder: (context, child) {
              return
                  SizedBox(
                    width: _iconSize + (2 * _mainPadding),
                    height: _iconSize + (2 * _mainPadding),
                    child: Center(
                      child: Container(
                        width: _iconSize + _circleAnimation.value,
                        height: _iconSize + _circleAnimation.value,
                        decoration: const BoxDecoration(
                          color: AppColors.orange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.stop,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
            },
          )
              : Padding(
                padding: EdgeInsets.all(_mainPadding),
                child: Icon(Icons.volume_up_outlined, color: AppColors.orange, size: _iconSize),
              ),
        ],
      ),
    );
  }
}
