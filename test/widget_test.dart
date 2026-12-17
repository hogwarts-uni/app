import 'package:asfaloth/app/asfaloth_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders the Asfaloth home shell', (WidgetTester tester) async {
    await tester.pumpWidget(const AsfalothApp());

    expect(find.text('吃法'), findsOneWidget);
    expect(find.text('拍摄'), findsOneWidget);
    expect(find.text('发现'), findsOneWidget);
    expect(find.text('健康'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });

  testWidgets('opens the auth page from profile tab', (WidgetTester tester) async {
    await tester.pumpWidget(const AsfalothApp());

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    await tester.tap(find.text('登录 / 注册'));
    await tester.pumpAndSettle();

    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.text('登录'), findsOneWidget);
  });
}
