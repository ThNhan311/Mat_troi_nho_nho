import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fitcenter_ad/screens/account_page.dart';
import 'package:fitcenter_ad/services/admin_account_service.dart';
import 'package:fitcenter_ad/services/api_client.dart';
import 'package:fitcenter_ad/services/kiosk_desk_service.dart';

String id(int n) =>
    '10000000-0000-4000-8000-0000000000${n.toString().padLeft(2, '0')}';

Map<String, dynamic> account(int n, String name, String role) => {
  'userId': id(n),
  'profileId': id(n + 20),
  'email': 'p$n@example.invalid',
  'fullName': name,
  'role': role,
  'status': 'ACTIVE',
  'activationPending': false,
};

http.Response json(Object? body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> open(WidgetTester t, {required bool camera}) async {
  await t.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final api = ApiClient(
    expectedRole: 'ADMIN',
    baseUri: Uri.parse('http://localhost/api/v1'),
    client: MockClient((r) async {
      final path = r.url.path;
      if (path.endsWith('/login')) {
        return json({'role': 'ADMIN', 'accessToken': 'a', 'refreshToken': 'r'});
      }
      if (path.endsWith('/admin/attendance')) return json([]);
      if (path.endsWith('/account-details')) {
        Map<String, dynamic> detail(int n, String? plan, String? face) => {
          'profileId': id(n + 20),
          'planName': plan,
          'planState': plan == null ? null : 'ACTIVE',
          'face': face,
        };
        return json([
          detail(1, 'Goi 30', 'ENROLLED'),
          detail(2, 'Goi 90', 'NONE'),
          detail(3, null, null),
          detail(4, null, 'NONE'),
        ]);
      }
      if (path.endsWith('/personal-trainers')) {
        return json([account(4, 'Huan', 'PT')]);
      }
      return json([
        account(1, 'An', 'MEMBER'),
        account(2, 'Binh', 'MEMBER'),
        account(3, 'Chi', 'MEMBER'),
      ]);
    }),
  );
  addTearDown(api.dispose);
  await api.login('admin@example.invalid', 'synthetic');
  await t.pumpWidget(
    MaterialApp(
      home: AccountsPage(
        service: AdminAccountService(api),
        onLogout: () {},
        kiosk: camera ? KioskDeskService(api) : null,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Finder get dropdown => find.byType(DropdownMenu<String>);

Future<void> choose(WidgetTester t, String label) async {
  await t.tap(dropdown);
  await t.pumpAndSettle();
  await t.tap(find.widgetWithText(MenuItemButton, label).last);
  await t.pumpAndSettle();
}

List<String> choices(WidgetTester t) => [
  for (final entry
      in t.widget<DropdownMenu<String>>(dropdown).dropdownMenuEntries)
    entry.label,
];

void main() {
  testWidgets('filters by missing face and by package', (t) async {
    await open(t, camera: true);
    expect(choices(t), [
      'Tất cả',
      'Chưa đăng ký khuôn mặt',
      'Gói: Goi 30',
      'Gói: Goi 90',
    ]);
    await choose(t, 'Chưa đăng ký khuôn mặt');
    // An unknown face state (Chi) is not reported as missing.
    expect(find.text('Binh'), findsOneWidget);
    expect(find.text('An'), findsNothing);
    expect(find.text('Chi'), findsNothing);
    await choose(t, 'Gói: Goi 30');
    expect(find.text('An'), findsOneWidget);
    expect(find.text('Binh'), findsNothing);
    await choose(t, 'Tất cả');
    expect(find.text('3 tài khoản'), findsOneWidget);
  });

  testWidgets('the list opens below the field', (t) async {
    await open(t, camera: true);
    final field = t.getRect(dropdown);
    await t.tap(dropdown);
    await t.pumpAndSettle();
    final first = t.getRect(find.widgetWithText(MenuItemButton, 'Tất cả').last);
    expect(first.top, greaterThanOrEqualTo(field.bottom - 1));
  });

  testWidgets('trainers have no package choices and the filter resets', (
    t,
  ) async {
    await open(t, camera: true);
    await choose(t, 'Gói: Goi 90');
    await t.tap(find.text('Huấn luyện viên').first);
    await t.pumpAndSettle();
    expect(choices(t), ['Tất cả', 'Chưa đăng ký khuôn mặt']);
    expect(find.text('Huan'), findsOneWidget);
  });

  testWidgets('no face choice without a camera screen', (t) async {
    await open(t, camera: false);
    expect(choices(t), ['Tất cả', 'Gói: Goi 30', 'Gói: Goi 90']);
  });
}
