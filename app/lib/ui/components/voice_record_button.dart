import 'package:app/env/emuladores.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:html' as html;
import 'package:app/constants/colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// IMPORTANTE: Si no está funcionando este botón en mobile, hay que hacer un "flutter clean" y un "flutter pub get"
/// La primera vez que implementamos estos cambios hay que resetear el caché así, porque si no no funciona em móvil el _speech.initialize()
class VoiceRecordButton extends StatefulWidget {
  final Function(String) onTextRecognized;
  final double scale;

  const VoiceRecordButton({super.key, required this.onTextRecognized, this.scale = 1.0});

  @override
  State<VoiceRecordButton> createState() => _VoiceRecordButtonState();
}

class _VoiceRecordButtonState extends State<VoiceRecordButton>
    with SingleTickerProviderStateMixin {
  // Si modificamos estas medidas, reajustar el Send Button también
  double get _mainPadding => 8.0 * widget.scale;
  double get _iconSize => 24.0 * widget.scale;

  bool _isListening = false;
  final _recorder = Record();
  late SpeechToText _speech;
  bool _isSpeechAvailable = false;

  late AnimationController _animationController;
  late Animation<double> _circleAnimation;

  @override
  void initState() {
    super.initState();
    _speech = SpeechToText();
    _initSpeech();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _circleAnimation = Tween<double>(begin: 2.0, end: _mainPadding).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _animationController.repeat(reverse: true);
  }

  Future<void> _initSpeech() async {
    _isSpeechAvailable = await _speech.initialize(
      onStatus: (status) => print('🎙️ STATUS: $status'),
      onError: (error) => print('❌ ERROR: $error'),
    );
  }

  void _showSnackbar(String message, {Color? backgroundColor}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? Colors.black87,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<bool> listenForPermissions() async {
    bool isGranted = false;
    final status = await Permission.microphone.status;

    switch (status) {
      case PermissionStatus.permanentlyDenied:
        _showSnackbar('🎤 Permiso denegado permanentemente. Ve a Ajustes.', backgroundColor: Colors.red);
        isGranted = false;
        break;
      case PermissionStatus.denied:
        final result = await Permission.microphone.request();
        isGranted = result.isGranted;
        if (!isGranted) {
          _showSnackbar('🎤 Permiso denegado.', backgroundColor: Colors.red);
        }
        break;
      default:
        isGranted = true;
        break;
    }
    return isGranted;
  }

  String _getBrowserName() {
    final userAgent = html.window.navigator.userAgent.toLowerCase();

    if (userAgent.contains('edg')) {
      return 'Edge';
    } else if (userAgent.contains('chrome') && !userAgent.contains('edg') && !userAgent.contains('opr')) {
      return 'Chrome';
    } else if (userAgent.contains('safari') && !userAgent.contains('chrome')) {
      return 'Safari';
    } else if (userAgent.contains('firefox')) {
      return 'Firefox';
    } else if (userAgent.contains('opr') || userAgent.contains('opera')) {
      return 'Opera';
    } else {
      return 'Unknown';
    }
  }

  Future<void> _listenWithSpeechToText() async {
    if (!_isListening) {
      if (_isSpeechAvailable) {
        setState(() => _isListening = true);
        _speech.listen(
          /* partialResults permite ver en tiempo real la transcripción,
          en desktop funciona perfecto pero en mobile se duplica el texto */
          listenOptions: SpeechListenOptions(
            partialResults: false,
          ),
          onResult: (val) => setState(() {
            _isListening = false;
            _speech.cancel(); // cancel(), porque si ponemos stop() se vuelve a llamar onResult y puede dar lugar a duplicados
            widget.onTextRecognized(val.recognizedWords);
          }),
          //localeId: 'es_ES', // Si activamos esto funciona mal en algunos dispositivos
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  // This version use record and then send the audio to OpenAI API Whisper model to transcribe it
  Future<void> _toggleRecording() async {
    if (_isListening) {
      final path = await _recorder.stop();
      setState(() => _isListening = false);
      if (path == null) return;
      final bytes = await http.readBytes(Uri.parse(path));
      await _transcribeAudio(bytes);
    } else {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) return;
      await _recorder.start(encoder: AudioEncoder.wav);
      setState(() => _isListening = true);
    }
  }

  Future<void> _transcribeAudio(Uint8List audioBytes) async {
    try {
      widget.onTextRecognized('⏳ Transcribiendo...');
      const mimeType = 'audio/wav';
      final audioBase64 = base64Encode(audioBytes);

      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final response = await http.post(
        urlFuncion('transcribeAudio'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({
          'audioBase64': audioBase64,
          'mimeType': mimeType,
        }),
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final transcription = (json['text'] as String?) ?? '';
        widget.onTextRecognized(transcription);
      } else {
        widget.onTextRecognized('❌ Error transcribiendo (backend)');
      }
    } catch (e) {
      widget.onTextRecognized('❌ Error transcribiendo');
    }
  }

  Future<void> _handlePressed() async {
    final granted = await listenForPermissions();
    if (!granted) return;

    final browser = _getBrowserName();
    if (browser == 'Chrome' || browser == 'Safari') {
      await _listenWithSpeechToText();
    } else {
      await _toggleRecording();
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _handlePressed,
      child: Row(
        children: [
          _isListening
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
                          Icons.check,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
            },
          )
              : Padding(
                padding: EdgeInsets.symmetric(horizontal: _mainPadding, vertical: _mainPadding),
                child: Image.asset('assets/icon_microphone.png', width: _iconSize),
              ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _speech.cancel();
    _animationController.dispose();
    super.dispose();
  }
}
