// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app_theme.dart';
import 'bindings.dart';
import 'companion_controller.dart';
import 'device_stats_service.dart';
import 'game_widgets.dart';
import 'links.dart';
import 'models.dart';
import 'translations.dart';

/// The screen that lives on the second display while you play.
/// All the logic is in [CompanionController].
class CompanionView extends GetView<CompanionController> {
  const CompanionView({super.key, this.inApp = false});

  /// Shown inside the setup app (on the main screen) rather than on its own
  /// display: adds an app bar with a back button.
  final bool inApp;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: inApp ? AppBar(title: Text('view_here_title'.tr)) : null,
      body: SafeArea(
        top: !inApp,
        child: Column(
          children: [
            Expanded(child: _buildMain(context)),
            Obx(() {
              final stats = controller.stats.value;
              return stats == null ? const SizedBox.shrink() : _StatusBar(stats: stats);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMain(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: Obx(() => _buildBody(context))),
        // Always Positioned, so an empty banner doesn't change the Stack's size.
        Obx(() {
          final banner = controller.banner.value;
          return Positioned(
            left: 8,
            right: 8,
            top: 8,
            child: banner == null
                ? const SizedBox.shrink()
                // Tap to dismiss: it covers the top of the screen for a few seconds.
                : GestureDetector(
                    onTap: controller.dismissBanner,
                    // Keyed so a second unlock replays the entrance.
                    child: _UnlockBanner(key: ValueKey(banner.id), achievement: banner),
                  ),
          );
        }),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final c = controller;
    if (!c.loaded.value) {
      return const Center(child: CircularProgressIndicator());
    }
    final settings = c.settings.value;
    final demo = c.demo.value;
    if (!settings.hasCredentials && !demo) {
      return _Message(
        icon: Icons.key,
        title: 'not_set_up_title'.tr,
        text: 'not_set_up_text'.trParams({'app': kAppName}),
        action: _tryDemo(),
      );
    }

    final page = demo ? CompanionPage.current : c.page.value;
    return Column(
      children: [
        // "My games" needs an account; the demo stays on its sample game.
        if (!demo)
          _PageTabs(
            page: page,
            playing: c.playingNow,
            pinned: c.pinned.value != null,
            onNow: c.showCurrent,
            onLibrary: c.openLibrary,
          ),
        Expanded(
          child: switch (page) {
            CompanionPage.current => _buildCurrent(context),
            CompanionPage.library => _buildLibrary(context),
            CompanionPage.search => _buildSearch(context),
            CompanionPage.libraryGame => _buildBrowsed(context),
          },
        ),
      ],
    );
  }

  Widget _tryDemo() => OutlinedButton.icon(
    onPressed: controller.startDemo,
    icon: const Icon(Icons.play_arrow),
    label: Text('demo_try'.tr),
  );

  Widget _pickGame() => OutlinedButton.icon(
    onPressed: controller.openSearch,
    icon: const Icon(Icons.search),
    label: Text('pick_game'.tr),
  );

  /// Under the game header: the pin, or why nothing is live and what to do.
  Widget? _notice() {
    final c = controller;
    if (c.demo.value || c.playingNow) return null;
    if (c.pinned.value != null) return _PinnedNotice(onUnpin: c.unpinGame);
    return _StaleNotice(
      lastSeen: c.presence.value?.lastSeen,
      emulator: c.openEmulator.value,
      canDetect: c.emulatorAccess.value,
      onPick: c.openSearch,
      onAllow: c.allowEmulatorDetection,
    );
  }

  /// The game being played right now (or the demo).
  Widget _buildCurrent(BuildContext context) {
    final c = controller;
    final demo = c.demo.value;
    final game = c.game.value;
    final error = c.error.value;
    if (game == null) {
      if (error != null) {
        return _Message(
          icon: Icons.cloud_off,
          title: 'load_failed'.tr,
          text: error.text,
          action: _tryDemo(),
        );
      }
      return _Message(
        icon: Icons.sports_esports,
        title: 'no_game_title'.tr,
        text: 'no_game_text'.tr,
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [_pickGame(), _tryDemo()],
        ),
      );
    }

    final detected = demo ? null : c.detectedGame.value;

    return Column(
      children: [
        if (demo)
          Material(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.science_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('demo_label'.tr)),
                  TextButton(onPressed: c.stopDemo, child: Text('demo_exit'.tr)),
                ],
              ),
            ),
          ),
        if (detected != null)
          _DetectedStrip(
            title: detected.title,
            onSwitch: c.unpinGame,
            onDismiss: c.dismissDetectedGame,
          ),
        Expanded(
          child: _GameAchievements(
            game: game,
            // Stale Rich Presence would describe a session that is over.
            richPresence: c.playingNow ? c.presence.value?.richPresence ?? '' : '',
            error: demo ? null : error,
            live: c.playingNow,
            notice: _notice(),
            sets: demo ? const [] : c.achievementSets.toList(),
          ),
        ),
      ],
    );
  }

  /// "My games": everything the user has played, most recent first.
  Widget _buildLibrary(BuildContext context) {
    final c = controller;
    final games = c.recentGames.toList();
    final loading = c.libraryLoading.value;
    final error = c.libraryError.value;
    final hardcore = c.settings.value.hardcore;

    final Widget body;
    if (games.isNotEmpty) {
      body = RefreshIndicator(
        onRefresh: c.refreshLibrary,
        child: ListView.builder(
          itemCount: games.length,
          itemBuilder: (context, i) => _RecentGameTile(
            game: games[i],
            hardcore: hardcore,
            isCurrent: games[i].id == c.game.value?.id,
            onTap: () => c.openGame(games[i].id),
          ),
        ),
      );
    } else if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (error != null) {
      body = _Message(
        icon: Icons.cloud_off,
        title: 'load_failed'.tr,
        text: error.text,
        action: OutlinedButton(
          onPressed: c.refreshLibrary,
          child: Text('retry'.tr),
        ),
      );
    } else {
      body = _Message(
        icon: Icons.videogame_asset_off_outlined,
        title: 'library_empty_title'.tr,
        text: 'library_empty_text'.tr,
      );
    }

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: c.openSearch,
            icon: const Icon(Icons.search, size: 18),
            label: Text('search_game'.tr),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  /// Find any game by system and title, to open it or pin it.
  Widget _buildSearch(BuildContext context) {
    final c = controller;
    final consoles = c.consoles.toList();
    final consoleId = c.searchConsoleId.value;
    final error = c.searchError.value;
    final loading = c.searchLoading.value;
    final results = c.searchResults;
    final colors = GameColors.of(context);

    final Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (error != null) {
      body = _Message(
        icon: Icons.cloud_off,
        title: 'load_failed'.tr,
        text: error.text,
        action: OutlinedButton(
          onPressed: consoleId == null || consoles.isEmpty
              ? c.openSearch
              : () => c.selectSearchConsole(consoleId),
          child: Text('retry'.tr),
        ),
      );
    } else if (consoleId == null) {
      body = _Message(
        icon: Icons.search,
        title: 'search_game'.tr,
        text: 'search_pick_system'.tr,
      );
    } else if (results.isEmpty) {
      body = _Message(
        icon: Icons.search_off,
        title: 'search_none'.tr,
        text: '',
      );
    } else {
      body = ListView.separated(
        itemCount: results.length,
        separatorBuilder: (_, _) =>
            Divider(height: 2, color: colors.edge.withValues(alpha: 0.6)),
        itemBuilder: (context, i) {
          final g = results[i];
          final iconUrl = g.iconUrl;
          return ListTile(
            leading: BadgeFrame(
              earned: false,
              size: 44,
              child: iconUrl == null
                  ? Icon(Icons.sports_esports, color: colors.muted)
                  : Image.network(
                      iconUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 132,
                      errorBuilder: (_, _, _) => Icon(Icons.sports_esports, color: colors.muted),
                    ),
            ),
            title: Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  size: 16,
                  color: colors.muted,
                ),
                const SizedBox(width: 4),
                Text(
                  '${g.numAchievements}',
                  style: pixelStyle(null, size: 15, color: colors.muted),
                ),
              ],
            ),
            onTap: () => c.openGame(g.id),
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: DropdownButton<int>(
                  isExpanded: true,
                  value: consoles.any((x) => x.id == consoleId)
                      ? consoleId
                      : null,
                  hint: Text('search_system'.tr),
                  items: [
                    for (final x in consoles)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(
                          x.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) c.selectSearchConsole(id);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: _SearchField(
                  initial: c.searchQuery.value,
                  onChanged: c.setSearchQuery,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  /// One game picked from "My games".
  Widget _buildBrowsed(BuildContext context) {
    final c = controller;
    final game = c.browsedGame.value;
    final error = c.browsedError.value;
    final fromSearch = c.browseOrigin == CompanionPage.search;
    final pinnedHere = game != null && c.pinned.value?.gameId == game.id;
    final back = Row(
      children: [
        TextButton.icon(
          onPressed: c.backFromGame,
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text(fromSearch ? 'search_game'.tr : 'tab_library'.tr),
        ),
        const Spacer(),
        if (game != null && !pinnedHere)
          TextButton.icon(
            onPressed: () => c.pinGame(game.id),
            icon: const Icon(Icons.push_pin_outlined, size: 18),
            label: Text('pin_game'.tr),
          ),
      ],
    );

    final Widget body;
    if (game != null) {
      body = _GameAchievements(game: game, richPresence: '', error: null);
    } else if (error != null) {
      body = _Message(icon: Icons.cloud_off, title: 'load_failed'.tr, text: error.text);
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        back,
        Expanded(child: body),
      ],
    );
  }
}

/// "Now playing" (or "Last played") / "My games" switch at the top of the companion.
class _PageTabs extends StatelessWidget {
  const _PageTabs({
    required this.page,
    required this.playing,
    required this.pinned,
    required this.onNow,
    required this.onLibrary,
  });

  final CompanionPage page;
  final bool playing;

  /// The current game was picked by hand.
  final bool pinned;
  final VoidCallback onNow;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    return GameTabs<bool>(
      tabs: [
        GameTab(
          value: true,
          label: playing
              ? 'tab_now'.tr
              : pinned
              ? 'tab_pinned'.tr
              : 'tab_last'.tr,
          icon: playing
              ? Icons.sports_esports
              : pinned
              ? Icons.push_pin
              : Icons.history,
        ),
        GameTab(value: false, label: 'tab_library'.tr, icon: Icons.collections_bookmark_outlined),
      ],
      selected: page == CompanionPage.current,
      onSelected: (now) => now ? onNow() : onLibrary(),
    );
  }
}

/// Header, filter and achievement list of one game. Used for the game being
/// played and for games picked from "My games".
class _GameAchievements extends GetView<CompanionController> {
  const _GameAchievements({
    required this.game,
    required this.richPresence,
    required this.error,
    this.live = false,
    this.notice,
    this.sets = const [],
  });

  final GameProgress game;
  final String richPresence;
  final TrText? error;

  /// The game being played and its subsets; a picker shows when there are two or more.
  final List<SystemGame> sets;

  /// The game is being played right now.
  final bool live;

  /// Shown under the header: the pin, or why nothing is live.
  final Widget? notice;

  // Own Obx: the filter and hardcore mode are read here, in a separate build.
  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final c = controller;
    final hardcore = c.settings.value.hardcore;
    final filter = c.effectiveFilter(game);
    final visible = c.filtered(game);
    final err = error;
    final unlocked = game.unlockedCount(hardcore: hardcore);
    final total = game.achievements.length;
    final missable = c.missableLeft(game);
    final colors = GameColors.of(context);

    return Column(
      children: [
        _GameHeader(
          game: game,
          richPresence: richPresence,
          hardcore: hardcore,
          live: live,
          notice: notice,
          collapsed: c.headerCollapsed.value,
          onToggle: c.toggleHeader,
        ),
        if (sets.length > 1)
          _SetPicker(sets: sets, selectedId: game.id, onSelected: c.selectAchievementSet),
        if (err != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Text(
              err.text,
              style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
            ),
          ),
        if (total > 0)
          GameTabs<CompanionFilter>(
            tabs: [
              GameTab(
                value: CompanionFilter.locked,
                label: 'filter_locked'.tr,
                count: total - unlocked,
              ),
              if (missable > 0)
                GameTab(
                  value: CompanionFilter.missable,
                  label: 'filter_missable'.tr,
                  count: missable,
                ),
              GameTab(
                value: CompanionFilter.unlocked,
                label: 'filter_unlocked'.tr,
                count: unlocked,
              ),
              GameTab(value: CompanionFilter.all, label: 'filter_all'.tr, count: total),
            ],
            selected: filter,
            onSelected: c.setFilter,
          ),
        Expanded(
          child: total == 0
              ? _Message(
                  icon: Icons.info_outline,
                  title: 'no_achievements'.tr,
                  text: 'no_achievements_hint'.tr,
                )
              : visible.isEmpty
              ? _Message(
                  icon: filter == CompanionFilter.locked ? Icons.emoji_events : Icons.lock_outline,
                  title: filter == CompanionFilter.locked ? 'all_done'.tr : 'nothing_unlocked'.tr,
                  text: '',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 2, indent: 76, color: colors.edge.withValues(alpha: 0.6)),
                  itemBuilder: (context, i) =>
                      _AchievementTile(achievement: visible[i], hardcore: hardcore),
                ),
        ),
      ],
    );
  }
}

class _RecentGameTile extends StatelessWidget {
  const _RecentGameTile({
    required this.game,
    required this.hardcore,
    required this.isCurrent,
    required this.onTap,
  });

  final RecentGame game;
  final bool hardcore;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final achieved = game.achieved(hardcore: hardcore);
    final total = game.numPossible;
    final mastered = game.isMastered(hardcore: hardcore);
    final iconUrl = game.iconUrl;
    final lastPlayed = game.lastPlayed;
    final date = lastPlayed == null
        ? null
        : MaterialLocalizations.of(context).formatShortDate(lastPlayed.toLocal());

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            BadgeFrame(
              earned: mastered,
              size: 56,
              child: iconUrl == null
                  ? Icon(Icons.sports_esports, color: colors.muted)
                  : Image.network(
                      iconUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(Icons.sports_esports, color: colors.muted),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          game.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (isCurrent) Icon(Icons.play_circle, size: 18, color: colors.gold),
                      if (mastered) Icon(Icons.emoji_events, size: 18, color: colors.gold),
                    ],
                  ),
                  Text(
                    date == null ? game.consoleName : '${game.consoleName}, $date',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  if (game.hasAchievements)
                    Row(
                      children: [
                        Expanded(
                          child: SegmentedMeter(value: achieved / total, segments: 16, height: 6),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '$achieved/$total',
                          style: pixelStyle(null, size: 14, color: colors.muted),
                        ),
                      ],
                    )
                  else
                    Text('library_no_achievements'.tr, style: textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Game icon, title, Rich Presence and the big progress meter. Tapping it
/// shrinks it to one row, so the list has room on short screens.
class _GameHeader extends StatelessWidget {
  const _GameHeader({
    required this.game,
    required this.richPresence,
    required this.hardcore,
    this.live = false,
    this.notice,
    this.collapsed = false,
    this.onToggle,
  });

  final GameProgress game;
  final String richPresence;
  final bool live;
  final Widget? notice;
  final bool hardcore;
  final bool collapsed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final unlocked = game.unlockedCount(hardcore: hardcore);
    final total = game.achievements.length;
    final points = game.unlockedPoints(hardcore: hardcore);
    final ratio = total == 0 ? 0.0 : unlocked / total;
    final iconUrl = game.iconUrl;

    final icon = BadgeFrame(
      earned: total > 0 && unlocked == total,
      size: collapsed ? 36 : 64,
      child: iconUrl == null
          ? Icon(Icons.sports_esports, color: colors.muted)
          : Image.network(
              iconUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(Icons.sports_esports, color: colors.muted),
            ),
    );
    final tags = <Widget>[
      _ModeTag(hardcore: hardcore),
      if (live) ...[
        const SizedBox(width: 6),
        const _LiveTag(),
      ],
    ];
    final chevron = Icon(
      collapsed ? Icons.expand_more : Icons.expand_less,
      size: 22,
      color: colors.muted,
    );

    final Widget body;
    if (collapsed) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              icon,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Row(children: tags),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Stat(value: '$unlocked/$total', icon: Icons.emoji_events_outlined),
              const SizedBox(width: 4),
              chevron,
            ],
          ),
          const SizedBox(height: 6),
          SegmentedMeter(value: ratio, segments: 24, height: 5),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            game.consoleName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ...tags,
                      ],
                    ),
                  ],
                ),
              ),
              chevron,
            ],
          ),
          if (richPresence.isNotEmpty) ...[
            const SizedBox(height: 10),
            DialogBox(text: richPresence),
          ],
          const SizedBox(height: 12),
          // The memorable bit: a big pixel percentage over an XP-style bar.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(ratio * 100).floor()}%',
                style: pixelStyle(null, size: 34, color: colors.gold),
              ),
              const Spacer(),
              _Stat(value: '$unlocked/$total', icon: Icons.emoji_events_outlined),
              const SizedBox(width: 14),
              _Stat(value: '$points/${game.totalPoints}', icon: Icons.toll),
            ],
          ),
          const SizedBox(height: 6),
          SegmentedMeter(value: ratio, segments: 24, height: 12),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: collapsed ? 'header_expand'.tr : 'header_collapse'.tr,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, collapsed ? 6 : 10, 12, collapsed ? 6 : 8),
              child: body,
            ),
          ),
        ),
        if (notice case final n?)
          Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: n),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.icon});

  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.muted),
        const SizedBox(width: 4),
        Text(
          value,
          style: pixelStyle(null, size: 17, color: Theme.of(context).colorScheme.onSurface),
        ),
      ],
    );
  }
}

/// Switches between a game's main set and its subsets (e.g. "Shiny").
class _SetPicker extends StatelessWidget {
  const _SetPicker({required this.sets, required this.selectedId, required this.onSelected});

  final List<SystemGame> sets;
  final int selectedId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Semantics(
      container: true,
      label: 'achievement_set'.tr,
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          itemCount: sets.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final set = sets[i];
            final selected = set.id == selectedId;
            final color = selected ? colors.gold : colors.muted;
            return Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                onTap: selected ? null : () => onSelected(set.id),
                borderRadius: BorderRadius.circular(kRadius),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? colors.gold.withValues(alpha: 0.12) : null,
                    border: Border.all(color: selected ? colors.gold : colors.edge, width: 2),
                    borderRadius: BorderRadius.circular(kRadius),
                  ),
                  child: Text(
                    subsetName(set.title) ?? 'set_main'.tr,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Softcore / hardcore tag. Hardcore is the ember colour: it's the stakes-on mode.
class _ModeTag extends StatelessWidget {
  const _ModeTag({required this.hardcore});

  final bool hardcore;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final color = hardcore ? colors.ember : colors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(kRadius),
      ),
      child: Text(
        hardcore ? 'mode_hardcore'.tr : 'mode_softcore'.tr,
        style: pixelStyle(null, size: 12, color: color),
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
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final a = achievement;
    final unlocked = a.isUnlocked(hardcore: hardcore);
    final (IconData? typeIcon, Color? typeColor, String? typeLabel) = switch (a.type) {
      AchievementType.progression => (Icons.flag, colors.muted, 'type_progression'.tr),
      AchievementType.winCondition => (Icons.emoji_events, colors.gold, 'type_win'.tr),
      AchievementType.missable => (Icons.warning_amber_rounded, colors.ember, 'type_missable'.tr),
      AchievementType.normal => (null, null, null),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BadgeFrame(
            earned: unlocked,
            size: 52,
            child: _Badge(
              url: a.badgeName.isEmpty ? null : (unlocked ? a.badgeUrl : a.lockedBadgeUrl),
              unlocked: unlocked,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: unlocked ? null : textTheme.titleSmall?.color?.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
                if (typeIcon != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(typeIcon, size: 14, color: typeColor),
                      const SizedBox(width: 4),
                      Text(typeLabel!, style: textTheme.labelSmall?.copyWith(color: typeColor)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          PointsCoin(points: a.points, earned: unlocked),
        ],
      ),
    );
  }
}

/// The one animated moment: the banner drops in when something unlocks.
class _UnlockBanner extends StatelessWidget {
  const _UnlockBanner({super.key, required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final banner = Material(
      color: colors.bannerBackground,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: colors.gold, width: 3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            BadgeFrame(
              earned: true,
              size: 60,
              child: _Badge(
                url: achievement.badgeName.isEmpty ? null : achievement.badgeUrl,
                unlocked: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'achievement_unlocked'.tr,
                    style: pixelStyle(null, size: 20, color: colors.gold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    achievement.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            PointsCoin(points: achievement.points, earned: true),
          ],
        ),
      ),
    );

    if (reduceMotion) return banner;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, -40 * (1 - t)), child: child),
      ),
      child: banner,
    );
  }
}

/// One line at the bottom of the companion: battery, clock, temperatures,
/// CPU/GPU speed and RAM. Values the device doesn't expose are left out.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.stats});

  final DeviceStats stats;

  /// CPU temperature from which the value is shown as a warning.
  static const double hotCpuC = 80;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final warn = colors.ember;
    final s = stats;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.now(),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

    final battery = s.batteryLevel;
    final cpuTemp = s.cpuTempC;
    final cpuFreq = s.cpuFreqMhz;
    final gpuFreq = s.gpuFreqMhz;
    final gpuBusy = s.gpuBusy;
    final ramUsed = s.ramUsedMb;
    final ramTotal = s.ramTotalMb;
    final batteryTemp = s.batteryTempC;

    final items = <Widget>[
      if (battery != null)
        _StatItem(
          icon: s.charging
              ? Icons.battery_charging_full
              : battery <= 15
              ? Icons.battery_alert
              : Icons.battery_full,
          text: '$battery%',
          color: !s.charging && battery <= 15 ? warn : null,
        ),
      _StatItem(icon: Icons.schedule, text: time),
      if (cpuTemp != null)
        _StatItem(
          icon: Icons.thermostat,
          label: 'CPU',
          text: '${cpuTemp.round()}°',
          color: cpuTemp >= hotCpuC ? warn : null,
        ),
      if (cpuFreq != null) _StatItem(icon: Icons.memory, text: _ghz(cpuFreq)),
      if (gpuFreq != null)
        _StatItem(
          icon: Icons.videogame_asset_outlined,
          label: 'GPU',
          text: gpuBusy == null ? '$gpuFreq MHz' : '$gpuFreq MHz $gpuBusy%',
        ),
      if (ramUsed != null && ramTotal != null)
        _StatItem(icon: Icons.storage, label: 'RAM', text: '${_gb(ramUsed)}/${_gb(ramTotal)} GB'),
      if (batteryTemp != null)
        _StatItem(
          icon: Icons.device_thermostat,
          label: 'stats_battery_temp'.tr,
          text: '${batteryTemp.round()}°',
        ),
      if (s.isThrottling)
        _StatItem(icon: Icons.local_fire_department, text: 'stats_hot'.tr, color: warn),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(top: BorderSide(color: colors.edge, width: 2)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              for (final item in items)
                Padding(padding: const EdgeInsets.only(right: 16), child: item),
            ],
          ),
        ),
      ),
    );
  }

  /// "2.4 GHz" in English, "2,4 GHz" in Spanish.
  static String _ghz(int mhz) => '${_decimal(mhz / 1000)} GHz';

  static String _gb(int mb) => _decimal(mb / 1024);

  static String _decimal(double v) {
    final text = v.toStringAsFixed(1);
    return Get.locale?.languageCode == 'es' ? text.replaceAll('.', ',') : text;
  }
}

/// Icon, optional small label, and the value in the pixel face.
class _StatItem extends StatelessWidget {
  const _StatItem({required this.icon, required this.text, this.label, this.color});

  final IconData icon;
  final String text;
  final String? label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final label = this.label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color ?? colors.muted),
        const SizedBox(width: 4),
        if (label != null) ...[
          Text(
            label,
            style: TextStyle(fontFamily: kBodyFont, fontSize: 12, color: color ?? colors.muted),
          ),
          const SizedBox(width: 4),
        ],
        Text(text, style: pixelStyle(null, size: 15, color: color ?? onSurface)),
      ],
    );
  }
}

/// Achievement badge from RetroAchievements, or a trophy icon when there is
/// none (demo data) or it fails to load.
class _Badge extends StatelessWidget {
  const _Badge({required this.url, required this.unlocked});

  final String? url;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final fallback = ColoredBox(
      color: colors.panel,
      child: Center(
        child: Icon(
          unlocked ? Icons.emoji_events : Icons.lock_outline,
          size: 26,
          color: unlocked ? colors.gold : colors.muted,
        ),
      ),
    );
    final u = url;
    if (u == null) return fallback;
    return Image.network(u, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback);
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text, this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BadgeFrame(
                earned: true,
                size: 64,
                child: ColoredBox(
                  color: colors.panel,
                  child: Icon(icon, size: 32, color: colors.gold),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: pixelStyle(
                  textTheme.titleLarge,
                  size: 22,
                  color: textTheme.titleLarge?.color,
                ),
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(text, textAlign: TextAlign.center, style: textTheme.bodyMedium),
              ],
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// The companion as a page of the setup app, for people who want their
/// achievements on the main screen (or have only one screen). It gets its own
/// controller, removed when the page closes.
class CompanionInApp extends StatefulWidget {
  const CompanionInApp({super.key});

  @override
  State<CompanionInApp> createState() => _CompanionInAppState();
}

class _CompanionInAppState extends State<CompanionInApp> {
  @override
  void initState() {
    super.initState();
    putCompanionController();
  }

  @override
  void dispose() {
    Get.delete<CompanionController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const CompanionView(inApp: true);
}

/// "Live" tag next to the game title while the emulator is pinging RA.
class _LiveTag extends StatelessWidget {
  const _LiveTag();

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: colors.gold, borderRadius: BorderRadius.circular(kRadius)),
      child: Text(
        'live'.tr,
        style: pixelStyle(null, size: 12, color: Theme.of(context).colorScheme.onPrimary),
      ),
    );
  }
}

/// Shown under the last game when nothing is running.
class _NotPlaying extends StatelessWidget {
  const _NotPlaying({required this.lastSeen});

  final DateTime? lastSeen;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final seen = lastSeen;
    final text = seen == null
        ? 'not_playing'.tr
        : 'not_playing_since'.trParams({'when': _when(context, seen.toLocal())});
    return Row(
      children: [
        Icon(Icons.pause_circle_outline, size: 16, color: colors.muted),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      ],
    );
  }

  /// Time only for today, date and time otherwise.
  static String _when(BuildContext context, DateTime t) {
    final l = MaterialLocalizations.of(context);
    final time = l.formatTimeOfDay(
      TimeOfDay.fromDateTime(t),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final now = DateTime.now();
    final today = t.year == now.year && t.month == now.month && t.day == now.day;
    return today ? time : '${l.formatShortDate(t)} $time';
  }
}

/// Nothing live: when RetroAchievements last saw activity, why it may see
/// nothing, and a way to pick the game by hand.
class _StaleNotice extends StatelessWidget {
  const _StaleNotice({
    required this.lastSeen,
    required this.emulator,
    required this.canDetect,
    required this.onPick,
    required this.onAllow,
  });

  final DateTime? lastSeen;

  /// Name of an emulator on screen, if one was found.
  final String? emulator;

  /// Usage access is granted, so an open emulator would be found.
  final bool canDetect;
  final VoidCallback onPick;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final emulator = this.emulator;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NotPlaying(lastSeen: lastSeen),
        const SizedBox(height: 4),
        Text(
          emulator == null
              ? 'stale_hint'.tr
              : 'stale_emulator'.trParams({'emulator': emulator}),
          style: textTheme.bodySmall?.copyWith(
            color: emulator == null ? null : colors.ember,
          ),
        ),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.search, size: 18),
              label: Text('pick_game'.tr),
            ),
            if (!canDetect)
              TextButton.icon(
                onPressed: onAllow,
                icon: const Icon(Icons.radar, size: 18),
                label: Text('allow_detection'.tr),
              ),
          ],
        ),
      ],
    );
  }
}

/// The current game was pinned by hand.
class _PinnedNotice extends StatelessWidget {
  const _PinnedNotice({required this.onUnpin});

  final VoidCallback onUnpin;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    return Row(
      children: [
        Icon(Icons.push_pin, size: 16, color: colors.gold),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'pinned_text'.tr,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        TextButton(onPressed: onUnpin, child: Text('unpin'.tr)),
      ],
    );
  }
}

/// While a game is pinned, RetroAchievements saw another one being played.
class _DetectedStrip extends StatelessWidget {
  const _DetectedStrip({
    required this.title,
    required this.onSwitch,
    required this.onDismiss,
  });

  final String title;
  final VoidCallback onSwitch;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            const Icon(Icons.sports_esports, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'detected_text'.trParams({'title': title}),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: onDismiss,
              child: Text('detected_dismiss'.tr),
            ),
            TextButton(onPressed: onSwitch, child: Text('detected_switch'.tr)),
          ],
        ),
      ),
    );
  }
}

/// Search box that keeps its text when the page is rebuilt or reopened.
class _SearchField extends StatefulWidget {
  const _SearchField({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    onChanged: widget.onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      isDense: true,
      prefixIcon: const Icon(Icons.search, size: 20),
      hintText: 'search_hint'.tr,
    ),
  );
}
