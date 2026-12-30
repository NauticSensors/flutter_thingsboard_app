import 'package:flutter/foundation.dart';
import 'package:open_settings_plus/open_settings_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Opens the settings of the phone where the user can switch on notifications:
/// after a refusal iOS does not ask again, and Android asks only one more time.
///
/// Android has a page for the notifications of one app. iOS has a link for that
/// too (`app-settings:notifications`), but it opened the first page of the
/// settings in the simulators of iOS 17, 26 and 27. The page of the app itself,
/// one tap further, does work.
Future<void> openNotificationSettings() async {
  try {
    if (defaultTargetPlatform == TargetPlatform.android &&
        await const OpenSettingsPlusAndroid().appNotification()) {
      return;
    }
  } catch (_) {
    // Below: the page of the app.
  }
  await openAppSettings();
}
