import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/posts/post_api.dart';
import '../../../core/posts/post_models.dart';
import '../model/meal_group.dart';
import 'meal_carousel.dart';
import 'meal_detail_sheet.dart';

enum _DateFilterAction { day, range, clear }

class MyMealsPage extends StatefulWidget {
  const MyMealsPage({
    super.key,
    this.postApi,
    this.now,
    this.autoPlayCarousels = true,
  });

  final PostApi? postApi;
  final DateTime Function()? now;
  final bool autoPlayCarousels;

  static Route<void> route({PostApi? postApi}) {
    return MaterialPageRoute<void>(
      builder: (_) => MyMealsPage(postApi: postApi),
    );
  }

  @override
  State<MyMealsPage> createState() => _MyMealsPageState();
}

class _MyMealsPageState extends State<MyMealsPage> {
  static const int _pageSize = 3;

  late final ScrollController _scrollController;
  PostApi? _postApi;
  bool _ownsPostApi = false;
  String? _token;
  bool _initialized = false;

  final List<Post> _posts = <Post>[];
  String? _nextCursor;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  DateTimeRange? _dateFilter;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    if (widget.postApi != null) {
      _postApi = widget.postApi;
    } else {
      _postApi = PostApi();
      _ownsPostApi = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _token = AuthScope.read(context).token;
    unawaited(_reload());
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    if (_ownsPostApi) {
      _postApi?.close();
    }
    super.dispose();
  }

  DateTime _today() {
    final now = (widget.now ?? DateTime.now)();
    return localDateOnly(now);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 180) {
      unawaited(_loadMore());
    }
  }

  ({int? from, int? to}) _filterEpochRange() {
    final filter = _dateFilter;
    if (filter == null) {
      return (from: null, to: null);
    }
    final start = localDateOnly(filter.start);
    final endExclusive = DateTime(
      filter.end.year,
      filter.end.month,
      filter.end.day + 1,
    );
    return (
      from: start.millisecondsSinceEpoch ~/ 1000,
      to: endExclusive.millisecondsSinceEpoch ~/ 1000,
    );
  }

  Future<void> _reload() async {
    final api = _postApi;
    final token = _token;
    final generation = ++_loadGeneration;
    if (api == null || token == null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _posts.clear();
        _nextCursor = null;
        _hasMore = false;
        _loading = false;
        _loadingMore = false;
        _error = token == null ? '请先登录后查看我的三餐' : '服务暂不可用';
      });
      return;
    }

    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    final range = _filterEpochRange();
    try {
      final page = await api.listPosts(
        token: token,
        limit: _pageSize,
        mine: true,
        from: range.from,
        to: range.to,
      );
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _posts
          ..clear()
          ..addAll(page.items);
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      if (error.statusCode == 401) {
        AuthScope.read(context).clearSession();
      }
      setState(() {
        _error = error.displayMessage;
        _loading = false;
      });
    } on Object {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _error = '加载失败，请检查网络或稍后重试';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) {
      return;
    }
    final api = _postApi;
    final token = _token;
    final cursor = _nextCursor;
    if (api == null || token == null || cursor == null) {
      return;
    }
    final generation = _loadGeneration;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    final range = _filterEpochRange();
    try {
      final page = await api.listPosts(
        token: token,
        limit: _pageSize,
        cursor: cursor,
        mine: true,
        from: range.from,
        to: range.to,
      );
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        final existingIds = _posts.map((post) => post.id).toSet();
        _posts.addAll(
          page.items.where((post) => !existingIds.contains(post.id)),
        );
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      if (error.statusCode == 401) {
        AuthScope.read(context).clearSession();
      }
      setState(() {
        _error = error.displayMessage;
        _loadingMore = false;
      });
    } on Object {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _error = '加载失败，请检查网络或稍后重试';
        _loadingMore = false;
      });
    }
  }

  void _applyFilter(DateTimeRange? range) {
    setState(() => _dateFilter = range);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    unawaited(_reload());
  }

  Future<void> _openDatePicker() async {
    final action = await showModalBottomSheet<_DateFilterAction>(
      context: context,
      backgroundColor: AsfalothColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AsfalothColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '选择日期',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  '可以只查看某一天，或筛选一段日期范围。',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 10),
                _DateFilterOption(
                  key: const Key('meals-filter-day'),
                  icon: Icons.today_outlined,
                  title: '选择某一天',
                  subtitle: '只看这一天的餐食',
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DateFilterAction.day),
                ),
                _DateFilterOption(
                  key: const Key('meals-filter-range'),
                  icon: Icons.date_range_outlined,
                  title: '选择日期范围',
                  subtitle: '按开始和结束日期筛选',
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DateFilterAction.range),
                ),
                if (_dateFilter != null)
                  _DateFilterOption(
                    key: const Key('meals-filter-clear'),
                    icon: Icons.filter_alt_off_outlined,
                    title: '清除日期筛选',
                    subtitle: '重新展示全部餐食',
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_DateFilterAction.clear),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }

    switch (action) {
      case _DateFilterAction.clear:
        _applyFilter(null);
        break;
      case _DateFilterAction.day:
        final today = _today();
        final picked = await showDatePicker(
          context: context,
          initialDate: _dateFilter?.start.isAfter(today) == true
              ? today
              : (_dateFilter?.start ?? today),
          firstDate: DateTime(2020, 1, 1),
          lastDate: today,
          helpText: '选择某一天',
        );
        if (picked != null && mounted) {
          final day = localDateOnly(picked);
          _applyFilter(DateTimeRange(start: day, end: day));
        }
        break;
      case _DateFilterAction.range:
        final today = _today();
        final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020, 1, 1),
          lastDate: today,
          initialDateRange: _dateFilter,
          helpText: '选择日期范围',
          saveText: '确定',
        );
        if (range != null && mounted) {
          _applyFilter(
            DateTimeRange(
              start: localDateOnly(range.start),
              end: localDateOnly(range.end),
            ),
          );
        }
        break;
    }
  }

  String _formatFilterRange(DateTimeRange range) {
    final start = range.start;
    final end = range.end;
    final sameDay =
        start.year == end.year &&
        start.month == end.month &&
        start.day == end.day;
    if (sameDay) {
      return '${start.year} 年 ${start.month} 月 ${start.day} 日';
    }
    if (start.year == end.year) {
      return '${start.year} 年 ${start.month} 月 ${start.day} 日 - ${end.month} 月 ${end.day} 日';
    }
    return '${start.year} 年 ${start.month} 月 ${start.day} 日 - ${end.year} 年 ${end.month} 月 ${end.day} 日';
  }

  List<Widget> _buildListChildren() {
    final groups = groupPostsByDay(_posts);
    final now = (widget.now ?? DateTime.now)();
    return <Widget>[
      for (final group in groups) ...<Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
          child: Row(
            children: <Widget>[
              Text(
                formatMealDayLabel(group.date, now: now),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '${group.totalCalories} 千卡',
                style: const TextStyle(
                  color: AsfalothColors.accentSoft,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        for (final post in group.posts)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MealCarousel(
              key: ValueKey<String>('meal-carousel-${post.id}'),
              post: post,
              token: _token,
              autoPlay: widget.autoPlayCarousels,
              onTap: () => unawaited(
                showMealDetailSheet(context, post: post, token: _token),
              ),
            ),
          ),
      ],
      if (_loadingMore)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
      if (_error != null && _posts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AsfalothColors.danger,
                    fontSize: 11.5,
                  ),
                ),
              ),
              TextButton(
                key: const Key('meals-load-more-retry'),
                onPressed: () => unawaited(_loadMore()),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      if (!_hasMore && _posts.isNotEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 12),
          child: Center(
            child: Text(
              '没有更多记录了',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildBody() {
    if (_loading && _posts.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.6),
        ),
      );
    }
    if (_error != null && _posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              if (_token != null) ...<Widget>[
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('meals-retry'),
                  onPressed: () => unawaited(_reload()),
                  child: const Text('重试'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (_posts.isEmpty) {
      return Center(
        child: Text(
          _dateFilter == null ? '还没有饮食记录' : '该时间段内没有饮食记录',
          style: const TextStyle(
            color: AsfalothColors.textSecondary,
            fontSize: 12.5,
          ),
        ),
      );
    }
    return ListView(
      key: const Key('meals-list'),
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: _buildListChildren(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('my-meals-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('meals-back'),
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    color: AsfalothColors.textPrimary,
                  ),
                  const Expanded(
                    child: Text(
                      '我的三餐',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('meals-date-filter'),
                    tooltip: '按日期筛选',
                    onPressed: () => unawaited(_openDatePicker()),
                    icon: const Icon(Icons.calendar_month_outlined),
                    color: AsfalothColors.textPrimary,
                  ),
                ],
              ),
            ),
            if (_dateFilter != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 8, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AsfalothColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AsfalothColors.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.date_range_outlined,
                              size: 15,
                              color: AsfalothColors.accentSoft,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _formatFilterRange(_dateFilter!),
                                style: const TextStyle(
                                  color: AsfalothColors.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('meals-clear-filter'),
                      tooltip: '清除日期筛选',
                      onPressed: () => _applyFilter(null),
                      icon: const Icon(Icons.close, size: 18),
                      color: AsfalothColors.textSecondary,
                    ),
                  ],
                ),
              ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }
}

class _DateFilterOption extends StatelessWidget {
  const _DateFilterOption({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: AsfalothColors.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: AsfalothColors.accentSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AsfalothColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
