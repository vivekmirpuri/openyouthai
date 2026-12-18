import 'dart:html'; // Importa dart:html para usar IFrameElement
//Cambio de dart:ui por dart:ui_web para poder ejecutar
import 'dart:ui_web' as ui;

import 'package:flutter/material.dart';

class WebDialog extends StatefulWidget {
  final String url;

  const WebDialog({required this.url, Key? key}) : super(key: key);

  @override
  State<WebDialog> createState() => _WebDialogExampleState();
}

class _WebDialogExampleState extends State<WebDialog> {
  @override
  void initState() {
    super.initState();

    ui.platformViewRegistry.registerViewFactory(
      'webview',
          (int viewId) => IFrameElement()
        ..src = widget.url
        ..style.border = 'none',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      contentPadding: EdgeInsets.zero,
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.7,
        child: const HtmlElementView(viewType: 'webview'),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text("Cerrar"),
        ),
      ],
    );
  }
}