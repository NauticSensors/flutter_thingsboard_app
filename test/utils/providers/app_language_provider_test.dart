import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/utils/app_languages.dart';
import 'package:thingsboard_app/utils/providers/app_language/app_language_provider.dart';

/// The same wiring as the app shell: the provider feeds `MaterialApp.locale`.
class _Shell extends ConsumerWidget {
  const _Shell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      locale: ref.watch(appLanguageProvider),
      supportedLocales: appLanguages,
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder:
            (context) => Column(
              children: [
                // a text of the app and a text of Flutter's own widgets
                Text(S.of(context).loginWelcomeTitle),
                Text(MaterialLocalizations.of(context).cancelButtonLabel),
              ],
            ),
      ),
    );
  }
}

void main() {
  Future<ProviderContainer> pumpShell(
    WidgetTester tester, {
    required Locale phone,
  }) async {
    tester.platformDispatcher.localesTestValue = [phone];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const _Shell()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('follows the phone while the user chose nothing', (tester) async {
    await pumpShell(tester, phone: const Locale('nl', 'NL'));

    expect(find.text('Welkom bij BlueStar'), findsOneWidget);
    expect(find.text('Annuleren'), findsOneWidget);
  });

  testWidgets('a phone in another language gets English', (tester) async {
    await pumpShell(tester, phone: const Locale('fr', 'FR'));

    expect(find.text('Welcome to BlueStar'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets(
    "the chosen language wins over the phone, for app texts and Flutter's own",
    (tester) async {
      final container = await pumpShell(
        tester,
        phone: const Locale('nl', 'NL'),
      );

      container.read(appLanguageProvider.notifier).state = const Locale(
        'de',
        'DE',
      );
      await tester.pumpAndSettle();

      expect(find.text('Willkommen bei BlueStar'), findsOneWidget);
      expect(find.text('Abbrechen'), findsOneWidget);
    },
  );

  testWidgets('goes back to the phone when the choice is cleared (logout)', (
    tester,
  ) async {
    final container = await pumpShell(tester, phone: const Locale('nl', 'NL'));
    container.read(appLanguageProvider.notifier).state = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('Welcome to BlueStar'), findsOneWidget);

    container.read(appLanguageProvider.notifier).state = null;
    await tester.pumpAndSettle();

    expect(find.text('Welkom bij BlueStar'), findsOneWidget);
    expect(find.text('Annuleren'), findsOneWidget);
  });
}
