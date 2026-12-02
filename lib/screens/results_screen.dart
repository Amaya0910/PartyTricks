import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:party_tricks/services/feedback/haptics.dart';
import 'package:party_tricks/services/game_engine/award_calculator.dart';
import 'package:party_tricks/services/game_engine/game_state.dart';
import 'package:party_tricks/services/game_engine/match_results.dart';
import 'package:party_tricks/theme/app_colors.dart';
import 'package:party_tricks/widgets/app_background.dart';
import 'package:party_tricks/widgets/fx/confetti_burst.dart';
import 'package:party_tricks/widgets/fx/idle_motion.dart';
import 'package:party_tricks/widgets/fx/motion.dart';
import 'package:party_tricks/widgets/fx/party_button.dart';
import 'package:party_tricks/widgets/fx/pop_in.dart';
import 'package:party_tricks/widgets/party_panel.dart';
import 'package:party_tricks/widgets/party_pill.dart';

/// Las escenas del final de la partida, en orden. Cada una dura un rato y
/// pasa a la siguiente sola; tocar la pantalla salta a la que sigue.
enum _Scene { drumroll, reveal, winner, awards, rewards, summary }

/// Pantalla final de la partida. En vez de una sola lista, es una pequeña
/// película: un redoble, los puestos de abajo hacia arriba, el ganador con
/// confeti, los diamantes finales y tus premios. Al terminar queda el resumen
/// completo (clasificación, diamantes y tus estadísticas) y el botón de salir.
///
/// Solo dibuja. Los resultados salen de [MatchResultsBuilder], los mismos
/// que se guardan en las estadísticas y en el registro de la partida.
class ResultsScreen extends StatefulWidget {
  ResultsScreen({
    super.key,
    required this.game,
    required this.myId,
    required this.onExit,
    MatchResultsBuilder results = const MatchResultsBuilder(),
  }) : results = results.build(game);

  /// La partida ya terminada.
  final GameState game;
  final String myId;
  final MatchResults results;

  /// Volver al inicio.
  final VoidCallback onExit;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with SingleTickerProviderStateMixin {
  /// Lo que tarda en salir cada puesto del 2.º hacia abajo y cada diamante.
  static const _placeStep = Duration(milliseconds: 1100);
  static const _awardStep = Duration(milliseconds: 900);

  GameState get game => widget.game;
  MatchResults get results => widget.results;

  /// Los puestos que se revelan antes del ganador, del último al 2.º.
  late final List<PlayerResult> _revealed = [
    for (final result in results.ranking.reversed)
      if (result.place > 1) result,
  ];

  /// Las escenas que sí hay en esta partida y cuánto dura cada una. El
  /// resumen es la última y no se acaba.
  late final List<(_Scene, Duration)> _timeline = [
    (_Scene.drumroll, const Duration(milliseconds: 2200)),
    if (_revealed.isNotEmpty)
      (
        _Scene.reveal,
        _placeStep * _revealed.length + const Duration(seconds: 1),
      ),
    (_Scene.winner, const Duration(milliseconds: 4200)),
    if (results.awards.isNotEmpty)
      (
        _Scene.awards,
        _awardStep * results.awards.length + const Duration(seconds: 1),
      ),
    if (results.of(widget.myId) != null)
      (_Scene.rewards, const Duration(milliseconds: 3400)),
  ];

  late final Duration _total = _timeline.fold(
    Duration.zero,
    (sum, scene) => sum + scene.$2,
  );

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _total,
  )..addListener(_onTick);

  _Scene _scene = _Scene.drumroll;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      // Sin animaciones: directo al resumen.
      _clock.value = 1;
      _scene = _Scene.summary;
    } else {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// La escena que toca según cuánto lleva corriendo el reloj.
  _Scene _sceneAt(double progress) {
    if (progress >= 1) return _Scene.summary;
    var elapsed = _total * progress;
    for (final (scene, duration) in _timeline) {
      if (elapsed < duration) return scene;
      elapsed -= duration;
    }
    return _Scene.summary;
  }

  void _onTick() {
    final scene = _sceneAt(_clock.value);
    if (scene == _scene) return;
    HapticsScope.of(context).select();
    setState(() => _scene = scene);
  }

  /// Salta a la escena que sigue.
  void _skip() {
    if (_scene == _Scene.summary) return;
    var start = Duration.zero;
    for (final (scene, duration) in _timeline) {
      start += duration;
      if (scene == _scene) break;
    }
    _clock.forward(from: start.inMicroseconds / _total.inMicroseconds);
  }

  Color _colorOf(String id) {
    final index = game.turnOrder.indexOf(id);
    const colors = AppColors.players;
    return colors[(index < 0 ? 0 : index) % colors.length];
  }

  String _names(List<String> ids) {
    if (ids.isEmpty) return 'Nadie';
    return ids.map((id) => game.players[id]?.username ?? id).join(' y ');
  }

  String _winnerTitle() {
    final ids = results.winnerIds;
    if (ids.contains(widget.myId)) {
      return results.isTie ? '¡Ganaste en empate!' : '¡Ganaste!';
    }
    return results.isTie
        ? '¡Empate! Ganan ${_names(ids)}'
        : '¡Ganó ${_names(ids)}!';
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: KeyedSubtree(key: ValueKey(scene), child: _stage(scene)),
        ),
      ),
    );
  }

  Widget _stage(_Scene scene) {
    return switch (scene) {
      _Scene.drumroll => _Stage(
        backdrop: const _Backdrop.night(),
        child: _Drumroll(
          rounds: results.rounds,
          players: results.ranking.length,
        ),
      ),
      _Scene.reveal => _Stage(
        backdrop: const _Backdrop.day(),
        child: _Reveal(
          revealed: _revealed,
          step: _placeStep,
          colorOf: _colorOf,
          myId: widget.myId,
        ),
      ),
      _Scene.winner => _Stage(
        backdrop: const _Backdrop.gold(),
        confetti: true,
        child: _Winner(
          title: _winnerTitle(),
          results: results,
          colorOf: _colorOf,
        ),
      ),
      _Scene.awards => _Stage(
        backdrop: const _Backdrop.day(),
        child: _Awards(awards: results.awards, names: _names, step: _awardStep),
      ),
      _Scene.rewards => _Stage(
        backdrop: const _Backdrop.night(),
        confetti: true,
        child: _MyRewards(result: results.of(widget.myId)!),
      ),
      _Scene.summary => _summary(),
    };
  }

  /// Lo de siempre: todo junto y para revisar con calma.
  Widget _summary() {
    final mine = results.of(widget.myId);
    // Cada bloque entra un poco después del anterior.
    var order = 0;
    Widget enter(Widget child) => PopIn.staggered(
      index: order++,
      base: const Duration(milliseconds: 120),
      child: child,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const AppBackground(),
        SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    enter(
                      _WinnerBanner(
                        title: _winnerTitle(),
                        subtitle: 'Partida de ${results.rounds} rondas',
                      ),
                    ),
                    if (mine != null) ...[
                      const SizedBox(height: 14),
                      enter(_Rewards(result: mine)),
                    ],
                    const SizedBox(height: 14),
                    enter(
                      _Section(
                        title: 'Clasificación',
                        children: [
                          for (final result in results.ranking)
                            _RankingRow(
                              result: result,
                              color: _colorOf(result.id),
                              isMe: result.id == widget.myId,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    enter(
                      _Section(
                        title: 'Diamantes finales',
                        children: [
                          for (final entry in results.awards.entries)
                            _StatRow(
                              label: entry.key.label,
                              value: _names(entry.value),
                            ),
                        ],
                      ),
                    ),
                    if (mine != null) ...[
                      const SizedBox(height: 14),
                      enter(
                        _Section(
                          title: 'Tu partida',
                          children: _myStats(mine.player),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: PartyButton(
                  label: 'Volver al inicio',
                  icon: Icons.home_rounded,
                  onPressed: widget.onExit,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _myStats(PlayerState p) {
    return [
      _StatRow(label: 'Dados lanzados', value: '${p.diceRolled}'),
      _StatRow(label: 'Suma de los dados', value: '${p.diceTotal}'),
      _StatRow(label: 'Casillas positivas', value: '${p.positiveTiles}'),
      _StatRow(label: 'Casillas negativas', value: '${p.negativeTiles}'),
      _StatRow(label: 'Casillas especiales', value: '${p.specialTiles}'),
      _StatRow(label: 'Atajos tomados', value: '${p.shortcutsTaken}'),
      _StatRow(label: 'Vueltas al mapa', value: '${p.laps}'),
      _StatRow(label: 'Diamantes del mapa', value: '${p.mapDiamonds}'),
      _StatRow(
        label: 'Minijuegos ganados',
        value: '${p.minigamesWon} de ${results.rounds}',
      ),
      _StatRow(label: 'Compras en tiendas', value: '${p.purchases}'),
      _StatRow(label: 'Ítems usados', value: '${p.itemsUsed}'),
    ];
  }
}

// ---------------------------------------------------------------------------
// Escenas

/// Fondo de una escena.
class _Backdrop extends StatelessWidget {
  const _Backdrop.night() : _kind = 0;
  const _Backdrop.day() : _kind = 1;
  const _Backdrop.gold() : _kind = 2;

  final int _kind;

  @override
  Widget build(BuildContext context) {
    return switch (_kind) {
      0 => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.1,
            colors: [AppColors.resultsNightTop, AppColors.resultsNightBottom],
          ),
        ),
        child: SizedBox.expand(),
      ),
      1 => const Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppColors.screenBackground),
          AppBackground(),
        ],
      ),
      _ => const Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.4),
                radius: 1.0,
                colors: [
                  AppColors.resultsSpotlight,
                  AppColors.resultsGlow,
                  AppColors.screenBackground,
                ],
                stops: [0, 0.3, 1],
              ),
            ),
            child: SizedBox.expand(),
          ),
          _Rays(),
        ],
      ),
    };
  }
}

/// Rayos de luz que giran detrás del ganador.
class _Rays extends StatefulWidget {
  const _Rays();

  @override
  State<_Rays> createState() => _RaysState();
}

class _RaysState extends State<_Rays> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RaysPainter(_controller),
        ),
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.turn) : super(repaint: turn);

  final Animation<double> turn;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.3);
    final radius = size.longestSide;
    final paint = Paint()..color = const Color(0x40FFFFFF);
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final start = turn.value * 2 * math.pi + i * 2 * math.pi / rays;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          start,
          math.pi / rays,
          false,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter oldDelegate) => false;
}

/// El marco de una escena: fondo, su contenido centrado y la ayuda para
/// saltar. Con [confetti], lanza confeti desde el centro y desde las
/// esquinas de abajo.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.backdrop,
    required this.child,
    this.confetti = false,
  });

  final Widget backdrop;
  final Widget child;
  final bool confetti;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        backdrop,
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            // En pantallas bajitas la escena se encoge en vez de salirse.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(width: 340, child: child),
              ),
            ),
          ),
        ),
        if (confetti) ...const [
          Positioned.fill(child: ConfettiBurst(pieces: 56, seed: 3)),
          _Cannon(delay: Duration(milliseconds: 900), left: true, seed: 11),
          _Cannon(delay: Duration(milliseconds: 1300), left: false, seed: 23),
          Positioned.fill(
            child: _Delayed(
              delay: Duration(milliseconds: 2200),
              child: ConfettiBurst(pieces: 64, seed: 5),
            ),
          ),
        ],
        const Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Toca para saltar ▸▸',
                style: TextStyle(
                  color: Color(0xB3FFFFFF),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Color(0x66000000), blurRadius: 3)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Un cañón de confeti en una esquina de abajo.
class _Cannon extends StatelessWidget {
  const _Cannon({required this.delay, required this.left, required this.seed});

  final Duration delay;
  final bool left;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: left ? Alignment.bottomLeft : Alignment.bottomRight,
      child: _Delayed(
        delay: delay,
        child: SizedBox(
          width: 320,
          height: 320,
          child: ConfettiBurst(pieces: 40, seed: seed),
        ),
      ),
    );
  }
}

/// Muestra [child] pasado [delay]. La espera corre en un reloj de animación
/// (no en un temporizador), así que las pruebas pueden adelantarla.
class _Delayed extends StatefulWidget {
  const _Delayed({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_Delayed> createState() => _DelayedState();
}

class _DelayedState extends State<_Delayed>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay,
  )..addStatusListener(_onStatus);

  bool _shown = false;
  bool _started = false;

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_shown && mounted) {
      setState(() => _shown = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.delay == Duration.zero || Motion.reduced(context)) {
      _shown = true;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _shown ? widget.child : const SizedBox.shrink();
}

/// Un tambor que tiembla mientras se espera.
class _Trembling extends StatefulWidget {
  const _Trembling({required this.child});

  final Widget child;

  @override
  State<_Trembling> createState() => _TremblingState();
}

class _TremblingState extends State<_Trembling>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(math.sin(t) * 3, math.cos(t * 2) * 2),
          child: Transform.rotate(angle: math.sin(t) * 0.06, child: child),
        );
      },
    );
  }
}

const _bigTitle = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w900,
  color: AppColors.white,
  height: 1.15,
  shadows: [Shadow(color: AppColors.headerBorder, offset: Offset(0, 3))],
);

/// Escena 1: el redoble.
class _Drumroll extends StatelessWidget {
  const _Drumroll({required this.rounds, required this.players});

  final int rounds;
  final int players;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(
          child: Text(
            'PARTIDA TERMINADA',
            style: TextStyle(
              color: AppColors.blueLight,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
        ),
        const SizedBox(height: 28),
        const PopIn(
          startScale: 0.3,
          from: Offset.zero,
          duration: Duration(milliseconds: 700),
          child: _Trembling(child: Text('🥁', style: TextStyle(fontSize: 84))),
        ),
        const SizedBox(height: 24),
        const PopIn(
          delay: Duration(milliseconds: 500),
          child: Text(
            '¡Y los resultados son…!',
            textAlign: TextAlign.center,
            style: _bigTitle,
          ),
        ),
        const SizedBox(height: 18),
        PopIn(
          delay: const Duration(milliseconds: 1100),
          child: Text(
            '$rounds rondas · $players jugadores',
            style: const TextStyle(
              color: AppColors.blueLight,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// Escena 2: los puestos de abajo hacia arriba, y el 1.º escondido.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.revealed,
    required this.step,
    required this.colorOf,
    required this.myId,
  });

  final List<PlayerResult> revealed;
  final Duration step;
  final Color Function(String id) colorOf;
  final String myId;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(child: PartyPill(label: 'Puestos', fontSize: 20)),
        const SizedBox(height: 16),
        for (final (index, result) in revealed.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PopIn(
              delay: step * index + const Duration(milliseconds: 250),
              from: const Offset(1.2, 0),
              startScale: 0.9,
              child: PartyPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                radius: 16,
                child: _RankingRow(
                  result: result,
                  color: colorOf(result.id),
                  isMe: result.id == myId,
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        const PopIn(
          delay: Duration(milliseconds: 400),
          child: Floating(child: Text('❓', style: TextStyle(fontSize: 46))),
        ),
        const SizedBox(height: 4),
        const PopIn(
          delay: Duration(milliseconds: 600),
          child: Text(
            '¿Quién quedó primero?',
            style: TextStyle(
              color: AppColors.headerBorder,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

/// Escena 3: el ganador con el trofeo, el confeti y el podio.
class _Winner extends StatelessWidget {
  const _Winner({
    required this.title,
    required this.results,
    required this.colorOf,
  });

  final String title;
  final MatchResults results;
  final Color Function(String id) colorOf;

  /// Quienes suben al podio: los del 2.º puesto a la izquierda, los del 1.º
  /// al centro y los del 3.º a la derecha.
  List<PlayerResult> get _podium => [
    for (final place in const [2, 1, 3])
      ...results.ranking.where((result) => result.place == place),
  ];

  @override
  Widget build(BuildContext context) {
    final winner = results.of(results.winnerIds.first);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopIn(
          child: Text(
            results.isTie ? '¡EMPATE!' : '¡EL GANADOR!',
            style: const TextStyle(
              color: Color(0xFF9B6A00),
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
        ),
        // El trofeo cae con rebote y luego flota.
        const PopIn(
          from: Offset(0, -1.6),
          startScale: 0.3,
          delay: Duration(milliseconds: 150),
          duration: Duration(milliseconds: 900),
          child: Floating(
            child: Icon(
              Icons.emoji_events,
              size: 110,
              color: AppColors.medalGold,
              shadows: [
                Shadow(color: AppColors.medalBronze, offset: Offset(0, 5)),
              ],
            ),
          ),
        ),
        PopIn(
          delay: const Duration(milliseconds: 600),
          startScale: 0.4,
          duration: const Duration(milliseconds: 700),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: AppColors.authError,
              height: 1.1,
              shadows: [
                Shadow(color: AppColors.white, offset: Offset(0, 3)),
                Shadow(color: AppColors.white, blurRadius: 10),
              ],
            ),
          ),
        ),
        if (winner != null && !results.isTie) ...[
          const SizedBox(height: 6),
          PopIn(
            delay: const Duration(milliseconds: 900),
            child: Text(
              '+${winner.diamonds} diamantes · +${winner.coins} monedas',
              style: const TextStyle(
                color: Color(0xFF9B6A00),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (index, result) in _podium.indexed)
              _PodiumStep(
                result: result,
                color: colorOf(result.id),
                delay: Duration(milliseconds: 1000 + 250 * index),
              ),
          ],
        ),
      ],
    );
  }
}

/// Un escalón del podio con su jugador encima.
class _PodiumStep extends StatelessWidget {
  const _PodiumStep({
    required this.result,
    required this.color,
    required this.delay,
  });

  final PlayerResult result;
  final Color color;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final (medal, height) = switch (result.place) {
      1 => (AppColors.medalGold, 104.0),
      2 => (AppColors.medalSilver, 76.0),
      _ => (AppColors.medalBronze, 54.0),
    };
    return PopIn(
      delay: delay,
      from: const Offset(0, 1),
      startScale: 0.9,
      duration: const Duration(milliseconds: 700),
      child: SizedBox(
        width: 92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.white,
              child: CircleAvatar(
                radius: 17,
                backgroundColor: color,
                child: Text(
                  result.username.characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Text(
                result.username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.headerBorder,
                ),
              ),
            ),
            Container(
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                color: medal,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                border: Border.all(color: AppColors.white, width: 3),
              ),
              child: Text(
                '${result.place}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: AppColors.white,
                  shadows: [
                    Shadow(color: AppColors.pillShadow, offset: Offset(0, 3)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Escena 4: los diamantes finales, uno por uno.
class _Awards extends StatelessWidget {
  const _Awards({
    required this.awards,
    required this.names,
    required this.step,
  });

  final Map<FinalAward, List<String>> awards;
  final String Function(List<String> ids) names;
  final Duration step;

  static IconData _icon(FinalAward award) => switch (award) {
    FinalAward.minigames => Icons.sports_esports,
    FinalAward.worstLuck => Icons.sentiment_very_dissatisfied,
    FinalAward.richest => Icons.monetization_on,
    FinalAward.topBuyer => Icons.shopping_bag,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(child: PartyPill(label: 'Diamantes finales', fontSize: 20)),
        const SizedBox(height: 16),
        for (final (index, entry) in awards.entries.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PopIn(
              delay: step * index + const Duration(milliseconds: 250),
              startScale: 0.7,
              from: const Offset(0, 0.4),
              duration: const Duration(milliseconds: 650),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.tileSpecial, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.tileSpecial,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      _icon(entry.key),
                      size: 30,
                      color: AppColors.tileSpecial,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.authText,
                            ),
                          ),
                          Text(
                            names(entry.value),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: AppColors.tileSpecial,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopIn(
                      delay: step * index + const Duration(milliseconds: 650),
                      startScale: 0.2,
                      from: Offset.zero,
                      duration: const Duration(milliseconds: 600),
                      child: const Icon(
                        Icons.diamond,
                        size: 30,
                        color: AppColors.diamond,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Escena 5: lo que te llevas, con los números subiendo.
class _MyRewards extends StatelessWidget {
  const _MyRewards({required this.result});

  final PlayerResult result;

  @override
  Widget build(BuildContext context) {
    final rewards = [
      (Icons.star, AppColors.medalGold, result.experience, ' XP'),
      (Icons.monetization_on, AppColors.coin, result.coins, ''),
      (Icons.diamond, AppColors.diamond, result.diamonds, ''),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(
          child: Text(
            'TUS PREMIOS',
            style: TextStyle(
              color: AppColors.blueLight,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
        ),
        const SizedBox(height: 10),
        PopIn(
          delay: const Duration(milliseconds: 200),
          child: Text(
            'Quedaste en el puesto ${result.place}',
            textAlign: TextAlign.center,
            style: _bigTitle.copyWith(fontSize: 24),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final (index, (icon, color, value, suffix)) in rewards.indexed)
              _Delayed(
                delay: Duration(milliseconds: 600 + 650 * index),
                child: PopIn(
                  startScale: 0.2,
                  from: Offset.zero,
                  duration: const Duration(milliseconds: 650),
                  child: Column(
                    children: [
                      Icon(
                        icon,
                        color: color,
                        size: 56,
                        shadows: const [
                          Shadow(
                            color: AppColors.pillShadow,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: value.toDouble()),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Text(
                          '+${v.round()}$suffix',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        const PopIn(
          delay: Duration(milliseconds: 2400),
          child: Text(
            'Las monedas y los diamantes pasan a tu cuenta.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.blueLight, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Resumen

class _WinnerBanner extends StatelessWidget {
  const _WinnerBanner({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return PartyPanel(
      child: Column(
        children: [
          // El trofeo cae con un rebote y luego flota.
          const PopIn(
            from: Offset(0, -1),
            startScale: 0.3,
            duration: Duration(milliseconds: 800),
            child: Floating(
              child: Icon(
                Icons.emoji_events,
                size: 80,
                color: AppColors.medalGold,
                shadows: [
                  Shadow(color: AppColors.medalBronze, offset: Offset(0, 4)),
                ],
              ),
            ),
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: AppColors.authAccent,
              shadows: [
                Shadow(color: AppColors.headerBorder, offset: Offset(0, 2)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Lo que te llevas a tu cuenta.
class _Rewards extends StatelessWidget {
  const _Rewards({required this.result});

  final PlayerResult result;

  @override
  Widget build(BuildContext context) {
    return PartyPanel(
      child: Column(
        children: [
          Text(
            'Quedaste en el puesto ${result.place}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            // Los premios saltan uno detrás de otro.
            children: [
              for (final (index, reward) in [
                _Reward(
                  icon: Icons.star,
                  color: AppColors.medalGold,
                  value: '+${result.experience} XP',
                ),
                _Reward(
                  icon: Icons.monetization_on,
                  color: AppColors.coin,
                  value: '+${result.coins}',
                ),
                _Reward(
                  icon: Icons.diamond,
                  color: AppColors.diamond,
                  value: '+${result.diamonds}',
                ),
              ].indexed)
                PopIn.staggered(
                  index: index,
                  base: const Duration(milliseconds: 400),
                  startScale: 0.3,
                  from: Offset.zero,
                  duration: const Duration(milliseconds: 650),
                  child: reward,
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Las monedas y los diamantes pasan a tu cuenta.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({required this.icon, required this.color, required this.value});

  final IconData icon;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: 38,
          shadows: const [
            Shadow(color: AppColors.pillShadow, offset: Offset(0, 2)),
          ],
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PartyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PartyPill(label: title, fontSize: 18),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.result,
    required this.color,
    required this.isMe,
  });

  final PlayerResult result;
  final Color color;
  final bool isMe;

  Color? get _medal => switch (result.place) {
    1 => AppColors.medalGold,
    2 => AppColors.medalSilver,
    3 => AppColors.medalBronze,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final medal = _medal;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isMe ? AppColors.resultsMine : null,
        borderRadius: BorderRadius.circular(12),
        border: isMe ? Border.all(color: AppColors.blueMain, width: 2) : null,
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: medal ?? color,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.white, width: 2),
            boxShadow: const [
              BoxShadow(
                color: AppColors.pillShadow,
                blurRadius: 0,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            '${result.place}',
            style: const TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w900,
              shadows: [
                Shadow(color: AppColors.pillShadow, offset: Offset(0, 1)),
              ],
            ),
          ),
        ),
        title: Row(
          children: [
            CircleAvatar(backgroundColor: color, radius: 6),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                isMe ? '${result.username} (tú)' : result.username,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        subtitle: Text('+${result.experience} XP'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monetization_on, color: AppColors.coin, size: 18),
            Text(' ${result.coins}   '),
            const Icon(Icons.diamond, color: AppColors.diamond, size: 18),
            Text(' ${result.diamonds}'),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
