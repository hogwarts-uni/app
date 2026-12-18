import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../model/captured_photo.dart';
import '../model/meal_slot.dart';

typedef ConfirmPostCallback = Future<String?> Function(
  MealSlot meal,
  Map<String, int> caloriesByPhotoId,
);

class PostConfirmDrawer extends StatefulWidget {
  const PostConfirmDrawer({
    super.key,
    required this.photos,
    required this.initialMeal,
    required this.onConfirm,
    required this.onDeletePhoto,
  });

  final List<CapturedPhoto> photos;
  final MealSlot initialMeal;
  final ConfirmPostCallback onConfirm;
  final ValueChanged<String> onDeletePhoto;

  @override
  State<PostConfirmDrawer> createState() => _PostConfirmDrawerState();
}

class _PostConfirmDrawerState extends State<PostConfirmDrawer> {
  static const int _maxCalories = 3000;

  late MealSlot _meal;
  late final List<CapturedPhoto> _photos;
  final Map<String, int> _calories = <String, int>{};
  final Set<String> _touched = <String>{};
  String? _selectedPhotoId;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _meal = widget.initialMeal;
    _photos = <CapturedPhoto>[...widget.photos];
    for (final photo in _photos) {
      _calories[photo.id] = 0;
    }
  }

  CapturedPhoto? get _selectedPhoto {
    final id = _selectedPhotoId;
    if (id == null) {
      return null;
    }
    for (final photo in _photos) {
      if (photo.id == id) {
        return photo;
      }
    }
    return null;
  }

  void _deletePhoto(String photoId) {
    if (_submitting) {
      return;
    }
    final index = _photos.indexWhere((photo) => photo.id == photoId);
    if (index < 0) {
      return;
    }
    widget.onDeletePhoto(photoId);
    setState(() {
      _photos.removeAt(index);
      _calories.remove(photoId);
      _touched.remove(photoId);
      if (_selectedPhotoId == photoId) {
        _selectedPhotoId = null;
      }
    });
    if (_photos.isEmpty && mounted) {
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _confirm() async {
    if (_submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final error = await widget.onConfirm(
      _meal,
      Map<String, int>.unmodifiable(_calories),
    );
    if (!mounted) {
      return;
    }
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedPhoto;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '确认餐食',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('drawer-close-button'),
                    tooltip: '关闭',
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    color: AsfalothColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '每一张照片单独设置卡路里',
                style: TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '餐次',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final meal in MealSlot.values)
                    _MealTypeChip(
                      key: Key('drawer-meal-${meal.apiValue}'),
                      label: meal.label,
                      selected: meal == _meal,
                      onTap: _submitting
                          ? null
                          : () => setState(() => _meal = meal),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _PhotoStrip(
                photos: _photos,
                selectedPhotoId: _selectedPhotoId,
                calories: _calories,
                touched: _touched,
                onSelect: (photoId) {
                  setState(() => _selectedPhotoId = photoId);
                },
                onDelete: _deletePhoto,
              ),
              const SizedBox(height: 8),
              if (selected == null)
                Container(
                  key: const Key('select-photo-hint'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AsfalothColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AsfalothColors.border),
                  ),
                  child: const Text(
                    '点击上方照片，为它输入卡路里',
                    style: TextStyle(
                      color: AsfalothColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                _CalorieEditor(
                  key: ValueKey<String>('calorie-editor-${selected.id}'),
                  photoIndex:
                      _photos.indexWhere((photo) => photo.id == selected.id) + 1,
                  calories: _calories[selected.id] ?? 0,
                  maxCalories: _maxCalories,
                  enabled: !_submitting,
                  onChanged: (value) {
                    setState(() {
                      _calories[selected.id] = value;
                      _touched.add(selected.id);
                    });
                  },
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('post-drawer-error'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AsfalothColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AsfalothColors.danger.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AsfalothColors.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('confirm-post-button'),
                onPressed: _submitting ? null : _confirm,
                child: Text(_submitting ? '正在发布...' : '确认发布'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealTypeChip extends StatelessWidget {
  const _MealTypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AsfalothColors.accent.withValues(alpha: 0.16)
          : AsfalothColors.surfaceHigh,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AsfalothColors.accent
                  : AsfalothColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? AsfalothColors.accentSoft
                  : AsfalothColors.textSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.photos,
    required this.selectedPhotoId,
    required this.calories,
    required this.touched,
    required this.onSelect,
    required this.onDelete,
  });

  final List<CapturedPhoto> photos;
  final String? selectedPhotoId;
  final Map<String, int> calories;
  final Set<String> touched;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onDelete;

  static const double _cardWidth = 92;
  static const double _cardHeight = 116;
  static const double _step = 82;
  static const double _stripHeight = 182;
  static const List<double> _angles = <double>[
    -0.10,
    0.07,
    -0.05,
    0.11,
    -0.08,
    0.06,
    -0.12,
    0.09,
    -0.04,
  ];
  static const List<double> _offsets = <double>[
    24,
    12,
    32,
    16,
    10,
    26,
    14,
    30,
    20,
  ];

  @override
  Widget build(BuildContext context) {
    final selectedIndex = photos.indexWhere(
      (photo) => photo.id == selectedPhotoId,
    );
    final order = <int>[
      for (var index = 0; index < photos.length; index += 1)
        if (index != selectedIndex) index,
      if (selectedIndex >= 0) selectedIndex,
    ];
    final totalWidth =
        44 + (photos.length - 1) * _step + _cardWidth;
    return SingleChildScrollView(
      key: const Key('drawer-photo-strip'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: SizedBox(
        width: math.max(totalWidth, 1),
        height: _stripHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final index in order)
              Positioned(
                left: 22 + index * _step,
                top: _offsets[index % _offsets.length],
                child: Transform.rotate(
                  angle: _angles[index % _angles.length],
                  child: _PhotoCard(
                    photo: photos[index],
                    selected: index == selectedIndex,
                    calories: calories[photos[index].id] ?? 0,
                    showBadge:
                        (calories[photos[index].id] ?? 0) > 0 ||
                        touched.contains(photos[index].id),
                    photoIndex: index,
                    onTap: () => onSelect(photos[index].id),
                    onDelete: () => onDelete(photos[index].id),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.photo,
    required this.selected,
    required this.calories,
    required this.showBadge,
    required this.photoIndex,
    required this.onTap,
    required this.onDelete,
  });

  final CapturedPhoto photo;
  final bool selected;
  final int calories;
  final bool showBadge;
  final int photoIndex;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: Key('drawer-photo-$photoIndex'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: _PhotoStrip._cardWidth,
        height: _PhotoStrip._cardHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? AsfalothColors.accent
                        : AsfalothColors.textPrimary.withValues(alpha: 0.25),
                    width: selected ? 2.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: selected
                          ? AsfalothColors.accent.withValues(alpha: 0.35)
                          : const Color(0x66000000),
                      blurRadius: selected ? 16 : 8,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    photo.bytes,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Container(
                      color: AsfalothColors.surfaceHigh,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: AsfalothColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (selected)
              Positioned(
                top: -12,
                right: -12,
                child: GestureDetector(
                  key: Key('drawer-photo-delete-$photoIndex'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onDelete,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (showBadge)
              Positioned(
                bottom: -8,
                left: -8,
                child: Container(
                  key: Key('photo-calorie-badge-$photoIndex'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AsfalothColors.accent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AsfalothColors.background,
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    '$calories 千卡',
                    style: const TextStyle(
                      color: AsfalothColors.onAccent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CalorieEditor extends StatelessWidget {
  const _CalorieEditor({
    super.key,
    required this.photoIndex,
    required this.calories,
    required this.maxCalories,
    required this.enabled,
    required this.onChanged,
  });

  final int photoIndex;
  final int calories;
  final int maxCalories;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final value = calories.clamp(0, maxCalories).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '第 $photoIndex 张照片',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              '$calories 千卡',
              style: const TextStyle(
                color: AsfalothColors.accentSoft,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Slider(
          key: const Key('calorie-slider'),
          value: value,
          min: 0,
          max: maxCalories.toDouble(),
          divisions: maxCalories ~/ 5,
          label: '$calories',
          onChanged: enabled
              ? (next) => onChanged((next / 5).round() * 5)
              : null,
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '0',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
            Text(
              '3000 千卡',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
