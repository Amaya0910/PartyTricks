import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:party_tricks/controllers/character_look_controller.dart';
import 'package:party_tricks/models/character_look.dart';
import 'package:party_tricks/services/social/social_providers.dart';
import 'package:party_tricks/controllers/results_controller.dart';
import 'package:party_tricks/models/app_protocol.dart';
import 'package:party_tricks/controllers/room_guard.dart';
import 'package:party_tricks/controllers/stats_controller.dart';
import 'package:party_tricks/screens/results_screen.dart';
import 'package:party_tricks/services/game/game_providers.dart';
import 'package:party_tricks/services/game_engine/game_action.dart';
import 'package:party_tricks/services/game_engine/game_state.dart';
import 'package:party_tricks/services/game_engine/minigames.dart';
import 'package:party_tricks/services/game_engine/tile_effects.dart';
import 'package:party_tricks/services/map/board_validator.dart';
import 'package:party_tricks/services/map/map_catalog.dart';
import 'package:party_tricks/services/map/map_providers.dart';
import 'package:party_tricks/services/rooms/room_providers.dart';
import 'package:party_tricks/services/stats/match_time_tracker.dart';
import 'package:party_tricks/theme/app_colors.dart';
import 'package:party_tricks/widgets/fx/party_button.dart';
import 'package:party_tricks/widgets/party_panel.dart';
import 'package:party_tricks/widgets/party_pill.dart';
import 'package:party_tricks/widgets/board_view.dart';
import 'package:party_tricks/widgets/confirm_dialog.dart';
import 'package:party_tricks/widgets/dice_roll_overlay.dart';
import 'package:party_tricks/widgets/map_items_dialog.dart';
import 'package:party_tricks/widgets/map/board_map_view.dart';
import 'package:party_tricks/widgets/minigames/minigame_result_overlay.dart';
import 'package:party_tricks/widgets/minigames/minigame_view.dart';
import 'package:party_tricks/widgets/no_players_left_view.dart';

/// Pantalla de la partida: el tablero, los jugadores y lo que toca hacer.
///
/// En el teléfono del anfitrión también corre el que aplica las acciones de
/// todos. Si el anfitrión se va, otro jugador toma su lugar ([RoomGuard]) y
/// su teléfono empieza a aplicarlas; [isHost] solo dice quién empieza.
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key, required this.roomId, required this.isHost});

  final String roomId;
  final bool isHost;

  static Route<void> route(String roomId, {required bool isHost}) {
    return MaterialPageRoute(
      builder: (_) => BoardScreen(roomId: roomId, isHost: isHost),
    );
  }

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  void Function()? _stopHost;

  /// Presencia, cambio de anfitrión y turnos de los desconectados.
  RoomGuard? _guard;
  String? _myUid;

  /// Todos los demás se fueron: se muestra el mensaje de "no quedan
  /// jugadores". Si alguien vuelve, se quita solo.
  bool _alone = false;

  /// Mide la partida para las estadísticas (tiempo jugando y en minijuegos).
  final _timeTracker = MatchTimeTracker();

  /// Para guardar la partida en las estadísticas una sola vez.
  bool _statsRecorded = false;

  /// Veces que lanzó cada jugador, para saber quién acaba de lanzar. Al
  /// entrar (o volver) a la partida no se anima la tirada anterior.
  Map<String, int>? _diceCounts;

  /// El dado se está animando.
  bool _diceBusy = false;

  /// Alguien camina por el mapa.
  bool _walkBusy = false;

  /// El minijuego espera a que terminen el dado y la caminata, para que se
  /// vea cómo llega cada quien a su casilla. Si por algún motivo los avisos
  /// no llegan, pasado este tiempo el minijuego sale igual.
  static const _maxHold = Duration(seconds: 25);
  bool _holdExpired = false;
  Timer? _holdTimer;

  /// La última tirada que se anima sobre el mapa.
  DiceRoll? _roll;

  /// Cierra el minijuego cuando ya se vio cómo terminó.
  Timer? _closeMinigame;

  bool get _isHost => _stopHost != null;

  @override
  void initState() {
    super.initState();
    if (widget.isHost) _setHosting(true);
    ref.listenManual(
      roomIdentityProvider,
      (_, next) => _onIdentity(next.value?.uid),
      fireImmediately: true,
    );
    ref.listenManual(roomProvider(widget.roomId), (_, next) {
      final room = next.value;
      _guard?.update(room: room);
      final uid = _myUid;
      if (room != null && uid != null) _setHosting(room.hostUid == uid);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _closeMinigame?.cancel();
    _stopHost?.call();
    _holdTimer?.cancel();
    _guard?.dispose();
    super.dispose();
  }

  /// Un minijuego que ya terminó solo espera a que todos lo vean. El árbitro
  /// lo cerraría igual, pero revisa cada dos segundos: así no se queda la
  /// pantalla quieta. Si este teléfono no es el anfitrión, no hace nada.
  void _closeWhenSeen(MinigameState? minigame, String mapId) {
    _closeMinigame?.cancel();
    if (minigame == null || !minigame.ending || !_isHost) return;
    final rules = ref.read(gameEngineProvider(mapId)).minigameRules;
    _closeMinigame = Timer(rules.timeLimit(minigame), () {
      _send(MinigameTimeout(minigame.round, minigame.step));
    });
  }

  void _onIdentity(String? uid) {
    if (uid == null || _myUid != null) return;
    _myUid = uid;
    final rooms = ref.read(roomServiceProvider);
    // Para volver a la partida si se cierra la app.
    rooms.setActiveGame(uid, widget.roomId).catchError((Object error) {
      debugPrint('No se pudo guardar la partida en curso: $error');
    });
    _guard = RoomGuard(
      roomId: widget.roomId,
      uid: uid,
      rooms: rooms,
      presence: ref.read(presenceServiceProvider),
      policy: ref.read(disconnectionPolicyProvider),
      onSkipTurn: (playerId) => ref
          .read(gameServiceProvider)
          .sendAction(widget.roomId, SkipTurn(playerId)),
      onMinigameTimeout: (action) =>
          ref.read(gameServiceProvider).sendAction(widget.roomId, action),
      onAloneChanged: (alone) {
        if (mounted) setState(() => _alone = alone);
      },
    )..start();
    final room = ref.read(roomProvider(widget.roomId)).value;
    _guard!.update(
      room: room,
      game: ref.read(gameProvider(widget.roomId)).value,
    );
    if (room != null) _setHosting(room.hostUid == uid);
  }

  /// Empieza o deja de aplicar las acciones de todos. Las que llegaron
  /// mientras no había anfitrión siguen en la fila y se aplican al empezar.
  void _setHosting(bool host) {
    if (host == _isHost) return;
    if (host) {
      _stopHost = ref.read(gameServiceProvider).runHost(widget.roomId);
    } else {
      _stopHost!.call();
      _stopHost = null;
    }
    if (mounted) setState(() {});
  }

  /// Salir de la sala: deja de ser su partida en curso. Si era el último en
  /// la sala, la sala se borra.
  Future<void> _leave() async {
    final uid = _myUid;
    if (uid != null) {
      final rooms = ref.read(roomServiceProvider);
      try {
        await rooms.setActiveGame(uid, null);
        await rooms.leave(roomId: widget.roomId, uid: uid);
      } catch (error) {
        debugPrint('No se pudo salir de la sala: $error');
      }
    }
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// A mitad de partida se pregunta antes de salir.
  Future<void> _confirmLeave() async {
    final leave = await ConfirmDialog.show(
      context,
      title: 'Salir',
      message:
          'Si sales, la partida sigue sin ti y no ganas XP ni premios. '
          'Tus turnos se saltan.',
      confirmLabel: 'Salir de la partida',
    );
    if (leave) await _leave();
  }

  void _send(GameAction action) {
    ref.read(gameServiceProvider).sendAction(widget.roomId, action);
  }

  void _openItems(String myId, ItemsMode mode) {
    MapItemsDialog.show(
      context,
      roomId: widget.roomId,
      myId: myId,
      mode: mode,
      onAction: _send,
    );
  }

  /// Al terminar la partida cada jugador guarda sus estadísticas, su XP y
  /// lo que pasa a su cuenta; el anfitrión además guarda el resultado en el
  /// registro de partidas.
  void _onGameChanged(GameState? game) {
    if (game == null) return;
    _watchDice(game);
    _closeWhenSeen(game.minigame, game.mapId);
    _timeTracker.onPhase(game.phase);
    if (game.phase != GamePhase.finished || _statsRecorded) return;
    _statsRecorded = true;
    final room = ref.read(roomProvider(widget.roomId)).value;
    final isPublic = room?.isPublic ?? false;
    ref
        .read(statsControllerProvider)
        .recordFinishedMatch(
          roomId: widget.roomId,
          game: game,
          tracker: _timeTracker,
          isHost: _isHost,
          isPublic: isPublic,
        );
    final hostUid = room?.hostUid ?? ref.read(roomIdentityProvider).value?.uid;
    if (_isHost && hostUid != null) {
      ref
          .read(resultsControllerProvider)
          .saveFinishedMatch(
            roomId: widget.roomId,
            hostUid: hostUid,
            game: game,
            isPublic: isPublic,
          );
    }
  }

  /// Si alguien acaba de lanzar, muestra su dado. Solo es visual: el
  /// número ya viene en la partida.
  void _watchDice(GameState game) {
    final counts = _diceCountsOf(game);
    final before = _diceCounts;
    _diceCounts = counts;
    if (before == null) return;
    for (final (index, id) in game.turnOrder.indexed) {
      if ((counts[id] ?? 0) <= (before[id] ?? 0)) continue;
      _holdExpired = false;
      _holdTimer?.cancel();
      _holdTimer = Timer(_maxHold, () {
        if (mounted) setState(() => _holdExpired = true);
      });
      setState(() {
        // De una vez, sin esperar al aviso del dado: si el minijuego empieza
        // con esta misma tirada, no debe aparecer ni por un cuadro.
        _diceBusy = true;
        _roll = DiceRoll(
          serial: (_roll?.serial ?? 0) + 1,
          username: game.players[id]!.username,
          color: AppColors.players[index % AppColors.players.length],
          value: game.lastRoll,
          extra: game.lastExtraRoll,
          boost: game.lastBoost,
        );
      });
      return;
    }
  }

  static Map<String, int> _diceCountsOf(GameState game) => {
    for (final player in game.players.values) player.id: player.diceRolled,
  };

  @override
  Widget build(BuildContext context) {
    ref.listen(gameProvider(widget.roomId), (_, next) {
      _guard?.update(game: next.value);
      _onGameChanged(next.value);
    });
    // Se escucha la sala para tenerla cargada al terminar (si es pública y
    // quién es el anfitrión); si no, Riverpod la pausa y llega vacía.
    final room = ref.watch(roomProvider(widget.roomId)).value;
    final game = ref.watch(gameProvider(widget.roomId)).value;
    final me = ref.watch(roomIdentityProvider).value;
    if (game != null) _diceCounts ??= _diceCountsOf(game);
    if (game != null && me != null && game.phase == GamePhase.finished) {
      return ResultsScreen(game: game, myId: me.uid, onExit: _leave);
    }
    if (_alone && game != null && game.phase != GamePhase.finished) {
      return NoPlayersLeftView(onExit: _leave);
    }
    // Dos defensas: el protocolo de la sala y, por si el catálogo no tiene
    // el mapa aunque el protocolo diga que sí, el mapa de la partida.
    final tooNew = room != null && !AppProtocol.supports(room.requiredProtocol);
    if (tooNew || (game != null && MapCatalog.byId(game.mapId) == null)) {
      return _UpdateRequired(onLeave: _confirmLeave);
    }
    final mapView = game == null || me == null ? null : _mapView(game, me.uid);
    final players = game == null ? null : _minigamePlayers(game);
    final minigame = game?.minigame;
    // El minijuego empezó en la partida, pero se espera a que terminen el
    // dado y la caminata para mostrarlo. Sin mapa dibujado no hay caminata
    // que esperar. El árbitro del anfitrión tampoco cuenta mientras tanto.
    final minigameStarted =
        game != null && game.phase == GamePhase.minigame && minigame != null;
    final holdMinigame =
        minigameStarted &&
        !_holdExpired &&
        (_diceBusy || (_walkBusy && mapView != null));
    _guard?.minigameHeld = holdMinigame;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.screenBackground,
        body: SafeArea(
          child: game == null || me == null
              ? const Center(child: Text('Preparando la partida...'))
              : Column(
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (minigameStarted && !holdMinigame)
                            MinigameView(
                              minigame: minigame,
                              myId: me.uid,
                              players: players!,
                              rules: ref
                                  .watch(gameEngineProvider(game.mapId))
                                  .minigameRules,
                              onPlay: (score) => _send(
                                MinigameMove(me.uid, minigame.round, score),
                              ),
                            )
                          else
                            mapView ??
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: BoardView(
                                    board: ref.watch(boardProvider(game.mapId)),
                                    state: game,
                                  ),
                                ),
                          DiceRollOverlay(
                            roll: _roll,
                            onBusyChanged: (busy) {
                              if (mounted) setState(() => _diceBusy = busy);
                            },
                          ),
                          MinigameResultOverlay(
                            result: game.lastMinigame,
                            players: players!,
                            coins: ref
                                .watch(gameEngineProvider(game.mapId))
                                .minigameCoins,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: _Panel.height,
                      child: _Panel(
                        game: game,
                        myId: me.uid,
                        branchButtons: mapView == null,
                        // Sin lanzar otra vez hasta que se quite el dado.
                        rollEnabled: !_diceBusy,
                        onAction: _send,
                        onOpenItems: (mode) => _openItems(me.uid, mode),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Nombre y color de cada jugador, para los minijuegos.
  MinigamePlayers _minigamePlayers(GameState game) {
    return MinigamePlayers(
      names: {for (final p in game.players.values) p.id: p.username},
      colors: {
        for (final (index, id) in game.turnOrder.indexed)
          id: AppColors.players[index % AppColors.players.length],
      },
    );
  }

  /// El mapa dibujado, o null si todavía no carga o no coincide con el
  /// tablero. En ese caso se muestra el tablero de cuadritos para que se
  /// pueda jugar.
  Widget? _mapView(GameState game, String myId) {
    final map = ref.watch(boardMapProvider(game.mapId));
    final themeAsync = ref.watch(mapThemeProvider(game.mapId));
    if (themeAsync.hasError) debugPrint('Tema: ${themeAsync.error}');
    final theme = themeAsync.value;
    final board = ref.watch(boardProvider(game.mapId));
    if (map.hasError) debugPrint('Mapa: ${map.error}');
    final loaded = map.value;
    if (loaded == null || theme == null) return null;
    final problems = validateBoard(board, map: loaded);
    if (problems.isNotEmpty) {
      debugPrint('Mapa: ${problems.join(' ')}');
      return null;
    }
    return BoardMapView(
      map: loaded,
      board: board,
      theme: theme,
      state: game,
      myId: myId,
      // El mío sale de mi vestuario; el de los demás, de su perfil público.
      // Mientras llega (o si no existe) se dibuja el de quien no ha elegido.
      looks: {
        for (final id in game.players.keys)
          if (id != myId)
            id:
                ref.watch(publicProfileProvider(id)).value?.look ??
                CharacterLook.standard,
        myId: ref.watch(characterLookProvider),
      },
      onChooseBranch: (branch) => _send(ChooseBranch(myId, branch)),
      onWalkingChanged: (walking) {
        if (mounted) setState(() => _walkBusy = walking);
      },
      // Primero el dado: nadie camina hasta que se quita.
      holdWalks: _diceBusy && !_holdExpired,
    );
  }
}

/// Parte de abajo: ronda, jugadores y el botón de lo que toca hacer.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.game,
    required this.myId,
    required this.branchButtons,
    required this.rollEnabled,
    required this.onAction,
    required this.onOpenItems,
  });

  /// Alto del panel debajo del mapa.
  static const height = 230.0;

  final GameState game;
  final String myId;

  /// Botones Seguir y Atajo, solo si no se ve el mapa dibujado (en el mapa
  /// se elige con las flechas).
  final bool branchButtons;

  /// El botón de lanzar el dado se puede tocar (no mientras se ve el dado).
  final bool rollEnabled;
  final void Function(GameAction action) onAction;

  /// Abre la tienda del mapa o tu mochila.
  final void Function(ItemsMode mode) onOpenItems;

  @override
  Widget build(BuildContext context) {
    return PartyPanel(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            // La ronda nueva entra con un saltito.
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutBack,
                ),
                child: child,
              ),
              child: PartyPill(
                key: ValueKey(game.round),
                label: 'Ronda ${game.round} de ${game.totalRounds}',
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              children: [
                for (final (index, id) in game.turnOrder.indexed)
                  _PlayerRow(
                    player: game.players[id]!,
                    color: AppColors.players[index % AppColors.players.length],
                    hasTurn:
                        game.phase != GamePhase.minigame &&
                        game.phase != GamePhase.finished &&
                        id == game.currentPlayerId,
                  ),
              ],
            ),
          ),
          // Lo que toca hacer cambia con un deslizamiento suave.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey((game.phase, game.currentPlayerId)),
              child: _actions(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final myTurn = game.currentPlayerId == myId;
    final current = game.currentPlayer.username;
    return switch (game.phase) {
      GamePhase.rolling when myTurn => Row(
        children: [
          Expanded(
            flex: 3,
            child: _Button(
              label: 'Lanzar dado',
              onPressed: rollEnabled ? () => onAction(RollDice(myId)) : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _Button(
              label: 'Mochila',
              onPressed: () => onOpenItems(ItemsMode.backpack),
            ),
          ),
        ],
      ),
      GamePhase.rolling => Text(
        '${_lastRoll()}Turno de $current',
        textAlign: TextAlign.center,
      ),
      GamePhase.choosingBranch when myTurn && !branchButtons => const Text(
        'Toca una flecha en el mapa para elegir el camino',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      GamePhase.choosingBranch when myTurn => Row(
        children: [
          Expanded(
            child: _Button(
              label: 'Seguir',
              onPressed: () => onAction(ChooseBranch(myId, 0)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _Button(
              label: 'Atajo',
              onPressed: () => onAction(ChooseBranch(myId, 1)),
            ),
          ),
        ],
      ),
      GamePhase.choosingBranch => Text(
        '$current está eligiendo camino',
        textAlign: TextAlign.center,
      ),
      GamePhase.shopping when myTurn => Row(
        children: [
          Expanded(
            child: _Button(
              label: 'Tienda',
              onPressed: () => onOpenItems(ItemsMode.shop),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _Button(
              // De paso (le quedan pasos) sigue su camino; si cayó, termina.
              label: game.stepsLeft > 0 ? 'Seguir' : 'Terminar',
              onPressed: () => onAction(LeaveShop(myId)),
            ),
          ),
        ],
      ),
      GamePhase.shopping => Text(
        '$current está comprando en la tienda',
        textAlign: TextAlign.center,
      ),
      // El minijuego se juega arriba, en lugar del mapa.
      GamePhase.minigame => Text(
        switch (game.minigame) {
          final minigame? => 'Minijuego: ${minigame.type.title}',
          null => 'Esperando el minijuego...',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      // Al terminar se muestra ResultsScreen en vez del tablero.
      GamePhase.finished => const SizedBox.shrink(),
    };
  }

  /// "Último dado: 4 + 2 (dado extra) + 3 (impulso). "
  String _lastRoll() {
    if (game.lastRoll == 0) return '';
    final extra = game.lastExtraRoll > 0
        ? ' + ${game.lastExtraRoll} (dado extra)'
        : '';
    final boost = game.lastBoost > 0 ? ' + ${game.lastBoost} (impulso)' : '';
    return 'Último dado: ${game.lastRoll}$extra$boost. ';
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.color,
    required this.hasTurn,
  });

  final PlayerState player;
  final Color color;
  final bool hasTurn;

  /// Ítems en la mochila.
  int get _items => player.inventory.values.fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    // Quien tiene el turno se resalta y su ficha crece.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: hasTurn ? AppColors.resultsMine : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasTurn ? AppColors.blueMain : AppColors.boardPanel,
          width: 2,
        ),
      ),
      child: ListTile(
        dense: true,
        leading: AnimatedScale(
          scale: hasTurn ? 1.35 : 1,
          duration: const Duration(milliseconds: 350),
          curve: Curves.elasticOut,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color,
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
          ),
        ),
        title: Text(
          player.username,
          style: TextStyle(
            fontWeight: hasTurn ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
        // Lo que le dejó una casilla especial para su siguiente turno.
        subtitle: switch (player.pendingEffect) {
          final effect? => Text(
            '✨ ${effect.title}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: switch (effect.kind) {
                EffectKind.good => Colors.green.shade700,
                EffectKind.bad => Colors.red.shade700,
                EffectKind.neutral => Colors.deepPurple,
              },
            ),
          ),
          null => null,
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monetization_on, color: AppColors.coin, size: 18),
            Text(' ${player.coins}   '),
            const Icon(Icons.diamond, color: AppColors.diamond, size: 18),
            Text(' ${player.diamonds}'),
            if (_items > 0) ...[
              const Text('   '),
              const Icon(Icons.backpack, color: AppColors.tileShop, size: 18),
              Text(' $_items'),
            ],
          ],
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return PartyButton(label: label, onPressed: onPressed);
  }
}

/// La partida usa algo que esta versión de la app no tiene: pide un
/// protocolo mayor o un mapa que no está en el catálogo (la creó alguien con
/// una versión más nueva). No se puede mostrar ni jugar.
class _UpdateRequired extends StatelessWidget {
  const _UpdateRequired({required this.onLeave});

  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Esta partida necesita una versión más nueva de la app. '
                'Actualízala para jugarla.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),
              _Button(label: 'Salir', onPressed: onLeave),
            ],
          ),
        ),
      ),
    );
  }
}
