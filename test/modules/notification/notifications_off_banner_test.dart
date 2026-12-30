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
  late ValueNotifier<bool?> allowed;
  late int opened;

  setUp(() {
    allowed = ValueNotifier(null);
    opened = 0;
    final service = _Service();
    when(() => service.notificationsAllowed).thenReturn(allowed);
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

  testWidgets('shows nothing while the permission is unknown or given', (
    tester,
  ) async {
    await show(tester);
    expect(find.byType(TextButton), findsNothing);

    allowed.value = true;
    await tester.pumpAndSettle();
    expect(find.byType(TextButton), findsNothing);
    expect(tester.getSize(find.byType(NotificationsOffBanner)).height, 0);
  });

  testWidgets('appears when notifications are off, and goes away again', (
    tester,
  ) async {
    await show(tester);
    allowed.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Meldingen staan uit'), findsOneWidget);
    expect(
      find.text('U krijgt op deze telefoon geen alarm van uw boot.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Aanzetten'));
    expect(opened, 1);

    allowed.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Meldingen staan uit'), findsNothing);
  });

  testWidgets(
    'says the way through the settings on an iPhone',
    (tester) async {
      allowed.value = false;
      await show(tester);
      expect(
        find.text(
          'U krijgt op deze telefoon geen alarm van uw boot. '
          'Zet ze aan bij Instellingen > Meldingen > BlueStar.',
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
    allowed.value = false;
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
      allowed.value = false;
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
