import 'package:adati/services/updates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads latest.json manifest', () {
    final u = UpdateService.parseManifest(
        '{"version":"1.1.0","build":2,"apk":"apks/adati-1.1.0.apk","notes":"جديد"}');
    expect(u!.versionName, '1.1.0');
    expect(u.buildNumber, 2);
    expect(u.apkUrl,
        'https://raw.githubusercontent.com/ahmedemak11-sys/adati-releases/main/apks/adati-1.1.0.apk');
    expect(u.notes, 'جديد');
  });

  test('broken manifest is ignored', () {
    expect(UpdateService.parseManifest('not json'), isNull);
    expect(UpdateService.parseManifest('{"version":"1"}'), isNull);
  });
}
