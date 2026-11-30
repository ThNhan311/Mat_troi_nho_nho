import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitcenter_kiosk/features/kiosk/screens/kiosk_success_screen.dart';

void main() {
  testWidgets('a successful check-in also says the barrier is open', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: KioskSuccessScreen(memberName: 'An')),
    );
    expect(find.text('Check-in thành công'), findsOneWidget);
    expect(find.text('Thanh chắn cửa đã được mở.'), findsOneWidget);
  });
}
