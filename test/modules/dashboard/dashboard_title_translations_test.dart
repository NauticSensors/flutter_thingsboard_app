import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/modules/dashboard/domain/dashboard_title_translations.dart';
import 'package:thingsboard_app/modules/dashboard/presentation/providers/dashboard_title_translations_provider.dart';

void main() {
  const english = Locale('en');
  const dutch = Locale('nl', 'NL');
  const german = Locale('de', 'DE');

  // The shape of the tenant resource as the backend stores it.
  final resource = jsonEncode({
    'nl_NL': {
      'custom': {
        'Sensoren': 'Sensoren',
        'Instellen': 'Instellen',
        'Alarm instellingen': 'Alarm instellingen',
      },
    },
    'en_US': {
      'custom': {
        'Sensoren': 'Sensors',
        'Instellen': 'Setup',
        'Alarm instellingen': 'Alarm settings',
      },
    },
    'de_DE': {
      'custom': {
        'Sensoren': 'Sensoren',
        'Instellen': 'Einrichten',
        'Alarm instellingen': 'Alarmeinstellungen',
      },
    },
  });

  group('DashboardTitleTranslations', () {
    final translations = DashboardTitleTranslations.fromResource(resource);

    test('gives the title in the language of the app', () {
      expect(translations.translate('Instellen', english), 'Setup');
      expect(translations.translate('Instellen', german), 'Einrichten');
      expect(translations.translate('Instellen', dutch), 'Instellen');
      expect(
        translations.translate('Alarm instellingen', english),
        'Alarm settings',
      );
      expect(
        translations.translate('Alarm instellingen', german),
        'Alarmeinstellungen',
      );
      expect(translations.translate('Sensoren', english), 'Sensors');
    });

    test('leaves a title without a translation, such as a boat, as it is', () {
      expect(translations.translate('Pelikaan', english), 'Pelikaan');
      expect(translations.translate('Pelikaan', german), 'Pelikaan');
    });

    test('reads the resource as decoded JSON too', () {
      final decoded = DashboardTitleTranslations.fromResource(
        jsonDecode(resource),
      );
      expect(decoded.translate('Instellen', german), 'Einrichten');
    });

    test('uses the same language in another region', () {
      final british = DashboardTitleTranslations.fromResource({
        'en_GB': {
          'custom': {'Instellen': 'Set-up'},
        },
      });
      expect(british.translate('Instellen', english), 'Set-up');
    });

    test('never shows a Dutch user another language', () {
      final withoutDutch = DashboardTitleTranslations.fromResource({
        'en_US': {
          'custom': {'Instellen': 'Setup'},
        },
      });
      expect(withoutDutch.translate('Instellen', dutch), 'Instellen');
    });

    test('skips empty translations and values that are not text', () {
      final odd = DashboardTitleTranslations.fromResource({
        'en_US': {
          'custom': {'Instellen': '', 'Sensoren': 12},
        },
        'de_DE': 'Einrichten',
        'xx': {'custom': 'nothing'},
      });
      expect(odd.translate('Instellen', english), 'Instellen');
      expect(odd.translate('Sensoren', english), 'Sensoren');
      expect(odd.translate('Instellen', german), 'Instellen');
    });

    test('leaves every title as it is when the resource is unusable', () {
      for (final content in <Object?>[
        null,
        '',
        'not json',
        '[1, 2]',
        <Object?>[],
        42,
      ]) {
        final unusable = DashboardTitleTranslations.fromResource(content);
        expect(
          unusable.translate('Instellen', english),
          'Instellen',
          reason: 'content: $content',
        );
      }
      expect(
        DashboardTitleTranslations.none.translate('Instellen', german),
        'Instellen',
      );
    });

    test('loads the resource the web UI of BlueStar loads', () {
      expect(
        customTranslationsPath,
        '/api/resource/js_module/tenant/custom-translations.json',
      );
    });
  });

  group('localizedDashboardTitle', () {
    Future<String> titleIn(
      WidgetTester tester,
      Locale language,
      DashboardTitleTranslations? translations,
    ) async {
      late String title;
      await tester.pumpWidget(
        Localizations(
          locale: language,
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Builder(
            builder: (context) {
              title = localizedDashboardTitle(
                context,
                translations,
                'Instellen',
              );
              return const SizedBox();
            },
          ),
        ),
      );
      return title;
    }

    testWidgets('follows the language the app is shown in', (tester) async {
      final translations = DashboardTitleTranslations.fromResource(resource);
      expect(await titleIn(tester, english, translations), 'Setup');
      expect(await titleIn(tester, german, translations), 'Einrichten');
      expect(await titleIn(tester, dutch, translations), 'Instellen');
    });

    testWidgets('shows the title as it is while nothing is loaded', (
      tester,
    ) async {
      expect(await titleIn(tester, german, null), 'Instellen');
    });
  });
}
