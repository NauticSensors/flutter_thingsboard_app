import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every text of the app must exist in the three languages it is offered in.
/// A key that is missing in Dutch or German silently shows up in English.
void main() {
  Map<String, dynamic> readArb(String name) {
    return jsonDecode(File('lib/l10n/$name').readAsStringSync())
        as Map<String, dynamic>;
  }

  Set<String> textKeys(Map<String, dynamic> arb) {
    return arb.keys.where((key) => !key.startsWith('@')).toSet();
  }

  // The names that are filled in at runtime: {count}, {code}. In a plural or
  // select text only the argument counts ("count" in "{count, plural, ...}"):
  // the words inside its branches differ per language.
  Set<String> placeholders(String text) {
    final arguments = RegExp(r'\{(\w+)\s*,\s*(?:plural|select)');
    if (arguments.hasMatch(text)) {
      return arguments.allMatches(text).map((m) => m[1]!).toSet();
    }
    return RegExp(r'\{(\w+)\}').allMatches(text).map((m) => m[1]!).toSet();
  }

  final english = readArb('intl_en.arb');

  for (final file in ['intl_nl_NL.arb', 'intl_de_DE.arb']) {
    group(file, () {
      final translation = readArb(file);

      test('has every English key', () {
        expect(
          textKeys(english).difference(textKeys(translation)),
          isEmpty,
          reason: 'these keys would be shown in English',
        );
      });

      test('uses the same placeholders as the English text', () {
        final different = <String>[];
        for (final key in textKeys(english)) {
          final text = translation[key];
          if (text is! String) continue;
          final expected = placeholders(english[key] as String);
          if (!placeholders(text).containsAll(expected) ||
              !expected.containsAll(placeholders(text))) {
            different.add(key);
          }
        }
        expect(different, isEmpty);
      });
    });
  }
}
