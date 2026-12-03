import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/modules/profile/delete_account/account_deletion.dart';
import 'package:thingsboard_app/modules/profile/delete_account/delete_account_entry.dart';
import 'package:thingsboard_app/modules/profile/delete_account/delete_account_page.dart';
import 'package:thingsboard_app/thingsboard_client.dart';
import 'package:thingsboard_app/utils/services/overlay_service/i_overlay_service.dart';
import 'package:thingsboard_app/utils/translation_utils.dart';

/// Answers the confirmation dialog and records what the page shows.
class _FakeOverlay implements IOverlayService {
  _FakeOverlay(this.context);

  final BuildContext Function() context;
  bool? answer = true;
  DialogContent? dialog;
  final successes = <String>[];
  final errors = <String>[];

  @override
  Future<bool?> showConfirmDialog({
    required TranslatedDialogBuilder content,
  }) async {
    dialog = content(context());
    return answer;
  }

  @override
  void showSuccessNotification(
    TranslationBuilder message, {
    Duration? duration,
  }) => successes.add(message(context()));

  @override
  void showErrorNotification(
    TranslationBuilder tranlatedMessage, {
    Duration? duration,
  }) => errors.add(tranlatedMessage(context()));

  @override
  Future<bool?> showAlertDialog({required TranslatedDialogBuilder content}) =>
      throw UnimplementedError();

  @override
  void hideNotification() {}

  @override
  void showInfoNotification(TranslationBuilder message, {Duration? duration}) {}

  @override
  void showWarnNotification(TranslationBuilder message, {Duration? duration}) {}
}

const List<LocalizationsDelegate<dynamic>> _localizations = [
  S.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

void main() {
  late _FakeOverlay overlay;
  late List<http.Request> requests;
  late int signOuts;
  late int status;
  late BuildContext appContext;

  setUp(() {
    requests = [];
    signOuts = 0;
    status = 200;
    overlay = _FakeOverlay(() => appContext);
    getIt.registerSingleton<IOverlayService>(overlay);
  });

  tearDown(() => getIt.unregister<IOverlayService>());

  Future<void> pumpView(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountDeletionProvider.overrideWithValue(
            AccountDeletion(
              endpoint: 'https://tb.example.com',
              accessToken: () async => 'jwt-token',
              signOut: () async => signOuts++,
              httpClient: MockClient((request) async {
                requests.add(request);
                return http.Response('', status);
              }),
            ),
          ),
        ],
        child: MaterialApp(
          locale: locale ?? const Locale('nl', 'NL'),
          localizationsDelegates: _localizations,
          supportedLocales: S.delegate.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                appContext = context;
                return const DeleteAccountView();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapDelete(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    // the dialog, the request and the sign-out are futures, no frames
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  testWidgets('says what goes and what stays, in Dutch with "u"', (
    tester,
  ) async {
    await pumpView(tester);

    expect(find.text('Dit verdwijnt'), findsOneWidget);
    expect(find.text('Dit blijft'), findsOneWidget);
    expect(
      find.text('alle metingen, ook de posities van uw boot;'),
      findsOneWidget,
    );
    expect(
      find.text('Uw facturen bewaren we 7 jaar, omdat de wet dat vraagt.'),
      findsOneWidget,
    );
    expect(find.text('Account definitief verwijderen'), findsOneWidget);
  });

  testWidgets('is in German and English too', (tester) async {
    await pumpView(tester, locale: const Locale('de', 'DE'));
    expect(find.text('Konto endgültig löschen'), findsOneWidget);
    expect(find.text('Das bleibt'), findsOneWidget);

    await pumpView(tester, locale: const Locale('en'));
    expect(find.text('Delete account permanently'), findsOneWidget);
    expect(find.text('What is deleted'), findsOneWidget);
  });

  testWidgets('does nothing when the user cancels the confirmation', (
    tester,
  ) async {
    await pumpView(tester);
    overlay.answer = false;

    await tapDelete(tester, 'Account definitief verwijderen');

    expect(overlay.dialog?.title, 'Account verwijderen?');
    expect(
      overlay.dialog?.message,
      'Uw account en uw gegevens in BlueStar worden nu verwijderd.',
    );
    expect(overlay.dialog?.ok, 'Verwijderen');
    expect(overlay.dialog?.cancel, 'Annuleren');
    expect(requests, isEmpty);
    expect(signOuts, 0);
  });

  testWidgets('deletes after the confirmation, signs out and says so', (
    tester,
  ) async {
    await pumpView(tester);

    await tapDelete(tester, 'Account definitief verwijderen');

    expect(requests, hasLength(1));
    expect(requests.single.method, 'DELETE');
    expect(signOuts, 1);
    expect(overlay.successes, ['Uw account is verwijderd.']);
  });

  testWidgets('shows that it is busy and keeps the user on the page', (
    tester,
  ) async {
    await pumpView(tester);
    final waiting = MockClient((request) async {
      requests.add(request);
      await Future<void>.delayed(const Duration(seconds: 30));
      return http.Response('', 200);
    });
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DeleteAccountView)),
    );
    container.updateOverrides([
      accountDeletionProvider.overrideWithValue(
        AccountDeletion(
          endpoint: 'https://tb.example.com',
          accessToken: () async => 'jwt-token',
          signOut: () async => signOuts++,
          httpClient: waiting,
        ),
      ),
    ]);

    await tapDelete(tester, 'Account definitief verwijderen');

    expect(find.text('Uw account wordt verwijderd…'), findsOneWidget);
    expect(find.text('Account definitief verwijderen'), findsNothing);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);

    await tester.pump(const Duration(seconds: 31));
    expect(signOuts, 1);
  });

  testWidgets('keeps the user signed in and points to support on failure', (
    tester,
  ) async {
    await pumpView(tester);
    status = 500;

    await tapDelete(tester, 'Account definitief verwijderen');

    const failure =
        'Het verwijderen is niet gelukt. Probeer het later opnieuw of mail '
        'naar support@nauticsensors.com.';
    expect(signOuts, 0);
    expect(overlay.successes, isEmpty);
    expect(find.text(failure), findsOneWidget);
    // the button is back, to try again
    expect(find.text('Account definitief verwijderen'), findsOneWidget);
    // and the message is above it, where the user still sees it
    expect(
      tester.getTopLeft(find.text(failure)).dy,
      lessThan(
        tester.getTopLeft(find.text('Account definitief verwijderen')).dy,
      ),
    );
  });

  group('the entry on the profile page', () {
    Future<void> pumpEntry(WidgetTester tester, Authority authority) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder:
                (context, state) => Scaffold(
                  body: DeleteAccountEntry(
                    user: User('jan@example.com', authority),
                  ),
                ),
          ),
          GoRoute(
            path: '/profile/delete-account',
            builder: (context, state) => const Text('delete page'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          locale: const Locale('nl', 'NL'),
          localizationsDelegates: _localizations,
          supportedLocales: S.delegate.supportedLocales,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opens the page for a customer user', (tester) async {
      await pumpEntry(tester, Authority.CUSTOMER_USER);

      await tester.tap(find.text('Account verwijderen'));
      await tester.pumpAndSettle();

      expect(find.text('delete page'), findsOneWidget);
    });

    for (final authority in [Authority.TENANT_ADMIN, Authority.SYS_ADMIN]) {
      testWidgets('is not there for a ${authority.name}', (tester) async {
        await pumpEntry(tester, authority);

        expect(find.text('Account verwijderen'), findsNothing);
      });
    }
  });
}
