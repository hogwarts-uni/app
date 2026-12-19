import 'dart:async';
import 'dart:convert';

import 'package:asfaloth/core/auth/auth_api.dart';
import 'package:asfaloth/core/auth/auth_controller.dart';
import 'package:asfaloth/core/auth/auth_models.dart';
import 'package:asfaloth/core/auth/auth_scope.dart';
import 'package:asfaloth/core/designsystem/asfaloth_theme.dart';
import 'package:asfaloth/core/posts/post_api.dart';
import 'package:asfaloth/core/posts/post_photo_image.dart';
import 'package:asfaloth/feature/capture/model/captured_photo.dart';
import 'package:asfaloth/feature/capture/presentation/capture_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

const AuthUser _testUser = AuthUser(
  id: 'user-1',
  email: 'linyi@asfaloth.app',
  createdAt: 1766000000,
);

http.Response _json(Object payload, int status) {
  return http.Response(
    jsonEncode(payload),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

class _PostApiRecorder {
  _PostApiRecorder({
    this.failUploadStatus = 0,
    List<Map<String, dynamic>>? recentItems,
  }) : recentItems = recentItems ?? const <Map<String, dynamic>>[] {
    var uploadIndex = 0;
    api = PostApi(
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET' && request.url.path == '/api/v1/posts') {
          return _json({
            'items': recentItems ?? const <Map<String, dynamic>>[],
            'nextCursor': null,
          }, 200);
        }
        if (request.url.path == '/api/v1/uploads/photos') {
          if (failUploadStatus != 0) {
            return _json({
              'error': 'Upload failed',
              'code': 'payload-too-large',
            }, failUploadStatus);
          }
          uploadIndex += 1;
          return _json({
            'id': 'photo-$uploadIndex',
            'r2Key': 'photos/user-1/photo-$uploadIndex.png',
            'contentType': request.headers['content-type'],
            'sizeBytes': request.bodyBytes.length,
          }, 201);
        }
        if (request.url.path == '/api/v1/posts') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final photos = <Map<String, dynamic>>[];
          var totalCalories = 0;
          final rawPhotos = (body['photos'] as List<dynamic>).cast<Map<String, dynamic>>();
          for (var index = 0; index < rawPhotos.length; index += 1) {
            final photo = rawPhotos[index];
            final calories = photo['totalCalories'] as int;
            totalCalories += calories;
            photos.add({
              'id': 'photo-${index + 1}',
              'r2Key': photo['r2Key'],
              'position': index,
              'totalCalories': calories,
              'caloriesSource': 'manual',
              'llmResults': <Object>[],
              'contentUrl': 'https://cdn-asfaloth.ebichu.cc/${photo['r2Key']}',
            });
          }
          return _json({
            'id': 'post-1',
            'author': {
              'id': 'user-1',
              'displayName': null,
              'avatar': {'initial': 'L', 'bgColor': '#F0ABFC'},
            },
            'createdAt': 1797567600,
            'mealType': body['mealType'],
            'totalCalories': totalCalories,
            'photos': photos,
            'likes': {'count': 0, 'likedByMe': false},
          }, 201);
        }
        return _json({'error': 'Not found', 'code': 'post-not-found'}, 404);
      }),
      baseUrl: () => 'http://test.local',
    );
  }

  final int failUploadStatus;
  final List<Map<String, dynamic>>? recentItems;
  final List<http.Request> requests = <http.Request>[];
  late final PostApi api;
}

Map<String, dynamic> _recentPostJson(
  String id,
  int createdAt, {
  String mealType = 'lunch',
  int totalCalories = 420,
}) {
  return {
    'id': id,
    'author': {
      'id': 'user-1',
      'displayName': null,
      'avatar': {'initial': 'L', 'bgColor': '#F0ABFC'},
    },
    'createdAt': createdAt,
    'mealType': mealType,
    'totalCalories': totalCalories,
    'photos': [
      {
        'id': '$id-photo-0',
        'r2Key': 'photos/user-1/$id-photo-0.jpg',
        'position': 0,
        'totalCalories': totalCalories,
        'caloriesSource': 'manual',
        'llmResults': <Object>[],
        'contentUrl': 'http://test.local/photos/$id-photo-0.jpg',
      },
    ],
    'likes': {'count': 0, 'likedByMe': false},
  };
}

Widget _wrapCapture({
  required FakeCaptureMediaSource source,
  required PostApi postApi,
  AuthController? authController,
  List<CapturedPhoto>? initialPhotos,
}) {
  final controller = authController ??
      AuthController(
        AuthApi(baseUrl: () => 'http://test.local'),
        initialUser: _testUser,
        initialToken: 'token-123',
      );
  return AuthScope(
    controller: controller,
    child: MaterialApp(
      theme: AsfalothTheme.dark(),
      home: Scaffold(
        body: CapturePage(
          mediaSource: source,
          postApi: postApi,
          initialPhotos: initialPhotos ?? const <CapturedPhoto>[],
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    PostApi.clearCachedPosts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('native capture appends thumbnails and drawer posts per-photo calories', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(source: source, postApi: recorder.api),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('confirm-photos-button')), findsNothing);
    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('capture-thumbnail-0')), findsOneWidget);
    expect(find.byKey(const Key('confirm-photos-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('capture-thumbnail-1')), findsOneWidget);
    expect(source.takeCalls, 2);

    await tester.tap(find.byKey(const Key('confirm-photos-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-photo-hint')), findsOneWidget);
    expect(find.byKey(const Key('calorie-slider')), findsNothing);
    expect(find.byKey(const Key('drawer-photo-0')), findsOneWidget);
    expect(find.byKey(const Key('drawer-photo-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('drawer-photo-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calorie-slider')), findsOneWidget);
    var slider = tester.widget<Slider>(find.byKey(const Key('calorie-slider')));
    expect(slider.value, 0);
    slider.onChanged!(420);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-calorie-badge-0')), findsOneWidget);
    expect(find.text('420 千卡'), findsWidgets);

    await tester.tap(find.byKey(const Key('drawer-photo-1')));
    await tester.pumpAndSettle();
    slider = tester.widget<Slider>(find.byKey(const Key('calorie-slider')));
    expect(slider.value, 0);
    slider.onChanged!(200);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-calorie-badge-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('drawer-photo-0')));
    await tester.pumpAndSettle();
    slider = tester.widget<Slider>(find.byKey(const Key('calorie-slider')));
    expect(slider.value, 420);

    await tester.tap(find.byKey(const Key('drawer-meal-dinner')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-post-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('select-photo-hint')), findsNothing);
    expect(find.byKey(const Key('capture-thumbnails')), findsNothing);
    expect(find.text('发布成功'), findsOneWidget);

    final uploads = recorder.requests
        .where((request) => request.url.path == '/api/v1/uploads/photos')
        .toList();
    expect(uploads, hasLength(2));
    for (final upload in uploads) {
      expect(upload.method, 'POST');
      expect(upload.headers['authorization'], 'Bearer token-123');
      expect(upload.headers['content-type'], 'image/png');
      expect(upload.bodyBytes, testPngBytes());
    }

    final createRequest = recorder.requests.singleWhere(
      (request) =>
          request.method == 'POST' && request.url.path == '/api/v1/posts',
    );
    expect(createRequest.headers['authorization'], 'Bearer token-123');
    final body = jsonDecode(createRequest.body) as Map<String, dynamic>;
    expect(body['mealType'], 'dinner');
    expect(body['photos'], [
      {'r2Key': 'photos/user-1/photo-1.png', 'totalCalories': 420},
      {'r2Key': 'photos/user-1/photo-2.png', 'totalCalories': 200},
    ]);
  });

  testWidgets('web viewfinder opens multi-select picker and appends photos', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource(
      isFilePickerPlatform: true,
      pickQueue: [testPhoto('pick-a'), testPhoto('pick-b')],
    );
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(source: source, postApi: recorder.api),
    );
    await tester.pumpAndSettle();

    expect(find.text('点击选择照片'), findsOneWidget);
    await tester.tap(find.byKey(const Key('web-photo-picker')));
    await tester.pumpAndSettle();

    expect(source.pickCalls, 1);
    expect(find.byKey(const Key('capture-thumbnail-0')), findsOneWidget);
    expect(find.byKey(const Key('capture-thumbnail-1')), findsOneWidget);
    expect(find.byKey(const Key('confirm-photos-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-photos-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawer-photo-strip')), findsOneWidget);
  });

  testWidgets('long press shutter shows progress and opens drawer', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(
        source: source,
        postApi: recorder.api,
        initialPhotos: [testPhoto('existing-1')],
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('shutter-button'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    await tester.pump(const Duration(milliseconds: 900));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('drawer-photo-strip')), findsOneWidget);
    expect(source.takeCalls, 0);
  });

  testWidgets('early release of shutter captures instead of opening drawer', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(
        source: source,
        postApi: recorder.api,
        initialPhotos: [testPhoto('existing-1')],
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('shutter-button'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('drawer-photo-strip')), findsNothing);
    expect(source.takeCalls, 1);
    expect(find.byKey(const Key('capture-thumbnail-1')), findsOneWidget);
  });

  testWidgets('photo stack shows recent posts and opens My Meals', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder(
      recentItems: [
        _recentPostJson('recent-1', 1797577200, mealType: 'lunch'),
        _recentPostJson('recent-2', 1797573600, mealType: 'dinner'),
      ],
    );
    await tester.pumpWidget(
      _wrapCapture(source: source, postApi: recorder.api),
    );
    await tester.pumpAndSettle();

    final listRequest = recorder.requests.singleWhere(
      (request) =>
          request.method == 'GET' &&
          request.url.path == '/api/v1/posts' &&
          request.url.queryParameters['mine'] == 'true',
    );
    expect(listRequest.url.queryParameters['limit'], '2');
    expect(find.byKey(const Key('recent-photo-0')), findsOneWidget);
    expect(find.byKey(const Key('recent-photo-1')), findsOneWidget);
    expect(
      find.byKey(const Key('recent-photo-placeholder-0')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('photo-stack')));
    await tester.pumpAndSettle();
    expect(find.text('我的三餐'), findsOneWidget);
    expect(find.byKey(const Key('my-meals-page')), findsOneWidget);
  });

  testWidgets('refreshes each home thumbnail when post identity changes', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final refreshedPosts = Completer<http.Response>();
    var requestCount = 0;
    final postApi = PostApi(
      client: MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/v1/posts') {
          requestCount += 1;
          if (requestCount == 1) {
            return _json({
              'items': [
                _recentPostJson('post-b', 1797577200),
                _recentPostJson('post-c', 1797573600),
              ],
              'nextCursor': null,
            }, 200);
          }
          return refreshedPosts.future;
        }
        return _json({'error': 'Not found', 'code': 'not-found'}, 404);
      }),
      baseUrl: () => 'http://test.local',
    );

    await postApi.listPosts(token: 'token-123', limit: 2, mine: true);
    await tester.pumpWidget(
      _wrapCapture(
        source: FakeCaptureMediaSource(),
        postApi: postApi,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<PostPhotoImage>(
            find.byKey(const ValueKey<String>('post-b-photo-0')),
          )
          .photo
          .id,
      'post-b-photo-0',
    );

    refreshedPosts.complete(
      _json({
        'items': [
          _recentPostJson('post-a', 1797580000),
          _recentPostJson('post-b', 1797577200),
        ],
        'nextCursor': null,
      }, 200),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<PostPhotoImage>(
            find.byKey(const ValueKey<String>('post-a-photo-0')),
          )
          .photo
          .id,
      'post-a-photo-0',
    );
    expect(
      tester
          .widget<PostPhotoImage>(
            find.byKey(const ValueKey<String>('post-b-photo-0')),
          )
          .photo
          .id,
      'post-b-photo-0',
    );
  });

  testWidgets('unauthenticated capture prompts login', (tester) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    final auth = AuthController(AuthApi(baseUrl: () => 'http://test.local'));
    await tester.pumpWidget(
      _wrapCapture(
        source: source,
        postApi: recorder.api,
        authController: auth,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();

    expect(source.takeCalls, 0);
    expect(find.text('请先登录后再拍摄'), findsOneWidget);
    expect(find.text('欢迎回来'), findsOneWidget);
  });

  testWidgets('caps photos at 9 and shows limit feedback', (tester) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource(
      isFilePickerPlatform: true,
      pickQueue: [for (var i = 0; i < 11; i += 1) testPhoto('pick-$i')],
    );
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(source: source, postApi: recorder.api),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('web-photo-picker')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('capture-thumbnail-0')), findsOneWidget);
    expect(find.text('9/$maxPhotosPerPost'), findsOneWidget);
    expect(find.byKey(const Key('capture-thumbnail-9')), findsNothing);
    expect(find.text('最多上传 9 张照片'), findsOneWidget);
  });

  testWidgets('selected drawer photo shows a delete action and removes it', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(
        source: source,
        postApi: recorder.api,
        initialPhotos: [testPhoto('a'), testPhoto('b')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm-photos-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawer-photo-delete-0')), findsNothing);

    await tester.tap(find.byKey(const Key('drawer-photo-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawer-photo-delete-0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('drawer-photo-delete-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-photo-hint')), findsOneWidget);
    expect(find.byKey(const Key('drawer-photo-1')), findsNothing);

    await tester.tap(find.byKey(const Key('drawer-close-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('capture-thumbnail-0')), findsOneWidget);
    expect(find.byKey(const Key('capture-thumbnail-1')), findsNothing);
  });

  testWidgets('dragging a capture thumbnail to the bottom deletes it', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder();
    await tester.pumpWidget(
      _wrapCapture(source: source, postApi: recorder.api),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shutter-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('capture-thumbnail-0')), findsOneWidget);
    expect(find.byKey(const Key('capture-thumbnail-1')), findsOneWidget);

    final start = tester.getCenter(
      find.byKey(const Key('capture-thumbnail-0')),
    );
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(Offset(start.dx, screenHeight - 30));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('capture-delete-zone')), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('capture-thumbnail-1')), findsNothing);
    expect(find.text('1/9'), findsOneWidget);
  });

  testWidgets('confirm failure keeps drawer open and shows error', (tester) async {
    _usePhoneViewport(tester);
    final source = FakeCaptureMediaSource();
    final recorder = _PostApiRecorder(failUploadStatus: 413);
    await tester.pumpWidget(
      _wrapCapture(
        source: source,
        postApi: recorder.api,
        initialPhotos: [testPhoto('existing-1')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm-photos-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-photo-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-post-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('post-drawer-error')), findsOneWidget);
    expect(find.text('单张照片不能超过 10 MB'), findsOneWidget);
    expect(find.byKey(const Key('drawer-photo-strip')), findsOneWidget);
  });
}
