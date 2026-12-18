import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// La página se cargó con «atrás» del navegador (no al volver de un inicio de
/// sesión, que llega como navegación normal).
bool llegoConAtras() {
  final entradas = (globalContext['performance'] as JSObject)
      .callMethod<JSArray<JSObject>>('getEntriesByType'.toJS, 'navigation'.toJS)
      .toDart;
  return entradas.isNotEmpty &&
      (entradas.first['type'] as JSString?)?.toDart == 'back_forward';
}

/// Ejecuta [abrir] quedándose con la ventana que abra (window.open) y llama a
/// [alCerrar] en cuanto se cierra sin traer un inicio de sesión. Firebase tarda
/// unos 8 s en dar por cerrada su ventana; `closed` se puede leer aunque la
/// página sea de otro dominio. El resultado le llega a Firebase como mensaje
/// «signInViaPopup» desde [origenAuth] (su iframe): si llegó, la ventana se
/// cerró porque entró y no se avisa. window.open solo se intercepta hasta que se
/// abre la ventana.
Future<T> vigilarVentana<T>(Future<T> Function() abrir,
    {required void Function() alCerrar, String? origenAuth}) async {
  final ventana = globalContext;
  final original = ventana['open'] as JSFunction;
  JSObject? emergente;
  ventana['open'] = ((JSAny? url, JSAny? nombre, JSAny? opciones) {
    final abierta = original.callAsFunction(ventana, url, nombre, opciones);
    if (emergente == null && abierta.isA<JSObject>()) {
      emergente = abierta as JSObject;
    }
    return abierta;
  }).toJS;

  var conResultado = false;
  final alMensaje = ((JSObject evento) {
    if (origenAuth == null ||
        (evento['origin'] as JSString?)?.toDart != origenAuth) {
      return;
    }
    // Al abrirse llega un authEvent «unknown» (no hay nada pendiente): solo
    // cuenta el resultado de esta ventana.
    if (_texto(evento['data']).contains('signInViaPopup')) conResultado = true;
  }).toJS;
  ventana.callMethod('addEventListener'.toJS, 'message'.toJS, alMensaje);

  Timer? margen;
  final sondeo = Timer.periodic(const Duration(milliseconds: 200), (t) {
    final e = emergente;
    if (e == null) {
      // No llegó a abrirse (bloqueada: se sigue por redirect).
      if (t.tick >= 30) {
        ventana['open'] = original;
        t.cancel();
      }
      return;
    }
    ventana['open'] = original;
    if ((e['closed'] as JSBoolean?)?.toDart ?? false) {
      t.cancel();
      // Lo que el iframe de Firebase aún esté pasando a la página.
      margen = Timer(const Duration(milliseconds: 400), () {
        if (!conResultado) alCerrar();
      });
    }
  });
  try {
    return await abrir();
  } finally {
    sondeo.cancel();
    margen?.cancel();
    ventana['open'] = original;
    ventana.callMethod('removeEventListener'.toJS, 'message'.toJS, alMensaje);
  }
}

String _texto(JSAny? datos) {
  if (datos == null) return '';
  if (datos.isA<JSString>()) return (datos as JSString).toDart;
  try {
    return ((globalContext['JSON'] as JSObject)
                .callMethod<JSString?>('stringify'.toJS, datos))
            ?.toDart ??
        '';
  } catch (_) {
    return '';
  }
}
