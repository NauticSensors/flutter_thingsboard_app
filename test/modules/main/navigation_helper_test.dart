import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/modules/main/providers/navigation_helper.dart';
import 'package:thingsboard_app/utils/app_languages.dart';

void main() {
  // The label the server sends for a page: one text for every user.
  const serverLabel = 'Doorverwijzen';

  Future<String> titleIn(
    WidgetTester tester,
    Locale language, {
    String? id,
    required String path,
    String fallback = serverLabel,
  }) async {
    late String title;
    await tester.pumpWidget(
      MaterialApp(
        locale: language,
        supportedLocales: appLanguages,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            title = NavigationHelper.getLocalizedTitle(
              context,
              id,
              path,
              fallback,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return title;
  }

  testWidgets('the referral page is named in the language of the app', (
    tester,
  ) async {
    expect(
      await titleIn(tester, const Locale('nl', 'NL'), path: '/referral'),
      'Doorverwijzen',
    );
    expect(
      await titleIn(tester, const Locale('en'), path: '/referral'),
      'Refer',
    );
    expect(
      await titleIn(tester, const Locale('de', 'DE'), path: '/referral'),
      'Weiterempfehlen',
    );
  });

  testWidgets('the scanner page does not show the server label', (
    tester,
  ) async {
    expect(
      await titleIn(
        tester,
        const Locale('de', 'DE'),
        path: '/ble-scanner',
        fallback: 'Scannen',
      ),
      'Scan',
    );
  });

  testWidgets('an unknown custom page keeps the label of the server', (
    tester,
  ) async {
    expect(
      await titleIn(
        tester,
        const Locale('de', 'DE'),
        path: '/something-else',
        fallback: 'Handleiding',
      ),
      'Handleiding',
    );
  });
}
