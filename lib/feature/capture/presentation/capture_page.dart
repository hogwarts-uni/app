import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/posts/post_api.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/widgets/placeholder_sheet.dart';
import '../../auth/presentation/auth_page.dart';
import '../../feed/presentation/feed_page.dart';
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
    this.initialPhotos = const <CapturedPhoto>[],
  });

  final int consumedKcal;
  final int targetKcal;
  final CaptureMediaSource? mediaSource;
  final PostApi? postApi;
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
  void dispose() {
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

  bool _ensureLoggedIn() {
    final auth = AuthScope.read(context);
    if (auth.isAuthenticated) {
      return true;
    }
    _showMessage('请先登录后再拍摄');
    Navigator.of(context).push(AuthPage.route());
    return false;
  }

  void _openFeed() {
    Navigator.of(context).push(FeedPage.route());
  }

  void _showRecords() {
    showPlaceholderSheet(
      context,
      icon: Icons.receipt_long_outlined,
      title: '我的饮食记录',
      message: '自己的饮食记录列表与详情将在这里展示（待实现）。',
    );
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
        setState(() {
          _publishing = false;
          if (published) {
            _photos.clear();
            _uploadedKeys.clear();
            _longPressController.stop();
            _longPressController.value = 0;
          }
        });
        if (published) {
          _showMessage('发布成功');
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
      await api.createPost(
        token: token,
        mealType: meal.apiValue,
        photos: photoInputs,
      );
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
      child: Column(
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
                    onRetry: () => unawaited(_mediaSource.initialize()),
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
                      child: _PhotoStack(onTap: _showRecords),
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
                  child: _ThumbnailStrip(photos: photos),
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
  const _ThumbnailStrip({required this.photos});

  final List<CapturedPhoto> photos;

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
            return ClipRRect(
              key: Key('capture-thumbnail-$index'),
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                photos[index].bytes,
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
          },
        ),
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
  const _PhotoStack({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '我的饮食记录',
      child: GestureDetector(
        key: const Key('photo-stack'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 62,
          height: 62,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.16,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AsfalothColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AsfalothColors.border),
                  ),
                ),
              ),
              Transform.rotate(
                angle: 0.1,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AsfalothColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AsfalothColors.border),
                  ),
                ),
              ),
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3A2A22), Color(0xFF1C1C24)],
                  ),
                  border: Border.all(
                    color: AsfalothColors.textPrimary.withValues(alpha: 0.25),
                  ),
                ),
                child: const Icon(
                  Icons.restaurant,
                  size: 22,
                  color: AsfalothColors.accentSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
