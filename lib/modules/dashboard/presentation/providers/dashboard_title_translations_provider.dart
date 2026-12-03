import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:thingsboard_app/core/auth/login/provider/login_provider.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/modules/dashboard/domain/dashboard_title_translations.dart';
import 'package:thingsboard_app/thingsboard_client.dart';
import 'package:thingsboard_app/utils/services/tb_client_service/i_tb_client_service.dart';

/// BlueStar: the dashboard titles of the logged-in user's tenant in the
/// languages of the app, loaded once per login.
///
/// Until they are there, and when they cannot be loaded, every title stays
/// as the server has it.
final dashboardTitleTranslationsProvider =
    FutureProvider.autoDispose<DashboardTitleTranslations>((ref) async {
      final userId = ref.watch(
        loginProvider.select(
          (state) => state.isFullyAuthenticated() ? state.user?.id?.id : null,
        ),
      );
      if (userId == null) {
        return DashboardTitleTranslations.none;
      }
      ref.keepAlive();
      try {
        final response = await getIt<ITbClientService>().client.get<Object?>(
          customTranslationsPath,
          options: defaultHttpOptionsFromConfig(
            RequestConfig(ignoreLoading: true, ignoreErrors: true),
          ),
        );
        return DashboardTitleTranslations.fromResource(response.data);
      } catch (_) {
        return DashboardTitleTranslations.none;
      }
    });

/// [title] in the language the app is shown in at [context].
String localizedDashboardTitle(
  BuildContext context,
  DashboardTitleTranslations? translations,
  String title,
) {
  return (translations ?? DashboardTitleTranslations.none).translate(
    title,
    Localizations.localeOf(context),
  );
}
