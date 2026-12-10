// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Sebastian Orrego (Sebappz)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'appearance_service.dart';
import 'display_service.dart';
import 'links.dart';
import 'ra_client.dart';
import 'settings_store.dart';
import 'translations.dart';
import 'update_service.dart';

/// State and actions of the setup screen.
class HomeController extends GetxController {
  HomeController({
    required SettingsStore store,
    required RaClient client,
    required DisplayService displays,
    required AppearanceService appearance,
    UpdateService? updates,
  })  : _store = store,
        _client = client,
        _displays = displays,
        _appearance = appearance,
        _updates = updates;

  final SettingsStore _store;
  final RaClient _client;
  final DisplayService _displays;
  final AppearanceService _appearance;

  /// Null turns update checks off (tests, builds not from GitHub).
  final UpdateService? _updates;

  final userCtrl = TextEditingController();
  final keyCtrl = TextEditingController();

  final settings = const AppSettings().obs;
  final screens = <DisplayInfo>[].obs;
  final selectedDisplay = RxnInt();
  final obscureKey = true.obs;
  final checking = false.obs;
  final status = Rxn<TrText>();
  final statusOk = false.obs;

  /// The companion is running on some screen (see [toggleCompanion]).
  final companionOpen = false.obs;

  /// True while looking for a new version on GitHub.
  final checkingUpdate = false.obs;

  /// True while the user is changing the account after having signed in.
  final editingAccount = false.obs;

  /// Show the username/key form (no account yet, or changing it).
  bool get showAccountForm => !settings.value.hasCredentials || editingAccount.value;

  /// No account needed: without one the companion explains what to do and offers a demo.
  bool get canOpenCompanion => selectedDisplay.value != null;

  @override
  void onInit() {
    super.onInit();
    _displays.listenCompanion((open) {
      if (!isClosed) companionOpen.value = open;
    });
    load();
  }

  @override
  void onReady() {
    super.onReady();
    // Once per launch of the setup screen; quiet unless there is something new.
    checkForUpdate(quiet: true);
  }

  @override
  void onClose() {
    userCtrl.dispose();
    keyCtrl.dispose();
    super.onClose();
  }

  Future<void> load() async {
    final s = await _store.load();
    List<DisplayInfo> found = const [];
    try {
      found = await _displays.listDisplays();
    } on PlatformException {
      // Not on Android or the channel failed: the companion can still open here.
    } on MissingPluginException {
      // Same as above.
    }
    if (isClosed) return;
    settings.value = s;
    userCtrl.text = s.username;
    keyCtrl.text = s.apiKey;
    screens.assignAll(found);
    selectedDisplay.value = DisplayService.pickDefault(found, s.companionDisplayId)?.id;
    await refreshCompanionOpen();
  }

  /// Asks Android whether the companion is running.
  Future<void> refreshCompanionOpen() async {
    try {
      final open = await _displays.isCompanionOpen();
      if (!isClosed) companionOpen.value = open;
    } on PlatformException {
      // Unknown: keep what we had.
    } on MissingPluginException {
      // Not on Android.
    }
  }

  /// App bar button: closes the companion if it's open, opens it otherwise.
  Future<void> toggleCompanion() async {
    if (!companionOpen.value) return openCompanion();
    try {
      await _displays.closeCompanion();
      if (!isClosed) companionOpen.value = false;
    } on PlatformException catch (e) {
      Get.snackbar(
        'companion'.tr,
        'companion_close_failed'.trParams({'error': e.message ?? e.code}),
        snackPosition: SnackPosition.BOTTOM,
      );
    } on MissingPluginException {
      companionOpen.value = false;
    }
  }

  void toggleObscureKey() => obscureKey.toggle();

  void selectDisplay(int? id) => selectedDisplay.value = id;

  Future<void> saveAndCheck() async {
    final next = settings.value.copyWith(
      username: userCtrl.text.trim(),
      apiKey: keyCtrl.text.trim(),
    );
    if (!next.hasCredentials) {
      status.value = const TrText('enter_credentials');
      statusOk.value = false;
      return;
    }
    checking.value = true;
    status.value = null;
    try {
      await _client.getPresence(username: next.username, apiKey: next.apiKey);
      await _store.save(next);
      if (isClosed) return;
      settings.value = next;
      // The account card now shows who is signed in.
      status.value = null;
      statusOk.value = true;
      editingAccount.value = false;
    } on RaApiException catch (e) {
      if (isClosed) return;
      status.value = e.text;
      statusOk.value = false;
    } finally {
      if (!isClosed) checking.value = false;
    }
  }

  /// Shows the form again, filled with the saved account.
  void editAccount() {
    userCtrl.text = settings.value.username;
    keyCtrl.text = settings.value.apiKey;
    obscureKey.value = true;
    status.value = null;
    editingAccount.value = true;
  }

  void cancelEditAccount() {
    status.value = null;
    editingAccount.value = false;
  }

  /// Asks first, so a stray tap doesn't wipe the key (it's long and annoying to type again).
  Future<void> confirmSignOut() async {
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: Text('sign_out_confirm_title'.tr),
        content: Text('sign_out_confirm_text'.tr),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: Text('cancel'.tr)),
          FilledButton(onPressed: () => Get.back(result: true), child: Text('sign_out'.tr)),
        ],
      ),
    );
    if (ok == true) await signOut();
  }

  /// Forgets the username and key on this device. The companion notices on its next refresh.
  Future<void> signOut() async {
    userCtrl.clear();
    keyCtrl.clear();
    status.value = null;
    editingAccount.value = false;
    await _update(settings.value.copyWith(username: '', apiKey: ''));
  }

  Future<void> setHardcore(bool value) => _update(settings.value.copyWith(hardcore: value));

  Future<void> setShowDeviceStats(bool value) =>
      _update(settings.value.copyWith(showDeviceStats: value));

  Future<void> setPollSeconds(int? value) async {
    if (value != null) await _update(settings.value.copyWith(pollSeconds: value));
  }

  /// Saves the theme and applies it here. The companion picks it up on its next refresh.
  Future<void> setThemeMode(ThemeMode? value) async {
    if (value == null) return;
    await _update(settings.value.copyWith(themeMode: value));
    await _appearance.apply(settings.value);
  }

  /// Saves the language and applies it here. The companion picks it up on its next refresh.
  Future<void> setLanguage(AppLanguage? value) async {
    if (value == null) return;
    await _update(settings.value.copyWith(language: value));
    await _appearance.apply(settings.value);
  }

  Future<void> openCompanion() async {
    final id = selectedDisplay.value;
    if (id == null) return;
    await _update(settings.value.copyWith(companionDisplayId: id));
    try {
      final actual = await _displays.launchCompanion(id);
      if (!isClosed) companionOpen.value = true;
      // Some devices ignore the requested display. Say so instead of failing silently.
      if (actual != null && actual != id) {
        Get.snackbar(
          'companion'.tr,
          'companion_wrong_display'.trParams({'actual': '$actual', 'wanted': '$id'}),
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 8),
        );
      }
    } on PlatformException catch (e) {
      Get.snackbar(
        'companion'.tr,
        'companion_open_failed'.trParams({'error': e.message ?? e.code}),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /// Looks for a newer release on GitHub and offers to install it. With
  /// [quiet], says nothing when there is no update or the check fails.
  Future<void> checkForUpdate({bool quiet = false}) async {
    final updates = _updates;
    if (updates == null || checkingUpdate.value) return;
    checkingUpdate.value = true;
    AppUpdate? update;
    try {
      update = await updates.checkForUpdate();
    } catch (_) {
      if (!quiet && !isClosed) Get.snackbar(kAppName, 'update_check_failed'.tr);
      return;
    } finally {
      checkingUpdate.value = false;
    }
    if (isClosed) return;
    if (update == null) {
      if (!quiet) Get.snackbar(kAppName, 'update_none'.tr);
      return;
    }
    await _offerUpdate(updates, update);
  }

  Future<void> _offerUpdate(UpdateService updates, AppUpdate update) async {
    final install = await Get.dialog<bool>(AlertDialog(
      title: Text('update_title'.trParams({'version': update.version})),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('update_text'.tr),
            if (update.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(update.notes, maxLines: 12, overflow: TextOverflow.ellipsis),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: Text('update_later'.tr)),
        FilledButton(onPressed: () => Get.back(result: true), child: Text('update_install'.tr)),
      ],
    ));
    if (install != true) return;

    Get.dialog<void>(
      PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox.square(dimension: 24, child: CircularProgressIndicator()),
              const SizedBox(width: 16),
              Expanded(child: Text('update_downloading'.tr)),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
    try {
      await updates.downloadAndInstall(update);
      if (Get.isDialogOpen ?? false) Get.back<void>();
    } catch (_) {
      if (Get.isDialogOpen ?? false) Get.back<void>();
      Get.snackbar(kAppName, 'update_failed'.tr);
      await openLink(update.pageUrl);
    }
  }

  Future<void> openLink(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _update(AppSettings next) async {
    settings.value = next;
    await _store.save(next);
  }
}
