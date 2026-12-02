import 'package:flutter/widgets.dart';
import 'package:thingsboard_app/generated/l10n.dart';

final _userNotFound = RegExp(r'^User not found: (.+)$');

/// The e-mail address in ThingsBoard's `User not found: <email>` error after
/// an OAuth sign-in: the identity provider knows the account, ThingsBoard has
/// no user for it. Null for any other error.
String? unknownOAuthAccount(String error) =>
    _userNotFound.firstMatch(error.trim())?.group(1)?.trim();

/// The text to show for the OAuth sign-in [error], in the language of the app.
/// Errors the app does not know are shown as ThingsBoard sent them.
String oauthErrorMessage(BuildContext context, String error) {
  final email = unknownOAuthAccount(error);
  return email == null ? error : S.of(context).loginUnknownAccount(email);
}

/// How long the OAuth sign-in [error] stays on screen: the text for an unknown
/// account is long enough to need more than the usual two seconds.
Duration oauthErrorDuration(String error) =>
    unknownOAuthAccount(error) == null
        ? const Duration(seconds: 2)
        : const Duration(seconds: 10);
