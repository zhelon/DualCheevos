// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:ui';

import 'package:get/get.dart';

import 'settings_store.dart';

const Locale kEnglish = Locale('en');
const Locale kSpanish = Locale('es');
const List<Locale> kSupportedLocales = [kEnglish, kSpanish];

/// The locale to use for [language]. For [AppLanguage.system] it follows the
/// device: Spanish if the device is in Spanish, English otherwise.
Locale localeFor(AppLanguage language, {Locale? deviceLocale}) => switch (language) {
      AppLanguage.en => kEnglish,
      AppLanguage.es => kSpanish,
      AppLanguage.system =>
        (deviceLocale ?? PlatformDispatcher.instance.locale).languageCode == 'es'
            ? kSpanish
            : kEnglish,
    };

/// Text that is translated when it is shown, not when it is created, so it
/// follows a language change made while it is on screen.
class TrText {
  const TrText(this.key, [this.params = const {}]);

  final String key;
  final Map<String, String> params;

  String get text => params.isEmpty ? key.tr : key.trParams(params);

  @override
  bool operator ==(Object other) =>
      other is TrText && other.key == key && _sameParams(other.params, params);

  @override
  int get hashCode => Object.hash(key, Object.hashAllUnordered(params.entries.map((e) => e.toString())));

  static bool _sameParams(Map<String, String> a, Map<String, String> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  @override
  String toString() => 'TrText($key, $params)';
}

/// English and Spanish strings, used with GetX's `.tr` / `.trParams`.
/// Placeholders look like `@name`.
class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {'en': en, 'es': es};

  static const Map<String, String> en = {
    // Setup screen
    'home_tagline': 'Your RetroAchievements on the second screen while you play.',
    'account_section': 'RetroAchievements account',
    'username': 'Username',
    'api_key': 'Web API key',
    'api_key_help': 'Where do I find my Web API key?',
    'save_and_test': 'Sign in',
    'checking': 'Signing in…',
    'key_privacy':
        'Your key is stored only on this device and is only sent to retroachievements.org.',
    'enter_credentials': 'Enter your username and Web API key.',
    'companion_section': 'Companion screen',
    'hardcore_mode': 'Hardcore mode',
    'hardcore_mode_hint': 'Only count hardcore unlocks',
    'refresh_every': 'Refresh every',
    'show_device_stats': 'Device status bar',
    'show_device_stats_hint': 'Battery, temperature, CPU, GPU and RAM on the companion',
    'stats_battery_temp': 'Bat',
    'stats_hot': 'Hot: slowing down',
    'seconds_short': '@s s',
    'no_displays': 'No displays found.',
    'one_display': 'Only one screen detected. The companion will open on this screen.',
    'display_main': 'Main screen · @size',
    'display_second': 'Second screen · @size',
    'open_companion': 'Open companion',
    'close_companion': 'Close companion',
    'companion_close_failed': 'Couldn\'t close the companion: @error',
    'companion': 'Companion',
    'companion_open_failed': 'Could not open the companion: @error',
    'companion_wrong_display':
        'Android opened the companion on display @actual instead of @wanted. '
        'Your device may not allow apps to choose the screen.',
    'signed_in': 'Signed in to RetroAchievements',
    'tab_last': 'Last played',
    'live': 'Live',
    'set_main': 'Main set',
    'achievement_set': 'Achievement set',
    'tab_pinned': 'Pinned',
    'pin_game': 'Pin as current game',
    'pinned_text':
        'Picked by you. RetroAchievements activity doesn\'t change it.',
    'unpin': 'Unpin',
    'detected_text': 'RetroAchievements sees you playing @title.',
    'detected_switch': 'Switch',
    'detected_dismiss': 'Keep',
    'pick_game': 'Pick game',
    'search_game': 'Find a game',
    'search_system': 'System',
    'search_hint': 'Game title',
    'search_pick_system': 'Pick a system to see its games.',
    'search_none': 'No games match.',
    'stale_hint':
        'Playing something else? The emulator must be logged in to '
        'RetroAchievements and support your version of the game, or pick '
        'the game yourself.',
    'stale_emulator':
        '@emulator is open, but RetroAchievements gets nothing from it. '
        'Check that you are logged in and that your version of the game is '
        'supported (@emulator tells you when the game starts), or pick the '
        'game yourself.',
    'allow_detection': 'Detect open emulator',
    'not_playing': 'Not playing right now.',
    'not_playing_since': 'Not playing right now. Last activity: @when.',
    'view_here': 'View achievements on this screen',
    'view_here_title': 'My achievements',
    'check_updates': 'Check for updates',
    'update_title': 'Version @version is available',
    'update_text': 'A new version of DualCheevos is out. Download and install it now?',
    'update_later': 'Later',
    'update_install': 'Download and install',
    'update_downloading': 'Downloading the update…',
    'update_none': 'You have the latest version.',
    'update_check_failed': 'Could not check for updates. Check your connection.',
    'update_failed': 'Could not install the update. Opening the download page.',
    'mode_hardcore': 'Hardcore',
    'mode_softcore': 'Softcore',
    'type_progression': 'Progression',
    'type_win': 'Win condition',
    'type_missable': 'Missable',
    'change_account': 'Change account',
    'sign_out': 'Sign out',
    'sign_out_confirm_title': 'Sign out?',
    'sign_out_confirm_text': 'Your username and Web API key will be removed from this device. '
        'You will need to enter them again to use the companion.',
    'cancel': 'Cancel',

    // Demo mode
    'demo_try': 'Try a demo',
    'demo_label': 'Demo · sample data',
    'demo_exit': 'Exit demo',
    'demo_rich_presence': 'World 1-2 · 3 lives',
    'demo_game_title': 'Sample Quest',
    'demo_console': 'Demo console',
    'demo_a1_title': 'First Steps',
    'demo_a1_desc': 'Finish the tutorial.',
    'demo_a2_title': 'Gatekeeper',
    'demo_a2_desc': 'Beat the first boss.',
    'demo_a3_title': 'Treasure Hunter',
    'demo_a3_desc': 'Open 10 chests in World 1.',
    'demo_a4_title': 'Don\'t Look Back',
    'demo_a4_desc': 'Find the secret room before the bridge collapses.',
    'demo_a5_title': 'Speedy',
    'demo_a5_desc': 'Clear World 1 in under 5 minutes.',
    'demo_a6_title': 'The End',
    'demo_a6_desc': 'Beat the game.',
    'appearance_section': 'Appearance',
    'theme': 'Theme',
    'theme_system': 'System',
    'theme_light': 'Light',
    'theme_dark': 'Dark',
    'language': 'Language',
    'language_system': 'System',
    'support_section': 'Support',
    'support_text': '@app is free and open source, and it will stay that way. '
        'If it makes your gaming sessions better, you can buy me a coffee.',
    'support_kofi': 'Support on Ko-fi',
    'about': '@app @version · Created by @author · GPL-3.0\n'
        'Unofficial app. Not affiliated with RetroAchievements or any device maker.',

    // Companion screen
    'not_set_up_title': 'Not set up yet',
    'not_set_up_text': 'Open @app on the main screen and add your '
        'RetroAchievements username and Web API key.',
    'load_failed': 'Can\'t load achievements',
    'no_game_title': 'No game yet',
    'no_game_text': 'Start a game in an emulator logged in to RetroAchievements '
        '(RetroArch, DuckStation, PPSSPP…). It will show up here.',
    'filter_locked': 'To do',
    'filter_missable': 'Missable',
    'header_collapse': 'Hide game details',
    'header_expand': 'Show game details',
    'filter_unlocked': 'Unlocked',
    'filter_all': 'All',
    'no_achievements': 'This game has no achievements yet.',
    'no_achievements_hint': 'RetroAchievements has no achievement set for this game, '
        'or not for this version (region or ROM). Check the game page on retroachievements.org.',
    'tab_now': 'Now playing',
    'tab_library': 'My games',
    'library_empty_title': 'No games yet',
    'library_empty_text': 'Games you play with RetroAchievements will show up here.',
    'library_progress': '@done / @total achievements',
    'library_no_achievements': 'No achievements for this game',
    'retry': 'Retry',
    'all_done': 'All done here. 🏆',
    'nothing_unlocked': 'Nothing unlocked yet.',
    'achievement_unlocked': 'Achievement unlocked!',

    // RetroAchievements API errors
    'error_network': 'Could not reach RetroAchievements. Check your connection.',
    'error_auth': 'Invalid username or Web API key.',
    'error_rate_limit': 'Too many requests. Slowing down…',
    'error_http': 'RetroAchievements returned HTTP @code.',
    'error_response': 'Unexpected response from RetroAchievements.',
  };

  static const Map<String, String> es = {
    // Pantalla de configuración
    'home_tagline': 'Tus RetroAchievements en la segunda pantalla mientras juegas.',
    'account_section': 'Cuenta de RetroAchievements',
    'username': 'Usuario',
    'api_key': 'Web API key',
    'api_key_help': '¿Dónde encuentro mi Web API key?',
    'save_and_test': 'Iniciar sesión',
    'checking': 'Iniciando sesión…',
    'key_privacy':
        'Tu clave se guarda solo en este dispositivo y solo se envía a retroachievements.org.',
    'enter_credentials': 'Escribe tu usuario y tu Web API key.',
    'companion_section': 'Pantalla del compañero',
    'hardcore_mode': 'Modo hardcore',
    'hardcore_mode_hint': 'Contar solo los desbloqueos en hardcore',
    'refresh_every': 'Actualizar cada',
    'show_device_stats': 'Barra de estado del dispositivo',
    'show_device_stats_hint': 'Batería, temperatura, CPU, GPU y RAM en el compañero',
    'stats_battery_temp': 'Bat',
    'stats_hot': 'Caliente: bajando velocidad',
    'seconds_short': '@s s',
    'no_displays': 'No se encontraron pantallas.',
    'one_display': 'Solo se detectó una pantalla. El compañero se abrirá en esta pantalla.',
    'display_main': 'Pantalla principal · @size',
    'display_second': 'Segunda pantalla · @size',
    'open_companion': 'Abrir compañero',
    'close_companion': 'Cerrar compañero',
    'companion_close_failed': 'No se pudo cerrar el compañero: @error',
    'companion': 'Compañero',
    'companion_open_failed': 'No se pudo abrir el compañero: @error',
    'companion_wrong_display':
        'Android abrió el compañero en la pantalla @actual en vez de la @wanted. '
        'Puede que tu dispositivo no deje a las apps elegir la pantalla.',
    'signed_in': 'Sesión iniciada en RetroAchievements',
    'tab_last': 'Último juego',
    'live': 'En vivo',
    'set_main': 'Set principal',
    'achievement_set': 'Set de logros',
    'tab_pinned': 'Fijado',
    'pin_game': 'Fijar como juego actual',
    'pinned_text':
        'Elegido por ti. La actividad de RetroAchievements no lo cambia.',
    'unpin': 'Soltar',
    'detected_text': 'RetroAchievements te ve jugando @title.',
    'detected_switch': 'Cambiar',
    'detected_dismiss': 'Mantener',
    'pick_game': 'Elegir juego',
    'search_game': 'Buscar juego',
    'search_system': 'Sistema',
    'search_hint': 'Título del juego',
    'search_pick_system': 'Elige un sistema para ver sus juegos.',
    'search_none': 'Ningún juego coincide.',
    'stale_hint':
        '¿Jugando otra cosa? El emulador debe tener sesión en '
        'RetroAchievements y tu versión del juego debe estar soportada, o '
        'elige el juego tú.',
    'stale_emulator':
        '@emulator está abierto, pero RetroAchievements no recibe nada de él. '
        'Revisa que tengas sesión iniciada y que tu versión del juego esté '
        'soportada (@emulator lo avisa al iniciar el juego), o elige el juego tú.',
    'allow_detection': 'Detectar emulador abierto',
    'not_playing': 'No estás jugando ahora.',
    'not_playing_since': 'No estás jugando ahora. Última actividad: @when.',
    'view_here': 'Ver logros en esta pantalla',
    'view_here_title': 'Mis logros',
    'check_updates': 'Buscar actualizaciones',
    'update_title': 'Versión @version disponible',
    'update_text': 'Salió una nueva versión de DualCheevos. ¿Descargarla e instalarla ahora?',
    'update_later': 'Más tarde',
    'update_install': 'Descargar e instalar',
    'update_downloading': 'Descargando la actualización…',
    'update_none': 'Tienes la última versión.',
    'update_check_failed': 'No se pudo buscar actualizaciones. Revisa tu conexión.',
    'update_failed': 'No se pudo instalar la actualización. Abriendo la página de descarga.',
    'mode_hardcore': 'Hardcore',
    'mode_softcore': 'Softcore',
    'type_progression': 'Progresión',
    'type_win': 'Final del juego',
    'type_missable': 'Perdible',
    'change_account': 'Cambiar cuenta',
    'sign_out': 'Cerrar sesión',
    'sign_out_confirm_title': '¿Cerrar sesión?',
    'sign_out_confirm_text': 'Se borrarán tu usuario y tu Web API key de este dispositivo. '
        'Tendrás que escribirlos de nuevo para usar el compañero.',
    'cancel': 'Cancelar',

    // Modo demo
    'demo_try': 'Probar demo',
    'demo_label': 'Demo · datos de ejemplo',
    'demo_exit': 'Salir de la demo',
    'demo_rich_presence': 'Mundo 1-2 · 3 vidas',
    'demo_game_title': 'Aventura de ejemplo',
    'demo_console': 'Consola demo',
    'demo_a1_title': 'Primeros pasos',
    'demo_a1_desc': 'Termina el tutorial.',
    'demo_a2_title': 'Guardián',
    'demo_a2_desc': 'Vence al primer jefe.',
    'demo_a3_title': 'Cazatesoros',
    'demo_a3_desc': 'Abre 10 cofres en el Mundo 1.',
    'demo_a4_title': 'Sin mirar atrás',
    'demo_a4_desc': 'Encuentra la sala secreta antes de que caiga el puente.',
    'demo_a5_title': 'Veloz',
    'demo_a5_desc': 'Completa el Mundo 1 en menos de 5 minutos.',
    'demo_a6_title': 'El final',
    'demo_a6_desc': 'Termina el juego.',
    'appearance_section': 'Apariencia',
    'theme': 'Tema',
    'theme_system': 'Sistema',
    'theme_light': 'Claro',
    'theme_dark': 'Oscuro',
    'language': 'Idioma',
    'language_system': 'Sistema',
    'support_section': 'Apoyo',
    'support_text': '@app es gratis y de código abierto, y seguirá siéndolo. '
        'Si mejora tus partidas, puedes invitarme un café.',
    'support_kofi': 'Apoyar en Ko-fi',
    'about': '@app @version · Creado por @author · GPL-3.0\n'
        'App no oficial. Sin relación con RetroAchievements ni con ningún fabricante.',

    // Pantalla del compañero
    'not_set_up_title': 'Falta configurar',
    'not_set_up_text': 'Abre @app en la pantalla principal y agrega tu '
        'usuario y tu Web API key de RetroAchievements.',
    'load_failed': 'No se pudieron cargar los logros',
    'no_game_title': 'Ningún juego todavía',
    'no_game_text': 'Inicia un juego en un emulador con sesión en RetroAchievements '
        '(RetroArch, DuckStation, PPSSPP…). Aparecerá aquí.',
    'filter_locked': 'Pendientes',
    'filter_missable': 'Perdibles',
    'header_collapse': 'Ocultar detalles del juego',
    'header_expand': 'Mostrar detalles del juego',
    'filter_unlocked': 'Desbloqueados',
    'filter_all': 'Todos',
    'no_achievements': 'Este juego aún no tiene logros.',
    'no_achievements_hint': 'RetroAchievements no tiene logros para este juego, '
        'o no para esta versión (región o ROM). Revisa la página del juego en retroachievements.org.',
    'tab_now': 'Jugando ahora',
    'tab_library': 'Mis juegos',
    'library_empty_title': 'Aún no hay juegos',
    'library_empty_text': 'Aquí aparecerán los juegos que juegues con RetroAchievements.',
    'library_progress': '@done / @total logros',
    'library_no_achievements': 'Este juego no tiene logros',
    'retry': 'Reintentar',
    'all_done': 'Todo listo aquí. 🏆',
    'nothing_unlocked': 'Nada desbloqueado todavía.',
    'achievement_unlocked': '¡Logro desbloqueado!',

    // Errores de la API de RetroAchievements
    'error_network': 'No se pudo conectar con RetroAchievements. Revisa tu conexión.',
    'error_auth': 'Usuario o Web API key inválidos.',
    'error_rate_limit': 'Demasiadas solicitudes. Esperando un poco…',
    'error_http': 'RetroAchievements respondió HTTP @code.',
    'error_response': 'Respuesta inesperada de RetroAchievements.',
  };
}
