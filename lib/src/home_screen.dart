// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_theme.dart';
import 'display_service.dart';
import 'links.dart';
import 'ra_client.dart';
import 'settings_store.dart';

/// Setup screen (normally on the main/top display).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = SettingsStore();
  final _displays = const DisplayService();
  final _userCtrl = TextEditingController();
  final _keyCtrl = TextEditingController();

  AppSettings _settings = const AppSettings();
  List<DisplayInfo> _screens = const [];
  int? _selectedDisplay;
  bool _obscureKey = true;
  bool _checking = false;
  String? _status;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await _store.load();
    List<DisplayInfo> screens = const [];
    try {
      screens = await _displays.listDisplays();
    } on PlatformException {
      // Not on Android or the channel failed: the companion can still open here.
    } on MissingPluginException {
      // Same as above.
    }
    if (!mounted) return;
    setState(() {
      _settings = s;
      _userCtrl.text = s.username;
      _keyCtrl.text = s.apiKey;
      _screens = screens;
      _selectedDisplay = DisplayService.pickDefault(screens, s.companionDisplayId)?.id;
    });
  }

  Future<void> _saveAndCheck() async {
    final next = _settings.copyWith(username: _userCtrl.text.trim(), apiKey: _keyCtrl.text.trim());
    if (!next.hasCredentials) {
      setState(() {
        _status = 'Enter your username and Web API key.';
        _statusOk = false;
      });
      return;
    }
    setState(() {
      _checking = true;
      _status = null;
    });
    final client = RaClient(username: next.username, apiKey: next.apiKey);
    try {
      final presence = await client.getPresence();
      await _store.save(next);
      if (!mounted) return;
      setState(() {
        _settings = next;
        _status = 'Connected as ${presence.user.isEmpty ? next.username : presence.user}.';
        _statusOk = true;
      });
    } on RaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = e.message;
        _statusOk = false;
      });
    } finally {
      client.close();
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _updateSettings(AppSettings next) async {
    setState(() => _settings = next);
    await _store.save(next);
  }

  Future<void> _openCompanion() async {
    final id = _selectedDisplay;
    if (id == null) return;
    await _updateSettings(_settings.copyWith(companionDisplayId: id));
    try {
      await _displays.launchCompanion(id);
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the companion: ${e.message}')),
      );
    }
  }

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text(kAppName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Your RetroAchievements on the second screen while you play.',
              style: textTheme.bodyLarge),
          const SizedBox(height: 16),

          // --- Account ---
          _Section(
            title: 'RetroAchievements account',
            children: [
              TextField(
                controller: _userCtrl,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _keyCtrl,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'Web API key',
                  suffixIcon: IconButton(
                    icon: Icon(_obscureKey ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _open(kRaSettingsUrl),
                  child: const Text('Where do I find my Web API key?'),
                ),
              ),
              Row(
                children: [
                  FilledButton(
                    onPressed: _checking ? null : _saveAndCheck,
                    child: Text(_checking ? 'Checking…' : 'Save & test'),
                  ),
                  const SizedBox(width: 12),
                  if (_status != null)
                    Expanded(
                      child: Text(
                        _status!,
                        style: TextStyle(
                          color: _statusOk ? kGold : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Your key is stored only on this device and is only sent to retroachievements.org.',
                style: textTheme.bodySmall,
              ),
            ],
          ),

          // --- Companion ---
          _Section(
            title: 'Companion screen',
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hardcore mode'),
                subtitle: const Text('Only count hardcore unlocks'),
                value: _settings.hardcore,
                onChanged: (v) => _updateSettings(_settings.copyWith(hardcore: v)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Refresh every'),
                trailing: DropdownButton<int>(
                  value: _settings.pollSeconds,
                  items: const [30, 60, 120]
                      .map((s) => DropdownMenuItem(value: s, child: Text('$s s')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _updateSettings(_settings.copyWith(pollSeconds: v));
                  },
                ),
              ),
              const SizedBox(height: 8),
              if (_screens.isEmpty)
                const Text('No displays found.')
              else
                RadioGroup<int>(
                  groupValue: _selectedDisplay,
                  onChanged: (v) => setState(() => _selectedDisplay = v),
                  child: Column(
                    children: [
                      for (final d in _screens)
                        RadioListTile<int>(
                          contentPadding: EdgeInsets.zero,
                          value: d.id,
                          title: Text(d.label),
                          subtitle: Text(d.name),
                        ),
                    ],
                  ),
                ),
              if (_screens.length < 2)
                Text(
                  'Only one screen detected. The companion will open on this screen.',
                  style: textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _selectedDisplay == null || !_settings.hasCredentials
                    ? null
                    : _openCompanion,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open companion'),
              ),
            ],
          ),

          // --- Support ---
          _Section(
            title: 'Support',
            children: [
              const Text(
                '$kAppName is free and open source, and it will stay that way. '
                'If it makes your gaming sessions better, you can buy me a coffee.',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _open(kKofiUrl),
                    icon: const Icon(Icons.coffee),
                    label: const Text('Support on Ko-fi'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(kRepoUrl),
                    icon: const Icon(Icons.code),
                    label: const Text('Source code'),
                  ),
                ],
              ),
            ],
          ),

          // --- About / credits (keep this: see NOTICE, GPL-3.0 section 7 terms) ---
          const SizedBox(height: 8),
          Text(
            '$kAppName $kAppVersion · Created by $kAuthor · GPL-3.0\n'
            'Unofficial app. Not affiliated with RetroAchievements or any device maker.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}
