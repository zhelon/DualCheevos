// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'models.dart';
import 'ra_client.dart';
import 'settings_store.dart';

enum _Filter { locked, unlocked, all }

/// The screen that lives on the second display while you play.
///
/// Every few seconds it asks RetroAchievements what the user is playing
/// (LastGameID + Rich Presence) and refreshes that game's achievement list.
/// New unlocks show up as a banner.
class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key, this.store});

  final SettingsStore? store;

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> with WidgetsBindingObserver {
  late final SettingsStore _store = widget.store ?? SettingsStore();

  AppSettings _settings = const AppSettings();
  RaClient? _client;
  Timer? _timer;
  bool _busy = false;
  bool _loaded = false;

  UserPresence? _presence;
  GameProgress? _game;
  Set<int>? _knownUnlocked;
  String? _error;
  _Filter _filter = _Filter.locked;

  Achievement? _banner;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _bannerTimer?.cancel();
    _client?.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Don't poll while the screen is off or the companion is hidden.
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _start() async {
    _timer?.cancel();
    await _poll();
    if (!mounted) return;
    // Without credentials, check again soon: they may be saved on the other screen.
    final seconds = _settings.hasCredentials ? _settings.pollSeconds : 5;
    _timer?.cancel(); // _start() may have been called twice while awaiting.
    _timer = Timer.periodic(Duration(seconds: seconds), (_) => _poll());
  }

  Future<void> _reloadSettings() async {
    final s = await _store.load();
    final credentialsChanged = s.username != _settings.username || s.apiKey != _settings.apiKey;
    final pollChanged = s.pollSeconds != _settings.pollSeconds;
    final hadCredentials = _settings.hasCredentials;
    _settings = s;

    if (credentialsChanged) {
      _client?.close();
      _client = s.hasCredentials ? RaClient(username: s.username, apiKey: s.apiKey) : null;
      _presence = null;
      _game = null;
      _knownUnlocked = null;
    }
    // Restart the timer with the new interval (or once credentials appear).
    if (_timer != null && (pollChanged || hadCredentials != s.hasCredentials)) {
      _timer?.cancel();
      _timer = Timer.periodic(
        Duration(seconds: s.hasCredentials ? s.pollSeconds : 5),
        (_) => _poll(),
      );
    }
  }

  Future<void> _poll() async {
    if (_busy) return;
    _busy = true;
    try {
      await _reloadSettings();
      final client = _client;
      if (client == null) {
        if (mounted) setState(() => _loaded = true);
        return;
      }

      final presence = await client.getPresence();
      final gameId = presence.lastGameId;
      GameProgress? game = _game;

      if (gameId == null) {
        game = null;
        _knownUnlocked = null;
      } else {
        final fresh = await client.getGameProgress(gameId);
        final unlockedNow = fresh.unlockedIds(hardcore: _settings.hardcore);
        final known = _knownUnlocked;
        if (game != null && game.id == fresh.id && known != null) {
          final newOnes = fresh.achievements
              .where((a) => unlockedNow.contains(a.id) && !known.contains(a.id))
              .toList();
          if (newOnes.isNotEmpty) _showBanner(newOnes.last);
        }
        _knownUnlocked = unlockedNow;
        game = fresh;
      }

      if (!mounted) return;
      setState(() {
        _presence = presence;
        _game = game;
        _error = null;
        _loaded = true;
      });
    } on RaApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loaded = true;
        });
      }
    } finally {
      _busy = false;
    }
  }

  void _showBanner(Achievement a) {
    _bannerTimer?.cancel();
    setState(() => _banner = a);
    _bannerTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _buildBody(context)),
            if (_banner != null)
              Positioned(
                left: 8,
                right: 8,
                top: 8,
                child: _UnlockBanner(achievement: _banner!),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_settings.hasCredentials) {
      return const _Message(
        icon: Icons.key,
        title: 'Not set up yet',
        text: 'Open DualCheevos on the main screen and add your '
            'RetroAchievements username and Web API key.',
      );
    }

    final game = _game;
    final error = _error;
    if (game == null) {
      if (error != null) {
        return _Message(icon: Icons.cloud_off, title: 'Can\'t load achievements', text: error);
      }
      return const _Message(
        icon: Icons.sports_esports,
        title: 'No game yet',
        text: 'Start a game in an emulator logged in to RetroAchievements '
            '(RetroArch, DuckStation, PPSSPP…). It will show up here.',
      );
    }

    final hardcore = _settings.hardcore;
    final visible = game.achievements.where((a) {
      final unlocked = a.isUnlocked(hardcore: hardcore);
      return switch (_filter) {
        _Filter.locked => !unlocked,
        _Filter.unlocked => unlocked,
        _Filter.all => true,
      };
    }).toList();

    return Column(
      children: [
        _GameHeader(
          game: game,
          richPresence: _presence?.richPresence ?? '',
          hardcore: hardcore,
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(error,
                style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: SegmentedButton<_Filter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Filter.locked, label: Text('To do')),
              ButtonSegment(value: _Filter.unlocked, label: Text('Unlocked')),
              ButtonSegment(value: _Filter.all, label: Text('All')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text(
                    game.achievements.isEmpty
                        ? 'This game has no achievements yet.'
                        : _filter == _Filter.locked
                            ? 'All done here. 🏆'
                            : 'Nothing unlocked yet.',
                  ),
                )
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) =>
                      _AchievementTile(achievement: visible[i], hardcore: hardcore),
                ),
        ),
      ],
    );
  }
}

class _GameHeader extends StatelessWidget {
  const _GameHeader({required this.game, required this.richPresence, required this.hardcore});

  final GameProgress game;
  final String richPresence;
  final bool hardcore;

  @override
  Widget build(BuildContext context) {
    final unlocked = game.unlockedCount(hardcore: hardcore);
    final total = game.achievements.length;
    final points = game.unlockedPoints(hardcore: hardcore);
    final iconUrl = game.iconUrl;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (iconUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(iconUrl, width: 44, height: 44, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox(width: 44, height: 44)),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleMedium),
                    Text(game.consoleName,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                  ],
                ),
              ),
              Chip(
                label: Text(hardcore ? 'HC' : 'SC'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (richPresence.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(richPresence,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: total == 0 ? 0 : unlocked / total,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 4),
          Text('$unlocked / $total achievements · $points / ${game.totalPoints} points',
              style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.hardcore});

  final Achievement achievement;
  final bool hardcore;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final unlocked = a.isUnlocked(hardcore: hardcore);
    final typeIcon = switch (a.type) {
      AchievementType.progression => Icons.flag_outlined,
      AchievementType.winCondition => Icons.emoji_events_outlined,
      AchievementType.missable => Icons.warning_amber_rounded,
      AchievementType.normal => null,
    };

    return ListTile(
      dense: true,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.network(
          unlocked ? a.badgeUrl : a.lockedBadgeUrl,
          width: 40,
          height: 40,
          errorBuilder: (_, _, _) => const Icon(Icons.emoji_events, size: 40),
        ),
      ),
      title: Row(
        children: [
          Expanded(child: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (typeIcon != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(typeIcon,
                  size: 16,
                  color: a.type == AchievementType.missable ? Colors.orangeAccent : null),
            ),
        ],
      ),
      subtitle: Text(a.description, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Text('${a.points}',
          style: TextStyle(color: unlocked ? kGold : null, fontWeight: FontWeight.bold)),
    );
  }
}

class _UnlockBanner extends StatelessWidget {
  const _UnlockBanner({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1E1A10),
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: kGold),
      ),
      child: ListTile(
        leading: Image.network(achievement.badgeUrl,
            width: 40, height: 40, errorBuilder: (_, _, _) => const Icon(Icons.emoji_events)),
        title: const Text('Achievement unlocked!', style: TextStyle(color: kGold)),
        subtitle: Text('${achievement.title} · ${achievement.points} pts'),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: kGold),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
