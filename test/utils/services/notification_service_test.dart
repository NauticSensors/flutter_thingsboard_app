// The platform interface is not a dependency of the app itself, only of
// firebase_messaging. A fake platform is the way to test the real service.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:thingsboard_app/core/logger/tb_logger.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/thingsboard_client.dart';
import 'package:thingsboard_app/utils/services/notification_service.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';

/// A phone: its permission, its token and what firebase_messaging remembers.
class _Phone extends FirebaseMessagingPlatform {
  AuthorizationStatus status = AuthorizationStatus.authorized;
  bool autoInit = false;
  String? token = 'token';
  Completer<String?>? slowToken;
  int tokenRequests = 0;
  final refreshed = StreamController<String>.broadcast();

  NotificationSettings get _settings => NotificationSettings(
    alert: AppleNotificationSetting.enabled,
    announcement: AppleNotificationSetting.notSupported,
    authorizationStatus: status,
    badge: AppleNotificationSetting.enabled,
    carPlay: AppleNotificationSetting.notSupported,
    lockScreen: AppleNotificationSetting.enabled,
    notificationCenter: AppleNotificationSetting.enabled,
    showPreviews: AppleShowPreviewSetting.always,
    timeSensitive: AppleNotificationSetting.notSupported,
    criticalAlert: AppleNotificationSetting.notSupported,
    sound: AppleNotificationSetting.enabled,
    providesAppNotificationSettings: AppleNotificationSetting.notSupported,
  );

  @override
  FirebaseMessagingPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseMessagingPlatform setInitialValues({bool? isAutoInitEnabled}) => this;

  @override
  bool get isAutoInitEnabled => autoInit;

  @override
  Future<void> setAutoInitEnabled(bool enabled) async => autoInit = enabled;

  @override
  Future<RemoteMessage?> getInitialMessage() async => null;

  @override
  Future<NotificationSettings> getNotificationSettings() async => _settings;

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) async {
    expect(provisional, isFalse);
    return _settings;
  }

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    tokenRequests++;
    return slowToken?.future ?? token;
  }

  @override
  Future<String?> getAPNSToken() async => 'apns';

  @override
  Future<void> deleteToken() async => token = null;

  @override
  Stream<String> get onTokenRefresh => refreshed.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The phones that ThingsBoard has for this user.
class _Users extends Fake implements UserService {
  final phones = <String>{};
  bool offline = false;

  @override
  Future<MobileSessionInfo?> getMobileSession(
    String mobileToken, {
    RequestConfig? requestConfig,
  }) async =>
      phones.contains(mobileToken)
          ? MobileSessionInfo(DateTime.now().millisecondsSinceEpoch)
          : null;

  @override
  Future<void> saveMobileSession(
    String mobileToken,
    MobileSessionInfo sessionInfo, {
    RequestConfig? requestConfig,
  }) async => phones.add(mobileToken);

  @override
  Future<void> removeMobileSession(
    String mobileToken, {
    RequestConfig? requestConfig,
  }) async {
    if (offline) throw Exception('no internet');
    phones.remove(mobileToken);
  }
}

class _Client extends Mock implements ThingsboardClient {}

class _ClientService extends Mock implements ITbClientService {}

class _Storage extends Mock implements TbStorage<dynamic> {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  final phone = _Phone();
  late _Users users;
  late NotificationService service;

  setUpAll(() async {
    FirebaseMessagingPlatform.instance = phone;
    await Firebase.initializeApp();
    for (final channel in const [
      'dexterous.com/flutter/local_notifications',
      'flutter_new_badger',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (_) async => true);
    }
  });

  setUp(() {
    phone
      ..status = AuthorizationStatus.authorized
      ..autoInit = false
      ..token = 'token'
      ..slowToken = null
      ..tokenRequests = 0;
    users = _Users();
    final client = _Client();
    when(client.getUserService).thenReturn(users);
    when(client.getNotificationService).thenThrow(Exception('not needed'));
    final clientService = _ClientService();
    when(() => clientService.client).thenReturn(client);
    final storage = _Storage();
    when(() => storage.setItem(any(), any())).thenAnswer((_) async {});
    when(() => storage.deleteItem(any())).thenAnswer((_) async {});
    getIt
      ..registerSingleton(TbLogger())
      ..registerSingleton<ITbClientService>(clientService)
      ..registerSingleton<TbStorage>(storage);
    service = NotificationService();
  });

  tearDown(getIt.reset);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group('$platform', () {
      setUp(() => debugDefaultTargetPlatformOverride = platform);
      tearDown(() => debugDefaultTargetPlatformOverride = null);

      test('signs the phone on when notifications are allowed', () async {
        expect(service.notificationsAllowed.value, isNull);
        await service.init();
        expect(service.notificationsAllowed.value, isTrue);
        expect(users.phones, {'token'});
      });

      for (final refusal in [
        AuthorizationStatus.denied,
        AuthorizationStatus.deniedPermanently,
      ]) {
        test('takes a phone off the server that says $refusal', () async {
          phone
            ..status = refusal
            ..autoInit = true;
          users.phones.addAll({'token', 'other phone'});
          await service.init();
          expect(service.notificationsAllowed.value, isFalse);
          expect(users.phones, {'other phone'});
          expect(phone.autoInit, isFalse);
        });
      }

      test(
        'asks Google for nothing when this phone was never signed on',
        () async {
          phone.status = AuthorizationStatus.denied;
          await service.init();
          expect(service.notificationsAllowed.value, isFalse);
          expect(phone.tokenRequests, 0);
        },
      );

      test('follows the settings of the phone, both ways', () async {
        await service.init();

        phone.status = AuthorizationStatus.denied;
        await service.checkPermission();
        expect(service.notificationsAllowed.value, isFalse);
        expect(users.phones, isEmpty);

        // A new token must not bring the phone back.
        phone.refreshed.add('new token');
        await pumpEventQueue();
        expect(users.phones, isEmpty);

        phone.status = AuthorizationStatus.authorized;
        await service.checkPermission();
        expect(service.notificationsAllowed.value, isTrue);
        expect(users.phones, {'token'});
      });

      test('keeps the phone when the user switches on again halfway', () async {
        await service.init();
        phone
          ..status = AuthorizationStatus.denied
          ..slowToken = Completer();
        final signOff = service.checkPermission();
        await pumpEventQueue();
        expect(service.notificationsAllowed.value, isFalse);

        final slow = phone.slowToken!;
        phone
          ..status = AuthorizationStatus.authorized
          ..slowToken = null;
        await service.checkPermission();
        slow.complete('token');
        await signOff;
        expect(service.notificationsAllowed.value, isTrue);
        expect(users.phones, {'token'});
      });

      test('tries again at the next start without internet', () async {
        phone
          ..status = AuthorizationStatus.denied
          ..autoInit = true;
        users
          ..phones.add('token')
          ..offline = true;
        await service.init();
        expect(service.notificationsAllowed.value, isFalse);
        expect(phone.autoInit, isTrue);

        users.offline = false;
        await service.init();
        expect(users.phones, isEmpty);
      });

      test('does nothing when nobody is logged in', () async {
        phone.status = AuthorizationStatus.denied;
        await service.checkPermission();
        expect(service.notificationsAllowed.value, isNull);

        phone.status = AuthorizationStatus.authorized;
        await service.init();
        await service.logout();
        expect(service.notificationsAllowed.value, isNull);
      });
    });
  }
}
