import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/modules/notification/widgets/notifications_off_banner.dart';
import 'package:thingsboard_app/utils/services/notification_service.dart';

class _Service extends Mock implements NotificationService {}

void main() {
  late ValueNotifier<bool> off;
  late _Service service;
  late int opened;

  setUp(() {
    off = ValueNotifier(false);
    opened = 0;
    service = _Service();
    when(() => service.showNotificationsOff).thenReturn(off);
    when(service.acceptNotificationsOff).thenAnswer((_) async {
      off.value = false;
    });
    getIt.registerSingleton<NotificationService>(service);
  });

  tearDown(getIt.reset);

  Future<void> show(
    WidgetTester tester, {
    Locale? locale,
    Widget? below,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale ?? const Locale('nl', 'NL'),
        supportedLocales: S.delegate.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Column(
            children: [
              NotificationsOffBanner(openSettings: () async => opened++),
              Expanded(child: below ?? const SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows nothing when there is nothing to say', (tester) async {
    await show(tester);
    expect(find.byType(TextButton), findsNothing);
    expect(tester.getSize(find.byType(NotificationsOffBanner)).height, 0);
  });

  testWidgets('appears when notifications are off, and goes away again', (
    tester,
  ) async {
    await show(tester);
    off.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Meldingen staan uit'), findsOneWidget);
    expect(
      find.text('U krijgt op deze telefoon geen alarm van uw boot.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Aanzetten'));
    expect(opened, 1);

    off.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Meldingen staan uit'), findsNothing);
  });

  testWidgets('goes away when the user is fine without', (tester) async {
    off.value = true;
    await show(tester);
    await tester.tap(find.text('Prima zo'));
    await tester.pumpAndSettle();
    verify(service.acceptNotificationsOff).called(1);
    expect(opened, 0);
    expect(find.text('Meldingen staan uit'), findsNothing);
  });

  testWidgets(
    'says the way through the settings on an iPhone',
    (tester) async {
      off.value = true;
      await show(tester);
      expect(
        find.text(
          'U krijgt op deze telefoon geen alarm van uw boot. '
          'Aanzetten kan bij Instellingen > Meldingen > BlueStar.',
        ),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('keeps the page below it alive, so a dashboard does not reload', (
    tester,
  ) async {
    await show(tester, below: const _Page());
    final before = tester.state(find.byType(_Page));
    off.value = true;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_Page)), same(before));
  });

  for (final (locale, title) in const [
    (Locale('en'), 'Notifications are off'),
    (Locale('de', 'DE'), 'Mitteilungen sind ausgeschaltet'),
  ]) {
    testWidgets('fits on a small phone with large text in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      off.value = true;
      await show(tester, locale: locale);
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}
