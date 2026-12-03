import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:thingsboard_app/config/routes/v2/routes_config/routes/profile_routes.dart';
import 'package:thingsboard_app/config/themes/app_colors.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/thingsboard_client.dart';

/// BlueStar: "Delete account" at the bottom of the profile page. Only a
/// customer user has an account of their own to delete; a tenant admin is
/// NauticSensors itself.
class DeleteAccountEntry extends StatelessWidget {
  const DeleteAccountEntry({required this.user, super.key});

  final User user;

  @override
  Widget build(BuildContext context) {
    if (user.authority != Authority.CUSTOMER_USER) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const Divider(),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textError,
              padding: const EdgeInsets.all(16),
            ),
            onPressed:
                () => context.push(
                  '${ProfileRoutes.profile}${ProfileRoutes.deleteAccount}',
                ),
            icon: const Icon(Icons.delete_forever),
            label: Text(S.of(context).deleteMyAccount),
          ),
        ],
      ),
    );
  }
}
