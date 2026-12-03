import 'package:go_router/go_router.dart';
import 'package:thingsboard_app/modules/profile/change_password_page.dart';
import 'package:thingsboard_app/modules/profile/delete_account/delete_account_page.dart';
import 'package:thingsboard_app/modules/profile/profile_page.dart';
import 'package:thingsboard_app/modules/profile/widget/profile_edit_page.dart';

class ProfileRoutes {
  static const profile = '/profile';
  static const changePassword = '/changePassword';
  static const editeProfile =  '/edit';
  // BlueStar
  static const deleteAccount = '/delete-account';
}

// Profile routes
final List<GoRoute> profileRoutes = [
  GoRoute(
    path: ProfileRoutes.profile,
    builder: (context, state) {
      final fullscreen = state.uri.queryParameters['fullscreen'] == 'true';
      return ProfilePage(fullscreen: fullscreen);
    },
    routes: [
        GoRoute(path: ProfileRoutes.changePassword,
       builder: (context, state) => const ChangePasswordPage(),),
      GoRoute(path: ProfileRoutes.editeProfile,
       builder: (context, state) => const ProfileEditPage(),),
      GoRoute(
        path: ProfileRoutes.deleteAccount,
        builder: (context, state) => const DeleteAccountPage(),
      ),
    ]
  ),
];
