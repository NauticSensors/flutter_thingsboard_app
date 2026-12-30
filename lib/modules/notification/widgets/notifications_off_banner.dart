import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:thingsboard_app/config/themes/app_colors.dart';
import 'package:thingsboard_app/config/themes/tb_text_styles.dart';
import 'package:thingsboard_app/generated/l10n.dart';
import 'package:thingsboard_app/locator.dart';
import 'package:thingsboard_app/utils/services/notification_service.dart';
import 'package:thingsboard_app/utils/services/notification_settings_page.dart';

/// Says that this phone shows no alarms, because the user refused notifications
/// or switched them off. Without it nobody notices until an alarm is missed.
class NotificationsOffBanner extends StatelessWidget {
  const NotificationsOffBanner({
    super.key,
    this.openSettings = openNotificationSettings,
  });

  final Future<void> Function() openSettings;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: getIt<NotificationService>().notificationsAllowed,
      builder: (context, allowed, _) {
        if (allowed != false) {
          return const SizedBox.shrink();
        }
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          // Leaves half of the screen for the page, also with very large text.
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height / 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.notificationWarning.withValues(alpha: .12),
            border: Border.all(color: AppColors.notificationWarning),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    const Icon(
                      Icons.notifications_off_outlined,
                      color: AppColors.notificationWarning,
                    ),
                    Expanded(
                      child: Text(
                        S.of(context).notificationsOffTitle,
                        style: TbTextStyles.labelLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  // On an iPhone the button does not end at the switch itself.
                  child: Text(
                    defaultTargetPlatform == TargetPlatform.iOS
                        ? '${S.of(context).notificationsOffText} '
                            '${S.of(context).notificationsOffWhereIos}'
                        : S.of(context).notificationsOffText,
                    style: TbTextStyles.bodyMedium,
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: openSettings,
                    child: Text(S.of(context).notificationsOffButton),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
