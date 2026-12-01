import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/realtime.dart';
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/auth/auth_pages.dart';

void main() {
  late List<http.Request> requests;

  Future<void> pumpLogin(WidgetTester tester) async {
    requests = [];
    final api = ApiClient(
      client: MockClient((req) async {
        requests.add(req);
        return http.Response(
          jsonEncode({'message': 'Invalid username/email or password', 'code': 'INVALID_CREDENTIALS'}),
          401,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final auth = AuthController(api, RealtimeService(api))..status = AuthStatus.signedOut;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: LoginPage()),
      ),
    );
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('empty form shows both errors and sends nothing', (tester) async {
    await pumpLogin(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Nhập tên đăng nhập hoặc email'), findsOneWidget);
    expect(find.text('Nhập mật khẩu'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('whitespace-only username is rejected', (tester) async {
    await pumpLogin(tester);

    await tester.enterText(field('Tên đăng nhập hoặc email'), '   ');
    await tester.enterText(field('Mật khẩu'), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Nhập tên đăng nhập hoặc email'), findsOneWidget);
    expect(find.text('Nhập mật khẩu'), findsNothing);
    expect(requests, isEmpty);
  });

  testWidgets('valid form calls login and shows the server error', (tester) async {
    await pumpLogin(tester);

    await tester.enterText(field('Tên đăng nhập hoặc email'), '  an  ');
    await tester.enterText(field('Mật khẩu'), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.text('Nhập tên đăng nhập hoặc email'), findsNothing);
    expect(find.text('Nhập mật khẩu'), findsNothing);
    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/api/v1/auth/login');
    expect(jsonDecode(requests.single.body), {'usernameOrEmail': 'an', 'password': 'secret123'});
    // The backend code is shown as a Vietnamese sentence, not the raw message.
    expect(find.text('Sai tên đăng nhập hoặc mật khẩu.'), findsOneWidget);
  });
}
