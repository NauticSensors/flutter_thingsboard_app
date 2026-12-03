import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:thingsboard_app/utils/app_languages.dart';

/// BlueStar: the titles of the dashboards in the languages of the app.
///
/// A dashboard has one title on the server, and the backend finds its
/// dashboards by that title, so the title stays as it is. The translations
/// are in the tenant resource [customTranslationsPath], which the ThingsBoard
/// web UI uses for the same titles (and for everything else in a dashboard):
///
/// ```json
/// {"en_US": {"custom": {"Sensoren": "Sensors"}}, "de_DE": {"custom": {...}}}
/// ```
///
/// A title without a translation, such as the name of a boat, stays as it is.
class DashboardTitleTranslations {
  const DashboardTitleTranslations._(this._byLanguage);

  /// Reads the content of the resource, as text or as decoded JSON. Anything
  /// else gives [none]: a missing translation must never break the app.
  factory DashboardTitleTranslations.fromResource(Object? content) {
    try {
      final decoded = content is String ? jsonDecode(content) : content;
      if (decoded is! Map) {
        return none;
      }
      final byLanguage = <String, Map<String, String>>{};
      for (final MapEntry(key: language, value: translations)
          in decoded.entries) {
        final custom = translations is Map ? translations['custom'] : null;
        if (language is! String || custom is! Map) {
          continue;
        }
        byLanguage[language] = {
          for (final MapEntry(:key, :value) in custom.entries)
            if (key is String && value is String && value.isNotEmpty)
              key: value,
        };
      }
      return DashboardTitleTranslations._(byLanguage);
    } on FormatException {
      return none;
    }
  }

  /// Leaves every title as it is.
  static const none = DashboardTitleTranslations._({});

  final Map<String, Map<String, String>> _byLanguage;

  /// [title] in [language], one of the languages the app is shown in.
  String translate(String title, Locale language) {
    return _translationsFor(language)?[title] ?? title;
  }

  /// The translations of [language] as ThingsBoard stores it (`de_DE`), or
  /// else those of the same language in another region (`de_AT`).
  Map<String, String>? _translationsFor(Locale language) {
    final exact = _byLanguage[profileLanguageOf(language)];
    if (exact != null) {
      return exact;
    }
    for (final MapEntry(:key, :value) in _byLanguage.entries) {
      if (key.split(RegExp('[-_]')).first.toLowerCase() ==
          language.languageCode) {
        return value;
      }
    }
    return null;
  }
}

/// Where ThingsBoard serves the tenant resource with the translations. The
/// web UI of BlueStar's ThingsBoard loads the same one at login.
const customTranslationsPath =
    '/api/resource/js_module/tenant/custom-translations.json';
