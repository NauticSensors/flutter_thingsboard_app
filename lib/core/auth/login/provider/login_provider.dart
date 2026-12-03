import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:thingsboard_app/core/auth/login/models/login_state.dart';
import 'package:thingsboard_app/core/auth/login/oauth_error_message.dart';
import 'package:thingsboard_app/core/auth/oauth2/i_oauth2_client.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/utils/app_languages.dart';
import 'package:thingsboard_app/utils/providers/app_language/app_language_provider.dart';
import 'package:thingsboard_app/utils/services/communication/events/user_loaded_event.dart';
import 'package:thingsboard_app/utils/services/communication/i_communication_service.dart';
import 'package:thingsboard_app/utils/services/device_info/i_device_info_service.dart';
import 'package:thingsboard_app/utils/services/firebase/i_firebase_service.dart';
import 'package:thingsboard_app/utils/services/notification_service.dart';
import 'package:thingsboard_app/utils/services/overlay_service/i_overlay_service.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';
import 'package:thingsboard_client/thingsboard_client.dart';

part 'login_provider.g.dart';

@riverpod
class Login extends _$Login {
  final _tbClient = getIt<ITbClientService>().client;
  final _deviceInfoService = getIt<IDeviceInfoService>();
  late final StreamSubscription<UserLoadedEvent> _listener;
  final _overlayService = getIt<IOverlayService>();
  @override
  LoginState build() {
    _listener = getIt<ICommunicationService>().on<UserLoadedEvent>().listen((
      _,
    ) async {
      await handleUserLoaded();
    });
    ref.onDispose(() => _listener.cancel());
    Future(() => handleUserLoaded());
    return const LoginState(isUserLoaded: false);
  }

  Future<void> logout() async {
    if (getIt<IFirebaseService>().apps.isNotEmpty &&
        state.isFullyAuthenticated()) {
      // BlueStar: signing off push notifications must never keep the user
      // logged in. Without an APNs token, deleteToken throws, and a call that
      // never answers would hang the button.
      try {
        await getIt<NotificationService>().logout().timeout(
          const Duration(seconds: 5),
        );
      } catch (e) {
        log('Could not sign off push notifications: $e');
      }
    }
    await _tbClient.logout(requestConfig: RequestConfig(ignoreErrors: true));
  }

  Future<void> handleUserLoaded() async {
    log('handle user loaded: ${_tbClient.getAuthUser()?.userId}');

    if (!_tbClient.isAuthenticated()) {
      // BlueStar: nobody is logged in (any more), so follow the phone again
      // instead of keeping the language of the last user.
      await _showAppIn(null);
      state = const LoginState(isUserLoaded: false);
      return;
    }
    if (_tbClient.isPreVerificationToken() ||
        _tbClient.isMfaConfigurationToken()) {
      state = state.copyWith(
        isUserLoaded: true,
        userScope: _tbClient.getAuthUser()?.authority,
        user: null,
      );
      return;
    }
    await _onFullyLoggedIn();
  }

  Future<bool> login(String email, String password) async {
    try {
      final res = await _tbClient.login(LoginRequest(email, password));
      final user = _tbClient.getAuthUser();
      if (user != null &&
          (user.isMfaConfigurationToken() || user.isPreVerificationToken())) {
        return false;
      }
    } catch (e) {
      return false;
    }
    return true;
  }

  Future<void> loadUser() async {
    final mobileInfo = await _tbClient.getMobileService().getUserMobileInfo(
      MobileInfoQuery(
        platformType: _deviceInfoService.getPlatformType(),
        packageName: _deviceInfoService.getApplicationId(),
      ),
    );

    var userInfo = await _tbClient.getUserService().getUser();
    var profileLanguage = appLanguageFromProfile(
      userInfo.additionalInfo?['lang']?.toString(),
    );

    // BlueStar: a profile without a language gets the language the app is
    // shown in on this phone. The server needs it to send alarm messages in
    // the user's language, and the web UI and the dashboards then follow the
    // app. Upstream switches to English here.
    if (profileLanguage == null) {
      final deviceLanguage = appLanguageForDevice(
        WidgetsBinding.instance.platformDispatcher.locales,
      );
      final saved = await _rememberLanguage(userInfo, deviceLanguage);
      if (saved != null) {
        userInfo = saved;
        profileLanguage = deviceLanguage;
      }
    }
    await _showAppIn(profileLanguage);

    state = state.copyWith(
      isUserLoaded: true,
      user: userInfo,
      userScope: userInfo.authority,
      mobileLoginInfo: mobileInfo,
    );
  }

  /// Shows the app in [language], or in the phone's language when it is null.
  Future<void> _showAppIn(Locale? language) async {
    ref.read(appLanguageProvider.notifier).state = language;
    await S.load(
      language ??
          appLanguageForDevice(
            WidgetsBinding.instance.platformDispatcher.locales,
          ),
    );
  }

  /// Stores [language] in the user's ThingsBoard profile and returns the
  /// saved user, or null when that failed. A failure must never keep the user
  /// out of the app: the next start simply tries again.
  Future<User?> _rememberLanguage(User user, Locale language) async {
    try {
      user.additionalInfo ??= {};
      user.additionalInfo!['lang'] = profileLanguageOf(language);
      return await _tbClient.getUserService().saveUser(user);
    } catch (e) {
      // Keep the user in memory as the server has it: without a language.
      user.additionalInfo?.remove('lang');
      log('Could not store the language in the profile: $e');
      return null;
    }
  }

  Future<void> _onFullyLoggedIn() async {
    await loadUser();
    if (getIt<IFirebaseService>().apps.isNotEmpty) {
      await getIt<NotificationService>().init();
    }
  }

  Future<void> twoFaConfirmed(LoginResponse response) async {
    await _onFullyLoggedIn();
  }

  Future<bool> oauthLogin(String url) async {
    try {
      final result = await getIt<IOAuth2Client>().authenticate(url);
      if (result.success) {
        await _tbClient.setUserFromJwtToken(
          result.accessToken,
          result.refreshToken,
          true,
        );
        return true;
      } else {
        final error = result.error!;
        _overlayService.showErrorNotification(
          (context) => oauthErrorMessage(context, error),
          duration: oauthErrorDuration(error),
        );
      }
    } catch (e) {
      _overlayService.showErrorNotification((_) => e.toString());
    }
    return false;
  }
}
