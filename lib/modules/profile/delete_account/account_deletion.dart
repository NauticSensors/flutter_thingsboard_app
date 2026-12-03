import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:thingsboard_app/constants/app_constants.dart';
import 'package:thingsboard_app/core/auth/login/provider/login_provider.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';

/// BlueStar: deletes the account of the signed-in user (App Store guideline
/// 5.1.1(v)). The NauticSensors backend does the work, on a route next to the
/// ThingsBoard API (`DELETE /bluestar-app/account`): it releases the user's
/// devices and deletes the boats, the readings, the customer and the
/// NauticSensors ID, or only this user when others share the customer.
class AccountDeletion {
  AccountDeletion({
    required this.endpoint,
    required this.accessToken,
    required this.signOut,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// The ThingsBoard host (`thingsboardApiEndpoint`).
  final String endpoint;

  /// The ThingsBoard access token of the signed-in user.
  final Future<String?> Function() accessToken;

  /// Signs the user out of the app once the account is gone.
  final Future<void> Function() signOut;

  final http.Client _http;

  /// The backend answers when everything is deleted; Cloudflare, in front of
  /// it, closes a request after 100 seconds.
  static const timeout = Duration(seconds: 100);

  Uri get uri => Uri.parse(
    '${endpoint.replaceFirst(RegExp(r'/+$'), '')}/bluestar-app/account',
  );

  /// Returns when the backend has deleted the account. Throws an
  /// [AccountDeletionException] otherwise: the account, or part of it, is
  /// still there and the user is still signed in.
  Future<void> deleteAccount() async {
    final http.Response response;
    try {
      final token = await accessToken();
      if (token == null || token.isEmpty) {
        throw const AccountDeletionException('not signed in');
      }
      response = await _http
          .delete(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(timeout);
    } on AccountDeletionException {
      rethrow;
    } on TimeoutException {
      throw const AccountDeletionException('no answer in time');
    } catch (e) {
      throw AccountDeletionException('$e');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AccountDeletionException('HTTP ${response.statusCode}');
    }
  }
}

class AccountDeletionException implements Exception {
  const AccountDeletionException(this.reason);

  final String reason;

  @override
  String toString() => 'Account deletion failed: $reason';
}

final accountDeletionProvider = Provider<AccountDeletion>(
  (ref) => AccountDeletion(
    endpoint: ThingsboardAppConstants.thingsBoardApiEndpoint,
    accessToken: () async {
      final client = getIt<ITbClientService>().client;
      // The backend checks the token with ThingsBoard, so it must still be
      // valid. The client only refreshes it for its own requests.
      if (!client.isJwtTokenValid()) {
        await client.refreshJwtToken();
      }
      return client.getJwtToken();
    },
    signOut: () => ref.read(loginProvider.notifier).logout(),
  ),
);
