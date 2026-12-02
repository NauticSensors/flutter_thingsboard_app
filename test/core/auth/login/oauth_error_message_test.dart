import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/core/auth/login/oauth_error_message.dart';
import 'package:thingsboard_app/generated/l10n.dart';

Future<String> _messageIn(
  WidgetTester tester,
  Locale locale,
  String error,
) async {
  late String message;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.delegate.supportedLocales,
      home: Builder(
        builder: (context) {
          message = oauthErrorMessage(context, error);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return message;
}

void main() {
  test(
    'reads the e-mail address from ThingsBoard\'s "User not found" error',
    () {
      expect(
        unknownOAuthAccount('User not found: demo@nauticsensors.com'),
        'demo@nauticsensors.com',
      );
      expect(
        unknownOAuthAccount(' User not found: demo@nauticsensors.com \n'),
        'demo@nauticsensors.com',
      );
    },
  );

  test('knows no account in any other error', () {
    expect(
      unknownOAuthAccount('No authentication credentials in response.'),
      isNull,
    );
    expect(unknownOAuthAccount('Bad credentials'), isNull);
    expect(unknownOAuthAccount(''), isNull);
  });

  test('keeps an unknown account on screen longer than other errors', () {
    expect(
      oauthErrorDuration('User not found: demo@nauticsensors.com'),
      greaterThan(oauthErrorDuration('Bad credentials')),
    );
  });

  testWidgets('explains an unknown account in English, Dutch and German', (
    tester,
  ) async {
    const error = 'User not found: demo@nauticsensors.com';

    final en = await _messageIn(tester, const Locale('en'), error);
    expect(
      en,
      startsWith('There is no BlueStar account for demo@nauticsensors.com'),
    );

    final nl = await _messageIn(tester, const Locale('nl', 'NL'), error);
    expect(
      nl,
      startsWith('Er is nog geen BlueStar-account voor demo@nauticsensors.com'),
    );

    final de = await _messageIn(tester, const Locale('de', 'DE'), error);
    expect(
      de,
      startsWith('Für demo@nauticsensors.com gibt es noch kein BlueStar-Konto'),
    );
  });

  testWidgets('shows any other error as ThingsBoard sent it', (tester) async {
    final message = await _messageIn(
      tester,
      const Locale('nl', 'NL'),
      'Bad credentials',
    );
    expect(message, 'Bad credentials');
  });
}
