import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/utils/time_ago_languages.dart';
import 'package:timeago/timeago.dart' as timeago;

void main() {
  final fiveMinutesAgo = DateTime.now().subtract(const Duration(minutes: 5));

  setUpAll(registerTimeAgoLanguages);

  test('writes "5 minutes ago" in Dutch and German', () {
    final english = timeago.format(fiveMinutesAgo, locale: 'en');
    final dutch = timeago.format(fiveMinutesAgo, locale: 'nl');
    final german = timeago.format(fiveMinutesAgo, locale: 'de');

    expect(english, '5 minutes ago');
    expect(dutch, contains('geleden'));
    expect(german, startsWith('vor 5'));
  });

  test('has a compact form in every language of the app', () {
    final compact = {
      for (final language in ['en', 'nl', 'de'])
        language: timeago.format(fiveMinutesAgo, locale: '${language}_short'),
    };

    // A language that is not registered falls back to the long English text.
    for (final text in compact.values) {
      expect(text, isNot('5 minutes ago'));
      expect(text, contains('5'));
    }
  });
}
