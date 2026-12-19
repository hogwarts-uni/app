import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/posts/post_api.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/posts/post_photo_image.dart';
import '../../auth/presentation/auth_page.dart';
import '../../feed/presentation/feed_page.dart';
import '../../meals/presentation/my_meals_page.dart';
import '../media/capture_media_source.dart';
import '../media/capture_media_source_factory.dart';
import '../model/captured_photo.dart';
import '../model/meal_slot.dart';
import 'post_confirm_drawer.dart';

export '../model/meal_slot.dart';

/// Capture tab: energy budget, camera/picker viewfinder, meal picker, shutter, album.
class CapturePage extends StatefulWidget {
  const CapturePage({
    super.key,
    this.consumedKcal = 820,
    this.targetKcal = 2000,
    this.mediaSource,
    this.postApi,
    this.onOpenFeed,
    this.initialPhotos = const <CapturedPhoto>[],
  });

  final int consumedKcal;
  final int targetKcal;
  final CaptureMediaSource? mediaSource;
  final PostApi? postApi;
  final VoidCallback? onOpenFeed;
  final List<CapturedPhoto> initialPhotos;

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage>
    with SingleTickerProviderStateMixin {
  late final CaptureMediaSource _mediaSource;
  late final bool _ownsMediaSource;
  PostApi? _postApi;
  bool _ownsPostApi = false;
  late final AnimationController _longPressController;
  final List<CapturedPhoto> _photos = <CapturedPhoto>[];
  final Map<String, String> _uploadedKeys = <String, String>{};

  MealSlot _meal = MealSlot.lunch;
  double _verticalDrag = 0;
  bool _capturing = false;
  bool _picking = false;
  bool _publishing = false;
  bool _longPressTriggered = false;
  AuthController? _auth;
  String? _loadedRecentToken;
  List<Post> _recentPosts = const <Post>[];
  Post? _publishedPostForStack;
  String? _draggingPhotoId;
  bool _dragOverDeleteZone = false;

  @override
  void initState() {
    super.initState();
    _photos.addAll(widget.initialPhotos.take(maxPhotosPerPost));
    _mediaSource = widget.mediaSource ?? createCaptureMediaSource();
    _ownsMediaSource = widget.mediaSource == null;
    _mediaSource.addListener(_handleMediaSourceChanged);
    unawaited(_mediaSource.initialize());

    if (widget.postApi != null) {
      _postApi = widget.postApi;
    } else {
      _postApi = PostApi();
      _ownsPostApi = true;
    }

    _longPressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _longPressTriggered = true;
          _longPressController.value = 0;
          if (mounted) {
            unawaited(_openPostDrawer());
          }
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.read(context);
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_handleAuthChanged);
      _auth = auth;
      _auth!.addListener(_handleAuthChanged);
      _handleAuthChanged();
    }
  }

  void _handleAuthChanged() {
    final token = _auth?.token;
    if (token == _loadedRecentToken) {
      return;
    }
    final previousToken = _loadedRecentToken;
    _loadedRecentToken = token;
    if (previousToken != null) {
      PostApi.clearCachedPosts(token: previousToken);
    }
    if (token == null) {
      if (mounted) {
        setState(() => _recentPosts = const <Post>[]);
      }
      return;
    }
    unawaited(_loadRecentPosts(token));
  }

  Future<void> _loadRecentPosts(String token) async {
    final api = _postApi;
    if (api == null) {
      return;
    }
    final cacheScope = _auth?.user?.id;
    final cached = cacheScope == null
        ? api.cachedPosts(token: token, limit: 2, mine: true)
        : await api.restoreCachedPosts(
            token: token,
            cacheScope: cacheScope,
            limit: 2,
            mine: true,
          );
    if (!mounted || _auth?.token != token) {
      return;
    }
    if (cached != null && mounted && _auth?.token == token) {
      setState(() => _recentPosts = cached.items.take(2).toList());
    }
    try {
      final page = await api.listPosts(
        token: token,
        limit: 2,
        mine: true,
        cacheScope: cacheScope,
      );
      if (!mounted || _auth?.token != token) {
        return;
      }
      setState(() => _recentPosts = page.items.take(2).toList());
      await precachePostImages(context, page.items.take(2), token);
    } on Object {
      // Keep whatever thumbnails are already displayed.
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChanged);
    _longPressController.dispose();
    _mediaSource.removeListener(_handleMediaSourceChanged);
    if (_ownsMediaSource) {
      _mediaSource.dispose();
    }
    if (_ownsPostApi) {
      _postApi?.close();
    }
    super.dispose();
  }

  void _handleMediaSourceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _ensureLoggedIn({String message = '请先登录后再拍摄'}) {
    final auth = AuthScope.read(context);
    if (auth.isAuthenticated) {
      return true;
    }
    _showMessage(message);
    Navigator.of(context).push(AuthPage.route());
    return false;
  }

  void _openFeed() {
    final callback = widget.onOpenFeed;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).push(FeedPage.route(postApi: _postApi));
  }

  void _deletePhoto(String photoId) {
    if (_capturing || _picking || _publishing) {
      return;
    }
    if (!_photos.any((photo) => photo.id == photoId)) {
      return;
    }
    setState(() {
      _photos.removeWhere((photo) => photo.id == photoId);
      _uploadedKeys.remove(photoId);
    });
    _showMessage('已删除照片');
  }

  void _openMeals() {
    if (!_ensureLoggedIn(message: '请先登录后查看我的三餐')) {
      return;
    }
    Navigator.of(context).push(MyMealsPage.route(postApi: _postApi));
  }

  Future<void> _pickPhotos() async {
    if (_capturing || _picking) {
      return;
    }
    if (!_ensureLoggedIn()) {
      return;
    }
    if (_photos.length >= maxPhotosPerPost) {
      _showMessage('最多上传 $maxPhotosPerPost 张照片');
      return;
    }
    setState(() => _picking = true);
    try {
      final picked = await _mediaSource.pickPhotos();
      if (!mounted) {
        return;
      }
      _addPhotos(picked);
    } catch (error) {
      if (!mounted) {
        return;
      }
      final message = error is FormatException
          ? error.message
          : '选择照片失败，请重试';
      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  Future<void> _capturePhoto() async {
    if (_capturing || _picking) {
      return;
    }
    if (!_ensureLoggedIn()) {
      return;
    }
    if (_photos.length >= maxPhotosPerPost) {
      _showMessage('最多上传 $maxPhotosPerPost 张照片');
      return;
    }
    setState(() => _capturing = true);
    try {
      final photo = await _mediaSource.takePhoto();
      if (!mounted) {
        return;
      }
      if (photo != null) {
        _addPhotos(<CapturedPhoto>[photo]);
      }
    } on Object {
      if (mounted) {
        _showMessage('拍摄失败，请重试');
      }
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
      }
    }
  }

  void _addPhotos(List<CapturedPhoto> incoming) {
    if (incoming.isEmpty) {
      return;
    }
    final remaining = maxPhotosPerPost - _photos.length;
    final accepted = <CapturedPhoto>[];
    var skippedOversize = 0;
    var skippedType = 0;
    for (final photo in incoming) {
      if (accepted.length >= remaining) {
        break;
      }
      if (!allowedPhotoContentTypes.contains(photo.contentType)) {
        skippedType += 1;
        continue;
      }
      if (photo.bytes.isEmpty) {
        continue;
      }
      if (photo.bytes.length > maxPhotoBytes) {
        skippedOversize += 1;
        continue;
      }
      accepted.add(photo);
    }
    if (accepted.isNotEmpty) {
      setState(() => _photos.addAll(accepted));
    }
    if (skippedOversize > 0) {
      _showMessage('单张照片不能超过 10 MB');
    } else if (skippedType > 0) {
      _showMessage('仅支持 JPEG / PNG / WebP 图片');
    } else if (incoming.length > remaining && accepted.length == remaining) {
      _showMessage('最多上传 $maxPhotosPerPost 张照片');
    }
  }

  void _onShutterTapDown(TapDownDetails details) {
    if (_capturing || _picking || _publishing) {
      return;
    }
    _longPressTriggered = false;
    if (_photos.isNotEmpty && !_longPressController.isAnimating) {
      _longPressController.forward(from: 0);
    }
  }

  void _onShutterTapUp(TapUpDetails details) {
    if (_longPressTriggered) {
      _longPressTriggered = false;
      _longPressController.stop();
      _longPressController.value = 0;
      return;
    }
    _longPressController.stop();
    _longPressController.value = 0;
    if (_mediaSource.isFilePickerPlatform) {
      unawaited(_pickPhotos());
    } else {
      unawaited(_capturePhoto());
    }
  }

  void _onShutterTapCancel() {
    _longPressController.stop();
    _longPressController.value = 0;
    _longPressTriggered = false;
  }

  Future<void> _openPostDrawer() async {
    if (_photos.isEmpty || _publishing || _capturing || _picking) {
      return;
    }
    if (!_ensureLoggedIn()) {
      return;
    }
    final token = AuthScope.read(context).token;
    if (token == null) {
      return;
    }
    setState(() => _publishing = true);
    var published = false;
    try {
      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AsfalothColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          return PostConfirmDrawer(
            photos: List<CapturedPhoto>.unmodifiable(_photos),
            initialMeal: _meal,
            onDeletePhoto: (photoId) {
              if (!mounted) {
                return;
              }
              setState(() {
                _photos.removeWhere((photo) => photo.id == photoId);
                _uploadedKeys.remove(photoId);
              });
            },
            onConfirm: (meal, caloriesByPhotoId) async {
              final error = await _submitPost(
                token: token,
                meal: meal,
                caloriesByPhotoId: caloriesByPhotoId,
              );
              if (error == null && mounted) {
                setState(() => _meal = meal);
              }
              return error;
            },
          );
        },
      );
      published = result == true;
    } finally {
      if (mounted) {
        final created = published ? _publishedPostForStack : null;
        _publishedPostForStack = null;
        setState(() {
          _publishing = false;
          if (published) {
            _photos.clear();
            _uploadedKeys.clear();
            _longPressController.stop();
            _longPressController.value = 0;
            if (created != null) {
              _recentPosts = <Post>[
                created,
                ..._recentPosts.where((post) => post.id != created.id),
              ].take(2).toList();
            }
          }
        });
        if (published) {
          _showMessage('发布成功');
          if (created == null) {
            final token = _auth?.token;
            if (token != null) {
              unawaited(_loadRecentPosts(token));
            }
          }
        }
      }
    }
  }

  Future<String?> _submitPost({
    required String token,
    required MealSlot meal,
    required Map<String, int> caloriesByPhotoId,
  }) async {
    final api = _postApi;
    if (api == null) {
      return '服务暂不可用';
    }
    _publishedPostForStack = null;
    try {
      final photoInputs = <CreatePostPhotoInput>[];
      for (final photo in _photos) {
        var r2Key = _uploadedKeys[photo.id];
        if (r2Key == null) {
          final uploaded = await api.uploadPhoto(
            token: token,
            bytes: photo.bytes,
            contentType: photo.contentType,
          );
          r2Key = uploaded.r2Key;
          _uploadedKeys[photo.id] = r2Key;
        }
        final calories = (caloriesByPhotoId[photo.id] ?? 0)
            .clamp(0, 10000)
            .toInt();
        photoInputs.add(
          CreatePostPhotoInput(r2Key: r2Key, totalCalories: calories),
        );
      }
      final created = await api.createPost(
        token: token,
        mealType: meal.apiValue,
        photos: photoInputs,
      );
      _publishedPostForStack = created;
      return null;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        if (mounted) {
          AuthScope.read(context).clearSession();
        }
        return '登录已失效，请重新登录';
      }
      return error.displayMessage;
    } on Object {
      return '网络请求失败，请检查后端服务与 API 地址';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWebPicker = _mediaSource.isFilePickerPlatform;
    final busy = _capturing || _picking || _publishing;
    final hasPhotos = _photos.isNotEmpty;
    final recentPhotos = _recentPosts
        .expand((post) => post.photos.take(1))
        .take(2)
        .toList();
    final screenHeight = MediaQuery.sizeOf(context).height;
    return DragTarget<String>(
      key: const Key('capture-drag-target'),
      onWillAcceptWithDetails: (details) {
        setState(() => _draggingPhotoId = details.data);
        return true;
      },
      onMove: (details) {
        final inZone = details.offset.dy >= screenHeight - 150;
        if (_draggingPhotoId != details.data ||
            _dragOverDeleteZone != inZone) {
          setState(() {
            _draggingPhotoId = details.data;
            _dragOverDeleteZone = inZone;
          });
        }
      },
      onLeave: (_) {
        if (_dragOverDeleteZone) {
          setState(() => _dragOverDeleteZone = false);
        }
      },
      onAcceptWithDetails: (details) {
        final shouldDelete = _dragOverDeleteZone;
        setState(() {
          _draggingPhotoId = null;
          _dragOverDeleteZone = false;
        });
        if (shouldDelete) {
          _deletePhoto(details.data);
        }
      },
      builder: (context, candidateData, rejectedData) {
        return GestureDetector(
          key: const Key('capture-page'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => _verticalDrag = 0,
          onVerticalDragUpdate: (details) => _verticalDrag += details.delta.dy,
          onVerticalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (_verticalDrag < -60 || velocity < -300) {
              _verticalDrag = 0;
              _openFeed();
            }
          },
          child: Stack(
            children: [
              Column(
                children: [
                  EnergyBudgetBar(
                    consumedKcal: widget.consumedKcal,
                    targetKcal: widget.targetKcal,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Center(
                        child: AspectRatio(
                          key: const Key('camera-viewfinder'),
                          aspectRatio: 3 / 4,
                          child: _ViewfinderArea(
                            preview: _mediaSource.buildPreview(),
                            isFilePickerPlatform: isWebPicker,
                            initializing: _mediaSource.isInitializing,
                            errorMessage: _mediaSource.errorMessage,
                            busy: _capturing || _picking,
                            photos: _photos,
                            onRetry: () =>
                                unawaited(_mediaSource.initialize()),
                            onPickTap: isWebPicker ? _pickPhotos : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  MealSelector(
                    initialMeal: MealSlot.lunch,
                    selectedMeal: _meal,
                    onChanged: (meal) {
                      if (!busy) {
                        setState(() => _meal = meal);
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 92,
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 24),
                              child: _PhotoStack(
                                photos: recentPhotos,
                                token: _auth?.token,
                                onTap: _openMeals,
                              ),
                            ),
                          ),
                        ),
                        _ShutterButton(
                          busy: busy,
                          progress: _longPressController,
                          onTapDown: _onShutterTapDown,
                          onTapUp: _onShutterTapUp,
                          onTapCancel: _onShutterTapCancel,
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 14),
                              child: hasPhotos
                                  ? _DoneButton(
                                      onPressed: busy ? null : _openPostDrawer,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.keyboard_arrow_up,
                          size: 16,
                          color: AsfalothColors.textSecondary,
                        ),
                        SizedBox(width: 2),
                        Text(
                          '上滑查看团队照片流',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_draggingPhotoId != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _DeleteDropZone(active: _dragOverDeleteZone),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ViewfinderArea extends StatelessWidget {
  const _ViewfinderArea({
    required this.preview,
    required this.isFilePickerPlatform,
    required this.initializing,
    required this.errorMessage,
    required this.busy,
    required this.photos,
    required this.onRetry,
    required this.onPickTap,
  });

  final Widget? preview;
  final bool isFilePickerPlatform;
  final bool initializing;
  final String? errorMessage;
  final bool busy;
  final List<CapturedPhoto> photos;
  final VoidCallback onRetry;
  final VoidCallback? onPickTap;

  @override
  Widget build(BuildContext context) {
    final interactive =
        isFilePickerPlatform && !busy && onPickTap != null;
    Widget content;
    if (preview != null) {
      content = preview!;
    } else if (isFilePickerPlatform) {
      content = const _PickerPlaceholder();
    } else if (errorMessage != null) {
      content = _CameraErrorPlaceholder(
        message: errorMessage!,
        onRetry: onRetry,
      );
    } else {
      content = _CameraLoadingPlaceholder(initializing: initializing);
    }

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        key: isFilePickerPlatform ? const Key('web-photo-picker') : null,
        behavior: HitTestBehavior.opaque,
        onTap: interactive ? onPickTap : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: const Color(0xFF0A0A0D),
            border: Border.all(color: AsfalothColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              if (preview == null)
                const Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: IgnorePointer(
                      child: CustomPaint(painter: _ViewfinderFramePainter()),
                    ),
                  ),
                ),
              if (photos.isNotEmpty)
                Positioned(
                  top: 12,
                  right: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xAA000000),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AsfalothColors.textPrimary.withValues(
                            alpha: 0.2,
                          ),
                        ),
                      ),
                      child: Text(
                        '${photos.length}/$maxPhotosPerPost',
                        style: const TextStyle(
                          color: AsfalothColors.textPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              if (photos.isNotEmpty)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: _ThumbnailStrip(photos: photos, draggable: !busy),
                ),
              if (busy)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: const Color(0x55000000),
                      alignment: Alignment.center,
                      child: const SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AsfalothColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThumbnailStrip extends StatelessWidget {
  const _ThumbnailStrip({
    required this.photos,
    required this.draggable,
  });

  final List<CapturedPhoto> photos;
  final bool draggable;

  Widget _image(CapturedPhoto photo, {Key? key}) {
    return ClipRRect(
      key: key,
      borderRadius: BorderRadius.circular(10),
      child: Image.memory(
        photo.bytes,
        width: 44,
        height: 52,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Container(
          width: 44,
          height: 52,
          color: AsfalothColors.surfaceHigh,
          alignment: Alignment.center,
          child: const Icon(
            Icons.broken_image_outlined,
            size: 18,
            color: AsfalothColors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('capture-thumbnails'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xAA000000),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AsfalothColors.textPrimary.withValues(alpha: 0.12),
        ),
      ),
      child: SizedBox(
        height: 52,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: photos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final photo = photos[index];
            final thumb = _image(
              photo,
              key: Key('capture-thumbnail-$index'),
            );
            if (!draggable) {
              return thumb;
            }
            return Draggable<String>(
              data: photo.id,
              affinity: Axis.vertical,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: Material(
                color: Colors.transparent,
                child: Container(
                  width: 46,
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      photo.bytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.35, child: thumb),
              child: thumb,
            );
          },
        ),
      ),
    );
  }
}

class _DeleteDropZone extends StatelessWidget {
  const _DeleteDropZone({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      key: const Key('capture-delete-zone'),
      duration: const Duration(milliseconds: 140),
      height: 84,
      decoration: BoxDecoration(
        color: active
            ? const Color(0xCCD92D20)
            : const Color(0xCC1A1A20),
        border: Border(
          top: BorderSide(
            color: active
                ? const Color(0xFFFFB4AB)
                : AsfalothColors.border,
          ),
        ),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.delete_outline_rounded,
            color: active ? Colors.white : AsfalothColors.textSecondary,
            size: 24,
          ),
          const SizedBox(width: 8),
          Text(
            active ? '松手删除照片' : '拖到页面底部删除',
            style: TextStyle(
              color: active ? Colors.white : AsfalothColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerPlaceholder extends StatelessWidget {
  const _PickerPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              size: 42,
              color: AsfalothColors.accentSoft,
            ),
            const SizedBox(height: 10),
            const Text(
              '点击选择照片',
              style: TextStyle(
                color: AsfalothColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '可多选 · 支持 JPEG / PNG / WebP',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraLoadingPlaceholder extends StatelessWidget {
  const _CameraLoadingPlaceholder({required this.initializing});

  final bool initializing;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              valueColor: AlwaysStoppedAnimation<Color>(
                initializing
                    ? AsfalothColors.accentSoft
                    : AsfalothColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '正在启动相机...',
            style: TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraErrorPlaceholder extends StatelessWidget {
  const _CameraErrorPlaceholder({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              size: 38,
              color: AsfalothColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('retry-camera-button'),
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

class EnergyBudgetBar extends StatelessWidget {
  const EnergyBudgetBar({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
  });

  final int consumedKcal;
  final int targetKcal;

  @override
  Widget build(BuildContext context) {
    final remaining = targetKcal - consumedKcal;
    final isOver = remaining < 0;
    final ratio = targetKcal <= 0
        ? 0.0
        : (consumedKcal / targetKcal).clamp(0.0, 1.0).toDouble();
    final accent = isOver ? AsfalothColors.danger : AsfalothColors.accent;
    final remainingText = isOver
        ? '已超 ${-remaining} 千卡'
        : '还剩 $remaining 千卡';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AsfalothColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AsfalothColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text: '🔥 今日摄入 ',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextSpan(
                          text: '$consumedKcal',
                          style: const TextStyle(
                            color: AsfalothColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: ' / $targetKcal 千卡',
                          style: const TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  remainingText,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: AsfalothColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: constraints.maxWidth * ratio,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewfinderFramePainter extends CustomPainter {
  const _ViewfinderFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AsfalothColors.textPrimary.withValues(alpha: 0.55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const corner = 20.0;
    final path = Path()
      ..moveTo(0, corner)
      ..lineTo(0, 0)
      ..lineTo(corner, 0)
      ..moveTo(size.width - corner, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, corner)
      ..moveTo(size.width, size.height - corner)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width - corner, size.height)
      ..moveTo(corner, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, size.height - corner);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MealSelector extends StatefulWidget {
  const MealSelector({
    super.key,
    this.initialMeal = MealSlot.lunch,
    this.selectedMeal,
    this.onChanged,
  });

  final MealSlot initialMeal;
  final MealSlot? selectedMeal;
  final ValueChanged<MealSlot>? onChanged;

  @override
  State<MealSelector> createState() => _MealSelectorState();
}

class _MealSelectorState extends State<MealSelector> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = (widget.selectedMeal ?? widget.initialMeal).index;
    _controller = PageController(
      viewportFraction: 0.34,
      initialPage: _index,
    );
  }

  @override
  void didUpdateWidget(covariant MealSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = widget.selectedMeal;
    if (selected != null && selected.index != _index) {
      _index = selected.index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.animateToPage(
            _index,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) {
      return;
    }
    setState(() => _index = index);
    widget.onChanged?.call(MealSlot.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: PageView.builder(
        controller: _controller,
        itemCount: MealSlot.values.length,
        onPageChanged: _select,
        itemBuilder: (context, index) {
          final meal = MealSlot.values[index];
          final selected = index == _index;
          return Center(
            child: Semantics(
              selected: selected,
              button: true,
              label: meal.label,
              child: GestureDetector(
                onTap: () {
                  _controller.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AsfalothColors.accent.withValues(alpha: 0.14)
                        : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? AsfalothColors.accent.withValues(alpha: 0.45)
                          : const Color(0x00000000),
                    ),
                  ),
                  child: Text(
                    meal.label,
                    style: TextStyle(
                      color: selected
                          ? AsfalothColors.accentSoft
                          : AsfalothColors.textSecondary,
                      fontSize: selected ? 14 : 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PhotoStack extends StatelessWidget {
  const _PhotoStack({
    required this.photos,
    required this.token,
    required this.onTap,
  });

  final List<PostPhoto> photos;
  final String? token;
  final VoidCallback onTap;

  Widget _slot({
    required int index,
    required double angle,
    required Offset offset,
    required double size,
  }) {
    final photo = index < photos.length ? photos[index] : null;
    final Widget content;
    if (photo != null) {
      content = ClipRRect(
        key: Key('recent-photo-$index'),
        borderRadius: BorderRadius.circular(11),
        child: PostPhotoImage(
          key: ValueKey<String>(photo.id),
          photo: photo,
          token: token,
          width: size,
          height: size,
        ),
      );
    } else {
      content = Container(
        key: Key('recent-photo-placeholder-$index'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AsfalothColors.surfaceHigh.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(11),
        ),
        child: CustomPaint(
          painter: _DashedRoundedBorderPainter(
            color: AsfalothColors.textSecondary.withValues(alpha: 0.55),
            radius: 11,
          ),
        ),
      );
    }
    return Transform.translate(
      offset: offset,
      child: Transform.rotate(angle: angle, child: content),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '我的三餐',
      child: GestureDetector(
        key: const Key('photo-stack'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 66,
          height: 66,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              _slot(
                index: 1,
                angle: -0.17,
                offset: const Offset(-3, 2),
                size: 47,
              ),
              _slot(
                index: 0,
                angle: 0.08,
                offset: const Offset(3, -2),
                size: 52,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter({
    required this.color,
    required this.radius,
  });

  static const double _dashLength = 4.5;
  static const double _gapLength = 3.0;
  static const double _strokeWidth = 1.3;

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + _dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    required this.busy,
    required this.progress,
    required this.onTapDown,
    required this.onTapUp,
    required this.onTapCancel,
  });

  final bool busy;
  final AnimationController progress;
  final GestureTapDownCallback onTapDown;
  final GestureTapUpCallback onTapUp;
  final GestureTapCancelCallback onTapCancel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '拍摄',
      child: GestureDetector(
        key: const Key('shutter-button'),
        behavior: HitTestBehavior.opaque,
        onTapDown: busy ? null : onTapDown,
        onTapUp: busy ? null : onTapUp,
        onTapCancel: busy ? null : onTapCancel,
        child: SizedBox(
          width: 92,
          height: 92,
          child: AnimatedBuilder(
            animation: progress,
            builder: (context, child) {
              final value = progress.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (value > 0)
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 3.5,
                        backgroundColor: AsfalothColors.border.withValues(
                          alpha: 0.35,
                        ),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AsfalothColors.accentSoft,
                        ),
                      ),
                    ),
                  Opacity(
                    opacity: busy ? 0.55 : 1,
                    child: Container(
                      width: 78,
                      height: 78,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AsfalothColors.accentSoft,
                            AsfalothColors.accent,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AsfalothColors.accent.withValues(alpha: 0.3),
                            blurRadius: 22,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AsfalothColors.textPrimary,
                          border: Border.all(
                            color: AsfalothColors.background,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '确认照片',
      child: Tooltip(
        message: '确认照片',
        child: Material(
          color: AsfalothColors.success,
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('confirm-photos-button'),
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: const SizedBox(
              width: 46,
              height: 46,
              child: Icon(
                Icons.check,
                size: 26,
                color: AsfalothColors.background,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
