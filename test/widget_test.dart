import 'dart:convert';

import 'package:asfaloth/app/asfaloth_app.dart';
import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_scope.dart';
import 'package:asfaloth/core/config/app_config.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/feature/capture/presentation/capture_page.dart';
import 'package:asfaloth/feature/home/presentation/home_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

AsfalothApp _app({AuthController? authController}) {
  return AsfalothApp(
    authController: authController,
    captureMediaSource: FakeCaptureMediaSource(),
  );
}

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _shellWithAuth(Widget child, {AuthController? controller}) {
  final auth = controller ??
      AuthController(AuthApi(baseUrl: () => 'http://test.invalid'));
  return AuthScope(
    controller: auth,
    child: MaterialApp(theme: AsfalothTheme.dark(), home: child),
  );
}

http.Response _jsonResponse(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  setUp(() {
    AppConfig.setEnvironment(ApiEnvironment.remote);
  });

  testWidgets('renders the redesigned shell and capture tab', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('吃法'), findsOneWidget);
    expect(find.text('🍜'), findsOneWidget);
    expect(find.byKey(const Key('team-button')), findsOneWidget);
    expect(find.byKey(const Key('login-entry-button')), findsOneWidget);
    expect(find.byKey(const Key('brand-title')), findsOneWidget);

    // Only two bottom tabs with monochrome icons.
    expect(find.text('拍摄'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.text('📷'), findsNothing);
    expect(find.text('⭐'), findsNothing);
    expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsWidgets);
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

  testWidgets('opens the team page from the header', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('team-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('team-page')), findsOneWidget);
    expect(find.text('饮食男女'), findsOneWidget);
    expect(find.text('登录后查看我的团队'), findsOneWidget);
    expect(find.byKey(const Key('team-invite-code-button')), findsOneWidget);
  });

  testWidgets('photo stack prompts login when logged out', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('recent-photo-placeholder-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recent-photo-placeholder-1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('photo-stack')));
    await tester.pumpAndSettle();

    expect(find.text('请先登录后查看我的三餐'), findsOneWidget);
    expect(find.text('欢迎回来'), findsOneWidget);
  });

  testWidgets('shutter prompts login when logged out', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();

    expect(find.text('请先登录后再拍摄'), findsOneWidget);
    expect(find.text('欢迎回来'), findsOneWidget);
  });

  testWidgets('swiping up slides the photo feed up from the bottom and keeps tabs', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.fling(
      find.byKey(const Key('camera-viewfinder')),
      const Offset(0, -240),
      1200,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('feed-page')), findsOneWidget);
    expect(find.text('登录后查看团队照片流'), findsOneWidget);
    expect(find.text('拍摄'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);

    await tester.tap(find.byKey(const Key('feed-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feed-page')), findsNothing);
    expect(find.byKey(const Key('camera-viewfinder')), findsOneWidget);
  });

  testWidgets('AI tab opens its placeholder page', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();

    expect(find.text('AI 营养助手'), findsOneWidget);
  });

  testWidgets('energy bar shows over-budget state', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(
      _shellWithAuth(
        HomeShell(
          consumedKcal: 2300,
          targetKcal: 2000,
          captureMediaSource: FakeCaptureMediaSource(),
        ),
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

  testWidgets('tap 吃法 5 times enters developer mode and switches API base URL', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(AppConfig.apiBaseUrl, 'https://asfaloth.ebichu.cc');

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('brand-title')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('developer-sheet')), findsNothing);

    await tester.tap(find.byKey(const Key('brand-title')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('developer-sheet')), findsOneWidget);
    expect(find.text('http://localhost:5173'), findsOneWidget);
    expect(find.text('https://asfaloth.ebichu.cc'), findsOneWidget);

    await tester.tap(find.byKey(const Key('env-local')));
    await tester.pumpAndSettle();

    expect(AppConfig.environment.value, ApiEnvironment.local);
    expect(AppConfig.apiBaseUrl, 'http://localhost:5173');
  });

  testWidgets('login, profile, weight logging, and logout work end to end', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/auth/login') {
        return _jsonResponse({
          'user': {
            'id': 'u1',
            'email': 'linyi@asfaloth.app',
            'createdAt': 1766000000,
          },
          'token': 'token-123',
          'expiresAt': 1768592000,
        }, 200);
      }
      if (request.url.path == '/api/v1/auth/logout') {
        return _jsonResponse({'success': true}, 200);
      }
      return _jsonResponse({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    AppConfig.setEnvironment(ApiEnvironment.local);
    final auth = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://localhost:5173'),
    );
    await tester.pumpWidget(_app(authController: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-entry-button')));
    await tester.pumpAndSettle();
    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.text('http://localhost:5173'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('auth-email')), 'linyi@asfaloth.app');
    await tester.enterText(find.byKey(const Key('auth-password')), 'password123');
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.user?.email, 'linyi@asfaloth.app');
    expect(find.byKey(const Key('login-entry-button')), findsNothing);
    expect(find.byKey(const Key('profile-entry-button')), findsOneWidget);
    expect(find.text('L'), findsOneWidget);

    final loginRequest = requests.singleWhere(
      (request) => request.url.path == '/api/v1/auth/login',
    );
    expect(loginRequest.url.toString(), 'http://localhost:5173/api/v1/auth/login');
    final loginBody = jsonDecode(loginRequest.body) as Map<String, dynamic>;
    expect(loginBody['email'], 'linyi@asfaloth.app');
    expect(loginBody['password'], 'password123');

    await tester.tap(find.byKey(const Key('profile-entry-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-page')), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
    expect(find.text('林一'), findsOneWidget);
    expect(find.text('28 岁 · 68.4 公斤'), findsOneWidget);
    expect(find.text('体重管理'), findsOneWidget);
    expect(find.text('目标 64.0 公斤 · 还差 4.4 公斤'), findsOneWidget);
    expect(find.text('45%'), findsOneWidget);
    expect(find.text('体重下降趋势'), findsOneWidget);
    expect(find.byKey(const Key('weight-trend-chart')), findsOneWidget);
    expect(find.byKey(const Key('record-weight-button')), findsOneWidget);
    expect(find.byKey(const Key('logout-button')), findsOneWidget);

    final profileScrollable = find.descendant(
      of: find.byKey(const Key('profile-scroll')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('体重与营养矩阵'),
      200,
      scrollable: profileScrollable,
    );
    expect(find.text('体重与营养矩阵'), findsOneWidget);
    expect(find.text('23.1'), findsOneWidget);
    expect(find.text('正常范围'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('record-weight-button')),
      -200,
      scrollable: profileScrollable,
    );
    await tester.tap(find.byKey(const Key('record-weight-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weight-slider')), findsOneWidget);
    await tester.tap(find.byKey(const Key('save-weight-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-page')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('logout-button')),
      -200,
      scrollable: profileScrollable,
    );
    await tester.tap(find.byKey(const Key('logout-button')));
    await tester.pumpAndSettle();

    expect(auth.isAuthenticated, isFalse);
    expect(find.byKey(const Key('login-entry-button')), findsOneWidget);
    final logoutRequest = requests.singleWhere(
      (request) => request.url.path == '/api/v1/auth/logout',
    );
    expect(logoutRequest.headers['authorization'], 'Bearer token-123');
  });

  testWidgets('register submits to register endpoint and logs in', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/auth/register') {
        return _jsonResponse({
          'user': {
            'id': 'u2',
            'email': 'new@example.com',
            'createdAt': 1766000000,
          },
          'token': 'token-456',
          'expiresAt': 1768592000,
        }, 201);
      }
      return _jsonResponse({'error': 'Not found', 'code': 'not-found'}, 404);
    });
    final auth = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://localhost:5173'),
    );
    await tester.pumpWidget(_app(authController: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-entry-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('去注册'));
    await tester.pumpAndSettle();
    expect(find.text('创建账号'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('auth-email')), 'new@example.com');
    await tester.enterText(find.byKey(const Key('auth-password')), 'password123');
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.user?.email, 'new@example.com');
    expect(find.byKey(const Key('profile-entry-button')), findsOneWidget);
    expect(
      requests.singleWhere((r) => r.url.path == '/api/v1/auth/register').method,
      'POST',
    );
  });

  testWidgets('login shows backend error message', (tester) async {
    _usePhoneViewport(tester);
    final client = MockClient((request) async {
      return _jsonResponse({
        'error': 'Invalid e-mail or password',
        'code': 'invalid-credentials',
      }, 401);
    });
    final auth = AuthController(
      AuthApi(client: client, baseUrl: () => 'http://localhost:5173'),
    );
    await tester.pumpWidget(_app(authController: auth));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-entry-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth-email')), 'wrong@example.com');
    await tester.enterText(find.byKey(const Key('auth-password')), 'wrongpass');
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('邮箱或密码错误'), findsOneWidget);
    expect(auth.isAuthenticated, isFalse);
  });
}
