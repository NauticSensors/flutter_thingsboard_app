import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// The language the user chose in the profile, or null to follow the phone.
///
/// The app shell hands it to `MaterialApp.locale`. That way the app's own
/// texts, the texts of Flutter's widgets (date picker, tooltips) and
/// `Localizations.localeOf` all follow the same language, and a change of the
/// phone's language does not override the user's choice.
final appLanguageProvider = StateProvider<Locale?>((ref) => null);
