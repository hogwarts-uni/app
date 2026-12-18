import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/posts/post_photo_image.dart';
import '../model/meal_group.dart';

class MealCarousel extends StatefulWidget {
  const MealCarousel({
    super.key,
    required this.post,
    required this.token,
    required this.onTap,
    this.autoPlay = true,
  });

  final Post post;
  final String? token;
  final VoidCallback onTap;
  final bool autoPlay;

  @override
  State<MealCarousel> createState() => _MealCarouselState();
}

class _MealCarouselState extends State<MealCarousel> {
  static const Duration _autoPlayInterval = Duration(seconds: 4);

  late final PageController _controller;
  Timer? _timer;
  int _current = 0;

  int get _photoCount => widget.post.photos.length;

  @override
  void initState() {
    super.initState();
    final initialPage = _photoCount > 1 ? _photoCount * 1000 : 0;
    _controller = PageController(initialPage: initialPage);
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (!widget.autoPlay || _photoCount <= 1) {
      return;
    }
    _timer = Timer.periodic(_autoPlayInterval, (_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
      _controller.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  int _photoIndex(int page) => _photoCount == 0 ? 0 : page % _photoCount;

  @override
  Widget build(BuildContext context) {
    final photos = widget.post.photos;
    return Semantics(
      button: true,
      label:
          '${mealTypeLabel(widget.post.mealType)} ${widget.post.totalCalories} 千卡',
      child: GestureDetector(
        key: Key('meal-card-${widget.post.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 192,
          decoration: BoxDecoration(
            color: AsfalothColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AsfalothColors.border),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 18,
                offset: const Offset(0, 10),
                spreadRadius: -2,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: photos.isEmpty
              ? _EmptyMealPhoto(label: mealTypeLabel(widget.post.mealType))
              : Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    PageView.builder(
                      key: Key('meal-carousel-${widget.post.id}'),
                      controller: _controller,
                      itemCount: photos.length > 1 ? null : 1,
                      onPageChanged: (page) {
                        setState(() => _current = _photoIndex(page));
                      },
                      itemBuilder: (context, page) {
                        final photo = photos[_photoIndex(page)];
                        return PostPhotoImage(
                          photo: photo,
                          token: widget.token,
                        );
                      },
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const <double>[0.42, 1.0],
                              colors: <Color>[
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.84),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (photos.length > 1)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${_current + 1}/${photos.length}',
                              style: const TextStyle(
                                color: AsfalothColors.textPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 14,
                      bottom: 12,
                      child: Text(
                        mealTypeLabel(widget.post.mealType),
                        style: const TextStyle(
                          color: AsfalothColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          shadows: <Shadow>[
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 12,
                      child: Text(
                        '${widget.post.totalCalories} 千卡',
                        style: const TextStyle(
                          color: AsfalothColors.accentSoft,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          shadows: <Shadow>[
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 8,
                            ),
                          ],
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

class _EmptyMealPhoto extends StatelessWidget {
  const _EmptyMealPhoto({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AsfalothColors.surfaceHigh,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.image_not_supported_outlined,
            color: AsfalothColors.textSecondary,
            size: 28,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
