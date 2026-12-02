import 'package:flutter_test/flutter_test.dart';
import 'package:thingsboard_app/utils/ui/mdi_icon_lookup.dart';

void main() {
  test('resolves the dashed name the web UI writes and the camelCase name', () {
    final dashed = mdiIconFromString('account-circle');
    expect(dashed, isNotNull);
    expect(mdiIconFromString('accountCircle'), dashed);
    expect(dashed!.fontFamily, 'MaterialDesignIcons');
  });

  test('resolves boat and bluetooth icons', () {
    expect(mdiIconFromString('sail-boat'), isNotNull);
    expect(mdiIconFromString('bluetooth'), isNotNull);
  });

  test('returns null for an unknown name', () {
    expect(mdiIconFromString('no-such-icon'), isNull);
  });
}
