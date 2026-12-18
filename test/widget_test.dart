import 'package:asfaloth/app/asfaloth_app.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/feature/capture/presentation/capture_page.dart';
import 'package:asfaloth/feature/home/presentation/home_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('renders the redesigned shell and capture tab', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    expect(find.text('吃法'), findsOneWidget);
    expect(find.text('🍜'), findsOneWidget);
    expect(find.byKey(const Key('team-button')), findsOneWidget);
    expect(find.text('L'), findsOneWidget); // linyi@asfaloth.app

    // Only two bottom tabs.
    expect(find.text('拍摄'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.text('发现'), findsNothing);
    expect(find.text('健康'), findsNothing);
    expect(find.text('我的'), findsNothing);

    // Capture tab defaults.
    expect(find.textContaining('820', findRichText: true), findsOneWidget);
    expect(find.text('还剩 1180 千卡'), findsOneWidget);
    expect(find.byKey(const Key('camera-viewfinder')), findsOneWidget);
    expect(find.byKey(const Key('shutter-button')), findsOneWidget);
    expect(find.byKey(const Key('photo-stack')), findsOneWidget);
    expect(find.text('早餐'), findsOneWidget);
    expect(find.text('午餐'), findsOneWidget);
    expect(find.text('晚餐'), findsOneWidget);

    final viewfinder = tester.widget<AspectRatio>(
      find.byKey(const Key('camera-viewfinder')),
    );
    expect(viewfinder.aspectRatio, 3 / 4);
    final size = tester.getSize(find.byKey(const Key('camera-viewfinder')));
    expect(size.width / size.height, closeTo(3 / 4, 0.01));

    expect(tester.takeException(), isNull);
  });

  testWidgets('opens the teams placeholder sheet from the header', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('team-button')));
    await tester.pumpAndSettle();

    expect(find.text('我的团队'), findsOneWidget);
    expect(find.textContaining('团队功能后补'), findsOneWidget);
  });

  testWidgets('opens own records placeholder from the photo stack', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('photo-stack')));
    await tester.pumpAndSettle();

    expect(find.text('我的饮食记录'), findsOneWidget);
    expect(find.textContaining('待实现'), findsOneWidget);
  });

  testWidgets('shutter shows placeholder feedback', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pump();

    expect(find.text('拍摄与营养分析功能待接入'), findsOneWidget);
  });

  testWidgets('swiping up opens the team photo stream placeholder', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    await tester.fling(
      find.byKey(const Key('camera-viewfinder')),
      const Offset(0, -240),
      1200,
    );
    await tester.pumpAndSettle();

    expect(find.text('团队照片流'), findsOneWidget);
    expect(find.textContaining('按时间排序'), findsOneWidget);

    await tester.tap(find.byKey(const Key('feed-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('camera-viewfinder')), findsOneWidget);
  });

  testWidgets('AI tab opens its placeholder page', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const AsfalothApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();

    expect(find.text('AI 营养助手'), findsOneWidget);
  });

  testWidgets('energy bar shows over-budget state', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AsfalothTheme.dark(),
        home: const HomeShell(consumedKcal: 2300, targetKcal: 2000),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已超 300 千卡'), findsOneWidget);
  });

  testWidgets('meal selector supports tap and swipe selection', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final changes = <MealSlot>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AsfalothTheme.dark(),
        home: Scaffold(body: MealSelector(onChanged: changes.add)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('早餐'));
    await tester.pumpAndSettle();
    expect(changes.last, MealSlot.breakfast);

    await tester.drag(find.byType(PageView), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(changes.last, MealSlot.lunch);
  });
}
