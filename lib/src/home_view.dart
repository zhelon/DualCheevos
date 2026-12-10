// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app_theme.dart';
import 'companion_view.dart';
import 'game_widgets.dart';
import 'home_controller.dart';
import 'links.dart';
import 'models.dart';
import 'settings_store.dart';

/// The support section, so the app bar's heart can scroll to it.
final _supportKey = GlobalKey();

/// Setup screen (normally on the main/top display).
/// All the logic is in [HomeController].
class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: const Padding(padding: EdgeInsets.all(10), child: AppLogo()),
        title: const Text(kAppName),
        actions: [
          IconButton(
            tooltip: 'support_section'.tr,
            icon: Icon(Icons.coffee, color: GameColors.of(context).gold),
            onPressed: () => Scrollable.ensureVisible(
              _supportKey.currentContext!,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
            ),
          ),
          Obx(() {
            final open = c.companionOpen.value;
            final colors = GameColors.of(context);
            return IconButton(
              tooltip: open ? 'close_companion'.tr : 'open_companion'.tr,
              icon: Icon(
                open ? Icons.stop : Icons.play_arrow,
                color: open ? colors.ember : colors.gold,
              ),
              onPressed: open || c.canOpenCompanion ? c.toggleCompanion : null,
            );
          }),
        ],
      ),
      // Not a ListView: every section must be built so the app bar can scroll to support.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('home_tagline'.tr, style: textTheme.bodyLarge),
            const SizedBox(height: 16),

            // --- Account ---
            _Section(
              icon: Icons.person,
              title: 'account_section'.tr,
              children: [Obx(() => c.showAccountForm ? const _AccountForm() : const _SignedIn())],
            ),

            // --- Companion ---
            _Section(
              icon: Icons.splitscreen,
              title: 'companion_section'.tr,
              children: [
                Obx(
                  () => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('hardcore_mode'.tr),
                    subtitle: Text('hardcore_mode_hint'.tr),
                    value: c.settings.value.hardcore,
                    onChanged: c.setHardcore,
                  ),
                ),
                Obx(
                  () => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('show_device_stats'.tr),
                    subtitle: Text('show_device_stats_hint'.tr),
                    value: c.settings.value.showDeviceStats,
                    onChanged: c.setShowDeviceStats,
                  ),
                ),
                Obx(
                  () => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('refresh_every'.tr),
                    trailing: DropdownButton<int>(
                      value: c.settings.value.pollSeconds,
                      items: const [30, 60, 120]
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text('seconds_short'.trParams({'s': '$s'})),
                            ),
                          )
                          .toList(),
                      onChanged: c.setPollSeconds,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Obx(() {
                  final screens = c.screens.toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (screens.isEmpty)
                        Text('no_displays'.tr)
                      else
                        RadioGroup<int>(
                          groupValue: c.selectedDisplay.value,
                          onChanged: c.selectDisplay,
                          child: Column(
                            children: [
                              for (final d in screens)
                                RadioListTile<int>(
                                  contentPadding: EdgeInsets.zero,
                                  value: d.id,
                                  title: Text(
                                    (d.isDefault ? 'display_main' : 'display_second').trParams({
                                      'size': d.size,
                                    }),
                                  ),
                                  subtitle: Text(d.name),
                                ),
                            ],
                          ),
                        ),
                      if (screens.length < 2) Text('one_display'.tr, style: textTheme.bodySmall),
                    ],
                  );
                }),
                const SizedBox(height: 12),
                Obx(
                  () => FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: c.canOpenCompanion ? c.openCompanion : null,
                    icon: const Icon(Icons.play_arrow),
                    label: Text('open_companion'.tr),
                  ),
                ),
                const SizedBox(height: 8),
                // For people who want their achievements on this screen, or have only one.
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: (_) => const CompanionInApp())),
                  icon: const Icon(Icons.emoji_events_outlined),
                  label: Text('view_here'.tr),
                ),
              ],
            ),

            // --- Appearance ---
            _Section(
              icon: Icons.palette_outlined,
              title: 'appearance_section'.tr,
              children: [
                Obx(
                  () => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('theme'.tr),
                    trailing: DropdownButton<ThemeMode>(
                      value: c.settings.value.themeMode,
                      items: [
                        DropdownMenuItem(value: ThemeMode.system, child: Text('theme_system'.tr)),
                        DropdownMenuItem(value: ThemeMode.light, child: Text('theme_light'.tr)),
                        DropdownMenuItem(value: ThemeMode.dark, child: Text('theme_dark'.tr)),
                      ],
                      onChanged: c.setThemeMode,
                    ),
                  ),
                ),
                Obx(
                  () => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('language'.tr),
                    trailing: DropdownButton<AppLanguage>(
                      value: c.settings.value.language,
                      items: [
                        DropdownMenuItem(
                          value: AppLanguage.system,
                          child: Text('language_system'.tr),
                        ),
                        // Language names are always shown in their own language.
                        const DropdownMenuItem(value: AppLanguage.en, child: Text('English')),
                        const DropdownMenuItem(value: AppLanguage.es, child: Text('Español')),
                      ],
                      onChanged: c.setLanguage,
                    ),
                  ),
                ),
              ],
            ),

            // --- Support ---
            _Section(
              key: _supportKey,
              icon: Icons.favorite_border,
              title: 'support_section'.tr,
              children: [
                Text('support_text'.trParams({'app': kAppName})),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => c.openLink(kKofiUrl),
                      icon: const Icon(Icons.coffee),
                      label: Text('support_kofi'.tr),
                    ),
                  ],
                ),
              ],
            ),

            // --- About / credits (keep this: see NOTICE, GPL-3.0 section 7 terms) ---
            const SizedBox(height: 8),
            Text(
              'about'.trParams({'app': kAppName, 'version': kAppVersion, 'author': kAuthor}),
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: () => c.openLink(kWebsiteUrl),
                  child: const Text('sebappz.com'),
                ),
                // The project link the NOTICE asks to keep next to the credits.
                TextButton(onPressed: () => c.openLink(kRepoUrl), child: const Text('GitHub')),
                Obx(
                  () => TextButton(
                    onPressed: c.checkingUpdate.value ? null : c.checkForUpdate,
                    child: Text('check_updates'.tr),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Username + Web API key form. Shown until the account works, or while changing it.
class _AccountForm extends GetView<HomeController> {
  const _AccountForm();

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: c.userCtrl,
          autocorrect: false,
          decoration: InputDecoration(labelText: 'username'.tr),
        ),
        const SizedBox(height: 8),
        Obx(
          () => TextField(
            controller: c.keyCtrl,
            autocorrect: false,
            enableSuggestions: false,
            obscureText: c.obscureKey.value,
            decoration: InputDecoration(
              labelText: 'api_key'.tr,
              suffixIcon: IconButton(
                icon: Icon(c.obscureKey.value ? Icons.visibility : Icons.visibility_off),
                onPressed: c.toggleObscureKey,
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => c.openLink(kRaSettingsUrl),
            child: Text('api_key_help'.tr),
          ),
        ),
        Obx(() {
          final checking = c.checking.value;
          final status = c.status.value;
          return Row(
            children: [
              FilledButton(
                onPressed: checking ? null : c.saveAndCheck,
                child: Text(checking ? 'checking'.tr : 'save_and_test'.tr),
              ),
              if (c.editingAccount.value) ...[
                const SizedBox(width: 8),
                TextButton(onPressed: c.cancelEditAccount, child: Text('cancel'.tr)),
              ],
              const SizedBox(width: 12),
              if (status != null)
                Expanded(
                  child: Text(
                    status.text,
                    style: TextStyle(
                      color: c.statusOk.value
                          ? GameColors.of(context).gold
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          );
        }),
        const SizedBox(height: 4),
        Text('key_privacy'.tr, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// Shown once the account has been checked and saved.
class _SignedIn extends GetView<HomeController> {
  const _SignedIn();

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = GameColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Player card: RetroAchievements avatar and username.
        Obx(() {
          final user = c.settings.value.username;
          return Row(
            children: [
              BadgeFrame(
                earned: true,
                size: 64,
                child: Image.network(
                  raUserPicUrl(user),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(Icons.person, color: colors.gold),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pixelStyle(textTheme.headlineSmall, size: 26, color: colors.gold),
                    ),
                    const SizedBox(height: 2),
                    Text('signed_in'.tr, style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          );
        }),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(onPressed: c.editAccount, child: Text('change_account'.tr)),
            TextButton(onPressed: c.confirmSignOut, child: Text('sign_out'.tr)),
          ],
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.icon, required this.title, required this.children});

  final IconData icon;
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
            SectionTitle(icon: icon, text: title),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}
