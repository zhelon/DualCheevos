![DualCheevos](docs/banner.png)

# DualCheevos

**Your RetroAchievements on the second screen while you play.**

DualCheevos is a free, open-source companion app for dual-screen Android handhelds such as the **AYN Thor**. Play on one screen, and the other one shows the achievements for the game you're playing: what's left, what you just unlocked and how close you are to mastering it.

[![Support on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/sebappz)

> ⚠️ **Early development.** [v0.1.0](https://github.com/zhelon/DualCheevos/releases/latest) is the first public build. Feedback, bug reports and pull requests are very welcome.

---

## Features

- 🎮 **Detects what you're playing.** It reads your current game and Rich Presence from RetroAchievements, so it works with any emulator that has RetroAchievements login (RetroArch, DuckStation, PPSSPP, Dolphin, PCSX2, melonDS forks and more).
- 🏆 **Achievement list for the current game**, filtered by *To do*, *Missable* (missables still locked, when the game has any), *Unlocked* or *All*, with badges, descriptions and points.
- 🔽 **Collapsible header.** Tap the game header to shrink it to one row and leave more of the screen for the list. The app remembers it.
- 🧩 **Subsets.** Switch the current game to one of its subsets (for example a Shiny or Professional set). The app remembers your pick for that game.
- 📌 **Pick the game yourself.** If your emulator doesn't report to RetroAchievements, find the game by system and title (or open it from *My games*) and pin it as the current one. If RetroAchievements later sees you playing something else, the app offers to switch.
- 📡 **Tells you when the emulator isn't reporting.** With the optional *Usage access* permission, the app notices an open emulator (RetroArch, PPSSPP, DuckStation…) that RetroAchievements gets nothing from, and tells you to check that it's logged in and supports your version of the game.
- ⚠️ **Marks missable, progression and win-condition achievements** so you don't skip something you can't come back for.
- ✨ **Unlock banner** when you earn a new achievement.
- 📊 **Progress bar** with unlocked achievements and points.
- 📚 **My games**: every game you played with RetroAchievements, with your progress, and its achievements one tap away.
- 🔋 **Device status bar**: battery, clock, CPU/GPU speed and temperature, RAM (whatever your device lets apps read).
- 🧪 **Demo mode** to try the companion without playing anything.
- 🔥 **Hardcore / softcore mode.**
- 🖥️ **Pick the screen.** It works on devices where the second screen is on top *or* on the bottom.
- 🌑 **Pure black dark theme** for OLED screens, plus a light theme (or follow the system).
- 🌐 **English and Spanish** (follows the device language, or pick one).
- 🔒 **Private.** Your Web API key stays on your device and is only sent to `retroachievements.org`.

## Screenshots

| Second screen: last played | Second screen: my games |
| --- | --- |
| ![Last played game with its achievements](docs/screenshots/companion-last-played.png) | ![List of played games with progress](docs/screenshots/companion-my-games.png) |

| Setup | Achievements on the main screen |
| --- | --- |
| <img src="docs/screenshots/setup.png" alt="Setup screen" width="360"> | <img src="docs/screenshots/achievements-main-screen.png" alt="Achievements with the device status bar" width="360"> |

| Collapsed header | Find a game |
| --- | --- |
| <img src="docs/screenshots/header-collapsed.png" alt="Game header collapsed to one row, leaving more room for the list" width="360"> | <img src="docs/screenshots/search-games.png" alt="Game search by system, with game icons" width="360"> |

| Subsets | Pinned game |
| --- | --- |
| <img src="docs/screenshots/subsets.png" alt="Switching between a game's main set and its subsets" width="360"> | <img src="docs/screenshots/pinned-game.png" alt="A game pinned by hand as the current one" width="360"> |

## Devices

| Device | Status |
| --- | --- |
| AYN Thor | Main target |
| AYANEO Pocket DS | Should work (not tested yet) |
| Retroid Pocket + Dual Screen add-on | Should work (not tested yet) |
| Any Android device with an external display | Should work |
| Single-screen Android | Works, opens on the same screen |

Tested it on another device? Please open an issue or PR to update this table.

## How to use

1. Install the APK (from [Releases](https://github.com/zhelon/DualCheevos/releases), or build it yourself, see below).
2. Get your **Web API key**: log in at [retroachievements.org](https://retroachievements.org), go to **Settings → Keys** and copy the *Web API Key*.
3. Open DualCheevos, enter your username and key, and tap **Sign in**.
4. Choose the screen for the companion (on the AYN Thor, the second screen is the bottom one) and tap **Open companion**. The ▶ button in the top bar does the same, and turns into ■ to close the companion while it is open.
5. Start a game in your emulator with RetroAchievements enabled. The companion updates by itself.

> The companion checks RetroAchievements every 30 seconds by default (you can change it to 60 or 120). Achievement changes can take that long to show up.

## How it works

Each screen runs its own Flutter engine:

- `MainActivity` → `main()` → **setup screen** (`lib/src/home_view.dart` + `home_controller.dart`)
- `CompanionActivity` → `companionMain()` → **companion screen** (`lib/src/companion_view.dart` + `companion_controller.dart`)

State, dependency injection and snackbars use [GetX](https://pub.dev/packages/get). Because each
screen is a separate engine (and isolate), each one has its own GetX container
(`lib/src/bindings.dart`): controllers are never shared. The two screens only share the settings,
on disk, through `SharedPreferencesAsync`.

The companion is started on the chosen display with `ActivityOptions.setLaunchDisplayId` (`android/.../DisplayChannel.kt`). It runs in its own task, so it stays visible while your emulator is in front on the other screen.

Data comes from the [RetroAchievements Web API](https://api-docs.retroachievements.org):

- `API_GetUserSummary.php` gives the last game played, Rich Presence and when the emulator last pinged RetroAchievements. RA has no "playing now" flag: a ping in the last 10 minutes counts as playing, otherwise the companion shows the last game played.
- `API_GetGameInfoAndUserProgress.php` gives the achievements and your unlocks.
- `API_GetConsoleIDs.php` and `API_GetGameList.php` give the systems and their games, for the game search and to find a game's subsets.

Android doesn't let apps see which game an emulator is running. With *Usage access* (optional, granted in Android's settings) the app can only see which app is on screen, so it can say which emulator is open (`android/.../AppsChannel.kt`).

> On the AYN Thor, Android treats the **top** screen as the main display and the bottom one as secondary. Other devices do the opposite, which is why the app lets you choose.

## Build from source

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel) and the Android SDK.

```bash
git clone https://github.com/zhelon/DualCheevos.git
cd DualCheevos
flutter pub get
flutter test
flutter run            # or: flutter build apk --release
```

The Gradle wrapper and `local.properties` are generated by Flutter on the first build.

## Releases and in-app updates

The app checks the latest GitHub release when the setup screen opens (and from **Check for updates**). If it is newer, it offers to download the APK and opens Android's installer. To publish one:

1. Bump `version:` in `pubspec.yaml`: the name (`0.2.0`) and the build number (`+2`). Android refuses an update with a lower build number.
2. Build with the release key: `flutter build apk --release --split-per-abi`. Android only installs an update signed with the same key as the installed app.
3. Create a GitHub release tagged `v0.2.0` and attach the APKs. The app picks the `arm64-v8a` one. The release notes are shown in the update dialog.

## Roadmap

- [ ] First release APK (GitHub Releases + Obtainium)
- [ ] Sound/vibration on unlock
- [ ] Leaderboards and Rich Presence history
- [ ] Achievement details (unlock rate, hints link)
- [x] Spanish translation
- [ ] More translations
- [ ] Home-screen-style widget layouts for the small screen

Have an idea? [Open an issue](https://github.com/zhelon/DualCheevos/issues).

## Contributing

Pull requests are welcome. For big changes, please open an issue first so we can talk about it. Please run `flutter analyze` and `flutter test` before sending a PR.

## Support the project

DualCheevos is and will stay **free, without ads or paid features**. If it makes your gaming sessions better, you can support development here:

👉 **[ko-fi.com/sebappz](https://ko-fi.com/sebappz)**

## License

Copyright © 2026 **Sebastian Orrego (Sebappz)**.

Licensed under the **GNU GPL v3.0 or later**: see [LICENSE](LICENSE). Under GPL section 7, [NOTICE](NOTICE) adds terms that require keeping the author attribution and a link to this project in any copy or fork.

DualCheevos is an unofficial fan project. It is not affiliated with RetroAchievements, AYN or any other device maker.

---

## Español

**DualCheevos** es una app gratuita y de código abierto que muestra tus logros de RetroAchievements en la segunda pantalla de consolas Android de doble pantalla como el **AYN Thor**. Juegas en una pantalla y en la otra ves los logros que te faltan, los que acabas de desbloquear y tu progreso.

**Cómo usarla:** consigue tu *Web API Key* en retroachievements.org (Settings → Keys), ingrésala junto a tu usuario en la app, elige la pantalla y toca **Abrir compañero**. Funciona con cualquier emulador que tenga sesión iniciada en RetroAchievements. La app está en español e inglés y tiene tema claro y oscuro (en *Apariencia*).

Es y seguirá siendo **gratis, sin anuncios ni funciones de pago**. Si te gusta, puedes apoyar el proyecto en **[ko-fi.com/sebappz](https://ko-fi.com/sebappz)**.

Creada por **TuGordoBello - zhelon** · [sebappz.com](https://sebappz.com/) · Licencia GPL-3.0
