import 'package:flutter/widgets.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Teaches the "5 minutes ago" texts Dutch and German. English is built in.
void registerTimeAgoLanguages() {
  timeago.setLocaleMessages('nl', timeago.NlMessages());
  timeago.setLocaleMessages('nl_short', timeago.NlShortMessages());
  timeago.setLocaleMessages('de', timeago.DeMessages());
  timeago.setLocaleMessages('de_short', timeago.DeShortMessages());
}

/// The timeago locale for the language the app is shown in: "nl", or
/// "nl_short" for the compact form.
String timeAgoLocaleOf(BuildContext context, {bool short = false}) {
  final language = Localizations.localeOf(context).languageCode;
  return short ? '${language}_short' : language;
}
