import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:thingsboard_app/modules/profile/delete_account/account_deletion.dart';

void main() {
  late List<http.Request> requests;

  AccountDeletion deletion({
    String endpoint = 'https://tb.example.com',
    String? token = 'jwt-token',
    Future<http.Response> Function(http.Request)? answer,
  }) {
    requests = [];
    return AccountDeletion(
      endpoint: endpoint,
      accessToken: () async => token,
      signOut: () async {},
      httpClient: MockClient((request) async {
        requests.add(request);
        return answer != null
            ? answer(request)
            : http.Response('{"deleted":true,"scope":"customer"}', 200);
      }),
    );
  }

  test(
    'asks the backend next to the ThingsBoard API, with the user token',
    () async {
      await deletion().deleteAccount();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'DELETE');
      expect(
        requests.single.url.toString(),
        'https://tb.example.com/bluestar-app/account',
      );
      expect(requests.single.headers['Authorization'], 'Bearer jwt-token');
    },
  );

  test('builds the address without a double slash', () async {
    await deletion(endpoint: 'https://tb.example.com/').deleteAccount();

    expect(
      requests.single.url.toString(),
      'https://tb.example.com/bluestar-app/account',
    );
  });

  for (final status in [401, 403, 500, 502]) {
    test('fails when the backend answers $status', () async {
      await expectLater(
        deletion(
          answer: (_) async => http.Response('', status),
        ).deleteAccount(),
        throwsA(
          isA<AccountDeletionException>().having(
            (e) => e.reason,
            'reason',
            'HTTP $status',
          ),
        ),
      );
    });
  }

  test('fails when the backend cannot be reached', () async {
    await expectLater(
      deletion(
        answer: (_) async => throw http.ClientException('no network'),
      ).deleteAccount(),
      throwsA(isA<AccountDeletionException>()),
    );
  });

  test('fails without a request when nobody is signed in', () async {
    await expectLater(
      deletion(token: null).deleteAccount(),
      throwsA(isA<AccountDeletionException>()),
    );
    expect(requests, isEmpty);
  });

  test('fails when the token cannot be refreshed', () async {
    requests = [];
    final failing = AccountDeletion(
      endpoint: 'https://tb.example.com',
      accessToken: () async => throw Exception('Session expired!'),
      signOut: () async {},
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response('', 200);
      }),
    );

    await expectLater(
      failing.deleteAccount(),
      throwsA(isA<AccountDeletionException>()),
    );
    expect(requests, isEmpty);
  });

  // testWidgets runs in fake time, so the 100 seconds pass at once
  testWidgets('gives up after the time Cloudflare allows', (tester) async {
    final never = Completer<http.Response>();
    Object? error;
    unawaited(
      deletion(answer: (_) => never.future).deleteAccount().catchError((
        Object e,
      ) {
        error = e;
      }),
    );

    await tester.pump(AccountDeletion.timeout - const Duration(seconds: 1));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(error, isA<AccountDeletionException>());
  });
}
