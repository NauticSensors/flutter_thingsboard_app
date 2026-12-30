import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:thingsboard_app/config/routes/router.dart';
import 'package:thingsboard_app/config/routes/v2/router_2.dart';
import 'package:thingsboard_app/config/themes/app_colors.dart';
import 'package:thingsboard_app/core/logger/tb_logger.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/modules/notification/service/i_notifications_local_service.dart';
import 'package:thingsboard_app/modules/notification/service/notifications_local_service.dart';
import 'package:thingsboard_app/thingsboard_client.dart';
import 'package:thingsboard_app/utils/services/local_database/i_local_database_service.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';
import 'package:thingsboard_app/utils/utils.dart';

class NotificationService {
  static FirebaseMessaging _messaging = FirebaseMessaging.instance;
  late NotificationDetails _notificationDetails;
  final TbLogger _log = getIt();
  final ThingsboardClient _tbClient = getIt<ITbClientService>().client;
  final INotificationsLocalService _localService = NotificationsLocalService();
  StreamSubscription? _foregroundMessageSubscription;
  StreamSubscription? _onMessageOpenedAppSubscription;
  StreamSubscription? _onTokenRefreshSubscription;

  String? _fcmToken;

  /// BlueStar: whether this phone shows notifications of the app. Null as long
  /// as that is not known: nobody is logged in, or the question is still open.
  final ValueNotifier<bool?> notificationsAllowed = ValueNotifier(null);

  /// BlueStar: whether the app says that notifications are off. It does so
  /// until the user answers that this is fine, see [acceptNotificationsOff].
  final ValueNotifier<bool> showNotificationsOff = ValueNotifier(false);

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    _log.debug('NotificationService::init()');

    final message = await FirebaseMessaging.instance.getInitialMessage();
    if (message != null) {
      NotificationService.handleClickOnNotification(message.data);
    }

    _onMessageOpenedAppSubscription = FirebaseMessaging.onMessageOpenedApp
        .listen((message) {
          NotificationService.handleClickOnNotification(message.data);
        });

    // BlueStar: Android asks a second time after one refusal. Not when the user
    // said that it is fine without notifications.
    final settings =
        await _isNotificationsOffAccepted()
            ? await _messaging.getNotificationSettings()
            : await _requestPermission();
    _log.debug(
      'Notification authorizationStatus: ${settings.authorizationStatus}',
    );
    // BlueStar: the two branches are methods, because the user can also switch
    // notifications on or off later on, see [checkPermission].
    notificationsAllowed.value = _isAllowed(settings);
    await _updateShowNotificationsOff();
    if (_isAllowed(settings)) {
      await _signOnPhone();
    } else {
      await _signOffPhone();
    }
  }

  bool _isAllowed(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  /// BlueStar: call this when the app comes back to the front. The user may
  /// have switched notifications on or off in the settings of the phone.
  Future<void> checkPermission() async {
    if (notificationsAllowed.value == null) {
      return;
    }
    try {
      final allowed = _isAllowed(await _messaging.getNotificationSettings());
      // Null: the user logged out in the meantime.
      if (notificationsAllowed.value == null ||
          notificationsAllowed.value == allowed) {
        return;
      }
      notificationsAllowed.value = allowed;
      await _updateShowNotificationsOff();
      if (allowed) {
        await _signOnPhone();
      } else {
        await _signOffPhone();
      }
    } catch (e) {
      // The next start of the app signs the phone on or off again.
      _log.debug('NotificationService: could not follow the settings: $e');
    }
  }

  /// BlueStar: the user is fine without notifications on this phone. The app
  /// does not mention it again, also not after a new login. Only when the user
  /// switches notifications on and they go off later, it says so once more.
  Future<void> acceptNotificationsOff() async {
    showNotificationsOff.value = false;
    final userId = _tbClient.getAuthUser()?.userId;
    if (userId != null) {
      await getIt<ILocalDatabaseService>().setNotificationsOffAccepted(userId);
    }
  }

  Future<bool> _isNotificationsOffAccepted() async {
    final userId = _tbClient.getAuthUser()?.userId;
    try {
      return userId != null &&
          await getIt<ILocalDatabaseService>().isNotificationsOffAccepted(
            userId,
          );
    } catch (e) {
      _log.debug('NotificationService: could not read the answer: $e');
      return false;
    }
  }

  Future<void> _updateShowNotificationsOff() async {
    final accepted = await _isNotificationsOffAccepted();
    // After the wait: the user can log out or switch on in the meantime.
    final allowed = notificationsAllowed.value;
    showNotificationsOff.value = allowed == false && !accepted;
    if (allowed == true && accepted) {
      final userId = _tbClient.getAuthUser()?.userId;
      if (userId != null) {
        await getIt<ILocalDatabaseService>().deleteNotificationsOffAccepted(
          userId,
        );
      }
    }
  }

  Future<void> _signOnPhone() async {
    // BlueStar: firebase_messaging 16 registers with APNs only once auto-init
    // is on, and Info.plist keeps it off until login. Turn it on before
    // asking for the token, and give iOS a moment to deliver the APNs token.
    await _configFirebaseMessaging();
    await _waitForApnsToken();
    await _getAndSaveToken();

    _onTokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
        .listen((token) {
          if (_fcmToken != null) {
            _tbClient.getUserService().removeMobileSession(_fcmToken!).then((
              _,
            ) {
              _fcmToken = token;
              if (_fcmToken != null) {
                _saveToken(_fcmToken!);
              }
            });
          } else {
            // BlueStar: the first token can arrive after login, when the
            // APNs token was late. Save that one too.
            _fcmToken = token;
            _saveToken(token);
          }
        });

    await _initFlutterLocalNotificationsPlugin();
    _subscribeOnForegroundMessage();
    await updateNotificationsCount();
  }

  /// BlueStar: takes this phone off the server, because it shows nothing.
  /// Google and Apple still accept messages for it, so the server would think
  /// that the user gets every alarm.
  Future<void> _signOffPhone() async {
    await _foregroundMessageSubscription?.cancel();
    await _onTokenRefreshSubscription?.cancel();
    // Off: this phone is not on the server, so don't ask Google for a token.
    // On an iPhone it is off until the phone signs on; Android starts with on.
    if (!_messaging.isAutoInitEnabled) {
      return;
    }
    try {
      await _waitForApnsToken();
      final token = await getToken();
      // Not false: the user switched notifications on again while this waited.
      if (token == null || notificationsAllowed.value != false) {
        return;
      }
      await _tbClient.getUserService().removeMobileSession(
        token,
        requestConfig: RequestConfig(ignoreErrors: true),
      );
      _fcmToken = null;
      await _messaging.setAutoInitEnabled(false);
    } catch (e) {
      // Auto-init is still on: the next start of the app tries again.
      _log.debug('NotificationService: could not sign off this phone: $e');
    }
  }

  Future<void> updateNotificationsCount() async {
    final localService = NotificationsLocalService();

    await localService.updateNotificationsCount(
      await _getNotificationsCountRemote(),
    );
  }

  Future<String?> getToken() async {
    try {
      return _fcmToken = await _messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  Future<RemoteMessage?> initialMessage() {
    return _messaging.getInitialMessage();
  }

  Future<void> logout() async {
    getIt<TbLogger>().debug('NotificationService::logout()');
    notificationsAllowed.value = null;
    showNotificationsOff.value = false;
    if (_fcmToken != null) {
      getIt<TbLogger>().debug(
        'NotificationService::logout() removeMobileSession',
      );
      _tbClient.getUserService().removeMobileSession(
        _fcmToken!,
        requestConfig: RequestConfig(ignoreErrors: true),
      );
    }

    await _foregroundMessageSubscription?.cancel();
    await _onMessageOpenedAppSubscription?.cancel();
    await _onTokenRefreshSubscription?.cancel();
    await _messaging.deleteToken();
    await _messaging.setAutoInitEnabled(false);
    await flutterLocalNotificationsPlugin.cancelAll();
    await _localService.clearNotificationBadgeCount();
  }

  Future<void> _configFirebaseMessaging() async {
    await _messaging.setAutoInitEnabled(true);
  }

  Future<void> _initFlutterLocalNotificationsPlugin() async {
    const initializationSettingsAndroid = AndroidInitializationSettings(
      '@drawable/ic_launcher_foreground',
    );

    const initializationSettingsIOS = DarwinInitializationSettings();

    const initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        if (response.notificationResponseType ==
            NotificationResponseType.selectedNotification) {
          final data =
              json.decode(response.payload ?? '') as Map<String, dynamic>;
          handleClickOnNotification(data);
        }
      },
    );

    final androidPlatformChannelSpecifics = AndroidNotificationDetails(
      color: AppColors.appPrimaryColor,
      'general',
      // translate-me-ignore-next-line
      'General notifications',
      importance: Importance.max,
      priority: Priority.high,
      // translate-me-ignore-next-line
      channelDescription: 'This channel is used for general notifications',
      showWhen: false,
    );

    const iOSPlatformChannelSpecifics = DarwinNotificationDetails();

    _notificationDetails = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );
  }

  Future<NotificationSettings> _requestPermission() async {
    _messaging = FirebaseMessaging.instance;
    // BlueStar: ask for full permission right away. Upstream asks for
    // provisional permission first, and flutter_local_notifications asks for
    // full permission after the token is saved. A phone then stays registered
    // on the server when the user refuses.
    final result = await _messaging.requestPermission();

    if (result.authorizationStatus == AuthorizationStatus.denied) {
      return result;
    }

    return result;
  }

  /// iOS only: waits up to [timeout] for the APNs token. Firebase hands out
  /// no token without it, and iOS delivers it shortly after the app registers.
  Future<void> _waitForApnsToken({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    final deadline = DateTime.now().add(timeout);
    try {
      while (await _messaging.getAPNSToken() == null &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } catch (e) {
      _log.debug('NotificationService: no APNs token: $e');
    }
  }

  Future<String?> _resetToken(String? token) async {
    if (token != null) {
      _tbClient.getUserService().removeMobileSession(token);
    }

    await _messaging.deleteToken();
    return await getToken();
  }

  Future<void> _getAndSaveToken() async {
    String? fcmToken = await getToken();
    _log.debug('FCM token: $fcmToken');

    if (fcmToken != null) {
      final MobileSessionInfo? mobileInfo = await _tbClient
          .getUserService()
          .getMobileSession(fcmToken);
      if (mobileInfo != null) {
        final int timeAfterCreatedToken =
            DateTime.now().millisecondsSinceEpoch -
            mobileInfo.fcmTokenTimestamp;
        if (timeAfterCreatedToken > const Duration(days: 30).inMilliseconds) {
          fcmToken = await _resetToken(fcmToken);
          if (fcmToken != null) {
            await _saveToken(fcmToken);
          }
        }
      } else {
        await _saveToken(fcmToken);
      }
    }
  }

  Future<void> _saveToken(String token) async {
    await _tbClient.getUserService().saveMobileSession(
      token,
      MobileSessionInfo(DateTime.now().millisecondsSinceEpoch),
    );
  }

  Future<void> showNotification(RemoteMessage message) async {
    final notification = message.notification;

    if (notification != null) {
      flutterLocalNotificationsPlugin.show(
        notification.hashCode,
        notification.title,
        notification.body,
        _notificationDetails,
        payload: json.encode(message.data),
      );

      _localService.increaseNotificationBadgeCount();
    }
  }

  void _subscribeOnForegroundMessage() {
    _foregroundMessageSubscription = FirebaseMessaging.onMessage.listen((
      message,
    ) {
      _log.debug('Message:$message');
      if (message.sentTime == null) {
        final map = message.toMap();
        map['sentTime'] = DateTime.now().millisecondsSinceEpoch;
        showNotification(RemoteMessage.fromMap(map));
      } else {
        showNotification(message);
      }
    });
  }

  static void handleClickOnNotification(
    Map<String, dynamic> data, {
    bool isOnNotificationsScreenAlready = false,
  }) {
    final context = globalNavigatorKey.currentContext!;
    if (data['enabled'] == true || data['onClick.enabled'] == 'true') {
      switch (data['linkType'] ?? data['onClick.linkType']) {
        case 'DASHBOARD':
          String? dashboardId;
          if ((data['dashboardId'] ?? data['onClick.dashboardId']) != null) {
            dashboardId =
                (data['dashboardId'] ?? data['onClick.dashboardId']).toString();
          }
          EntityId? entityId;
          if ((data['stateEntityId'] ?? data['onClick.stateEntityId']) !=
                  null &&
              (data['stateEntityType'] ?? data['onClick.stateEntityType']) !=
                  null) {
            entityId = EntityId.fromTypeAndUuid(
              entityTypeFromString(
                (data['stateEntityType'] ?? data['onClick.stateEntityType'])
                    .toString(),
              ),
              (data['stateEntityId'] ?? data['onClick.stateEntityId'])
                  .toString(),
            );
          }

          final state = Utils.createDashboardEntityState(
            entityId,
            stateId:
                (data['dashboardState'] ?? data['onClick.dashboardState'])
                    .toString(),
          );

          if (dashboardId != null) {
            getIt<ThingsboardAppRouter>().navigateToDashboard(
              dashboardId,
              state: state,
            );
          }

        case 'LINK':
          final rawLink = data['link'] ?? data['onClick.link'];
          if (rawLink != null) {
            final link = (data['link'] ?? data['onClick.link']).toString();
            if (Uri.parse(link).isAbsolute) {
              getIt<ThingsboardAppRouter>().navigateTo(
                '/url/${Uri.encodeComponent(link)}',
              );
            } else if (link == '/notifications' &&
                !isOnNotificationsScreenAlready) {
              getIt<ThingsboardAppRouter>().navigateTo(link);
            } else {
              getIt<ThingsboardAppRouter>().navigateTo(link);
            }
          }
      }
    } else {
      if (!isOnNotificationsScreenAlready) {
        getIt<ThingsboardAppRouter>().navigateTo('/notifications');
      }
    }
  }

  Future<int> _getNotificationsCountRemote() async {
    try {
      return _tbClient.getNotificationService().getUnreadNotificationsCount(
        'MOBILE_APP',
        requestConfig: RequestConfig(ignoreErrors: true),
      );
    } catch (_) {
      return 0;
    }
  }
}
