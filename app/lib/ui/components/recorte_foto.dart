import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app/constants/colors.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

const _maxBytes = 5 * 1024 * 1024;
const _ladoFinal = 400;

/// P-J13 · Cambiar foto: elige un archivo y, si es JPG o PNG de hasta 5 MB,
/// abre el recorte circular con zoom; si no, P-J14 · Foto no válida. Devuelve
/// el PNG recortado (400 × 400) o null si se cancela.
Future<Uint8List?> cambiarFoto(BuildContext context) async {
  final archivo = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (archivo == null || !context.mounted) return null;
  return showDialog<Uint8List>(
    context: context,
    builder: (_) => _DialogoFoto(archivo),
  );
}

/// El motivo por el que no vale, en el texto del Figma; null si vale.
String? fotoNoValida(String nombre, int bytes) {
  final extension = nombre.split('.').last.toLowerCase();
  final formato = ['jpg', 'jpeg', 'png'].contains(extension);
  final mb = (bytes / (1024 * 1024)).ceil();
  if (formato && bytes <= _maxBytes) return null;
  final motivo = [
    if (bytes > _maxBytes) 'pesa $mb MB',
    if (!formato) 'no es JPG ni PNG',
  ].join(' y ');
  return '«$nombre» $motivo. Elige otra foto de hasta 5 MB.';
}

class _DialogoFoto extends StatefulWidget {
  const _DialogoFoto(this.archivo);
  final XFile archivo;

  @override
  State<_DialogoFoto> createState() => _DialogoFotoState();
}

class _DialogoFotoState extends State<_DialogoFoto> {
  late XFile _archivo = widget.archivo;
  ui.Image? _imagen;
  String? _error;
  double _zoom = 1;
  Offset _desplazamiento = Offset.zero;
  bool _guardando = false;

  static const _alto = 200.0;
  static const _diametro = 168.0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final bytes = await _archivo.readAsBytes();
    final error = fotoNoValida(_archivo.name, bytes.length);
    ui.Image? imagen;
    if (error == null) {
      try {
        imagen = (await (await ui.instantiateImageCodec(bytes)).getNextFrame())
            .image;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _imagen = imagen;
      _error = error ??
          (imagen == null
              ? '«${_archivo.name}» no se puede abrir. Elige otra foto de hasta 5 MB.'
              : null);
      _zoom = 1;
      _desplazamiento = Offset.zero;
    });
  }

  Future<void> _elegirOtra() async {
    final archivo = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (archivo == null) return;
    _archivo = archivo;
    await _cargar();
  }

  /// La escala que cubre el círculo con zoom 1.
  double get _escala {
    final img = _imagen!;
    return math.max(_diametro / img.width, _diametro / img.height) * _zoom;
  }

  Offset _limitado(Offset o) {
    final img = _imagen!;
    final mx = (img.width * _escala - _diametro) / 2;
    final my = (img.height * _escala - _diametro) / 2;
    return Offset(o.dx.clamp(-mx, mx), o.dy.clamp(-my, my));
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final img = _imagen!;
    final lado = _diametro / _escala;
    final centro = Offset(img.width / 2, img.height / 2) - _desplazamiento / _escala;
    final origen = Rect.fromCenter(center: centro, width: lado, height: lado);
    final grabadora = ui.PictureRecorder();
    Canvas(grabadora).drawImageRect(
        img,
        origen,
        const Rect.fromLTWH(0, 0, _ladoFinal + 0.0, _ladoFinal + 0.0),
        Paint()..filterQuality = FilterQuality.high);
    final recorte =
        await grabadora.endRecording().toImage(_ladoFinal, _ladoFinal);
    final png = await recorte.toByteData(format: ui.ImageByteFormat.png);
    if (mounted) Navigator.pop(context, png!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final movil = MediaQuery.sizeOf(context).width <= 1000;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.all(movil ? 16 : 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text('Cambiar foto de perfil',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                              color: Color(0xFF0F1822))),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (_error != null) ..._noValida() else ..._recorte(),
            ],
          ),
        ),
      ),
    );
  }

  /// P-J14
  List<Widget> _noValida() => [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.jobErrorBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.jobErrorBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                signoLogin('!', AppColors.jobError, lado: 20, letra: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      const Text('No hemos podido subir la foto',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.jobError)),
                      Text(_error!,
                          style: const TextStyle(
                              fontSize: 14,
                              height: 1.43,
                              color: AppColors.jobError)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.jobSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.jobBorderInput),
          ),
          child: Column(
            spacing: 12,
            children: [
              BotonLogin(
                  texto: 'Elegir archivo',
                  secundario: true,
                  onPressed: _elegirOtra),
              const Text('JPG o PNG de hasta 5 MB', style: EstiloLogin.ayuda),
            ],
          ),
        ),
      ];

  /// P-J13
  List<Widget> _recorte() {
    final img = _imagen;
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: _alto,
          child: img == null
              ? const ColoredBox(
                  color: AppColors.jobToast,
                  child: Center(
                      child: CircularProgressIndicator(color: Colors.white)))
              : Semantics(
                  label:
                      'Vista previa del recorte. Muévela con las flechas del teclado.',
                  // También con el teclado, no solo arrastrando (WCAG 2.5.7).
                  child: Focus(
                    onKeyEvent: (_, e) {
                      if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
                        return KeyEventResult.ignored;
                      }
                      final paso = switch (e.logicalKey) {
                        LogicalKeyboardKey.arrowLeft => const Offset(-10, 0),
                        LogicalKeyboardKey.arrowRight => const Offset(10, 0),
                        LogicalKeyboardKey.arrowUp => const Offset(0, -10),
                        LogicalKeyboardKey.arrowDown => const Offset(0, 10),
                        _ => null,
                      };
                      if (paso == null) return KeyEventResult.ignored;
                      setState(() =>
                          _desplazamiento = _limitado(_desplazamiento + paso));
                      return KeyEventResult.handled;
                    },
                    child: GestureDetector(
                    onPanUpdate: (d) => setState(() =>
                        _desplazamiento = _limitado(_desplazamiento + d.delta)),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.move,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _Recorte(img, _escala, _desplazamiento,
                            _diametro),
                      ),
                    ),
                  ),
                )
                ),
        ),
      ),
      Row(
        spacing: 12,
        children: [
          const Text('Zoom',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.jobTextStrong)),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppColors.jobAccent,
                inactiveTrackColor: AppColors.jobDivider,
                thumbColor: Colors.white,
                overlayColor: AppColors.jobAccentSoft,
              ),
              child: Slider(
                value: _zoom,
                min: 1,
                max: 3,
                semanticFormatterCallback: (v) => 'Zoom ${v.toStringAsFixed(1)}',
                onChanged: img == null
                    ? null
                    : (v) => setState(() {
                          _zoom = v;
                          _desplazamiento = _limitado(_desplazamiento);
                        }),
              ),
            ),
          ),
        ],
      ),
      const Text(
          'Arrastra la foto para colocarla dentro del círculo. JPG o PNG de hasta 5 MB.',
          style: EstiloLogin.ayuda),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: 12,
        runSpacing: 12,
        children: [
          BotonLogin(
              texto: 'Elegir otra foto', secundario: true, onPressed: _elegirOtra),
          BotonLogin(
            texto: 'Guardar foto',
            cargando: _guardando,
            onPressed: img == null ? null : _guardar,
          ),
        ],
      ),
    ];
  }
}

class _Recorte extends CustomPainter {
  _Recorte(this.imagen, this.escala, this.desplazamiento, this.diametro);

  final ui.Image imagen;
  final double escala;
  final Offset desplazamiento;
  final double diametro;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.jobToast);
    final destino = Rect.fromCenter(
        center: centro + desplazamiento,
        width: imagen.width * escala,
        height: imagen.height * escala);
    canvas.drawImageRect(
        imagen,
        Rect.fromLTWH(0, 0, imagen.width + 0.0, imagen.height + 0.0),
        destino,
        Paint()..filterQuality = FilterQuality.medium);
    // Lo que queda fuera del círculo, velado; el círculo, con trazos.
    final circulo = Rect.fromCircle(center: centro, radius: diametro / 2);
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size),
            Path()..addOval(circulo)),
        Paint()..color = const Color(0x66000000));
    final trazo = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const tramos = 36;
    for (var i = 0; i < tramos; i += 1) {
      canvas.drawArc(circulo, i * 2 * math.pi / tramos, math.pi / tramos, false,
          trazo);
    }
  }

  @override
  bool shouldRepaint(_Recorte old) =>
      old.imagen != imagen ||
      old.escala != escala ||
      old.desplazamiento != desplazamiento;
}
