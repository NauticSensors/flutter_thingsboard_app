import 'package:flutter/widgets.dart';

/// The languages the BlueStar app is offered in.
///
/// English comes first: Flutter falls back to the first entry for a phone
/// that is set to any other language. The upstream app carries more
/// translations, but BlueStar's own screens only exist in these three, so
/// another language would give a mix of that language and English.
const List<Locale> appLanguages = [
  Locale('en'),
  Locale('nl', 'NL'),
  Locale('de', 'DE'),
];

/// How ThingsBoard writes each language in a user's profile
/// (`additionalInfo.lang`). The web UI and the dashboards read this value.
const Map<String, String> _profileLanguages = {
  'en': 'en_US',
  'nl': 'nl_NL',
  'de': 'de_DE',
};

/// The app language for a language as it is stored in the ThingsBoard
/// profile, or null when the profile has none or one the app does not offer.
///
/// Only the language part counts, so `en`, `en_US`, `nl_BE` and `de-AT` all
/// find their language: the profile may have been saved by the web UI, by an
/// older version of the app or by the backend at registration.
Locale? appLanguageFromProfile(String? profileLanguage) {
  if (profileLanguage == null) {
    return null;
  }
  final code =
      profileLanguage.trim().toLowerCase().split(RegExp('[-_]')).first;
  for (final language in appLanguages) {
    if (language.languageCode == code) {
      return language;
    }
  }
  return null;
}

/// The value to store in the ThingsBoard profile for [language].
String profileLanguageOf(Locale language) {
  return _profileLanguages[language.languageCode] ?? language.toString();
}

/// The app language for a phone whose preferred languages are
/// [deviceLanguages]: the first of them the app offers, otherwise English.
Locale appLanguageForDevice(List<Locale>? deviceLanguages) {
  return basicLocaleListResolution(deviceLanguages, appLanguages);
}

/// The name of [language] in that language itself, for the language picker.
String nativeNameOf(Locale language, Map<String, String> nativeLocaleNames) {
  return nativeLocaleNames[language.languageCode] ??
      nativeLocaleNames[language.toString()] ??
      language.toString();
}
