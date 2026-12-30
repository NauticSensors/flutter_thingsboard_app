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
import 'package:thingsboard_app/utils/services/local_database/i_local_database_service.dart';
import 'package:thingsboard_app/utils/services/local_database/local_database_service.dart';
import 'package:thingsboard_app/utils/services/notification_service.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';

/// A phone: its permission, its token and what firebase_messaging remembers.
class _Phone extends FirebaseMessagingPlatform {
  AuthorizationStatus status = AuthorizationStatus.authorized;
  bool autoInit = false;
  String? token = 'token';
  Completer<String?>? slowToken;
  int tokenRequests = 0;
  int questions = 0;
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
    questions++;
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

class _User extends Fake implements AuthUser {
  _User(this.userId);

  @override
  final String? userId;
}

class _ClientService extends Mock implements ITbClientService {}

class _Storage extends Fake implements TbStorage<dynamic> {
  final items = <dynamic, dynamic>{};
  bool broken = false;

  @override
  Future<dynamic> getItem(dynamic key, {dynamic defaultValue}) async =>
      broken ? throw Exception('broken') : items[key];

  @override
  Future<void> setItem(dynamic key, dynamic value) async => items[key] = value;

  @override
  Future<void> deleteItem(dynamic key) async => items.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  final phone = _Phone();
  late _Users users;
  late NotificationService service;
  late _Storage storage;
  late String userId;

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
      ..tokenRequests = 0
      ..questions = 0;
    users = _Users();
    final client = _Client();
    when(client.getUserService).thenReturn(users);
    when(client.getNotificationService).thenThrow(Exception('not needed'));
    final clientService = _ClientService();
    when(() => clientService.client).thenReturn(client);
    userId = 'user';
    when(client.getAuthUser).thenAnswer((_) => _User(userId));
    storage = _Storage();
    getIt
      ..registerSingleton(TbLogger())
      ..registerSingleton<ITbClientService>(clientService)
      ..registerSingleton<TbStorage>(storage)
      ..registerSingleton<ILocalDatabaseService>(
        LocalDatabaseService(storage: storage, logger: getIt()),
      );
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

      test('says that notifications are off until the user is fine', () async {
        phone.status = AuthorizationStatus.denied;
        await service.init();
        expect(service.showNotificationsOff.value, isTrue);
        expect(phone.questions, 1);

        await service.acceptNotificationsOff();
        expect(service.showNotificationsOff.value, isFalse);

        // Back in the app, a new start and a new login: no notice, no question.
        await service.checkPermission();
        expect(service.showNotificationsOff.value, isFalse);
        service = NotificationService();
        await service.init();
        expect(service.showNotificationsOff.value, isFalse);
        await service.logout();
        await service.init();
        expect(service.showNotificationsOff.value, isFalse);
        expect(service.notificationsAllowed.value, isFalse);
        expect(phone.questions, 1);
      });

      test('says so again when the user does not answer', () async {
        phone.status = AuthorizationStatus.denied;
        await service.init();
        await service.logout();
        expect(service.showNotificationsOff.value, isFalse);
        await service.init();
        expect(service.showNotificationsOff.value, isTrue);
      });

      test('keeps the answer of one user from the next', () async {
        phone.status = AuthorizationStatus.denied;
        await service.init();
        await service.acceptNotificationsOff();
        await service.logout();

        userId = 'someone else';
        await service.init();
        expect(service.showNotificationsOff.value, isTrue);
      });

      test('says so once more after on and off again', () async {
        phone.status = AuthorizationStatus.denied;
        await service.init();
        await service.acceptNotificationsOff();

        phone.status = AuthorizationStatus.authorized;
        service = NotificationService();
        await service.init();
        expect(service.showNotificationsOff.value, isFalse);
        expect(users.phones, contains(phone.token));

        phone.status = AuthorizationStatus.denied;
        await service.checkPermission();
        expect(service.showNotificationsOff.value, isTrue);
      });

      test('still signs the phone on when the storage fails', () async {
        storage.broken = true;
        await service.init();
        expect(service.showNotificationsOff.value, isFalse);
        expect(users.phones, {'token'});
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
