import 'package:app/constants/colors.dart';
import 'package:app/constants/infojobs_filters.dart';
import 'package:app/data/registro_repository.dart';
import 'package:app/ui/components/login_componentes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// "Selector con buscador" del alta (O5A/J6a centros, O5B/J6b municipio).
/// Cerrado muestra la elección. En escritorio se abre debajo, en el flujo
/// (empuja lo de abajo, como en el Figma); en móvil, en una hoja a pantalla
/// completa. Combobox: el foco se queda en el buscador, las flechas recorren
/// la lista, Enter elige y Escape cierra. En [multiple] la lista sigue
/// abierta al elegir y lo elegido va en etiquetas.
class SelectorConBuscador extends StatefulWidget {
  const SelectorConBuscador({
    super.key,
    required this.etiqueta,
    required this.tituloHoja,
    required this.marcador,
    required this.marcadorBusqueda,
    required this.ayuda,
    required this.opciones,
    required this.seleccion,
    required this.onElegir,
    required this.resultados,
    required this.sinResultados,
    this.contador,
    this.multiple = false,
    this.vacio = false,
    this.error,
    this.lupa = false,
    this.marcado = false,
  });

  final String etiqueta;

  /// Título de la hoja de móvil: «Elige tus centros».
  final String tituloHoja;
  final String marcador;
  final String marcadorBusqueda;
  final String ayuda;
  final List<OpcionLista> opciones;
  final Set<String> seleccion;

  /// Con [multiple] marca o desmarca; si no, elige.
  final ValueChanged<String> onElegir;

  /// «18 centros», «12 municipios».
  final String Function(int total) resultados;
  final String Function(String busqueda) sinResultados;

  /// «2 centros seleccionados» (solo con [multiple]).
  final String Function(int total)? contador;
  final bool multiple;

  /// No hay nada que elegir: la caja va en gris y no se abre.
  final bool vacio;
  final String? error;

  /// Mi perfil: cerrado lleva la lupa («Login · Entrada · Buscar») en vez
  /// de la flecha, y [marcado] es el borde naranja del campo editado.
  final bool lupa;
  final bool marcado;

  List<OpcionLista> filtrar(String busqueda) {
    final buscada = sinTildes(busqueda);
    return [
      for (final o in opciones)
        if (sinTildes('${o.texto} ${o.detalle ?? ''}').contains(buscada)) o,
    ];
  }

  /// "Login · Opción de lista" a 2 px; [activa] es la de las flechas.
  List<Widget> filas(List<OpcionLista> lista, void Function(OpcionLista) elegir,
          {int activa = -1, Key? claveActiva}) =>
      [
        for (final (i, o) in lista.indexed)
          Padding(
            key: i == activa ? claveActiva : null,
            padding: const EdgeInsets.only(top: 2),
            child: OpcionLogin(
              fila: true,
              casilla: multiple,
              texto: o.texto,
              descripcion: o.detalle,
              seleccionada: seleccion.contains(o.id),
              resaltada: i == activa,
              onTap: () => elegir(o),
            ),
          ),
      ];

  @override
  State<SelectorConBuscador> createState() => _SelectorConBuscadorState();
}

class _SelectorConBuscadorState extends State<SelectorConBuscador> {
  final _busqueda = TextEditingController();
  final _foco = FocusNode();
  final _scroll = ScrollController();
  final _filaActiva = GlobalKey();
  bool _abierto = false;

  /// Fila marcada con las flechas; -1 hasta que se usan.
  int _activa = -1;

  @override
  void initState() {
    super.initState();
    // Al salir con el tabulador se cierra, como un combobox.
    _foco.addListener(() {
      if (!_foco.hasFocus && _abierto) setState(() => _abierto = false);
    });
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _foco.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _abrir(bool abrir) async {
    if (abrir && MediaQuery.sizeOf(context).width < 800) {
      await showDialog<void>(
          context: context, builder: (_) => _Hoja(widget));
      if (mounted) setState(() {}); // etiquetas con lo elegido en la hoja
      return;
    }
    setState(() {
      _abierto = abrir;
      _activa = -1;
      _busqueda.clear();
    });
    if (abrir) _foco.requestFocus();
  }

  void _elegir(OpcionLista opcion) {
    widget.onElegir(opcion.id);
    if (!widget.multiple) _abrir(false);
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent evento) {
    if (evento is KeyUpEvent) return KeyEventResult.ignored;
    final filas = widget.filtrar(_busqueda.text);
    switch (evento.logicalKey) {
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowUp
          when filas.isNotEmpty:
        final paso = evento.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1;
        setState(() => _activa = (_activa + paso).clamp(0, filas.length - 1));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final fila = _filaActiva.currentContext;
          if (fila != null) Scrollable.ensureVisible(fila, alignment: 0.5);
        });
      case LogicalKeyboardKey.enter when _activa >= 0 && _activa < filas.length:
        _elegir(filas[_activa]);
      case LogicalKeyboardKey.escape:
        _abrir(false);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final elegidas = [
      for (final o in w.opciones)
        if (w.seleccion.contains(o.id)) o,
    ];
    final valor = w.multiple ? null : elegidas.firstOrNull?.texto;
    // Parte del buscador: un clic en la lista (filas, barra, etiquetas) no le
    // quita el foco; si no, en escritorio la lista se cerraba al pulsar.
    return TextFieldTapRegion(
      onTapOutside: (_) {
        if (_abierto) _abrir(false);
      },
      child: CampoLogin(
        etiqueta: w.etiqueta,
        error: w.error,
        ayuda: _abierto ? null : w.ayuda,
        // SemanticsRole.comboBox aún no está implementado en Flutter (assert).
        campo: Semantics(
          expanded: _abierto,
          label: w.etiqueta,
          child: _abierto
              ? CajaEntrada(
                  abierta: true,
                  prefijo: 'lupa',
                  hijo: Focus(
                    onKeyEvent: _tecla,
                    child: TextField(
                      controller: _busqueda,
                      focusNode: _foco,
                      onChanged: (_) => setState(() => _activa = -1),
                      style: EstiloLogin.valor,
                      cursorColor: AppColors.black,
                      decoration: InputDecoration.collapsed(
                          hintText: w.marcadorBusqueda,
                          hintStyle: EstiloLogin.marcador),
                    ),
                  ),
                )
              : InkWell(
                  onTap: w.vacio ? null : () => _abrir(true),
                  borderRadius: BorderRadius.circular(10),
                  child: CajaEntrada(
                    vacia: w.vacio,
                    error: w.error != null,
                    abierta: w.marcado,
                    prefijo: w.lupa ? 'lupa' : null,
                    sufijo: w.lupa ? null : 'chevron',
                    hijo: Text(valor ?? w.marcador,
                        style: valor == null
                            ? EstiloLogin.marcador
                            : EstiloLogin.valor),
                  ),
                ),
        ),
        debajo: [
          if (_abierto) _lista(w.filtrar(_busqueda.text)),
          if (w.multiple && elegidas.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: _abierto ? 10 : 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Text(w.contador!(elegidas.length),
                      style: EstiloLogin.seleccionados),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in elegidas)
                        ChipElegido(
                            texto: o.texto, onQuitar: () => w.onElegir(o.id)),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// "Lista desplegable": 320 de alto con resultados; sin ellos, el mensaje.
  Widget _lista(List<OpcionLista> filas) {
    final w = widget;
    final resultados = Semantics(
      liveRegion: true,
      child: Text(
          filas.isEmpty
              ? '0 resultados'
              : '${w.resultados(filas.length)}${w.multiple ? ' · puedes marcar varios' : ''}',
          style: EstiloLogin.resultados),
    );
    return Container(
      height: filas.isEmpty ? null : 320,
      // Con filas, la lista llega al borde (Figma corta ahí la última fila); los
      // 8 de abajo van dentro, al final del desplazamiento.
      padding: filas.isEmpty
          ? const EdgeInsets.fromLTRB(8, 8, 16, 16)
          : const EdgeInsets.only(left: 8, top: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.jobBorderSoft),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1F0F1721), offset: Offset(0, 8), blurRadius: 24),
        ],
      ),
      child: filas.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                resultados,
                Text(w.sinResultados(_busqueda.text.trim()),
                    style: const TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: AppColors.jobTextStrong)),
              ],
            )
          // El recuento va dentro de la lista: la barra empieza arriba.
          : RawScrollbar(
              controller: _scroll,
              thumbVisibility: true,
              thickness: 4,
              radius: const Radius.circular(2),
              // Como el Figma: a 5 del borde derecho y 11 del de arriba.
              crossAxisMargin: 5,
              mainAxisMargin: 2,
              thumbColor: AppColors.jobBorderMuted,
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.only(right: 16, bottom: 8),
                children: [
                  resultados,
                  ...w.filas(filas, _elegir,
                      activa: _activa, claveActiva: _filaActiva),
                ],
              ),
            ),
    );
  }
}

/// "Selector abierto · Móvil": hoja a pantalla completa con el foco dentro;
/// en [SelectorConBuscador.multiple], «Listo (N)» para cerrar.
class _Hoja extends StatefulWidget {
  const _Hoja(this.selector);

  final SelectorConBuscador selector;

  @override
  State<_Hoja> createState() => _HojaState();
}

class _HojaState extends State<_Hoja> {
  final _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  void _elegir(OpcionLista opcion) {
    final w = widget.selector;
    w.onElegir(opcion.id);
    w.multiple ? setState(() {}) : Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.selector;
    final filas = w.filtrar(_busqueda.text);
    final elegidas = w.seleccion.length;
    final conElegidas = w.multiple && elegidas > 0;
    return Dialog.fullscreen(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: DefaultTextStyle.merge(
          style: const TextStyle(letterSpacing: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(w.tituloHoja,
                          style: EstiloLogin.titulo
                              .copyWith(fontSize: 22, height: 1.184)),
                    ),
                    Semantics(
                      button: true,
                      label: 'Cerrar',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        customBorder: const CircleBorder(),
                        child: svgLogin('cerrar', lado: 44),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    CajaEntrada(
                      abierta: true,
                      prefijo: 'lupa',
                      hijo: TextField(
                        controller: _busqueda,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        style: EstiloLogin.valor,
                        cursorColor: AppColors.black,
                        decoration: InputDecoration.collapsed(
                            hintText: w.marcadorBusqueda,
                            hintStyle: EstiloLogin.marcador),
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        [
                          if (conElegidas) w.contador!(elegidas),
                          filas.isEmpty
                              ? '0 resultados'
                              : w.resultados(filas.length),
                        ].join(' · '),
                        style: EstiloLogin.resultados.copyWith(
                            fontSize: 13,
                            color: conElegidas
                                ? AppColors.jobAccentDark
                                : AppColors.jobTextMuted),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(
                  height: 1, thickness: 1, color: AppColors.jobBorderSoft),
              Expanded(
                child: filas.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                        child: Text(w.sinResultados(_busqueda.text.trim()),
                            style: const TextStyle(
                                fontSize: 15,
                                height: 1.45,
                                color: AppColors.jobTextStrong)),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                        children: w.filas(filas, _elegir),
                      ),
              ),
              if (w.multiple)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(
                        top: BorderSide(color: AppColors.jobBorderSoft)),
                  ),
                  child: BotonLogin(
                    texto: 'Listo ($elegidas)',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
