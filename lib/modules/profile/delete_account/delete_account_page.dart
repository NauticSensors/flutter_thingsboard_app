import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:thingsboard_app/config/themes/app_colors.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/modules/profile/delete_account/account_deletion.dart';
import 'package:thingsboard_app/utils/services/overlay_service/i_overlay_service.dart';
import 'package:thingsboard_app/widgets/tb_app_bar.dart';

/// BlueStar: says what deleting the account removes and what stays, and
/// deletes it after a confirmation. Opened from the profile page.
class DeleteAccountPage extends StatelessWidget {
  const DeleteAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: TbAppBar(title: Text(S.of(context).deleteMyAccount)),
      body: const DeleteAccountView(),
    );
  }
}

class DeleteAccountView extends HookConsumerWidget {
  const DeleteAccountView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary);
    final heading = textTheme.titleMedium?.copyWith(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.w600,
    );
    final deleting = useState(false);
    final failed = useState(false);

    Future<void> delete() async {
      final overlay = getIt<IOverlayService>();
      final deletion = ref.read(accountDeletionProvider);
      final confirmed = await overlay.showConfirmDialog(
        content:
            (ctx) => DialogContent(
              title: S.of(ctx).deleteMyAccountConfirmTitle,
              message: S.of(ctx).deleteMyAccountConfirmMessage,
              ok: S.of(ctx).delete,
              cancel: S.of(ctx).cancel,
            ),
      );
      if (confirmed != true || !context.mounted) return;

      deleting.value = true;
      failed.value = false;
      try {
        await deletion.deleteAccount();
      } catch (e) {
        log('$e');
        if (context.mounted) {
          deleting.value = false;
          failed.value = true;
        }
        return;
      }

      // The account is gone: sign out, and the login screen says so.
      await deletion.signOut();
      overlay.showSuccessNotification(
        (ctx) => S.of(ctx).deleteMyAccountDone,
        duration: const Duration(seconds: 4),
      );
    }

    Widget section(String title, List<String> items) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(title, style: heading),
          ...items.map(
            (item) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: body),
                Expanded(child: Text(item, style: body)),
              ],
            ),
          ),
        ],
      );
    }

    return PopScope(
      // Leaving the page does not stop a deletion that has started
      canPop: !deleting.value,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              Text(s.deleteMyAccountIntro, style: body),
              section(s.deleteMyAccountDeletedTitle, [
                s.deleteMyAccountDeletedId,
                s.deleteMyAccountDeletedBoats,
                s.deleteMyAccountDeletedReadings,
                s.deleteMyAccountDeletedSensors,
              ]),
              section(s.deleteMyAccountKeptTitle, [
                s.deleteMyAccountKeptDevices,
                s.deleteMyAccountKeptReadings,
                s.deleteMyAccountKeptInvoices,
              ]),
              Text(s.deleteMyAccountSharedBoat, style: body),
              Text(s.deleteMyAccountSignInAgain, style: body),
              // above the button: the button sits at the bottom of the screen,
              // so a text below it would be out of sight
              if (failed.value)
                Text(
                  s.deleteMyAccountFailed,
                  style: body?.copyWith(color: AppColors.textError),
                ),
              if (deleting.value)
                Row(
                  spacing: 16,
                  children: [
                    const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    Expanded(child: Text(s.deleteMyAccountBusy, style: body)),
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.textError,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.all(16),
                    ),
                    onPressed: delete,
                    icon: const Icon(Icons.delete_forever),
                    label: Text(s.deleteMyAccountButton),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
