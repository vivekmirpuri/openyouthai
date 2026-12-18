import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:universal_html/html.dart' as html;
import 'package:universal_html/js.dart' as js;

/// Banner inferior que promociona la instalación de la PWA.
/// Android/Chrome: dispara el prompt nativo capturado por el bridge
/// beforeinstallprompt de web/index.html.
/// iOS: muestra instrucciones de "Añadir a pantalla de inicio" (no hay API).
class InstallBanner extends StatefulWidget {
  const InstallBanner({super.key, required this.child});

  final Widget child;

  @override
  State<InstallBanner> createState() => _InstallBannerState();
}

class _InstallBannerState extends State<InstallBanner> {
  static const _dismissKey = 'yai_install_banner_dismissed';

  bool _installReady = false;
  bool _dismissed = true;
  final List<StreamSubscription> _subs = [];

  bool get _isStandalone =>
      html.window.matchMedia('(display-mode: standalone)').matches;

  bool get _isIos {
    final nav = html.window.navigator;
    final ua = nav.userAgent.toLowerCase();
    if (ua.contains('android')) return false;
    final touch = nav.maxTouchPoints ?? 0;
    final uaDevice =
        ua.contains('iphone') || ua.contains('ipad') || ua.contains('ipod');
    final iPadOs = ua.contains('macintosh') && touch > 1;
    // 'navigator.standalone' solo existe en WebKit de iOS: capability check
    // independiente del UA (exigimos táctil para descartar Safari de macOS).
    bool iosWebKit = false;
    try {
      iosWebKit =
          (js.context['navigator'] as js.JsObject).hasProperty('standalone');
    } catch (_) {}
    return uaDevice || iPadOs || (iosWebKit && touch > 0);
  }

  bool get _isAndroid =>
      html.window.navigator.userAgent.toLowerCase().contains('android');

  /// Navegadores embebidos (WhatsApp, Instagram, Facebook, LINE, app de
  /// Google): no ofrecen "Añadir a pantalla de inicio" ni beforeinstallprompt.
  bool get _isInAppBrowser {
    final ua = html.window.navigator.userAgent.toLowerCase();
    return ua.contains('whatsapp') ||
        ua.contains('instagram') ||
        ua.contains('fban') ||
        ua.contains('fbav') ||
        ua.contains('line/') ||
        ua.contains('gsa/');
  }

  String get _message {
    if (_isIos) {
      return _isInAppBrowser
          ? 'Instala YoüthAI: abre este enlace en Safari (menú ⋯ → "Abrir en Safari") y toca Compartir → "Añadir a pantalla de inicio"'
          : 'Instala YoüthAI: toca Compartir y "Añadir a pantalla de inicio"';
    }
    return _installReady
        ? 'Instala YoüthAI en tu dispositivo'
        : 'Instala YoüthAI: abre este enlace en Chrome para instalar la app';
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    _dismissed = html.window.localStorage[_dismissKey] == '1' || _isStandalone;
    _installReady =
        html.document.documentElement?.getAttribute('data-install-ready') ==
            '1';
    _subs.add(html.window.on['yai-install-ready'].listen((_) {
      if (mounted) setState(() => _installReady = true);
    }));
    _subs.add(html.window.on['yai-install-gone'].listen((_) {
      if (mounted) setState(() => _installReady = false);
    }));
    _subs.add(html.window.on['yai-installed'].listen((_) {
      if (mounted) setState(() => _dismissed = true);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _dismiss() {
    html.window.localStorage[_dismissKey] = '1';
    setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    // Solo móviles/tablets: iOS con instrucciones, Android con el prompt
    // nativo o con guía si está en un navegador embebido. En desktop nunca
    // (Chrome ya ofrece su icono).
    final show = kIsWeb &&
        !_dismissed &&
        (_isIos || (_isAndroid && (_installReady || _isInAppBrowser)));
    if (!show) return widget.child;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            left: 12,
            right: 12,
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    const Icon(Icons.install_mobile, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _message,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (_installReady)
                      TextButton(
                        onPressed: () => html.window
                            .dispatchEvent(html.Event('yai-install')),
                        child: const Text('Instalar'),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _dismiss,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
