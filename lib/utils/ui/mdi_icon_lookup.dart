import 'package:flutter/widgets.dart';
import 'package:thingsboard_app/utils/ui/mdi_icons.g.dart';

/// The Material Design Icons icon for [name]: `account-circle` as the
/// ThingsBoard web UI writes it, or `accountCircle`.
IconData? mdiIconFromString(String name) =>
    mdiIcons[name.replaceAll(RegExp('[-_]'), '').toLowerCase()];
