import 'package:app/ui/components/oportunidades.dart';
import 'package:app/constants/colors.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/avisos_vistos.dart';
import 'package:app/data/job_search_repository.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/compartir_participantes.dart';
import 'package:app/ui/components/texto_con_separadores.dart';
import 'package:app/ui/screens/job_search_controller.dart';
import 'package:app/ui/components/margen_centrado.dart';
import 'package:app/ui/components/aviso_etiquetas_infojobs.dart';
import 'package:app/ui/components/desplegable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

/// Los estilos de texto del frame "05 · CREAR — Empleo (buscador)", copiados
/// del Figma con su interlineado (el `lineHeight` en em del diseño es el mismo
/// número que `height` en Flutter). La familia (Open Sans) la pone el shell.
abstract final class _Fig {
  /// M05 usa el interlineado "auto" del Figma: el natural de Open Sans.
  static TextStyle auto(TextStyle estilo) => estilo.copyWith(height: 1.362);

  static const volver = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.jobSaved);
  static const titulo = TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.black);
  static const subtitulo =
      TextStyle(fontSize: 14, height: 1.5, color: AppColors.jobTextMuted);
  static const ctaBlanco = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: Colors.white);
  static const campoValor =
      TextStyle(fontSize: 14, height: 1.5, color: AppColors.black);
  static const campoHint =
      TextStyle(fontSize: 14, height: 1.5, color: AppColors.jobTextMuted);
  static const etiquetaFiltro = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.jobTextMuted);
  static const valorFiltro =
      TextStyle(fontSize: 13, height: 1.538, color: AppColors.black);
  static const limpiarFiltros =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.5);
  static const filtrosAplicados =
      TextStyle(fontSize: 12, height: 1.5, color: AppColors.jobTextMuted);
  static const contador = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.533,
      color: AppColors.black);
  static const ordenar = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.jobTextMuted);
  static const tituloOferta = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.533,
      color: AppColors.black);
  static const metaOferta =
      TextStyle(fontSize: 12, height: 1.5, color: AppColors.jobTextMuted);
  static const chipDato = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: AppColors.jobTextStrong);
  static const tagNeutro =
      TextStyle(fontSize: 12, height: 1.417, color: AppColors.jobTextStrong);
  static const etiquetaDetalle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.667,
      color: AppColors.jobTextMuted);
  static const valorDetalle =
      TextStyle(fontSize: 13, height: 1.538, color: AppColors.black);
  static const enlace = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.538,
    color: AppColors.jobSaved,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.jobSaved,
  );
  static const pieLista =
      TextStyle(fontSize: 13, height: 1.538, color: AppColors.jobTextMuted);

  /// "Ver detalles" / "Ocultar detalles": el color cambia según el estado.
  static TextStyle verDetalles(Color color) => TextStyle(
      fontSize: 12, fontWeight: FontWeight.w600, height: 1.5, color: color);

  /// "Añadir a Mis oportunidades" y "Añadido": mismo cuerpo, distinto color.
  static TextStyle accion(Color color) => TextStyle(
      fontSize: 13, fontWeight: FontWeight.w600, height: 1.538, color: color);
}

/// Comunidad de la persona (users/{uid}.place), para poner primero sus
/// provincias en el desplegable.
final _comunidadProvider = StreamProvider<String?>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref
      .watch(userRepositoryProvider)
      .watchUser(userId: uid)
      .map((u) => u?.place);
});

/// "05 · CREAR — Empleo (buscador)" del Figma de Mis oportunidades (perfil joven).
///
/// Los resultados vienen de InfoJobs en directo a través de la callable
/// `searchJobs`; el scroll infinito pinta 40 y mantiene 40 en la recámara
/// (ver JobSearchController).
class JobSearchPage extends ConsumerStatefulWidget {
  const JobSearchPage({super.key, this.orientador = false, this.para});

  /// "OS04 · BUSCAR EMPLEO — Guardar o compartir" (equipo de orientación):
  /// otros textos y, en cada oferta, «Guardar» y «Compartir con
  /// participante/s» en vez de «Añadir a Mis oportunidades».
  final bool orientador;

  /// Participante que llega ya puesto en el «Para» (desde su ficha).
  final String? para;

  @override
  ConsumerState<JobSearchPage> createState() => _JobSearchPageState();
}

class _JobSearchPageState extends ConsumerState<JobSearchPage> {
  static const double _contentWidth = 1100;

  final _scrollController = ScrollController();
  final _keywordsController = TextEditingController();

  /// La ✕ del aviso de etiquetas lo cierra para siempre; hasta que Firestore
  /// lo confirma, se oculta aquí.
  bool _avisoEtiquetasCerrado = false;

  /// Id de la oferta seleccionada. El diseño enseña una sola tarjeta resaltada
  /// y desplegada, así que seleccionar otra cierra la anterior.
  String? _seleccionada;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Primera carga: ofertas recientes sin filtrar, para no enseñar un vacío.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(jobSearchControllerProvider.notifier).search();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _keywordsController.dispose();
    super.dispose();
  }

  /// Dispara el siguiente tirón antes de tocar fondo, para que la recámara
  /// entre sin que se vea el hueco.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 600) {
      ref.read(jobSearchControllerProvider.notifier).loadMore();
    }
  }

  Future<void> _search() {
    final notifier = ref.read(jobSearchControllerProvider.notifier);
    final query = ref.read(jobSearchControllerProvider).query;
    final busqueda =
        notifier.search(query.copyWith(q: _keywordsController.text.trim()));
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    return busqueda;
  }

  /// "Botón · Limpiar filtros" del Figma: desplegables a su valor por defecto,
  /// mismas palabras clave y búsqueda nueva, con el nº de ofertas anunciado a
  /// los lectores de pantalla.
  Future<void> _clearFilters() async {
    final notifier = ref.read(jobSearchControllerProvider.notifier);
    final query = ref.read(jobSearchControllerProvider).query;
    notifier.updateQuery(query.copyWith(
        province: '', workday: '', teleworking: '', experienceMin: ''));
    await _search();
    if (!mounted) return;
    final total = ref.read(jobSearchControllerProvider).totalResults;
    SemanticsService.sendAnnouncement(
        View.of(context), '$total ofertas encontradas', TextDirection.ltr);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(jobSearchControllerProvider);
    final avisoEtiquetas =
        !_avisoEtiquetasCerrado && !avisoVisto(ref, avisoEtiquetasInfojobs);

    return Scaffold(
      backgroundColor: AppColors.backgroundChat,
      // A toda la pantalla, con el contenido centrado por el margen: el
      // scroll funciona también en los laterales (margenCentrado).
      body: LayoutBuilder(builder: (context, pantalla) {
        // M05: márgenes de 20 y 16 entre bloques, como Mis oportunidades.
        final movil = pantalla.maxWidth < 760;
        final hueco = movil ? 16.0 : 18.0;
        return SizedBox.expand(
          child: ListView(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(
              margenCentrado(pantalla.maxWidth, _contentWidth, movil ? 20 : 24),
              movil ? 12 : 26,
              margenCentrado(pantalla.maxWidth, _contentWidth, movil ? 20 : 24),
              28,
            ),
            children: [
              _BackLink(
                movil: movil,
                orientador: widget.orientador,
                participante: widget.para != null,
                // Si se entra por URL directa no hay nada que desapilar: se
                // va al destino que anuncia el enlace.
                onTap: () => context.canPop()
                    ? context.pop()
                    : context.go(widget.para != null
                        ? '/participantes/${widget.para}'
                        : widget.orientador
                            ? '/orientacion'
                            : '/oportunidades'),
              ),
              SizedBox(height: hueco),
              _Header(orientador: widget.orientador),
              SizedBox(height: hueco),
              _SearchPanel(
                keywordsController: _keywordsController,
                onSearch: _search,
                onClear: _clearFilters,
              ),
              SizedBox(height: hueco),
              if (state.error != null) ...[
                _ErrorNotice(message: state.error!, onRetry: _search),
                SizedBox(height: hueco),
              ],
              if (state.loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.jobAccent)),
                )
              else if (state.searched &&
                  state.visible.isEmpty &&
                  state.error == null) ...[
                _ResultsHeader(state: state, conOrden: false),
                SizedBox(height: hueco),
                _EmptyResults(
                    orientador: widget.orientador,
                    movil: movil,
                    onClear: _clearFilters),
              ] else if (state.visible.isNotEmpty) ...[
                _ResultsHeader(state: state),
                SizedBox(height: hueco),
                for (final (i, offer) in state.visible.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _ResultCard(
                    key: ValueKey(offer.id),
                    offer: offer,
                    orientador: widget.orientador,
                    para: widget.para,
                    seleccionada: offer.id == _seleccionada,
                    // En la oferta desplegada, como en el Figma (05).
                    onCerrarAvisoEtiquetas:
                        avisoEtiquetas && offer.id == _seleccionada
                            ? () {
                                setState(() => _avisoEtiquetasCerrado = true);
                                marcarAvisoVisto(ref, avisoEtiquetasInfojobs);
                              }
                            : null,
                    onSeleccionar: () => setState(
                      () => _seleccionada =
                          offer.id == _seleccionada ? null : offer.id,
                    ),
                  ),
                ],
                // Con un fallo manda el aviso de arriba; el scroll reintenta.
                if (state.hasMore && state.error == null) ...[
                  SizedBox(height: hueco),
                  CargandoMas('Cargando más ofertas…',
                      estilo: movil
                          ? _Fig.auto(_Fig.pieLista.copyWith(fontSize: 12))
                          : _Fig.pieLista),
                ] else if (state.error == null)
                  // 27 oct: sustituye al aviso «¿No encuentras…?» (05/OS04).
                  _FinDeLista(
                      total: state.totalResults,
                      orientador: widget.orientador,
                      movil: movil),
              ],
            ],
          ),
        );
      }),
    );
  }
}

class _BackLink extends StatelessWidget {
  const _BackLink(
      {required this.movil,
      required this.onTap,
      this.orientador = false,
      this.participante = false});
  final bool movil;
  final VoidCallback onTap;
  final bool orientador;

  /// Se llegó desde la ficha de un/a participante: «Volver» lleva allí.
  final bool participante;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.arrow_back_ios_new,
                size: 14, color: AppColors.jobSaved),
            const SizedBox(width: 4),
            Text(
              participante
                  ? 'Volver al participante'
                  : orientador
                      ? 'Volver a Oportunidades'
                      : 'Volver a Mis oportunidades',
              style: movil
                  ? _Fig.auto(_Fig.volver.copyWith(fontSize: 13))
                  : _Fig.volver,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.orientador = false});
  final bool orientador;

  @override
  Widget build(BuildContext context) {
    final (textoTitulo, textoSubtitulo, nueva) = orientador
        ? (
            'Buscar empleo para tus participantes',
            'Busca ofertas en Infojobs. Guárdalas para más adelante o '
                'compártelas ya con uno o varios participantes.',
            '/orientacion/nueva',
          )
        : (
            'Buscar y añadir empleo',
            'Encuentra ofertas de trabajo en Infojobs y guárdalas en Mis '
                'oportunidades para no perderlas de vista.',
            '/oportunidades/nueva',
          );
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(textoTitulo, style: _Fig.titulo),
        const SizedBox(height: 6),
        SizedBox(
          width: 700,
          child: Text(textoSubtitulo, style: _Fig.subtitulo),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final cta = _PrimaryButton(
          label: 'Crear personalizada',
          icon: Icons.add,
          borderRadius: 24,
          padding: const EdgeInsets.fromLTRB(20, 12, 22, 12),
          onTap: () => context.push(nueva),
        );

        // M05: en móvil el CTA va bajo el título, a todo el ancho y de
        // contorno; título, texto y botón a 16 entre sí.
        if (constraints.maxWidth < 700) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(textoTitulo,
                  style: _Fig.auto(_Fig.titulo.copyWith(fontSize: 26))),
              Text(textoSubtitulo, style: _Fig.auto(_Fig.subtitulo)),
              _PrimaryButton(
                label: 'Crear personalizada',
                icon: Icons.add,
                borderRadius: 99,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                expandido: true,
                contorno: true,
                onTap: () => context.push(nueva),
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: SizedBox(width: 700, child: titulo)),
            const SizedBox(width: 16),
            cta,
          ],
        );
      },
    );
  }
}

class _SearchPanel extends ConsumerWidget {
  const _SearchPanel({
    required this.keywordsController,
    required this.onSearch,
    required this.onClear,
  });

  final TextEditingController keywordsController;
  final VoidCallback onSearch;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(jobSearchControllerProvider).query;
    final notifier = ref.read(jobSearchControllerProvider.notifier);
    final movil = _movil(context);

    return Container(
      padding: EdgeInsets.all(movil ? 16 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            height: movil ? 43 : 45,
            padding: EdgeInsets.symmetric(horizontal: movil ? 14 : 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                  color:
                      movil ? AppColors.jobBorderInput : AppColors.jobBorder),
              borderRadius: BorderRadius.circular(movil ? 99 : 24),
            ),
            child: Row(
              spacing: movil ? 8 : 10,
              children: [
                const Icon(Icons.search, size: 18, color: AppColors.jobBorder),
                Expanded(
                  child: TextField(
                    controller: keywordsController,
                    onSubmitted: (_) => onSearch(),
                    style: movil ? _Fig.auto(_Fig.campoValor) : _Fig.campoValor,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Diseñador/a UX junior',
                      hintStyle:
                          movil ? _Fig.auto(_Fig.campoHint) : _Fig.campoHint,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: movil ? 12 : 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final filtros = [
                _ProvinceField(
                  options:
                      provinciasPara(ref.watch(_comunidadProvider).valueOrNull),
                  value: query.province,
                  onChanged: (v) =>
                      notifier.updateQuery(query.copyWith(province: v)),
                ),
                _FilterSelect(
                  label: 'Jornada',
                  options: jobWorkdays,
                  value: query.workday,
                  onChanged: (v) =>
                      notifier.updateQuery(query.copyWith(workday: v)),
                ),
                _FilterSelect(
                  label: 'Modalidad',
                  options: jobTeleworkings,
                  value: query.teleworking,
                  onChanged: (v) =>
                      notifier.updateQuery(query.copyWith(teleworking: v)),
                ),
                _FilterSelect(
                  label: 'Experiencia',
                  options: jobExperiences,
                  value: query.experienceMin,
                  onChanged: (v) =>
                      notifier.updateQuery(query.copyWith(experienceMin: v)),
                ),
              ];

              final aplicados = [
                query.province,
                query.workday,
                query.teleworking,
                query.experienceMin,
              ].where((v) => v.isNotEmpty).length;
              final limpiar = Row(
                spacing: 12,
                children: [
                  _ClearFiltersButton(onTap: aplicados > 0 ? onClear : null),
                  if (aplicados > 0)
                    Text(
                      aplicados == 1
                          ? '1 filtro aplicado'
                          : '$aplicados filtros aplicados',
                      style: _Fig.filtrosAplicados,
                    ),
                ],
              );

              final buscar = _PrimaryButton(
                label: 'Buscar',
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
                onTap: onSearch,
              );

              // Cuatro desplegables en fila necesitan ~170px cada uno para que
              // se lea la etiqueta; por debajo de eso se apilan, a 12 (M05).
              if (constraints.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    ...filtros,
                    limpiar,
                    // M05: "Buscar" ocupa todo el ancho del panel.
                    _PrimaryButton(
                      label: 'Buscar',
                      borderRadius: 99,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                      expandido: true,
                      onTap: onSearch,
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final filtro in filtros) ...[
                        Expanded(child: filtro),
                        const SizedBox(width: 10),
                      ],
                      buscar,
                    ],
                  ),
                  limpiar,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Por debajo de 760 la pantalla es la de móvil (M05).
bool _movil(BuildContext context) => MediaQuery.sizeOf(context).width < 760;

/// El valor de los desplegables: 13 en escritorio, 14 en móvil (M05).
TextStyle _valorFiltro(BuildContext context) => _movil(context)
    ? _Fig.auto(_Fig.valorFiltro.copyWith(fontSize: 14))
    : _Fig.valorFiltro;

/// La etiqueta sobre cada desplegable.
TextStyle _etiquetaFiltro(BuildContext context) =>
    _movil(context) ? _Fig.auto(_Fig.etiquetaFiltro) : _Fig.etiquetaFiltro;

class _FilterSelect extends StatelessWidget {
  const _FilterSelect({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<JobFilterOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _etiquetaFiltro(context)),
        const SizedBox(height: 6),
        Desplegable<String>(
          valor: value,
          opciones: [for (final o in options) (o.key, o.label)],
          onChanged: onChanged,
          builder: (context, abierto, etiqueta) => _CampoFiltro(
            abierto: abierto,
            child: Text(etiqueta,
                overflow: TextOverflow.ellipsis, style: _valorFiltro(context)),
          ),
        ),
      ],
    );
  }
}

/// Caja de los filtros: borde naranja y flecha arriba con el menú abierto.
/// En móvil (M05) mide 41, con radio 8 y el borde más claro.
class _CampoFiltro extends StatelessWidget {
  const _CampoFiltro({required this.abierto, required this.child});
  final bool abierto;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final movil = _movil(context);
    return Container(
      height: movil ? 41 : 40,
      padding: EdgeInsets.fromLTRB(12, 0, movil ? 12 : 10, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
            color: abierto
                ? AppColors.jobAccent
                : (movil ? AppColors.jobBorderInput : AppColors.jobBorder)),
        borderRadius: BorderRadius.circular(movil ? 8 : 10),
      ),
      child: Row(
        children: [
          Expanded(child: child),
          Icon(abierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 14),
        ],
      ),
    );
  }
}

/// Provincia: desplegable en el que también se escribe; la lista se acota al
/// teclear, sin distinguir tildes ni mayúsculas. Vaciar el campo quita el
/// filtro.
class _ProvinceField extends StatefulWidget {
  const _ProvinceField({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// La primera es la opción vacía ("Provincia" = sin filtro).
  final List<JobFilterOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_ProvinceField> createState() => _ProvinceFieldState();
}

class _ProvinceFieldState extends State<_ProvinceField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  Iterable<JobFilterOption> get _provincias => widget.options.skip(1);

  String _etiqueta(String key) => key.isEmpty
      ? ''
      : _provincias
          .firstWhere((o) => o.key == key,
              orElse: () => const JobFilterOption('', ''))
          .label;

  @override
  void initState() {
    super.initState();
    _controller.text = _etiqueta(widget.value);
    _focus.addListener(_alCambiarFoco);
  }

  @override
  void didUpdateWidget(covariant _ProvinceField old) {
    super.didUpdateWidget(old);
    // Una selección o "Limpiar filtros": el texto sigue al valor.
    if (old.value != widget.value) _controller.text = _etiqueta(widget.value);
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    setState(() {}); // borde naranja mientras se escribe
    if (_focus.hasFocus) {
      // Con una provincia puesta, lo que se escriba la sustituye.
      _controller.selection =
          TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
      return;
    }
    // Al salir sin elegir de la lista: si lo escrito es una provincia se
    // aplica, vacío quita el filtro y cualquier otra cosa se descarta.
    final texto = sinTildes(_controller.text);
    final escrita = _provincias
        .where((o) => sinTildes(o.label) == texto)
        .map((o) => o.key)
        .firstOrNull;
    final key = texto.isEmpty ? '' : escrita ?? widget.value;
    if (key != widget.value) widget.onChanged(key);
    _controller.text = _etiqueta(key);
  }

  Iterable<JobFilterOption> _opciones(TextEditingValue valor) {
    final texto = sinTildes(valor.text);
    // Al reabrirlo con una provincia puesta se ven todas, para cambiarla.
    if (texto.isEmpty || texto == sinTildes(_etiqueta(widget.value))) {
      return _provincias;
    }
    return _provincias.where((o) => sinTildes(o.label).contains(texto));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.options.first.label, style: _etiquetaFiltro(context)),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) => RawAutocomplete<JobFilterOption>(
            textEditingController: _controller,
            focusNode: _focus,
            displayStringForOption: (o) => o.label,
            optionsBuilder: _opciones,
            onSelected: (o) => widget.onChanged(o.key),
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
                GestureDetector(
              // La flecha y el relleno también abren la lista.
              onTap: focusNode.requestFocus,
              child: _CampoFiltro(
                abierto: focusNode.hasFocus,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onSubmitted: (_) => onSubmitted(),
                  style: _valorFiltro(context),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: widget.options.first.label,
                    hintStyle: _valorFiltro(context)
                        .copyWith(color: AppColors.jobTextMuted),
                  ),
                ),
              ),
            ),
            optionsViewBuilder: (context, onSelected, opciones) => Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextFieldTapRegion(
                  child: panelDesplegable(
                    ancho: constraints.maxWidth,
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: opciones.length,
                      itemBuilder: (context, i) {
                        final opcion = opciones.elementAt(i);
                        return OpcionDesplegable(
                          texto: opcion.label,
                          seleccionada: opcion.key == widget.value,
                          resaltada:
                              AutocompleteHighlightedOption.of(context) == i,
                          focoAlPasar: false,
                          onPressed: () => onSelected(opcion),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Botón · Limpiar filtros" del Figma. Sin filtros aplicados se ve
/// desactivado (onTap null).
class _ClearFiltersButton extends StatelessWidget {
  const _ClearFiltersButton({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    final color = activo ? AppColors.jobTextMuted : AppColors.jobTextDisabled;
    return Semantics(
      button: true,
      enabled: activo,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color:
                  activo ? AppColors.jobBorderMuted : AppColors.jobBorderSoft,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(Icons.close, size: 14, color: color),
              Text(
                'Limpiar filtros',
                style: _Fig.limpiarFiltros.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultsHeader extends ConsumerWidget {
  const _ResultsHeader({required this.state, this.conOrden = true});
  final JobSearchState state;

  /// Sin resultados no se ordena nada: se oculta (05 · Sin resultados).
  final bool conOrden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = jobOrders.firstWhere(
      (o) => o.key == state.query.order,
      orElse: () => jobOrders.first,
    );
    final movil = _movil(context);

    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(
            '${state.totalResults} ${state.totalResults == 1 ? 'oferta encontrada' : 'ofertas encontradas'}',
            // M05: 14 en móvil, como el de formación.
            style: movil
                ? _Fig.auto(_Fig.contador.copyWith(fontSize: 14))
                : _Fig.contador,
          ),
        ),
        // "Ordenar" a 34 px, como en el Figma: sacado del contenido el
        // desplegable salía mucho más alto que el contador de al lado.
        if (conOrden) Desplegable<String>(
          valor: order.key,
          opciones: [for (final o in jobOrders) (o.key, o.label)],
          onChanged: (v) =>
              ref.read(jobSearchControllerProvider.notifier).changeOrder(v),
          radio: 18,
          anchoMenu: 200,
          // M05: 32 de alto, en píldora y con el borde y el texto de los chips.
          builder: (context, abierto, etiqueta) => Container(
            height: movil ? 32 : 34,
            padding: EdgeInsets.fromLTRB(movil ? 12 : 14, 0, 12, 0),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                  color: abierto
                      ? AppColors.jobAccent
                      : (movil
                          ? AppColors.jobBorderSoft
                          : AppColors.jobBorderMuted)),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: movil ? 6 : 8,
              children: [
                Text('Ordenar: $etiqueta',
                    style: DefaultTextStyle.of(context).style.merge(movil
                        ? _Fig.auto(_Fig.ordenar
                            .copyWith(color: AppColors.jobTextStrong))
                        : _Fig.ordenar)),
                Icon(
                    abierto
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 14),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ResultCard extends ConsumerStatefulWidget {
  const _ResultCard({
    super.key,
    required this.offer,
    required this.seleccionada,
    required this.onSeleccionar,
    this.onCerrarAvisoEtiquetas,
    this.orientador = false,
    this.para,
  });

  final JobOffer offer;
  final bool orientador;
  final String? para;
  final bool seleccionada;
  final VoidCallback onSeleccionar;

  /// Con valor, la tarjeta enseña el aviso de etiquetas de Infojobs.
  final VoidCallback? onCerrarAvisoEtiquetas;

  @override
  ConsumerState<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends ConsumerState<_ResultCard> {
  bool _saving = false;

  /// El detalle se pide una sola vez por tarjeta, la primera vez que se abre.
  Future<JobOfferDetail>? _detail;

  bool get _expanded => widget.seleccionada;

  void _toggleDetails() => widget.onSeleccionar();

  /// El detalle se pide la primera vez que hace falta pintarlo, no al construir
  /// la tarjeta: una lista de 40 ofertas no debe disparar 40 llamadas.
  Future<JobOfferDetail> get _detalle =>
      _detail ??= ref.read(jobSearchRepositoryProvider).detail(widget.offer.id);

  void _reintentarDetalle() {
    setState(() {
      _detail = ref.read(jobSearchRepositoryProvider).detail(widget.offer.id);
    });
  }

  /// Funciones, requisitos y condiciones completos (los del acordeón) llegan
  /// aparte: se añaden a la tarjeta guardada en cuanto estén, sin retrasar el
  /// "Añadido". Si el detalle falla, se queda con lo del buscador.
  Future<void> _completarGuardada(String uid) async {
    final repo = ref.read(savedOpportunityRepositoryProvider);
    try {
      final detalle = await _detalle;
      await repo.addJobOfferDetail(
          uid, widget.offer.id, widget.offer.detalleGuardado(detalle));
    } catch (_) {}
  }

  Future<void> _save() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _saving) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(savedOpportunityRepositoryProvider)
          .saveJobOffer(uid, widget.offer);
      _completarGuardada(uid);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'No se ha podido guardar la oferta. Inténtalo de nuevo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// OS04: a cuántos participantes se la ha enviado ya el equipo y, si la
  /// envió quien mira, su envío (para ampliarlo con «Compartir con más»).
  ({Set<String> conElla, Envio? mio}) _compartida() {
    if (!widget.orientador) return (conElla: const {}, mio: null);
    final miUid = ref.watch(ambitoOrientadorProvider).valueOrNull?.uid;
    // shortcut: cada tarjeta recorre todos los envíos del equipo; con miles, indexarlos por oferta una vez.
    final envios = ref.watch(enviosProvider).valueOrNull ?? const <Envio>[];
    return (
      conElla: conLaOferta(envios, widget.offer.id),
      mio: envios
          .where((e) =>
              e.enviadaPor == miUid && e.datos['offerId'] == widget.offer.id)
          .firstOrNull,
    );
  }

  /// OS06: el diálogo se abre al momento; el detalle (funciones,
  /// requisitos…) se pide a InfoJobs a la vez y se añade al enviar.
  Future<void> _compartir(Envio? mio, Set<String> conElla) async {
    final datos = widget.offer.toSavedOpportunity();
    await compartirConParticipantes(
      context,
      ref,
      oportunidad: SavedOpportunity.fromMap(datos, widget.offer.id),
      datos: datos,
      // Si InfoJobs falla, se comparte lo del buscador (y nadie se queda con
      // un error sin recoger si se cierra el diálogo).
      detalle: _detalle.then(widget.offer.detalleGuardado,
          onError: (_) => const <String, dynamic>{}),
      grupo: mio?.grupo,
      // Quien ya la tiene del equipo no vuelve a salir en «Para».
      yaEnviadaA: conElla,
      preseleccion: {if (widget.para != null) widget.para!},
    );
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final saved = ref
            .watch(savedOpportunityIdsProvider)
            .valueOrNull
            ?.contains(offer.id) ??
        false;
    final (:conElla, :mio) = _compartida();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Los dos botones de acción miden ~420px juntos y no encogen: por
        // debajo de eso la tarjeta es la de móvil (M05).
        final narrow = constraints.maxWidth < 760;

        // M05: en móvil los bloques van a 10 y el interlineado es el "auto".
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: narrow ? 10 : 6,
          children: [
            Text(offer.title,
                style:
                    narrow ? _Fig.auto(_Fig.tituloOferta) : _Fig.tituloOferta),
            Text(offer.subtitle,
                style: narrow ? _Fig.auto(_Fig.metaOferta) : _Fig.metaOferta),
            if (offer.tags.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in offer.dataTags)
                    _DataChip(tag, movil: narrow),
                  for (final tag in offer.plainTags)
                    _PlainChip(tag, movil: narrow),
                ],
              ),
            if (widget.onCerrarAvisoEtiquetas != null)
              AvisoEtiquetasInfojobs(onCerrar: widget.onCerrarAvisoEtiquetas!),
          ],
        );

        final Widget anadir = widget.orientador
            ? _AccionesOrientador(
                guardada: saved,
                guardando: _saving,
                compartidaCon: conElla.length,
                movil: narrow,
                onGuardar: _save,
                onCompartir: () => _compartir(mio, conElla),
              )
            : saved
                ? BadgeOportunidadAnadida(expandido: narrow)
                : BotonAnadirOportunidad(
                    loading: _saving, onTap: _save, expandido: narrow);
        final toggle = _ToggleDetailsButton(
          expanded: _expanded,
          onTap: _toggleDetails,
          plano: narrow,
        );

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: _expanded ? AppColors.jobAccent : AppColors.grayExtraLight,
            ),
            borderRadius: BorderRadius.circular(narrow ? 12 : 10),
          ),
          child: Semantics(
            container: true,
            selected: widget.seleccionada,
            label: offer.title,
            // stretch: con Column centrada, una oferta de título corto se
            // quedaba en mitad de la tarjeta en vez de a la izquierda.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // El InkWell cubre solo la parte superior: pulsar el título o
                // un chip selecciona, pero tocar el detalle abierto ya no
                // cierra la tarjeta. excludeFromSemantics evita una segunda
                // parada de tabulación que haría lo mismo que "Ver detalles".
                InkWell(
                  onTap: _toggleDetails,
                  excludeFromSemantics: true,
                  canRequestFocus: false,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: narrow
                        ? const EdgeInsets.fromLTRB(16, 16, 16, 0)
                        : const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                    child: narrow
                        ? info
                        : Row(
                            children: [
                              Expanded(child: info),
                              const SizedBox(width: 16),
                              toggle,
                              const SizedBox(width: 8),
                              anadir,
                            ],
                          ),
                  ),
                ),
                if (_expanded)
                  _DetailPanel(
                    offer: offer,
                    detail: _detalle,
                    onReintentar: _reintentarDetalle,
                    movil: narrow,
                  ),
                // M05: "Añadir" a todo el ancho y "Ver detalles" centrado debajo.
                if (narrow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 6,
                      children: [anadir, Center(child: toggle)],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// OS04 / MO04: «Guardar» (o «Guardada») y «Compartir con participante/s»
/// (o, si ya se compartió, «Compartida con N» y «Compartir con más»).
class _AccionesOrientador extends StatelessWidget {
  const _AccionesOrientador({
    required this.guardada,
    required this.guardando,
    required this.compartidaCon,
    required this.movil,
    required this.onGuardar,
    required this.onCompartir,
  });

  final bool guardada;
  final bool guardando;
  final int compartidaCon;
  final bool movil;
  final VoidCallback onGuardar;
  final VoidCallback onCompartir;

  @override
  Widget build(BuildContext context) {
    final guardar = guardada
        ? _PildoraAzul(
            icono: Icons.bookmark_outline, texto: 'Guardada', expandido: movil)
        : _BotonAccion(
            icono: Icons.bookmark_border,
            texto: 'Guardar',
            color: AppColors.black,
            borde: AppColors.jobBorderMuted,
            cargando: guardando,
            expandido: movil,
            onTap: onGuardar,
          );
    final compartir = _BotonAccion(
      icono: Icons.share_outlined,
      texto: compartidaCon > 0
          ? 'Compartir con más'
          : (movil ? 'Compartir' : 'Compartir con participante/s'),
      color: AppColors.jobAccent,
      borde: AppColors.jobAccent,
      expandido: movil,
      onTap: onCompartir,
    );
    final compartida = compartidaCon > 0
        ? _PildoraAzul(
            icono: Icons.check, texto: 'Compartida con $compartidaCon')
        : null;
    if (movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (compartida != null) Center(child: compartida),
          Row(spacing: 8, children: [
            Expanded(child: guardar),
            Expanded(child: compartir),
          ]),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [if (compartida != null) compartida, guardar, compartir],
    );
  }
}

class _BotonAccion extends StatelessWidget {
  const _BotonAccion({
    required this.icono,
    required this.texto,
    required this.color,
    required this.borde,
    required this.onTap,
    this.cargando = false,
    this.expandido = false,
  });

  final IconData icono;
  final String texto;
  final Color color;
  final Color borde;
  final VoidCallback onTap;
  final bool cargando;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: StadiumBorder(side: BorderSide(color: borde, width: 1.5)),
      child: InkWell(
        onTap: cargando ? null : onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
          child: Row(
            mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              cargando
                  ? SizedBox.square(
                      dimension: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: color))
                  : Icon(icono, size: 15, color: color),
              Flexible(
                child: Text(texto,
                    overflow: TextOverflow.ellipsis, style: _Fig.accion(color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Guardada» y «Compartida con N»: estado, no botón (azul de información).
class _PildoraAzul extends StatelessWidget {
  const _PildoraAzul(
      {required this.icono, required this.texto, this.expandido = false});
  final IconData icono;
  final String texto;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      decoration: BoxDecoration(
        color: AppColors.blueLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          Icon(icono, size: 15, color: AppColors.jobSaved),
          Text(texto, style: _Fig.accion(AppColors.jobSaved)),
        ],
      ),
    );
  }
}

/// En móvil (M05) es una píldora con contorno y el texto sin negrita.
class _DataChip extends StatelessWidget {
  const _DataChip(this.label, {this.movil = false});
  final String label;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: movil ? 8 : 9, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.jobBorderSoft),
        borderRadius: BorderRadius.circular(movil ? 99 : 12),
      ),
      child: Text(
        label,
        style: movil
            ? _Fig.auto(_Fig.chipDato.copyWith(fontWeight: FontWeight.w400))
            : _Fig.chipDato,
      ),
    );
  }
}

/// Mismo contorno que _DataChip y texto normal; en móvil (M05), píldora gris
/// sin borde.
class _PlainChip extends StatelessWidget {
  const _PlainChip(this.label, {this.movil = false});
  final String label;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: movil ? 8 : 9, vertical: 3),
      decoration: BoxDecoration(
        color: movil ? AppColors.jobArrowOff : Colors.white,
        border: movil ? null : Border.all(color: AppColors.jobBorderSoft),
        borderRadius: BorderRadius.circular(movil ? 99 : 12),
      ),
      child: Text(
        label,
        style: movil
            ? _Fig.auto(_Fig.tagNeutro.copyWith(color: AppColors.jobTextMuted))
            : _Fig.tagNeutro,
      ),
    );
  }
}

class _ToggleDetailsButton extends StatelessWidget {
  const _ToggleDetailsButton(
      {required this.expanded, required this.onTap, this.plano = false});

  final bool expanded;
  final VoidCallback onTap;

  /// Solo texto, sin fondo: el de móvil, centrado bajo "Añadir" (M05).
  final bool plano;

  @override
  Widget build(BuildContext context) {
    final color = expanded
        ? AppColors.jobAccentDark
        : (plano ? AppColors.jobTextStrong : AppColors.jobTextMuted);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: plano
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 9)
            : const EdgeInsets.fromLTRB(12, 9, 10, 9),
        decoration: BoxDecoration(
          color: plano
              ? null
              : (expanded ? AppColors.jobAccentSoft : AppColors.jobSurface),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: plano ? 8 : 6,
          children: [
            Text(
              expanded ? 'Ocultar detalles' : 'Ver detalles',
              style: plano
                  ? _Fig.auto(_Fig.verDetalles(color))
                  : _Fig.verDetalles(color),
            ),
            Icon(expanded ? Icons.expand_less : Icons.expand_more,
                size: 14, color: color),
          ],
        ),
      ),
    );
  }
}

class BotonAnadirOportunidad extends StatelessWidget {
  const BotonAnadirOportunidad(
      {super.key,
      required this.loading,
      required this.onTap,
      this.expandido = false});

  final bool loading;
  final VoidCallback onTap;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: loading ? null : onTap,
      borderRadius: BorderRadius.circular(expandido ? 99 : 20),
      child: Container(
        padding: expandido
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
            : const EdgeInsets.fromLTRB(16, 9, 18, 9),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
              color: AppColors.jobAccent, width: expandido ? 1 : 1.5),
          borderRadius: BorderRadius.circular(expandido ? 99 : 20),
        ),
        child: Row(
          mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.jobAccent),
              )
            else
              const Icon(Icons.add, size: 15, color: AppColors.jobAccent),
            const SizedBox(width: 8),
            Text('Añadir a Mis oportunidades',
                style: expandido
                    ? _Fig.auto(_Fig.accion(AppColors.jobAccent))
                    : _Fig.accion(AppColors.jobAccent)),
          ],
        ),
      ),
    );
  }
}

class BadgeOportunidadAnadida extends StatelessWidget {
  const BadgeOportunidadAnadida({super.key, this.expandido = false});
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: expandido
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
          : const EdgeInsets.fromLTRB(16, 9, 18, 9),
      decoration: BoxDecoration(
        color: AppColors.jobSuccessBg,
        border:
            Border.all(color: AppColors.jobSuccess, width: expandido ? 1 : 1.5),
        borderRadius: BorderRadius.circular(expandido ? 99 : 20),
      ),
      child: Row(
        mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check, size: 15, color: AppColors.jobSuccess),
          const SizedBox(width: 8),
          Text('Añadido',
              style: expandido
                  ? _Fig.auto(_Fig.accion(AppColors.jobSuccess))
                  : _Fig.accion(AppColors.jobSuccess)),
        ],
      ),
    );
  }
}

/// Acordeón "Ver detalles": Funciones · Requisitos · Condiciones + enlace.
/// Acordeón "Ver detalles": Funciones · Requisitos · Condiciones + enlace.
class _DetailPanel extends StatelessWidget {
  const _DetailPanel({
    required this.offer,
    required this.detail,
    required this.onReintentar,
    this.movil = false,
  });

  final JobOffer offer;
  final Future<JobOfferDetail> detail;
  final VoidCallback onReintentar;
  final bool movil;

  @override
  Widget build(BuildContext context) {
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
          FutureBuilder<JobOfferDetail>(
            future: detail,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.jobAccent,
                      ),
                    ),
                  ),
                );
              }
              final data = snapshot.data;
              if (snapshot.hasError || data == null) {
                return Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'No se ha podido cargar el detalle de esta oferta.',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.jobTextMuted),
                      ),
                    ),
                    TextButton(
                        onPressed: onReintentar,
                        child: const Text('Reintentar')),
                  ],
                );
              }
              final filas = [
                ('Funciones', data.functions),
                (
                  'Requisitos',
                  data.requirements.isNotEmpty
                      ? data.requirements
                      : offer.requirementMin
                ),
                ('Condiciones', data.conditions),
              ].where((f) => f.$2.isNotEmpty);
              final url =
                  data.link.isNotEmpty ? data.link : data.externalUrlForm;
              // 05: filas a 6 y el enlace a 10; M05: todo a 10. Sin hueco
              // detrás de lo último.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: movil ? 10 : 6,
                children: [
                  for (final (etiqueta, valor) in filas)
                    _DetailRow(etiqueta, valor, movil: movil),
                  // El texto sigue al destino: solo si la oferta no trae su
                  // ficha de Infojobs se abre el formulario de la empresa.
                  if (url.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: movil ? 0 : 4),
                      child: _OfficialLink(
                        movil: movil,
                        label: data.link.isNotEmpty
                            ? 'Ver ficha completa en Infojobs'
                            : 'Ver ficha completa en la web de la empresa',
                        url: url,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.movil = false});

  final String label;
  final String value;

  /// M05: en móvil la etiqueta va encima del dato.
  final bool movil;

  @override
  Widget build(BuildContext context) {
    if (movil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(label, style: _Fig.auto(_Fig.etiquetaDetalle)),
          // M05: en móvil el separador es el "·" normal.
          Text(value, style: _Fig.auto(_Fig.valorDetalle)),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: _Fig.etiquetaDetalle,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text.rich(
            conSeparadores(value),
            style: _Fig.valorDetalle,
          ),
        ),
      ],
    );
  }
}

class _OfficialLink extends StatelessWidget {
  const _OfficialLink(
      {required this.label, required this.url, this.movil = false});

  final String label;
  final String url;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: movil ? 6 : 8,
        children: [
          const Icon(Icons.open_in_new, size: 14, color: AppColors.jobSaved),
          Flexible(
              child: Text(label,
                  style: movil ? _Fig.auto(_Fig.enlace) : _Fig.enlace)),
        ],
      ),
    );
  }
}

/// 05 · Sin resultados (27 oct): la búsqueda devuelve 0 ofertas.
class _EmptyResults extends StatelessWidget {
  const _EmptyResults(
      {required this.orientador, required this.movil, required this.onClear});
  final bool orientador;
  final bool movil;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    Widget boton(String texto, VoidCallback onTap) => _PrimaryButton(
          label: texto,
          onTap: onTap,
          contorno: true,
          expandido: movil,
          borderRadius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        );
    final botones = [
      boton('Limpiar filtros', onClear),
      boton('Crear personalizada', () => context
          .push(orientador ? '/orientacion/nueva' : '/oportunidades/nueva')),
    ];
    return Container(
      padding: movil
          ? const EdgeInsets.symmetric(horizontal: 24, vertical: 28)
          : const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.grayExtraLight),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const Icon(Icons.search, size: 32, color: AppColors.jobTextMuted),
          const Text('No hay ofertas con estos filtros',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  height: 26 / 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black)),
          Text(
              orientador
                  ? 'Prueba con otras palabras o quita algún filtro. Si ya tienes la oferta, créala a mano y podrás guardarla o compartirla con tus participantes.'
                  : 'Prueba con otras palabras o quita algún filtro. Si ya tienes la oferta, añádela a mano y la tendrás junto al resto de tus oportunidades.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, height: 20 / 14, color: AppColors.jobTextMuted)),
          if (movil)
            ...botones
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 10,
              children: botones,
            ),
        ],
      ),
    );
  }
}

/// 05 · Final de la lista (27 oct): ya no quedan ofertas por cargar. Una
/// línea con el enlace, sin caja ni ✕.
class _FinDeLista extends StatelessWidget {
  const _FinDeLista(
      {required this.total, required this.orientador, required this.movil});
  final int total;
  final bool orientador;
  final bool movil;

  @override
  Widget build(BuildContext context) {
    final texto = Text(
      'Has visto todas las ofertas ($total). '
      '${orientador ? '¿No encuentras lo que buscas para tus participantes?' : '¿No encuentras el empleo que buscas?'}',
      textAlign: TextAlign.center,
      style: const TextStyle(
          fontSize: 14, height: 20 / 14, color: AppColors.jobTextMuted),
    );
    final enlace = InkWell(
      onTap: () => context
          .push(orientador ? '/orientacion/nueva' : '/oportunidades/nueva'),
      child: const Text('Crear personalizada',
          style: TextStyle(
              fontSize: 14,
              height: 20 / 14,
              fontWeight: FontWeight.w600,
              color: AppColors.jobSaved,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.jobSaved)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: movil
          ? Column(spacing: 6, children: [texto, enlace])
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [Flexible(child: texto), enlace],
            ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.jobAccentSoft,
        border: Border.all(color: AppColors.jobAccent),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline,
              size: 18, color: AppColors.jobAccentDark),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style:
                  const TextStyle(fontSize: 13, color: AppColors.jobAccentDark),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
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

  /// Ocupa todo el ancho (móvil, M05).
  final bool expandido;

  /// Blanco con borde naranja: "Crear personalizada" en móvil (M05).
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
              style: (expandido ? _Fig.auto(_Fig.ctaBlanco) : _Fig.ctaBlanco)
                  .copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
