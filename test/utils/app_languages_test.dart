import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/utils/app_languages.dart';

void main() {
  const english = Locale('en');
  const dutch = Locale('nl', 'NL');
  const german = Locale('de', 'DE');

  group('appLanguages', () {
    test('are English, Dutch and German, with English first as fallback', () {
      expect(appLanguages, [english, dutch, german]);
    });

    test('all have translations in the app', () {
      for (final language in appLanguages) {
        expect(
          S.delegate.supportedLocales,
          contains(language),
          reason: '$language has no generated translations',
        );
      }
    });
  });

  group('appLanguageFromProfile', () {
    test('reads the values ThingsBoard stores', () {
      expect(appLanguageFromProfile('en_US'), english);
      expect(appLanguageFromProfile('nl_NL'), dutch);
      expect(appLanguageFromProfile('de_DE'), german);
    });

    test('reads what older app versions and the backend may have stored', () {
      expect(appLanguageFromProfile('en'), english);
      expect(appLanguageFromProfile('nl'), dutch);
      expect(appLanguageFromProfile('de'), german);
    });

    test('only looks at the language, whatever the region or separator', () {
      expect(appLanguageFromProfile('nl_BE'), dutch);
      expect(appLanguageFromProfile('en-GB'), english);
      expect(appLanguageFromProfile('de-AT'), german);
      expect(appLanguageFromProfile(' DE_de '), german);
    });

    test('gives nothing without a language or for one the app does not offer',
        () {
      expect(appLanguageFromProfile(null), isNull);
      expect(appLanguageFromProfile(''), isNull);
      expect(appLanguageFromProfile('fr_FR'), isNull);
      expect(appLanguageFromProfile('zh_CN'), isNull);
    });
  });

  group('profileLanguageOf', () {
    test('writes the language the way ThingsBoard does', () {
      expect(profileLanguageOf(english), 'en_US');
      expect(profileLanguageOf(dutch), 'nl_NL');
      expect(profileLanguageOf(german), 'de_DE');
    });

    test('is read back as the same language', () {
      for (final language in appLanguages) {
        expect(appLanguageFromProfile(profileLanguageOf(language)), language);
      }
    });
  });

  group('appLanguageForDevice', () {
    test('follows a phone set to one of the app languages', () {
      expect(appLanguageForDevice(const [Locale('nl', 'NL')]), dutch);
      expect(appLanguageForDevice(const [Locale('de', 'AT')]), german);
      expect(appLanguageForDevice(const [Locale('en', 'GB')]), english);
    });

    test('takes the first preferred language the app offers', () {
      expect(
        appLanguageForDevice(const [Locale('fr', 'FR'), Locale('nl', 'BE')]),
        dutch,
      );
    });

    test('falls back to English for any other language', () {
      expect(appLanguageForDevice(const [Locale('fr', 'FR')]), english);
      expect(appLanguageForDevice(const []), english);
      expect(appLanguageForDevice(null), english);
    });
  });

  group('nativeNameOf', () {
    const names = {'en': 'English', 'nl': 'Nederlands', 'de': 'Deutsch'};

    test('names each language in that language, without the country', () {
      expect(nativeNameOf(english, names), 'English');
      expect(nativeNameOf(dutch, names), 'Nederlands');
      expect(nativeNameOf(german, names), 'Deutsch');
    });

    test('falls back to the code when the name is unknown', () {
      expect(nativeNameOf(const Locale('fy', 'NL'), names), 'fy_NL');
    });
  });
}
