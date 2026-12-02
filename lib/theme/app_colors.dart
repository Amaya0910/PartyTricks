import 'package:flutter/material.dart';

/// Colores del mockup de Figma. Es el único lugar donde se definen.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // Colores compartidos
  // ---------------------------------------------------------------------------

  /// Blanco: fondo de tarjetas, texto sobre azul y bordes claros.
  static const Color white = Color(0xFFFFFFFF);

  /// Azul principal de la app: cabeceras, bordes, botones y controles.
  static const Color authAccent = Color(0xFF63A9DB);

  // ---------------------------------------------------------------------------
  // Barra de navegación y fondo
  // ---------------------------------------------------------------------------

  /// Botón activo de la barra de navegación.
  static const Color activeButton = Color(0xFF74B275);

  /// Botón inactivo y fondo de la barra de navegación.
  static const Color inactiveButton = Color(0xFF558455);

  /// Texto e íconos de la barra de navegación.
  static const Color navigationContent = Color(0xFF243824);

  /// Color principal del dibujo de fondo (se usa mientras no esté la imagen).
  static const Color screenBackground = Color(0xFF9BCCE1);

  // ---------------------------------------------------------------------------
  // Azules del diamante (botón "Jugar" y barra de carga)
  // ---------------------------------------------------------------------------

  /// Barra interior (efecto líquido) y fondo del botón "Jugar".
  static const Color blueLight = Color(0xFF8DDDFF);

  /// Barra exterior y color del diamante.
  static const Color blueMain = Color(0xFF45C7FF);

  /// Trazo de la barra y borde/texto del botón "Jugar".
  static const Color blueStrong = Color(0xFF139BFF);

  // ---------------------------------------------------------------------------
  // Cabecera del jugador
  // ---------------------------------------------------------------------------

  static const Color headerBackground = Color(0xB36AA7C9);
  static const Color headerBorder = Color(0xFF1B6CA8);
  static const Color headerPanel = Color(0x3DFFFFFF);
  static const Color avatarBackground = Color(0xFFA5D3C5);

  // ---------------------------------------------------------------------------
  // Monedas y diamantes
  // ---------------------------------------------------------------------------

  static const Color pillBackground = Color(0xFFF7FFC2);
  static const Color coin = Color(0xFFFF9800);
  static const Color diamond = blueMain;

  // ---------------------------------------------------------------------------
  // Barra de carga
  // ---------------------------------------------------------------------------

  /// Se ve si falta la imagen de la pantalla de carga.
  static const Color loadingFallback = Color(0xFF0B2A5B);

  // ---------------------------------------------------------------------------
  // Inicio de sesión y registro
  // (el fondo azul claro es [screenBackground])
  // ---------------------------------------------------------------------------

  /// Gris claro de los campos de texto.
  static const Color authField = Color(0xFFE4E4E4);

  /// Texto escrito en los campos y enlace de cambio de tarjeta.
  static const Color authText = Color(0xFF4A4A4A);

  /// Texto de ayuda: campos vacíos y subtítulos grises.
  static const Color authHint = Color(0xFF6E6E6E);

  static const Color authError = Color(0xFFD32F2F);

  /// Sombra azulada de la tarjeta.
  static const Color authShadow = Color(0x6663A9DB);

  // ---------------------------------------------------------------------------
  // Marcadores de posición (hasta tener el arte final)
  // ---------------------------------------------------------------------------

  static const Color placeholderIcon = Color(0xB3FFFFFF);

  // ---------------------------------------------------------------------------
  // Tablero (provisional hasta tener el dibujo del tablero)
  // ---------------------------------------------------------------------------

  static const Color tileStart = blueStrong;
  static const Color tilePositive = Color(0xFF66BB6A);
  static const Color tileNegative = Color(0xFFE57373);
  static const Color tileSpecial = Color(0xFFBA68C8);
  static const Color tileShop = coin;
  static const Color boardPanel = Color(0xE6FFFFFF);

  /// Trampa puesta en el tablero de cuadritos.
  static const Color trap = Color(0xFF424242);

  /// Camino del mapa dibujado si su textura no carga.
  static const Color mapPath = Color(0xFFB8AFA3);

  /// Tema de Mundo Dulce: suelo si el fondo no carga, camino sin textura y
  /// color del mapa en el selector.
  static const Color candyGround = Color(0xFFF9D6E3);
  static const Color candyPath = Color(0xFFE2A66B);
  static const Color candyAccent = Color(0xFFE0457B);

  /// Tema de Reino Nevado, con el mismo uso que los de Mundo Dulce.
  static const Color snowGround = Color(0xFFEAF4FB);
  static const Color snowPath = Color(0xFF9EC5E0);
  static const Color snowAccent = Color(0xFF3A8DDE);

  // ---------------------------------------------------------------------------
  // Resultados
  // ---------------------------------------------------------------------------

  /// Medallas del 1.º, 2.º y 3.º puesto.
  static const Color medalGold = Color(0xFFFFC107);
  static const Color medalSilver = Color(0xFFB0BEC5);
  static const Color medalBronze = Color(0xFFCD7F32);

  /// Fondo de tu fila en la clasificación.
  static const Color resultsMine = Color(0x3345C7FF);

  /// Fondo oscuro del redoble y de los premios, y los dorados del ganador.
  static const Color resultsNightTop = Color(0xFF2B4F86);
  static const Color resultsNightBottom = Color(0xFF0B2A5B);
  static const Color resultsSpotlight = Color(0xFFFFF3B0);
  static const Color resultsGlow = Color(0xFFFFD86B);

  /// Color de cada jugador, en el orden de turnos.
  static const List<Color> players = [
    Color(0xFFD32F2F),
    Color(0xFF1976D2),
    Color(0xFF388E3C),
    Color(0xFFFBC02D),
    Color(0xFF7B1FA2),
    Color(0xFFF57C00),
  ];

  // ---------------------------------------------------------------------------
  // Sala de espera
  // ---------------------------------------------------------------------------

  /// Fondo gris azulado del recuadro del código.
  static const Color lobbyCodePanel = Color(0xFFB8C7D1);

  /// Borde de los espacios de jugador.
  static const Color slotBorder = Color(0xFF6FA394);

  // ---------------------------------------------------------------------------
  // Diálogos
  // ---------------------------------------------------------------------------

  /// Velo suave detrás de los diálogos (el desenfoque hace el resto).
  static const Color dialogBarrier = Color(0x1F000000);

  // ---------------------------------------------------------------------------
  // Crear sala ("Alista tu party")
  // ---------------------------------------------------------------------------

  /// Parte sin rellenar de los deslizadores y fondo del interruptor.
  static const Color sliderInactive = Color(0xFFDADADA);
  static const Color switchBorder = Color(0xFFBDBDBD);

  /// Interruptor en modo privado (verde) y su ícono.
  static const Color switchGreen = Color(0xFF86CB87);
  static const Color switchGreenIcon = Color(0xFF3E7D40);

  /// Sombra suave bajo las etiquetas azules.
  static const Color pillShadow = Color(0x40000000);

  // ---------------------------------------------------------------------------
  // Efectos de la interfaz (brillos y relieve). Son blanco y negro con
  // transparencia, no colores nuevos: se mezclan con el color de cada botón.
  // ---------------------------------------------------------------------------

  /// Reflejo en la mitad de arriba de los botones con relieve.
  static const Color gloss = Color(0x59FFFFFF);

  /// Destello que cruza los botones importantes.
  static const Color shine = Color(0x8CFFFFFF);

  /// Oscurece el color de un botón para pintar su canto inferior.
  static const Color edgeShade = Color(0x40000000);

  // ---------------------------------------------------------------------------
  // Vestuario
  // ---------------------------------------------------------------------------

  /// Fondo gris de cada categoría en la barra de pestañas.
  static const Color wardrobeChip = Color(0xFFD9D9D9);

  /// Íconos, textos y bordes punteados de los cosméticos.
  static const Color wardrobeInk = Color(0xFF000000);

  // ---------------------------------------------------------------------------
  // Tienda
  // ---------------------------------------------------------------------------

  /// Franja "COFRES".
  static const Color shopBand = Color(0xFFD6EAB9);

  /// Borde punteado celeste de cada artículo de la lista.
  static const Color shopItemBorder = Color(0xFFA9D3E6);

  /// Fondo celeste muy claro detrás de la lista de artículos.
  static const Color shopListBackground = Color(0xFFEAF4F9);

  /// De cada cofre: `Card` para fondos y `Strong` para bordes, cabeceras
  /// y textos.
  static const Color chestBasicCard = Color(0xFFDDFF8F);
  static const Color chestBasicStrong = Color(0xFF8FA05A);
  static const Color chestPartyCard = Color(0xFFF5D391);
  static const Color chestPartyStrong = Color(0xFFB09868);
  static const Color chestDiamondCard = Color(0xFFC688FF);
  static const Color chestDiamondStrong = Color(0xFF8E62B6);

  // ---------------------------------------------------------------------------
  // Estadísticas
  // ---------------------------------------------------------------------------

  /// Cabecera y borde de las tarjetas de la pantalla Stats. Se repiten en
  /// orden: azul, azul oscuro y morado. Solo el azul oscuro es nuevo; los
  /// otros reutilizan colores que ya existían.
  static const Color statsBlue = authAccent;
  static const Color statsDarkBlue = Color(0xFF5381A5);
  static const Color statsPurple = chestDiamondStrong;

  /// Etiquetas y números de las filas.
  static const Color statsText = wardrobeInk;

  // ---------------------------------------------------------------------------
  // Amigos y chat (todos reutilizan colores que ya existían)
  // ---------------------------------------------------------------------------

  /// Borde de la tarjeta "Tus amigos" y del chat.
  static const Color friendsBorder = statsDarkBlue;

  /// Cabecera "Tus amigos", burbujas propias y botón "+".
  static const Color friendsAccent = authAccent;

  /// Cabecera del chat y recuadro de la foto de cada amigo.
  static const Color chatHeader = avatarBackground;

  /// Burbujas del amigo y campo para escribir.
  static const Color chatField = authField;

  /// Punto de mensajes sin leer.
  static const Color unreadDot = blueStrong;

  /// Botón Aceptar y Rechazar de las solicitudes.
  static const Color accept = activeButton;
  static const Color reject = authError;

  // ---------------------------------------------------------------------------
  // Ajustes (todos reutilizan colores que ya existían)
  // ---------------------------------------------------------------------------

  /// Cabeceras moradas de las tarjetas (Cuenta, Preferencias, Más opciones).
  static const Color settingsAccent = statsPurple;

  /// Fondo translúcido detrás de las tarjetas.
  static const Color settingsPanel = headerPanel;

  /// Borde de cada fila.
  static const Color settingsRowBorder = authField;

  /// Interruptores encendidos y botón Confirmar.
  static const Color settingsOn = inactiveButton;

  /// Botones Copiar y Recargar del código.
  static const Color settingsCopy = accept;
  static const Color settingsReload = statsDarkBlue;

  /// Cerrar sesión.
  static const Color settingsDanger = authError;

  // ---------------------------------------------------------------------------
  // Personaje y dado (provisionales hasta tener las hojas de animación)
  // ---------------------------------------------------------------------------

  /// Piel de la cara y las manos.
  static const Color characterSkin = Color(0xFFFFD9B8);

  /// Contorno negro del personaje (arte_imagenes.md, sección 1).
  static const Color characterOutline = Color(0xFF1A1A1A);

  /// Los 40 tonos de piel que se eligen en el Vestuario: 20 reales, de claro
  /// a oscuro, y 20 fantasiosos.
  /// En Firestore se guarda solo la posición en esta lista (ver SkinTone).
  static const List<Color> skinTones = [
    Color(0xFFFFF1E6),
    Color(0xFFFCE3D0),
    Color(0xFFF8D5BE),
    Color(0xFFF3C6A5),
    Color(0xFFEDB98A),
    Color(0xFFE5A97A),
    Color(0xFFD99A6C),
    Color(0xFFCB8B5C),
    Color(0xFFBE7B4F),
    Color(0xFFB06F45),
    Color(0xFFA0623C),
    Color(0xFF8F5535),
    Color(0xFF7E4A2F),
    Color(0xFF6F402A),
    Color(0xFF603624),
    Color(0xFF532E20),
    Color(0xFF47271C),
    Color(0xFF3D2219),
    Color(0xFF331C15),
    Color(0xFF2A1712),
    // Del 21 al 40: colores fantasiosos, nada realistas.
    Color(0xFF000000), // negro puro
    Color(0xFFFFFFFF), // blanco puro
    Color(0xFF8E9AA6), // gris
    Color(0xFFD50000), // rojo
    Color(0xFFFF6D00), // naranja
    Color(0xFFFFD600), // amarillo
    Color(0xFFAEEA00), // lima
    Color(0xFF00C853), // verde
    Color(0xFF00BFA5), // verde azulado
    Color(0xFF00E5FF), // turquesa
    Color(0xFF29B6F6), // celeste
    Color(0xFF2962FF), // azul
    Color(0xFF1A237E), // azul noche
    Color(0xFF651FFF), // violeta
    Color(0xFFAA00FF), // morado
    Color(0xFFE040FB), // orquídea
    Color(0xFFFF4081), // rosa chicle
    Color(0xFFF8BBD0), // rosa pastel
    Color(0xFFB9F6CA), // menta pastel
    Color(0xFFFFD180), // durazno pastel
  ];

  /// Colores de fondo de la foto de perfil (la cabeza del personaje). En
  /// Firestore se guarda solo la posición (ver AvatarColor).
  static const List<Color> avatarColors = [
    Color(0xFFA5D3C5),
    Color(0xFF8DDDFF),
    Color(0xFF3F9FD8),
    Color(0xFF1F3A93),
    Color(0xFF8A5CE0),
    Color(0xFFE040FB),
    Color(0xFFE0589B),
    Color(0xFFFF8A80),
    Color(0xFFD50000),
    Color(0xFFFF8A3D),
    Color(0xFFF2C230),
    Color(0xFFAEEA00),
    Color(0xFF2E9E6B),
    Color(0xFF8B5A2B),
    Color(0xFF8E9AA6),
    Color(0xFF2B2B2B),
  ];

  /// Colores de la rareza de los cosméticos (común a legendario).
  static const Color rarityCommon = Color(0xFF8FA05A);
  static const Color rarityUncommon = Color(0xFF3F9FD8);
  static const Color rarityRare = Color(0xFF8A5CE0);
  static const Color rarityEpic = Color(0xFFE0589B);
  static const Color rarityLegendary = Color(0xFFF2A81D);

  /// Los 20 colores de ojos que se eligen en el Vestuario. Tiñen la parte
  /// blanca de la línea del ojo (ver EyeColor); el primero, blanco, deja el
  /// dibujo original. En Firestore se guarda solo la posición.
  static const List<Color> eyeColors = [
    Color(0xFFFFFFFF), // original
    Color(0xFFB8C4CC),
    Color(0xFF77ABD5),
    Color(0xFF3F7FBF),
    Color(0xFF1F3A93),
    Color(0xFF4FC3C8),
    Color(0xFF2E9E6B),
    Color(0xFF8DBF4A),
    Color(0xFF6B7A2E),
    Color(0xFFF2C230),
    Color(0xFFD99A2B),
    Color(0xFFE0702A),
    Color(0xFF8B5A2B),
    Color(0xFF4A2C1D),
    Color(0xFFAA0033),
    Color(0xFF780422),
    Color(0xFFE85A9B),
    Color(0xFFAA00A7),
    Color(0xFF7A3FC2),
    Color(0xFF2B2B2B),
  ];

  /// Sombra en el piso y rubor de las mejillas.
  static const Color characterShadow = Color(0x40000000);
  static const Color characterBlush = Color(0x55FF7B7B);

  /// Fondo oscuro detrás del dado mientras rueda.
  static const Color diceScrim = Color(0x33000000);

  // ---------------------------------------------------------------------------
  // Minijuegos (reutilizan colores que ya existían)
  // ---------------------------------------------------------------------------

  /// Tarjeta del minijuego y del resultado.
  static const Color minigamePanel = boardPanel;

  /// Reacción: "Prepárate" (no toques) y "¡YA!" (toca).
  static const Color reactionWait = authError;
  static const Color reactionGo = accept;

  /// Botones para jugar ("¡Ya!", inflar).
  static const Color minigameButton = authAccent;

  /// Globo Bomba: el globo y los que ya reventaron.
  static const Color balloon = authError;
  static const Color minigameOut = authError;

  /// Quien ganó el minijuego.
  static const Color minigameWinner = coin;

  /// Cabecera, borde y botones de cada minijuego.
  static const Color minigameStopwatch = authAccent;
  static const Color minigameReaction = activeButton;
  static const Color minigameBalloon = chestDiamondStrong;
  static const Color minigameRhythm = Color(0xFFE85D9E);
  static const Color minigameDiceMemory = blueStrong;
  static const Color minigameCoinRain = coin;
  static const Color minigameColorTrap = Color(0xFF7B5BD6);
  static const Color minigameQuickMath = Color(0xFF2E9B72);
  static const Color minigameSafeLock = Color(0xFF4F6D8A);
  static const Color minigameWires = authError;
  static const Color minigameSecretBid = Color(0xFFB8467E);
  static const Color minigameHighLow = Color(0xFF1E9AA6);
  static const Color minigameGhostChair = Color(0xFF5E4AA8);

  /// Pulso Perfecto: sombra del corazón y de los textos.
  static const Color minigameRhythmDark = Color(0xFF9C2A68);

  /// Cazamonedas: el fogonazo de una bomba.
  static const Color coinRainFlash = Color(0x66D32F2F);

  /// Color Tramposo: el fondo cuando vale la palabra.
  static const Color colorTrapNight = Color(0xFF2B2650);

  /// Cuenta Rápida: la pizarra, cuando fallas y la tiza.
  static const Color chalkboard = Color(0xFF2F5D4E);
  static const Color chalkboardWrong = Color(0xFF7A3434);
  static const Color chalk = Color(0xFFF4F7EE);

  /// Cofre Fuerte: el acero de la caja y el aro de la cerradura.
  static const Color safeSteel = Color(0xFF5B7490);
  static const Color safeSteelDark = Color(0xFF2C3E50);
  static const Color safeRim = Color(0xFF9FB3C8);

  /// Cables Rojos: la carcasa y la pantalla de la bomba.
  static const Color bombCase = Color(0xFF4A4F57);
  static const Color bombDisplay = Color(0xFFFF4D4D);
  static const Color bombDisplayOff = Color(0xFF6B2020);

  /// Cables Rojos: un color por cable.
  static const List<Color> wireColors = [
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFDD835),
    Color(0xFFF5F5F5),
    Color(0xFFFB8C00),
    Color(0xFF8E24AA),
    Color(0xFFEC407A),
  ];

  /// Puja Secreta: el terciopelo de la mesa y la ficha boca abajo.
  static const Color bidVelvet = Color(0xFF8E3A6B);
  static const Color bidVelvetDark = Color(0xFF4D1F3A);
  static const Color bidHidden = Color(0xFFB0BEC5);

  /// Mayor o Menor: el botón de Mayor.
  static const Color highLowUp = Color(0xFF2E9B5B);

  /// Mayor o Menor: el paño de la mesa.
  static const Color feltLight = Color(0xFF2FA58C);
  static const Color feltDark = Color(0xFF14665C);

  /// La Silla Fantasma: la noche, el piso, el brillo y las sillas.
  static const Color ghostNight = Color(0xFF2A2352);
  static const Color ghostFloor = Color(0xFF4B3B7C);
  static const Color ghostFloorEdge = Color(0xFF362B60);
  static const Color ghostGlow = Color(0xFF9CF5D9);
  static const List<Color> ghostChairs = [
    Color(0xFFC98B5A),
    Color(0xFFB57A8C),
    Color(0xFF7FA3C7),
  ];

  /// Fondo suave de los recuadros de ayuda y de las píldoras.
  static const Color minigameSoft = Color(0xFFF2F8FC);

  /// Pista vacía del reloj y de la barra de tiempo.
  static const Color minigameTrack = authField;

  /// Brillo del globo y de los botones.
  static const Color minigameShine = Color(0x8CFFFFFF);

  /// Franja dorada del resultado y fila de quien ganó.
  static const Color minigameWinnerSoft = pillBackground;
}
