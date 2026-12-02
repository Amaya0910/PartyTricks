import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_tricks/screens/results_screen.dart';
import 'package:party_tricks/widgets/fx/confetti_burst.dart';
import 'package:party_tricks/services/game_engine/game_state.dart';
import 'package:party_tricks/services/game_engine/match_results.dart';

GameState _game({bool tie = false}) {
  return GameState(
    players: {
      'a': const PlayerState(
        id: 'a',
        username: 'Ana',
        diamonds: 3,
        coins: 25,
        diceRolled: 9,
        diceTotal: 31,
        purchases: 2,
        itemsUsed: 1,
        minigamesWon: 2,
      ),
      'b': PlayerState(
        id: 'b',
        username: 'Beto',
        diamonds: tie ? 5 : 1,
        coins: 4,
        negativeTiles: 6,
      ),
      'c': const PlayerState(id: 'c', username: 'Caro'),
    },
    turnOrder: const ['b', 'a', 'c'],
    totalRounds: 5,
    round: 5,
    diamondTileId: 1,
    phase: GamePhase.finished,
  );
}

Future<void> pump(
  WidgetTester tester,
  GameState game, {
  String myId = 'a',
  VoidCallback? onExit,
  Size screen = const Size(400, 2400),
  // Por defecto deja correr toda la secuencia hasta el resumen.
  bool finish = true,
}) async {
  tester.view
    ..physicalSize = screen
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ResultsScreen(game: game, myId: myId, onExit: onExit ?? () {}),
    ),
  );
  if (finish) await finishSequence(tester);
}

/// Deja correr la secuencia entera y que el resumen termine de entrar.
Future<void> finishSequence(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 40));
  await tester.pump(const Duration(seconds: 3));
}

/// Toca la pantalla para saltar a la escena que sigue.
Future<void> skip(WidgetTester tester) async {
  await tester.tapAt(const Offset(200, 300));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('muestra el ganador, la clasificación y tus premios', (
    tester,
  ) async {
    final game = _game();
    final results = const MatchResultsBuilder().build(game);
    await pump(tester, game);

    expect(find.text('¡Ganaste!'), findsOneWidget);
    expect(find.text('Partida de 5 rondas'), findsOneWidget);
    expect(find.text('Quedaste en el puesto 1'), findsOneWidget);
    expect(find.text('+${results.of('a')!.experience} XP'), findsNWidgets(2));
    // Clasificación completa, con tu fila marcada.
    expect(find.text('Ana (tú)'), findsOneWidget);
    // Beto sale en la clasificación y como ganador de "Peor suerte".
    expect(find.text('Beto'), findsNWidgets(2));
    expect(find.text('Caro'), findsOneWidget);
    // Diamantes finales, con quién los ganó.
    expect(find.text('Peor suerte'), findsOneWidget);
    expect(find.text('Más comprador'), findsOneWidget);
    expect(find.text('Nadie'), findsNothing);
    // Tu partida.
    expect(find.text('Dados lanzados'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('2 de 5'), findsOneWidget);
  });

  testWidgets('si gana otro lo dice con su nombre', (tester) async {
    final game = _game();
    final caro = const MatchResultsBuilder().build(game).of('c')!;
    await pump(tester, game, myId: 'c');

    expect(find.text('¡Ganó Ana!'), findsOneWidget);
    expect(find.text('Quedaste en el puesto 3'), findsOneWidget);
    expect(find.text('+${caro.experience} XP'), findsNWidgets(2));
  });

  testWidgets('en un empate nombra a los ganadores', (tester) async {
    await pump(tester, _game(tie: true), myId: 'c');

    expect(find.textContaining('¡Empate! Ganan'), findsOneWidget);
    expect(find.textContaining('Ana'), findsWidgets);
  });

  testWidgets('empieza con el redoble y todavía no muestra el resumen', (
    tester,
  ) async {
    await pump(tester, _game(), finish: false);
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('¡Y los resultados son…!'), findsOneWidget);
    expect(find.text('5 rondas · 3 jugadores'), findsOneWidget);
    expect(find.text('Volver al inicio'), findsNothing);
    expect(find.text('Clasificación'), findsNothing);
  });

  testWidgets('pasa sola del redoble a los puestos', (tester) async {
    await pump(tester, _game(), finish: false);
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Puestos'), findsOneWidget);
    expect(find.text('¿Quién quedó primero?'), findsOneWidget);
    expect(find.text('¡Y los resultados son…!'), findsNothing);
    // Los puestos salen de abajo hacia arriba: el 1.º no se muestra todavía.
    expect(find.text('Caro'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Ana (tú)'), findsNothing);
  });

  testWidgets('tocar la pantalla salta a la escena que sigue', (tester) async {
    await pump(tester, _game(), finish: false);
    await tester.pump(const Duration(milliseconds: 500));

    await skip(tester); // redoble -> puestos
    expect(find.text('Puestos'), findsOneWidget);

    await skip(tester); // puestos -> ganador
    expect(find.text('¡EL GANADOR!'), findsOneWidget);
    expect(find.text('¡Ganaste!'), findsOneWidget);
    expect(find.byType(ConfettiBurst), findsWidgets);
    expect(find.text('Volver al inicio'), findsNothing);

    await skip(tester); // ganador -> diamantes finales
    expect(find.text('Diamantes finales'), findsOneWidget);
    expect(find.text('Peor suerte'), findsOneWidget);

    await skip(tester); // diamantes -> tus premios
    expect(find.text('TUS PREMIOS'), findsOneWidget);
    expect(find.text('Quedaste en el puesto 1'), findsOneWidget);

    await skip(tester); // premios -> resumen
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Volver al inicio'), findsOneWidget);
    expect(find.text('Clasificación'), findsOneWidget);
  });

  testWidgets('el ganador sale con su podio', (tester) async {
    await pump(tester, _game(), finish: false);
    await skip(tester);
    await skip(tester);
    await tester.pump(const Duration(seconds: 2));

    // Podio: 2.º, 1.º y 3.º con sus nombres.
    for (final name in ['Ana', 'Beto', 'Caro']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('quien no juega no ve la escena de premios', (tester) async {
    await pump(tester, _game(), myId: 'nadie', finish: false);
    await skip(tester); // puestos
    await skip(tester); // ganador
    await skip(tester); // diamantes
    await skip(tester); // sin premios: directo al resumen
    await tester.pump(const Duration(seconds: 3));

    expect(find.text('TUS PREMIOS'), findsNothing);
    expect(find.text('Volver al inicio'), findsOneWidget);
  });

  testWidgets('sin animaciones va directo al resumen', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ResultsScreen(game: _game(), myId: 'a', onExit: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Volver al inicio'), findsOneWidget);
    expect(find.text('¡Y los resultados son…!'), findsNothing);
  });

  testWidgets('el botón vuelve al inicio', (tester) async {
    var exited = false;
    await pump(tester, _game(), onExit: () => exited = true);

    await tester.tap(find.text('Volver al inicio'));
    expect(exited, isTrue);
  });

  testWidgets('en un teléfono pequeño se puede recorrer sin salirse', (
    tester,
  ) async {
    await pump(tester, _game(), screen: const Size(360, 640));

    expect(tester.takeException(), isNull);
    expect(find.text('Volver al inicio'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump();
    expect(find.text('Ítems usados'), findsOneWidget);
  });
}
