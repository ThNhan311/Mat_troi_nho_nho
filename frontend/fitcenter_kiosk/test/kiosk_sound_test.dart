import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitcenter_kiosk/features/kiosk/services/kiosk_sound.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the success sound is bundled with the app', () async {
    final data = await rootBundle.load('assets/${KioskSound.successAsset}');
    expect(String.fromCharCodes(data.buffer.asUint8List(0, 4)), 'RIFF');
  });

  test('success plays that sound once', () async {
    final played = <String>[];
    await KioskSound(play: (asset) async => played.add(asset)).success();
    expect(played, [KioskSound.successAsset]);
  });

  test('a playback failure never breaks check-in', () async {
    final sound = KioskSound(play: (_) async => throw StateError('no audio'));
    await expectLater(sound.success(), completes);
  });
}
