import 'dart:math';

import 'package:flutter/material.dart';
import 'package:party_tricks/models/character_look.dart';
import 'package:party_tricks/models/character_view.dart';
import 'package:party_tricks/models/map/board_map.dart';
import 'package:party_tricks/services/game_engine/board_layout.dart';
import 'package:party_tricks/services/game_engine/game_state.dart';
import 'package:party_tricks/services/map/board_walk.dart';
import 'package:party_tricks/services/map/coin_tracker.dart';
import 'package:party_tricks/services/map/map_assets.dart';
import 'package:party_tricks/services/map/map_theme.dart';
import 'package:party_tricks/services/map/route_curves.dart';
import 'package:party_tricks/theme/app_colors.dart';
import 'package:party_tricks/widgets/character/animated_character.dart';
import 'package:party_tricks/widgets/character/walking_character.dart';
import 'package:party_tricks/widgets/map/map_scenery.dart';
import 'package:party_tricks/widgets/map/offscreen_marker.dart';

/// El mapa dibujado de la partida.
///
/// - Se puede mover y hacer zoom; la cámara sigue a tu personaje cuando
///   camina.
/// - Se ven todos los jugadores. Avanzan caminando de casilla en casilla
///   (de lado, mirando hacia donde van) y, quietos, se ven de frente. Si
///   comparten casilla, se ponen uno al lado del otro.
/// - Las casillas positivas tienen una moneda. Cuando tu personaje pasa por
///   ahí, crece, sube y desaparece solo para ti; vuelve en la siguiente
///   ronda.
/// - En una bifurcación, en tu turno, salen dos flechas para elegir camino.
///   Se dibujan sobre la pantalla y no sobre el mapa, así que siempre se
///   ven completas y del mismo tamaño, sin importar el zoom.
/// - Las trampas se ven en su casilla con el color de quien las puso.
/// - El camino, las marcas, el diamante, las trampas y las flechas salen del
///   [theme] del mapa.
/// - Si el diamante queda fuera de la pantalla, un indicador en el borde
///   apunta hacia él y dice a cuántas casillas está; al tocarlo, la cámara
///   va hasta el diamante.
class BoardMapView extends StatefulWidget {
  const BoardMapView({
    super.key,
    required this.map,
    required this.board,
    required this.theme,
    required this.state,
    required this.myId,
    required this.onChooseBranch,
    this.looks = const {},
    this.onWalkingChanged,
    this.holdWalks = false,
  });

  final BoardMap map;
  final BoardLayout board;
  final LoadedMapTheme theme;
  final GameState state;
  final String myId;

  /// 0 = la primera casilla de `next` (camino principal), 1 = la segunda.
  final void Function(int branch) onChooseBranch;

  /// Cómo se ve cada jugador (por id). Al que no esté se le dibuja con el
  /// aspecto de quien no ha elegido nada.
  final Map<String, CharacterLook> looks;

  /// Avisa cuando alguien empieza a caminar (true) y cuando todos quedan
  /// quietos (false). Sirve para esperar a que termine la caminata antes de
  /// pasar a lo que sigue (por ejemplo, el minijuego).
  final ValueChanged<bool>? onWalkingChanged;

  /// Mientras sea true, los personajes se quedan donde están aunque la
  /// partida ya los haya movido (por ejemplo, mientras cae el dado). Al
  /// pasar a false caminan hasta su casilla.
  final bool holdWalks;

  @override
  State<BoardMapView> createState() => _BoardMapViewState();
}

class _BoardMapViewState extends State<BoardMapView>
    with TickerProviderStateMixin {
  /// Ancho del mundo que se ve en la pantalla al empezar (unas 4 casillas).
  /// Más grande = más lejos; desde unos 2700 ya se ve casi todo el mapa.
  static const _visibleWidth = 1100.0;

  /// Lo que tarda en caminar de una casilla a la siguiente: una vuelta
  /// completa de la caminata (dos pasos).
  static const _stepDuration = Duration(milliseconds: 700);

  /// Alto del personaje en el mapa (arte_imagenes.md, sección 7).
  // El lienzo tiene un margen arriba para el cabello: el cuerpo mide lo mismo.
  static const _characterHeight = 210.0 * 968 / 768;
  static const _characterAspect = 512 / 968;

  /// Dónde están los pies en el lienzo del personaje, de 0 (arriba) a 1.
  static const _feetLine = (697 + 200) / 968;

  /// Separación entre jugadores que están en la misma casilla.
  static const _sideBySide = 120.0;
  static const _trapSize = 90.0;

  /// Distancia en el mapa del centro de la bifurcación a cada flecha.
  static const _arrowDistance = 230.0;

  /// Tamaño de las flechas en la pantalla: una parte del lado más corto,
  /// entre un mínimo para poder tocarlas y un máximo para no tapar el mapa.
  static const _arrowScreenShare = 0.2;
  static const _arrowMinSize = 56.0;
  static const _arrowMaxSize = 96.0;

  /// Espacio entre las flechas y el borde de la pantalla.
  static const _arrowMargin = 8.0;

  static const _coinSize = 110.0;
  static const _diamondSize = 150.0;

  /// Qué tan arriba del centro del pasto flotan la moneda y el diamante.
  static const _floatHeight = 40.0;
  static const _coinPop = Duration(milliseconds: 550);

  /// Tamaño del indicador del diamante en la pantalla: una parte del lado
  /// más corto, entre un mínimo que se vea y un máximo que no estorbe.
  static const _indicatorShare = 0.11;
  static const _indicatorMinSize = 40.0;
  static const _indicatorMaxSize = 52.0;
  static const _indicatorMargin = 12.0;

  final _camera = TransformationController();

  /// Un caminante por jugador, en el orden de turnos.
  final Map<String, _Walker> _walkers = {};

  late final _coins = CoinTracker([
    for (final tile in widget.board.tiles)
      if (tile.type == TileType.positive) tile.id,
  ])..onRound(widget.state.round);

  /// Monedas que se están desapareciendo ahora.
  final Map<int, AnimationController> _popping = {};

  Size _viewport = Size.zero;
  bool _placedCamera = false;

  /// La parte fija del mapa. Al ser siempre el mismo widget, no se vuelve a
  /// armar (ni a ordenar sus piezas) con cada cambio de la partida.
  late Widget _scenery = _buildScenery();

  /// Los caminos suaves; se vuelven a calcular solo si cambia el mapa.
  late RouteCurves _routes = RouteCurves.build(widget.map, widget.board);

  Widget _buildScenery() => MapScenery(
    map: widget.map,
    board: widget.board,
    routes: _routes,
    theme: widget.theme,
  );

  /// El estado al que ya se mandó a caminar a los personajes. Mientras se
  /// espera ([BoardMapView.holdWalks]) no cambia, y al soltar se camina
  /// desde él.
  GameState? _walkedState;

  /// Hay jugadores que todavía no salen hacia su casilla porque se espera.
  bool get _waitingToWalk =>
      widget.holdWalks &&
      widget.state.turnOrder.any(
        (id) =>
            _walkers[id] != null &&
            (widget.state.players[id]?.position ?? 0) != _walkers[id]!.tile,
      );

  bool get _anyWalking =>
      _walkers.values.any((walker) => walker.walking) || _waitingToWalk;

  /// Lo último que se avisó, para no repetirlo.
  bool _reportedWalking = false;

  /// Avisa si alguien camina. Se hace después del cuadro: el aviso puede
  /// salir mientras el árbol se arma y quien lo recibe cambia su estado.
  void _reportWalking() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final walking = _anyWalking;
      if (walking == _reportedWalking) return;
      _reportedWalking = walking;
      widget.onWalkingChanged?.call(walking);
    });
  }

  /// El zoom de la cámara. Se lee del eje x: `getMaxScaleOnAxis` también
  /// mira el eje z, que vale 1 en las matrices de la cámara, y con zoom
  /// menor a 1 devolvía 1 (por eso la cámara volvía a acercarse sola).
  double get _cameraScale => _camera.value.entry(0, 0);

  Offset _anchorOf(int tileId) =>
      widget.map.tiles[tileId]?.anchor ?? widget.map.size.center(Offset.zero);

  @override
  void initState() {
    super.initState();
    _syncWalkers();
  }

  @override
  void didUpdateWidget(BoardMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.map != widget.map ||
        oldWidget.board != widget.board ||
        oldWidget.theme != widget.theme) {
      if (oldWidget.map != widget.map || oldWidget.board != widget.board) {
        _routes = RouteCurves.build(widget.map, widget.board);
      }
      _scenery = _buildScenery();
    }
    _coins.onRound(widget.state.round);
    if (oldWidget.holdWalks && !widget.holdWalks) {
      _syncWalkers(previous: _walkedState ?? oldWidget.state);
    } else {
      _syncWalkers(previous: oldWidget.state);
    }
  }

  @override
  void dispose() {
    for (final walker in _walkers.values) {
      walker.dispose();
    }
    for (final pop in _popping.values) {
      pop.dispose();
    }
    _camera.dispose();
    super.dispose();
  }

  /// Crea los caminantes que faltan y les da su nueva casilla. Con el
  /// estado [previous], el que salía de una bifurcación camina por el
  /// camino que eligió y no por el más corto.
  void _syncWalkers({GameState? previous}) {
    if (widget.holdWalks && _walkers.isNotEmpty) {
      _reportWalking();
      return;
    }
    _walkedState = widget.state;
    final walk = BoardWalk(widget.board);
    for (final id in widget.state.turnOrder) {
      final position = widget.state.players[id]?.position ?? 0;
      final walker = _walkers.putIfAbsent(
        id,
        () => _Walker(
          start: position,
          anchorOf: _anchorOf,
          routes: () => _routes,
          controller: AnimationController(vsync: this, duration: _stepDuration),
          onHop: id == widget.myId ? _followMe : null,
          onArrive: id == widget.myId ? _collectCoin : null,
          onIdle: () {
            setState(() {}); // Para mostrar las flechas.
            _reportWalking();
          },
        ),
      );
      walker.walkTo(
        position,
        walk,
        fork: previous == null
            ? null
            : forkWalkBetween(previous, widget.state, id),
      );
    }
    _reportWalking();
  }

  /// Tu personaje llegó a [tile]: si hay moneda, la hace desaparecer.
  void _collectCoin(int tile) {
    if (!_coins.collect(tile)) return;
    final pop = AnimationController(vsync: this, duration: _coinPop);
    pop.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      setState(() => _popping.remove(tile));
      // Se libera después del cuadro, fuera de su propio aviso.
      WidgetsBinding.instance.addPostFrameCallback((_) => pop.dispose());
    });
    setState(() => _popping[tile] = pop);
    pop.forward();
  }

  void _followMe() => _follow(_feetOf(widget.myId));

  /// Dónde van los pies de un jugador ahora: con el saltito entre casillas y
  /// corrido a un lado si comparte casilla con otros.
  Offset _feetOf(String id) {
    final walker = _walkers[id]!;
    final mates = [
      for (final other in widget.state.turnOrder)
        if (_walkers[other]?.tile == walker.tile) other,
    ];
    final index = mates.indexOf(id);
    final shift = (index - (mates.length - 1) / 2) * _sideBySide;
    return walker.position.translate(shift, 0);
  }

  /// Centra la cámara en [world] sin cambiar el zoom ni salirse del mapa.
  void _follow(Offset world) {
    if (_viewport.isEmpty) return;
    final scale = _cameraScale;
    final mapSize = widget.map.size * scale;
    double clamp(double value, double view, double content) => content <= view
        ? (view - content) / 2
        : value.clamp(view - content, 0).toDouble();
    final dx = clamp(
      _viewport.width / 2 - world.dx * scale,
      _viewport.width,
      mapSize.width,
    );
    final dy = clamp(
      _viewport.height / 2 - world.dy * scale,
      _viewport.height,
      mapSize.height,
    );
    _camera.value = Matrix4.diagonal3Values(scale, scale, scale)
      ..setTranslationRaw(dx, dy, 0);
  }

  void _placeCamera(Size viewport) {
    _viewport = viewport;
    if (_placedCamera || viewport.isEmpty) return;
    _placedCamera = true;
    // Se aplica después del primer cuadro, cuando el visor ya está armado.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scale = max(viewport.width / _visibleWidth, _minScale(viewport));
      // El zoom va también en z: getMaxScaleOnAxis() mira los tres ejes y,
      // con z en 1, devolvería 1 y la cámara volvería al tamaño normal.
      _camera.value = Matrix4.diagonal3Values(scale, scale, scale);
      if (_walkers.containsKey(widget.myId)) _followMe();
    });
  }

  /// Lo más lejos que se puede alejar: el mapa llena la pantalla.
  double _minScale(Size viewport) {
    if (viewport.isEmpty) return 0.1;
    return max(
      viewport.width / widget.map.size.width,
      viewport.height / widget.map.size.height,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        _placeCamera(viewport);
        final arrows = _arrowTargets();
        final diamond = _diamondCenter();
        final diamondSteps = _diamondSteps();
        return ClipRect(
          child: Stack(
            children: [
              InteractiveViewer(
                transformationController: _camera,
                constrained: false,
                minScale: _minScale(viewport),
                maxScale: 1.2,
                child: SizedBox.fromSize(
                  size: widget.map.size,
                  child: Stack(
                    children: [
                      _scenery,
                      ..._coinWidgets(),
                      if (_diamondAnchor() case final diamond?)
                        Positioned(
                          left: diamond.dx - _diamondSize / 2,
                          top: diamond.dy - _floatHeight - _diamondSize,
                          width: _diamondSize,
                          height: _diamondSize,
                          child: _ThemedIcon(
                            asset: widget.theme.resolved[ThemeAsset.diamond],
                            icon: Icons.diamond,
                            color: widget.theme.colors.diamond,
                          ),
                        ),
                      ..._traps(),
                      ..._tokens(),
                    ],
                  ),
                ),
              ),
              if (diamond != null)
                // Debajo de las flechas, para no tapar la elección de camino.
                AnimatedBuilder(
                  animation: _camera,
                  builder: (context, _) => Stack(
                    children: [
                      ?_diamondIndicator(viewport, diamond, diamondSteps),
                    ],
                  ),
                ),
              if (arrows.isNotEmpty)
                // Siguen a la cámara cuando mueves o acercas el mapa.
                AnimatedBuilder(
                  animation: _camera,
                  builder: (context, _) =>
                      Stack(children: _arrows(viewport, arrows)),
                ),
            ],
          ),
        );
      },
    );
  }

  Offset? _diamondAnchor() {
    final id = widget.state.diamondTileId;
    return widget.map.tiles[id]?.anchor;
  }

  /// Las monedas que se ven y las que están desapareciendo. La del diamante
  /// no se dibuja para que no se encimen.
  List<Widget> _coinWidgets() {
    final diamondTile = widget.state.diamondTileId;
    return [
      for (final tile in _coins.tiles)
        if (tile != diamondTile && widget.map.tiles.containsKey(tile))
          if (_popping[tile] case final pop?)
            AnimatedBuilder(
              key: ValueKey('moneda-$tile'),
              animation: pop,
              builder: (context, child) {
                final t = Curves.easeOut.transform(pop.value);
                return _coinAt(
                  tile,
                  scale: 1 + 0.5 * t,
                  rise: 90 * t,
                  opacity: 1 - t,
                  child: child!,
                );
              },
              child: const _Coin(),
            )
          else if (_coins.isVisible(tile))
            _coinAt(tile, child: const _Coin()),
    ];
  }

  Widget _coinAt(
    int tile, {
    required Widget child,
    double scale = 1,
    double rise = 0,
    double opacity = 1,
  }) {
    final anchor = _anchorOf(tile);
    return Positioned(
      key: ValueKey('moneda-$tile'),
      left: anchor.dx - _coinSize / 2,
      top: anchor.dy - _floatHeight - _coinSize - rise,
      width: _coinSize,
      height: _coinSize,
      child: Opacity(
        opacity: opacity.clamp(0, 1).toDouble(),
        child: Transform.scale(scale: scale, child: child),
      ),
    );
  }

  /// El centro del dibujo del diamante, que flota sobre su casilla.
  Offset? _diamondCenter() =>
      _diamondAnchor()?.translate(0, -_floatHeight - _diamondSize / 2);

  /// A cuántas casillas está el diamante de tu personaje, por el camino más
  /// corto; null si no juegas o si estás encima.
  int? _diamondSteps() {
    final me = widget.state.players[widget.myId];
    final target = widget.state.diamondTileId;
    if (me == null || me.position == target) return null;
    if (target < 0 || target >= widget.board.tiles.length) return null;
    return BoardWalk(widget.board).between(me.position, target).length;
  }

  /// El indicador del diamante si está fuera de la pantalla; null si se ve.
  Widget? _diamondIndicator(Size viewport, Offset diamond, int? steps) {
    final size = (viewport.shortestSide * _indicatorShare)
        .clamp(_indicatorMinSize, _indicatorMaxSize)
        .toDouble();
    final marker = placeOffscreenMarker(
      target: MatrixUtils.transformPoint(_camera.value, diamond),
      viewport: viewport,
      size: size,
      margin: _indicatorMargin,
    );
    if (marker == null) return null;
    return Positioned(
      key: const Key('diamond-indicator'),
      left: marker.center.dx - size / 2,
      top: marker.center.dy - size / 2,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: steps == null
            ? 'Ver el diamante'
            : 'Ver el diamante, a $steps casillas',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _follow(diamond),
          child: _DiamondIndicator(
            angle: marker.angle,
            steps: steps,
            theme: widget.theme,
          ),
        ),
      ),
    );
  }

  /// Las trampas puestas, con el color de quien las puso.
  List<Widget> _traps() {
    return [
      for (final MapEntry(key: tileId, value: ownerId)
          in widget.state.traps.entries)
        if (widget.map.tiles[tileId]?.anchor case final anchor?)
          Positioned(
            left: anchor.dx - _trapSize / 2,
            top: anchor.dy - _trapSize / 2,
            width: _trapSize,
            height: _trapSize,
            child: _ThemedIcon(
              asset: widget.theme.resolved[ThemeAsset.trap],
              icon: Icons.dangerous,
              color: _colorOf(ownerId),
              // El dibujo del tema lleva un aro con el color del dueño.
              ring: true,
            ),
          ),
    ];
  }

  /// Los jugadores, con el tuyo encima de los demás.
  List<Widget> _tokens() {
    final order = widget.state.turnOrder;
    final ids = [
      for (final id in order)
        if (id != widget.myId) id,
      if (order.contains(widget.myId)) widget.myId,
    ];
    final moving = Listenable.merge([
      for (final walker in _walkers.values) walker.controller,
    ]);
    return [
      for (final id in ids)
        AnimatedBuilder(
          key: ValueKey(id),
          animation: moving,
          builder: (context, child) {
            final feet = _feetOf(id);
            const width = _characterHeight * _characterAspect;
            return Positioned(
              left: feet.dx - width / 2,
              // Los pies del dibujo quedan un poco arriba del borde del
              // lienzo.
              top: feet.dy - _characterHeight * _feetLine,
              width: width,
              height: _characterHeight,
              child: child!,
            );
          },
          child: _Figure(
            walker: _walkers[id]!,
            look: widget.looks[id] ?? CharacterLook.standard,
            color: _colorOf(id),
          ),
        ),
    ];
  }

  Color _colorOf(String id) {
    final index = widget.state.turnOrder.indexOf(id);
    const colors = AppColors.players;
    return colors[(index < 0 ? 0 : index) % colors.length];
  }

  /// Hacia dónde apunta cada flecha de la bifurcación (bifurcación y
  /// casilla siguiente), solo en tu turno y ya parado ahí. Vacío si no toca
  /// elegir.
  List<(Offset, Offset)> _arrowTargets() {
    final state = widget.state;
    final me = _walkers[widget.myId];
    final choosing =
        state.phase == GamePhase.choosingBranch &&
        state.currentPlayerId == widget.myId &&
        me != null &&
        !_anyWalking;
    if (!choosing) return const [];
    final fork = _anchorOf(me.tile);
    return [
      for (final tileId in widget.board.tile(me.tile).next)
        // La flecha apunta hacia donde sale la curva, no hacia la casilla.
        (
          fork,
          _routes
              .curve(
                me.tile,
                tileId,
                fallbackFrom: fork,
                fallbackTo: _anchorOf(tileId),
              )
              .pointAt(0.3),
        ),
    ];
  }

  /// Las flechas en la pantalla: salen de la bifurcación hacia cada camino
  /// y, si quedarían fuera (zoom, mapa movido o pantalla pequeña), se
  /// acercan al borde para que siempre se vean completas.
  List<Widget> _arrows(Size viewport, List<(Offset, Offset)> targets) {
    if (viewport.isEmpty) return const [];
    final matrix = _camera.value;
    final scale = _cameraScale;
    final size = min(
      (viewport.shortestSide * _arrowScreenShare)
          .clamp(_arrowMinSize, _arrowMaxSize)
          .toDouble(),
      viewport.shortestSide - _arrowMargin * 2,
    );
    if (size <= 0) return const [];
    final distance = max(_arrowDistance * scale, size * 0.9 + 16);
    final placed = <(Offset, Offset)>[]; // (centro, dirección)
    for (final (from, to) in targets) {
      final fork = MatrixUtils.transformPoint(matrix, from);
      final direction = MatrixUtils.transformPoint(matrix, to) - fork;
      final unit = direction.distance == 0
          ? const Offset(1, 0)
          : direction / direction.distance;
      placed.add((_insideScreen(fork + unit * distance, size, viewport), unit));
    }
    // Si al pegarse al borde quedan encimadas, se separan.
    if (placed.length == 2) {
      final (a, unitA) = placed[0];
      final (b, unitB) = placed[1];
      if ((a - b).distance < size * 1.1) {
        final apart = (b - a).distance == 0
            ? Offset(-unitA.dy, unitA.dx)
            : (b - a) / (b - a).distance;
        final middle = (a + b) / 2;
        placed[0] = (
          _insideScreen(middle - apart * size * 0.6, size, viewport),
          unitA,
        );
        placed[1] = (
          _insideScreen(middle + apart * size * 0.6, size, viewport),
          unitB,
        );
      }
    }
    return [
      for (final (branch, (center, unit)) in placed.indexed)
        _arrow(center, unit, size, () => widget.onChooseBranch(branch)),
    ];
  }

  Offset _insideScreen(Offset center, double size, Size viewport) {
    final half = size / 2 + _arrowMargin;
    return Offset(
      center.dx.clamp(half, max(half, viewport.width - half)).toDouble(),
      center.dy.clamp(half, max(half, viewport.height - half)).toDouble(),
    );
  }

  Widget _arrow(Offset center, Offset unit, double size, VoidCallback onTap) {
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Aparece creciendo un poco para que se note.
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          builder: (context, grow, child) =>
              Transform.scale(scale: grow, child: child),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.theme.colors.arrowBackground,
              boxShadow: const [
                BoxShadow(color: AppColors.characterShadow, blurRadius: 6),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(size * 0.1),
              child: Transform.rotate(
                angle: atan2(unit.dy, unit.dx),
                child: _ThemedIcon(
                  asset: widget.theme.resolved[ThemeAsset.branchArrow],
                  icon: Icons.arrow_forward,
                  color: widget.theme.colors.arrowIcon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Círculo con el diamante y una punta que apunta hacia él, con el mismo
/// estilo que las flechas de las bifurcaciones. Abajo, a cuántas casillas
/// está.
class _DiamondIndicator extends StatelessWidget {
  const _DiamondIndicator({
    required this.angle,
    required this.steps,
    required this.theme,
  });

  final double angle;
  final int? steps;
  final LoadedMapTheme theme;

  @override
  Widget build(BuildContext context) {
    final steps = this.steps;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _PointerPainter(
                  angle: angle,
                  color: theme.colors.arrowBackground,
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(size * 0.24),
                child: _ThemedIcon(
                  asset: theme.resolved[ThemeAsset.diamond],
                  icon: Icons.diamond,
                  color: theme.colors.diamond,
                ),
              ),
            ),
            if (steps != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: -size * 0.28,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colors.diamond,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$steps',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// El fondo del indicador: un círculo con una punta hacia [angle].
class _PointerPainter extends CustomPainter {
  const _PointerPainter({required this.angle, required this.color});

  final double angle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final radius = outer * 0.8;
    Offset at(double a, double r) => center + Offset(cos(a), sin(a)) * r;
    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..addPolygon([
        at(angle - 0.55, radius * 0.9),
        at(angle, outer),
        at(angle + 0.55, radius * 0.9),
      ], true);
    canvas.drawShadow(path, AppColors.characterShadow, 4, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.color != color;
}

/// El dibujo del tema, o [icon] si el tema no lo tiene (o no carga).
/// Ocupa todo el espacio que le dan.
class _ThemedIcon extends StatelessWidget {
  const _ThemedIcon({
    required this.asset,
    required this.icon,
    required this.color,
    this.ring = false,
  });

  final String? asset;
  final IconData icon;
  final Color color;

  /// Si se rodea el dibujo con un aro de [color].
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final asset = this.asset;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fallback = Icon(
          icon,
          size: constraints.biggest.shortestSide,
          color: color,
        );
        if (asset == null) return fallback;
        final image = Image.asset(
          asset,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        );
        if (!ring) return image;
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 8),
          ),
          child: Padding(padding: const EdgeInsets.all(8), child: image),
        );
      },
    );
  }
}

/// Lleva a un jugador de casilla en casilla, caminando.
class _Walker {
  _Walker({
    required int start,
    required this.anchorOf,
    required this.routes,
    required this.controller,
    required this.onIdle,
    this.onHop,
    this.onArrive,
  }) : tile = start,
       _curve = RouteCurve.straight(anchorOf(start), anchorOf(start)) {
    controller
      ..addListener(() => onHop?.call())
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        onArrive?.call(tile);
        _nextHop();
      });
  }

  final Offset Function(int tileId) anchorOf;

  /// Los caminos suaves; se pide al usarlos porque se recalculan si cambia
  /// el mapa.
  final RouteCurves Function() routes;
  final AnimationController controller;
  final VoidCallback onIdle;

  /// Solo para tu personaje: la cámara lo sigue.
  final VoidCallback? onHop;

  /// Solo para tu personaje: recoge la moneda de cada casilla que pisa.
  final void Function(int tile)? onArrive;

  /// Casilla a la que llegó o hacia la que está saltando.
  int tile;
  final List<int> _pending = [];
  RouteCurve _curve;

  /// Hacia dónde mira: a la derecha o a la izquierda según su último paso.
  bool faceRight = true;

  /// Si este paso va hacia arriba en la pantalla (más arriba que a los
  /// lados): entonces se le ve de espalda.
  bool goingUp = false;

  bool get walking => controller.isAnimating || _pending.isNotEmpty;

  /// Agrega las casillas hasta [target] y empieza a caminar si estaba quieto.
  /// Si viene de una bifurcación, [fork] dice por dónde siguió.
  void walkTo(int target, BoardWalk walk, {ForkWalk? fork}) {
    final last = _pending.isNotEmpty ? _pending.last : tile;
    if (target == last) return;
    _pending.addAll(walk.between(last, target, fork: fork));
    if (!controller.isAnimating) _nextHop();
  }

  void _nextHop() {
    if (_pending.isEmpty) {
      onIdle();
      return;
    }
    final next = _pending.removeAt(0);
    final from = anchorOf(tile);
    final to = anchorOf(next);
    _curve = routes().curve(tile, next, fallbackFrom: from, fallbackTo: to);
    if (to.dx != from.dx) faceRight = to.dx > from.dx;
    goingUp = isGoingUp(from, to);
    tile = next;
    controller.forward(from: 0);
  }

  /// Un paso va "hacia arriba" si sube bastante más de lo que se mueve de
  /// lado (más de unos 55 grados sobre la horizontal).
  static bool isGoingUp(Offset from, Offset to) {
    final up = from.dy - to.dy;
    return up > 0 && up > (to.dx - from.dx).abs() * 1.4;
  }

  /// Dónde van los pies ahora. El paso es parejo (sin acelerar ni frenar en
  /// cada casilla) para que se vea un solo caminar seguido y no coincida con
  /// los pasos de las piernas.
  Offset get position => _curve.pointAt(controller.value);

  void dispose() => controller.dispose();
}

/// El personaje de un jugador en el mapa: de frente y respirando cuando está
/// quieto, de lado caminando mientras avanza de casilla en casilla y de
/// espalda cuando el paso sube por la pantalla.
/// Debajo lleva una sombra con el color del jugador para distinguirlos.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.walker,
    required this.look,
    required this.color,
  });

  final _Walker walker;
  final CharacterLook look;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Se arman una vez; abajo solo se elige cuál se muestra.
    final idle = AnimatedCharacter.fromLook(look);
    final walking = WalkingCharacter(
      phase: walker.controller,
      look: look,
      faceRight: walker.faceRight,
    );
    // Cuando sube por el mapa se le ve de espalda.
    final walkingAway = AnimatedCharacter.fromLook(
      look,
      phase: walker.controller,
      view: CharacterView.espalda,
      animation: const WalkAwayAnimation(),
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top:
              _BoardMapViewState._characterHeight *
                  _BoardMapViewState._feetLine -
              9,
          height: 18,
          child: FractionallySizedBox(
            widthFactor: 0.8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.characterShadow,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: color, width: 3),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: walker.controller,
            builder: (context, _) => !walker.walking
                ? idle
                : walker.goingUp
                ? walkingAway
                : walking,
          ),
        ),
      ],
    );
  }
}

/// Moneda flotando sobre una casilla positiva.
class _Coin extends StatelessWidget {
  const _Coin();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      MapAssets.coin,
      errorBuilder: (_, _, _) => const Icon(
        Icons.monetization_on,
        size: _BoardMapViewState._coinSize,
        color: AppColors.coin,
      ),
    );
  }
}
