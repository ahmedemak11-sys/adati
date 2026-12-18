import 'package:adati/services/updates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads build number and version from release tag', () {
    expect(UpdateService.buildFromTag('v1.1.0+2'), 2);
    expect(UpdateService.versionFromTag('v1.1.0+2'), '1.1.0');
    expect(UpdateService.buildFromTag('v1.1.0'), isNull);
  });
}
