import 'package:app/constants/colors.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/data/training_firestore_source.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/env/flavor.dart';
import 'package:app/ui/components/texto_con_separadores.dart';
import 'package:app/ui/screens/job_search.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Una formación tal y como la pinta la tarjeta del frame 04.
///
/// El modelo existe ya para que la pantalla esté montada y probada; lo único
/// que falta es de dónde salen los datos (InfoJobs no sirve catálogo
/// formativo), y eso es una decisión pendiente.
class Training {
  const Training({
    required this.id,
    required this.title,
    this.center = '',
    this.location = '',
    this.contextLabel = '',
    this.dataChips = const [],
    this.deadlineChip = '',
    this.plainTags = const [],
    this.detailRows = const [],
    this.links = const [],
  });

  final String id;
  final String title;
  final String center;
  final String location;
  final String contextLabel;

  /// Pastillas blancas con borde: el dato con el que se decide
  /// ("FP · Grado D", "Sin requisitos previos", "Nota de corte…").
  final List<String> dataChips;

  /// Pastilla ámbar: la fecha que caduca ("Inscripción hasta el 25 sep").
  final String deadlineChip;

  /// Tags grises: modalidad, duración, precio.
  final List<String> plainTags;

  final List<({String label, String value})> detailRows;
  final List<({String label, String url})> links;

  /// Línea 2: "IES Zalaeta · A Coruña · Curso 2026/27". Los huecos se omiten
  /// con su separador, como manda la hoja de datos del Figma.
  String get contextLine =>
      [center, location, contextLabel].where((p) => p.isNotEmpty).join(' · ');

  /// Lo que se guarda en Mis oportunidades (tarjeta de Formación del frame
  /// 01): el chip del grado y el mismo detalle que en el buscador. Los tags
  /// (modalidad, horas) ya van en la fila "Organización".
  Map<String, dynamic> toSavedOpportunity({DateTime? savedAt}) {
    final now = savedAt ?? DateTime.now();
    return {
      'source': 'formacion',
      'type': 'formacion',
      'title': title,
      'entity': center,
      'location': location,
      'contextLabel': 'Guardado el ${JobOffer.formatShortDate(now)}',
      'decisionChips': dataChips,
      'deadlineChip': deadlineChip,
      'detailRows': [
        for (final f in detailRows) {'label': f.label, 'value': f.value}
      ],
      'links': [
        for (final l in links) {'label': l.label, 'url': l.url}
      ],
      'footer': 'Guardado desde el buscador de formación',
      'link': links.isEmpty ? '' : links.first.url,
      'status': 'sin_solicitar',
      'isNew': false,
    };
  }
}

/// De dónde salen las formaciones. Sin implementación todavía: la fuente de
/// datos del catálogo formativo está sin decidir.
abstract class TrainingSearchSource {
  Future<List<Training>> search(TrainingQuery query);
}

class TrainingQuery {
  const TrainingQuery({
    this.q = '',
    this.localidad = '',
    this.codigoPostal = '',
    this.centro = '',
    this.salida = '',
    this.orden = 'recientes',
  });

  final String q;
  final String localidad;
  final String codigoPostal;
  final String centro;
  final String salida;
  final String orden;

  TrainingQuery copyWith({
    String? q,
    String? localidad,
    String? codigoPostal,
    String? centro,
    String? salida,
    String? orden,
  }) {
    return TrainingQuery(
      q: q ?? this.q,
      localidad: localidad ?? this.localidad,
      codigoPostal: codigoPostal ?? this.codigoPostal,
      centro: centro ?? this.centro,
      salida: salida ?? this.salida,
      orden: orden ?? this.orden,
    );
  }
}

/// Sin fuente conectada la pantalla lo dice ("todavía no está conectado") en
/// vez de simular un catálogo. Solo youthaidev tiene la colección formaciones
/// (datos de ejemplo); prod sigue sin fuente.
final trainingSearchSourceProvider = Provider<TrainingSearchSource?>((ref) {
  return getFlavor() == Flavor.dev ? FirestoreTrainingSource() : null;
});

/// "04 · CREAR — Formación (buscador)" del Figma.
class TrainingSearchPage extends ConsumerStatefulWidget {
  const TrainingSearchPage({super.key});

  @override
  ConsumerState<TrainingSearchPage> createState() => _TrainingSearchPageState();
}

class _TrainingSearchPageState extends ConsumerState<TrainingSearchPage> {
  static const double _contentWidth = 1100;

  final _palabras = TextEditingController();
  final _localidad = TextEditingController();
  final _codigoPostal = TextEditingController();

  TrainingQuery _query = const TrainingQuery();
  List<Training> _resultados = const [];
  String? _expandida;
  bool _buscando = false;
  bool _buscado = false;
  bool _mostrarBanner = true;

  static const _centros = ['Todos los centros'];
  static const _salidas = ['Todas las salidas'];

  @override
  void initState() {
    super.initState();
    // Como el de empleo: al abrir ya hay formaciones, no una lista vacía.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(trainingSearchSourceProvider) != null) _buscar();
    });
  }

  @override
  void dispose() {
    for (final c in [_palabras, _localidad, _codigoPostal]) {
      c.dispose();
    }
    super.dispose();
  }

  void _volver() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/oportunidades');
    }
  }

  Future<void> _buscar() async {
    final fuente = ref.read(trainingSearchSourceProvider);
    setState(() {
      _query = _query.copyWith(
        q: _palabras.text.trim(),
        localidad: _localidad.text.trim(),
        codigoPostal: _codigoPostal.text.trim(),
      );
      _buscado = true;
      _buscando = fuente != null;
    });

    if (fuente == null) return;
    // Sin esto, un fallo al cargar el catálogo dejaba la rueda girando.
    try {
      final encontradas = await fuente.search(_query);
      if (mounted) setState(() => _resultados = encontradas);
    } catch (_) {
      if (!mounted) return;
      setState(() => _resultados = const []);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se ha podido cargar el catálogo de formación.')),
      );
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sinFuente = ref.watch(trainingSearchSourceProvider) == null;

    return Scaffold(
      backgroundColor: AppColors.backgroundChat,
      body: Stack(
        children: [
          // A toda la pantalla, con el contenido centrado por el margen: el
          // scroll funciona también en los laterales (margenCentrado).
          LayoutBuilder(
            builder: (context, pantalla) => SizedBox.expand(
              child: ListView(
                padding: EdgeInsets.symmetric(
                    horizontal:
                        margenCentrado(pantalla.maxWidth, _contentWidth, 24),
                    vertical: 28),
                children: [
                  _EnlaceVolver(onTap: _volver),
                  const SizedBox(height: 18),
                  _Cabecera(
                      onCrearPersonalizada: () =>
                          context.push('/oportunidades/nueva')),
                  const SizedBox(height: 18),
                  _panelDeBusqueda(),
                  const SizedBox(height: 18),
                  if (sinFuente)
                    const _CatalogoPendiente()
                  else if (_buscando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                            color: AppColors.jobAccent),
                      ),
                    )
                  else if (_resultados.isNotEmpty) ...[
                    _CabeceraResultados(
                      total: _resultados.length,
                      orden: _query.orden,
                      onOrden: (o) =>
                          setState(() => _query = _query.copyWith(orden: o)),
                    ),
                    const SizedBox(height: 10),
                    for (final formacion in _resultados) ...[
                      _TarjetaFormacion(
                        formacion: formacion,
                        expandida: formacion.id == _expandida,
                        onExpandir: () => setState(
                          () => _expandida =
                              formacion.id == _expandida ? null : formacion.id,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ] else if (_buscado)
                    const _SinResultados(),
                  // Hueco para que el aviso fijo no tape la última tarjeta.
                  SizedBox(height: _mostrarBanner ? 180 : 40),
                ],
              ),
            ),
          ),
          // "¿No encuentras la formación…?": aviso fijo abajo, como una
          // notificación, en vez de al final de la lista.
          if (_mostrarBanner)
            Positioned(
              left: 0,
              right: 0,
              bottom: 16,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _BannerPersonalizada(
                      onCrear: () => context.push('/oportunidades/nueva'),
                      onCerrar: () => setState(() => _mostrarBanner = false),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _panelDeBusqueda() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            height: _altoCampo,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.jobBorder),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 18, color: AppColors.jobBorder),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _palabras,
                    onSubmitted: (_) => _buscar(),
                    style:
                        const TextStyle(fontSize: 14, color: AppColors.black),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Desarrollo de aplicaciones web',
                      hintStyle: TextStyle(
                          fontSize: 14, color: AppColors.jobTextMuted),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final campos = [
                _CampoTexto(
                  etiqueta: 'Localidad',
                  hint: 'A Coruña',
                  controller: _localidad,
                  onSubmit: _buscar,
                ),
                _CampoTexto(
                  etiqueta: 'Código postal',
                  hint: '15002',
                  controller: _codigoPostal,
                  onSubmit: _buscar,
                  numerico: true,
                ),
                _CampoDesplegable(
                  etiqueta: 'Centro educativo',
                  opciones: _centros,
                  valor: _query.centro.isEmpty ? _centros.first : _query.centro,
                  onChanged: (v) =>
                      setState(() => _query = _query.copyWith(centro: v)),
                ),
                _CampoDesplegable(
                  etiqueta: 'Salida profesional',
                  opciones: _salidas,
                  valor: _query.salida.isEmpty ? _salidas.first : _query.salida,
                  onChanged: (v) =>
                      setState(() => _query = _query.copyWith(salida: v)),
                ),
              ];

              final buscar = _BotonBuscar(onTap: _buscar);

              if (constraints.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    // M04: localidad y código postal comparten fila.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 10,
                      children: [
                        Expanded(child: campos[0]),
                        Expanded(child: campos[1])
                      ],
                    ),
                    campos[2],
                    campos[3],
                    _BotonSolido(
                      label: 'Buscar',
                      onTap: _buscar,
                      borderRadius: 99,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                      expandido: true,
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final campo in campos) ...[
                    Expanded(child: campo),
                    const SizedBox(width: 10),
                  ],
                  buscar,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EnlaceVolver extends StatelessWidget {
  const _EnlaceVolver({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_back_ios_new, size: 14, color: AppColors.jobLink),
            SizedBox(width: 4),
            Text(
              'Volver a Mis oportunidades',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.jobLink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.onCrearPersonalizada});
  final VoidCallback onCrearPersonalizada;

  @override
  Widget build(BuildContext context) {
    // M04: 26 en móvil (con 28 el título partía en dos líneas).
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Buscar y añadir formación',
          style: TextStyle(
              fontSize: MediaQuery.sizeOf(context).width < 760 ? 26 : 28,
              fontWeight: FontWeight.w600,
              color: AppColors.black),
        ),
        SizedBox(height: 6),
        SizedBox(
          width: 700,
          child: Text(
            'Encuentra ciclos, cursos y grados, y guárdalos en Mis oportunidades '
            'con un solo clic.',
            style: TextStyle(fontSize: 14, color: AppColors.jobTextMuted),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final cta = _BotonSolido(
          label: 'Crear personalizada',
          icon: Icons.add,
          onTap: onCrearPersonalizada,
          borderRadius: 24,
          padding: const EdgeInsets.fromLTRB(20, 12, 22, 12),
        );

        // M04: en móvil el CTA va a todo el ancho y de contorno.
        if (constraints.maxWidth < 700) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titulo,
              const SizedBox(height: 16),
              _BotonSolido(
                label: 'Crear personalizada',
                icon: Icons.add,
                onTap: onCrearPersonalizada,
                borderRadius: 99,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                expandido: true,
                contorno: true,
              ),
            ],
          );
        }
        return Row(
          children: [Expanded(child: titulo), const SizedBox(width: 16), cta],
        );
      },
    );
  }
}

/// Alto de los campos del buscador en el Figma (04/M04): barra de búsqueda,
/// localidad, código postal, desplegables y "Buscar" iguales. Sacado del
/// contenido cada uno medía distinto y las etiquetas no quedaban alineadas.
const double _altoCampo = 40;
const double _interlineado = 1.2;
const double _relleno = (_altoCampo - 13 * _interlineado) / 2;

class _CampoTexto extends StatelessWidget {
  const _CampoTexto({
    required this.etiqueta,
    required this.hint,
    required this.controller,
    required this.onSubmit,
    this.numerico = false,
  });

  final String etiqueta;
  final String hint;
  final TextEditingController controller;
  final VoidCallback onSubmit;
  final bool numerico;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.jobTextMuted,
          ),
        ),
        const SizedBox(height: 6),
        // Densidad estándar: en web de escritorio la adaptativa (compacta) le
        // quitaba ~8 px y quedaba más bajo que los desplegables.
        Theme(
          data:
              Theme.of(context).copyWith(visualDensity: VisualDensity.standard),
          child: TextField(
            controller: controller,
            onSubmitted: (_) => onSubmit(),
            keyboardType: numerico ? TextInputType.number : null,
            style: const TextStyle(
                fontSize: 13, height: _interlineado, color: AppColors.black),
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              hintText: hint,
              hintStyle: const TextStyle(
                  fontSize: 13,
                  height: _interlineado,
                  color: AppColors.jobTextMuted),
              // Una línea mide justo _altoCampo, como los desplegables.
              contentPadding:
                  const EdgeInsets.fromLTRB(12, _relleno, 10, _relleno),
              border: _borde(AppColors.jobBorder),
              enabledBorder: _borde(AppColors.jobBorder),
              focusedBorder: _borde(AppColors.jobAccent),
            ),
          ),
        ),
      ],
    );
  }

  static OutlineInputBorder _borde(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );
}

class _CampoDesplegable extends StatelessWidget {
  const _CampoDesplegable({
    required this.etiqueta,
    required this.opciones,
    required this.valor,
    required this.onChanged,
  });

  final String etiqueta;
  final List<String> opciones;
  final String valor;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    // "Todos los centros" es el estado por defecto y va en gris, como el resto
    // de valores sin elegir del diseño.
    final porDefecto = valor == opciones.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.jobTextMuted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: _altoCampo,
          padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.jobBorder),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: valor,
              isExpanded: true,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, size: 14),
              // DropdownButton no mezcla su estilo con el de la app: sin esto
              // el valor salía en la fuente por defecto, no en Rubik.
              style: DefaultTextStyle.of(context).style.merge(TextStyle(
                    fontSize: 13,
                    color:
                        porDefecto ? AppColors.jobTextMuted : AppColors.black,
                  )),
              onChanged: (v) => onChanged(v ?? valor),
              items: [
                for (final opcion in opciones)
                  DropdownMenuItem(
                    value: opcion,
                    child: Text(opcion, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BotonBuscar extends StatelessWidget {
  const _BotonBuscar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _altoCampo,
      child: _BotonSolido(
        label: 'Buscar',
        onTap: onTap,
        borderRadius: 10,
        padding: const EdgeInsets.symmetric(horizontal: 24),
      ),
    );
  }
}

class _BotonSolido extends StatelessWidget {
  const _BotonSolido({
    required this.label,
    required this.onTap,
    required this.borderRadius,
    required this.padding,
    this.icon,
    this.expandido = false,
    this.contorno = false,
  });

  final String label;
  final VoidCallback onTap;
  final double borderRadius;
  final EdgeInsets padding;
  final IconData? icon;

  /// Ocupa todo el ancho (móvil, M04).
  final bool expandido;

  /// Blanco con borde naranja: "Crear personalizada" en móvil (M04).
  final bool contorno;

  @override
  Widget build(BuildContext context) {
    final color = contorno ? AppColors.jobAccent : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: contorno ? Colors.white : AppColors.jobAccent,
          border: contorno ? Border.all(color: AppColors.jobAccent) : null,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Row(
          mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _CabeceraResultados extends StatelessWidget {
  const _CabeceraResultados({
    required this.total,
    required this.orden,
    required this.onOrden,
  });

  final int total;
  final String orden;
  final ValueChanged<String> onOrden;

  static const _ordenes = [
    ('recientes', 'Recientes'),
    ('alfabetico', 'Título (A-Z)'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(
            '$total ${total == 1 ? 'formación encontrada' : 'formaciones encontradas'}',
            style: TextStyle(
              fontSize: MediaQuery.sizeOf(context).width < 760 ? 14 : 15,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ),
        // "Ordenar" a 34 px, como en el Figma: sacado del contenido el
        // desplegable salía mucho más alto que el contador de al lado.
        Container(
          height: 34,
          padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.jobBorderMuted),
            borderRadius: BorderRadius.circular(18),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: orden,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, size: 14),
              style: DefaultTextStyle.of(context).style.merge(const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.jobTextMuted,
                  )),
              selectedItemBuilder: (_) => [
                for (final (_, etiqueta) in _ordenes)
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Ordenar: $etiqueta')),
              ],
              onChanged: (v) {
                if (v != null) onOrden(v);
              },
              items: [
                for (final (clave, etiqueta) in _ordenes)
                  DropdownMenuItem(value: clave, child: Text(etiqueta)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TarjetaFormacion extends StatelessWidget {
  const _TarjetaFormacion({
    required this.formacion,
    required this.expandida,
    required this.onExpandir,
  });

  final Training formacion;
  final bool expandida;
  final VoidCallback onExpandir;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: expandida ? AppColors.jobAccent : AppColors.grayExtraLight,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      // stretch: con Column centrada, una formación de título corto se
      // quedaba en mitad de la tarjeta en vez de a la izquierda.
      child: LayoutBuilder(
        builder: (context, fuera) {
          final movil = fuera.maxWidth < 760;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: movil
                    ? const EdgeInsets.fromLTRB(16, 16, 16, 0)
                    : const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final estrecho = movil;

                    final info = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formacion.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.black,
                          ),
                        ),
                        if (formacion.contextLine.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            formacion.contextLine,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.jobTextMuted),
                          ),
                        ],
                        if (formacion.dataChips.isNotEmpty ||
                            formacion.deadlineChip.isNotEmpty ||
                            formacion.plainTags.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final chip in formacion.dataChips)
                                _ChipDato(chip),
                              if (formacion.deadlineChip.isNotEmpty)
                                _ChipFecha(formacion.deadlineChip),
                              for (final tag in formacion.plainTags)
                                _TagNeutro(tag),
                            ],
                          ),
                        ],
                      ],
                    );

                    final acciones = _AccionesFormacion(
                      expandida: expandida,
                      onExpandir: onExpandir,
                    );

                    if (estrecho) return info;

                    return Row(
                      children: [
                        Expanded(child: info),
                        const SizedBox(width: 16),
                        acciones,
                        const SizedBox(width: 8),
                        _AnadirFormacion(formacion: formacion),
                      ],
                    );
                  },
                ),
              ),
              if (expandida)
                _DetalleFormacion(formacion: formacion, movil: movil),
              // M04: "Añadir" a todo el ancho justo encima de "Ver detalles",
              // también con la tarjeta abierta (debajo del detalle).
              if (movil)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child:
                      _AnadirFormacion(formacion: formacion, expandido: true),
                ),
              // M04: "Ver detalles" centrado bajo la tarjeta.
              if (movil)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Center(
                    child: _AccionesFormacion(
                      expandida: expandida,
                      onExpandir: onExpandir,
                      plano: true,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// "Añadir a Mis oportunidades" / "Añadido" (04), el mismo botón que en el
/// buscador de empleo. "Añadido" sale de los ids ya guardados, así que se
/// actualiza solo.
class _AnadirFormacion extends ConsumerStatefulWidget {
  const _AnadirFormacion({required this.formacion, this.expandido = false});
  final Training formacion;
  final bool expandido;

  @override
  ConsumerState<_AnadirFormacion> createState() => _AnadirFormacionState();
}

class _AnadirFormacionState extends ConsumerState<_AnadirFormacion> {
  bool _guardando = false;

  Future<void> _guardar() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _guardando) return;
    setState(() => _guardando = true);
    try {
      await ref.read(savedOpportunityRepositoryProvider).saveTraining(
          uid, widget.formacion.id, widget.formacion.toSavedOpportunity());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'No se ha podido guardar la formación. Inténtalo de nuevo.')));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guardada = ref
            .watch(savedOpportunityIdsProvider)
            .valueOrNull
            ?.contains(widget.formacion.id) ??
        false;
    return guardada
        ? BadgeOportunidadAnadida(expandido: widget.expandido)
        : BotonAnadirOportunidad(
            loading: _guardando, onTap: _guardar, expandido: widget.expandido);
  }
}

class _AccionesFormacion extends StatelessWidget {
  const _AccionesFormacion({
    required this.expandida,
    required this.onExpandir,
    this.plano = false,
  });

  final bool expandida;
  final VoidCallback onExpandir;

  /// Solo texto, sin fondo (móvil, M04).
  final bool plano;

  @override
  Widget build(BuildContext context) {
    final color = expandida
        ? AppColors.jobAccentDark
        : (plano ? AppColors.jobTextStrong : AppColors.jobTextMuted);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: onExpandir,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
            decoration: BoxDecoration(
              color: plano
                  ? null
                  : (expandida
                      ? AppColors.jobAccentSoft
                      : AppColors.jobSurface),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  expandida ? 'Ocultar detalles' : 'Ver detalles',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(width: 6),
                Icon(expandida ? Icons.expand_less : Icons.expand_more,
                    size: 14, color: color),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetalleFormacion extends StatelessWidget {
  const _DetalleFormacion({required this.formacion, this.movil = false});
  final Training formacion;

  /// M04: en móvil la etiqueta va encima del dato.
  final bool movil;

  @override
  Widget build(BuildContext context) {
    const etiqueta = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.jobTextMuted,
      height: 1.67,
    );
    const dato = TextStyle(fontSize: 13, color: AppColors.black, height: 1.54);
    return Padding(
      padding: movil
          ? const EdgeInsets.fromLTRB(16, 10, 16, 0)
          : const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(
              height: 1, thickness: 1, color: AppColors.grayExtraLight),
          const SizedBox(height: 10),
          for (final fila in formacion.detailRows)
            if (movil)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(fila.label, style: etiqueta),
                    // M04: en móvil el separador es el "·" normal.
                    Text(fila.value, style: dato)
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 140,
                      child: Text(
                        fila.label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.jobTextMuted,
                          height: 1.67,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text.rich(
                        conSeparadores(fila.value),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.black,
                          height: 1.54,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (formacion.links.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 20,
              runSpacing: 6,
              children: [
                for (final enlace in formacion.links)
                  // Antes no abría nada: era un Row sin pulsación.
                  InkWell(
                    onTap: () => launchUrl(
                      Uri.parse(enlace.url),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.open_in_new,
                            size: 14, color: AppColors.jobLink),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            enlace.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.jobLink,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.jobLink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChipDato extends StatelessWidget {
  const _ChipDato(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.jobBorderSoft),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.jobTextStrong,
        ),
      ),
    );
  }
}

class _ChipFecha extends StatelessWidget {
  const _ChipFecha(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.jobDeadlineBg,
        border: Border.all(color: AppColors.jobDeadlineBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.jobDeadlineText,
        ),
      ),
    );
  }
}

class _TagNeutro extends StatelessWidget {
  const _TagNeutro(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.jobSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 12, color: AppColors.jobTextMuted),
      ),
    );
  }
}

/// Mientras no haya catálogo conectado, se dice tal cual en vez de dejar la
/// lista en blanco o inventar formaciones de ejemplo.
class _CatalogoPendiente extends StatelessWidget {
  const _CatalogoPendiente();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        border: Border.all(color: AppColors.jobInfoBorder),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.jobSaved),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'El catálogo de formación todavía no está conectado',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Mientras tanto puedes añadir a mano cualquier curso, ciclo o grado '
                  'que encuentres fuera.',
                  style: TextStyle(fontSize: 13, color: AppColors.jobInfoText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SinResultados extends StatelessWidget {
  const _SinResultados();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Text(
            'No hemos encontrado formaciones con estos filtros',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.black),
          ),
          SizedBox(height: 6),
          Text(
            'Prueba con otras palabras clave o quita algún filtro.',
            style: TextStyle(fontSize: 13, color: AppColors.jobTextMuted),
          ),
        ],
      ),
    );
  }
}

class _BannerPersonalizada extends StatelessWidget {
  const _BannerPersonalizada({required this.onCrear, required this.onCerrar});

  final VoidCallback onCrear;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // M04: en estrecho el texto ocupa la fila y el botón baja, a lo ancho.
        // Antes el texto se quedaba en una columna de 40 px.
        final estrecho = constraints.maxWidth < 600;
        final textos = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿No encuentras la formación que buscas?',
              style: TextStyle(
                fontSize: estrecho ? 13 : 14,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Puedes añadirla a mano con todos sus datos y se guardará igual en '
              'Mis oportunidades.',
              style: TextStyle(
                  fontSize: estrecho ? 12 : 13, color: AppColors.jobTextMuted),
            ),
          ],
        );
        final crear = InkWell(
          onTap: onCrear,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            padding: EdgeInsets.symmetric(
                horizontal: 18, vertical: estrecho ? 9 : 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                color: estrecho ? AppColors.jobAccent : AppColors.jobNoticeText,
                width: estrecho ? 1 : 1.5,
              ),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              'Crear personalizada',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: estrecho ? AppColors.jobAccent : AppColors.jobNoticeText,
              ),
            ),
          ),
        );
        final cerrar = IconButton(
          onPressed: onCerrar,
          icon:
              const Icon(Icons.close, size: 16, color: AppColors.jobNoticeText),
          tooltip: 'Cerrar aviso',
        );

        return Container(
          padding: estrecho
              ? const EdgeInsets.all(14)
              : const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.jobNoticeBg,
            border: Border.all(color: AppColors.jobNoticeBorder),
            borderRadius: BorderRadius.circular(estrecho ? 12 : 10),
            // Flota fijo sobre la lista: la sombra lo separa de las tarjetas.
            boxShadow: const [
              BoxShadow(
                  color: Color(0x1F0F1822),
                  blurRadius: 16,
                  offset: Offset(0, 4)),
            ],
          ),
          child: estrecho
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 20, color: AppColors.jobNoticeText),
                        const SizedBox(width: 10),
                        Expanded(child: textos),
                        SizedBox(width: 32, height: 32, child: cerrar),
                      ],
                    ),
                    crear,
                  ],
                )
              : Row(
                  children: [
                    const Icon(Icons.info_outline,
                        size: 20, color: AppColors.jobNoticeText),
                    const SizedBox(width: 14),
                    Expanded(child: textos),
                    const SizedBox(width: 14),
                    crear,
                    cerrar,
                  ],
                ),
        );
      },
    );
  }
}
