import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/posts/post_api.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/posts/post_photo_image.dart';
import '../../../core/teams/team_api.dart';
import '../../auth/presentation/auth_page.dart';
import '../../meals/model/meal_group.dart';
import '../../meals/model/meal_nutrition.dart';

Color _parseAvatarColor(String hex) {
  final normalized = hex.replaceFirst('#', '').trim();
  if (normalized.length == 6) {
    final value = int.tryParse('FF$normalized', radix: 16);
    if (value != null) {
      return Color(value);
    }
  }
  return AsfalothColors.accent;
}

int _budgetPercent(int calories, int targetKcal) {
  if (targetKcal <= 0) {
    return 0;
  }
  return ((calories / targetKcal) * 100).round().clamp(0, 999);
}

String _formatFeedTime(int epochSeconds) {
  final local = DateTime.fromMillisecondsSinceEpoch(
    epochSeconds * 1000,
  ).toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(day.year, day.month, day.day))
      .inDays;
  final dateLabel = switch (diff) {
    0 => '今天',
    1 => '昨天',
    _ => '${local.month} 月 ${local.day} 日',
  };
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$dateLabel $hour:$minute';
}

class FeedPage extends StatefulWidget {
  const FeedPage({
    super.key,
    this.postApi,
    this.teamApi,
    this.onClose,
    this.targetKcal = 2000,
  });

  final PostApi? postApi;
  final TeamApi? teamApi;
  final VoidCallback? onClose;
  final int targetKcal;

  static Route<void> route({PostApi? postApi, TeamApi? teamApi}) {
    return PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondaryAnimation) =>
          FeedPage(postApi: postApi, teamApi: teamApi),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final offset = Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
        return SlideTransition(position: offset, child: child);
      },
    );
  }

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  static const int _pageSize = 3;

  late final PostApi _postApi;
  late final bool _ownsPostApi;
  late final TeamApi _teamApi;
  late final bool _ownsTeamApi;
  late final PageController _verticalController;

  AuthController? _auth;
  String? _loadedToken;
  bool _initialized = false;

  final List<Post> _posts = <Post>[];
  final Map<String, PostLikes> _likeOverrides = <String, PostLikes>{};
  final Set<String> _likeBusy = <String>{};
  final Map<String, String> _teamNameByAuthor = <String, String>{};
  bool _teamsEmpty = false;
  String? _nextCursor;
  bool _hasMore = true;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _loadGeneration = 0;
  String? _currentPostId;

  @override
  void initState() {
    super.initState();
    if (widget.postApi != null) {
      _postApi = widget.postApi!;
      _ownsPostApi = false;
    } else {
      _postApi = PostApi();
      _ownsPostApi = true;
    }
    if (widget.teamApi != null) {
      _teamApi = widget.teamApi!;
      _ownsTeamApi = false;
    } else {
      _teamApi = TeamApi();
      _ownsTeamApi = true;
    }
    _verticalController = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.read(context);
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_handleAuthChanged);
      _auth = auth;
      _auth!.addListener(_handleAuthChanged);
    }
    _syncAuth();
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChanged);
    _verticalController.dispose();
    if (_ownsPostApi) {
      _postApi.close();
    }
    if (_ownsTeamApi) {
      _teamApi.close();
    }
    super.dispose();
  }

  void _handleAuthChanged() {
    _syncAuth();
  }

  void _syncAuth() {
    final token = _auth?.token;
    if (_initialized && token == _loadedToken) {
      return;
    }
    _initialized = true;
    final previousToken = _loadedToken;
    _loadedToken = token;
    if (previousToken != null && previousToken != token) {
      PostApi.clearCachedPosts(token: previousToken);
    }
    if (token == null) {
      if (mounted) {
        setState(() {
          _posts.clear();
          _currentPostId = null;
          _likeOverrides.clear();
          _teamNameByAuthor.clear();
          _nextCursor = null;
          _hasMore = false;
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    if (mounted) {
      unawaited(_reload());
    }
  }

  Future<void> _reload() async {
    final token = _loadedToken;
    final generation = ++_loadGeneration;
    if (token == null) {
      return;
    }
    final cacheScope = _auth?.user?.id;
    var cached = _postApi.cachedPosts(
      token: token,
      limit: _pageSize,
      team: true,
    );
    setState(() {
      _loading = cached == null;
      _loadingMore = false;
      _error = null;
      if (cached != null) {
        _replacePosts(cached.items);
        _likeOverrides.clear();
        _nextCursor = cached.nextCursor;
        _hasMore = cached.nextCursor != null;
      }
    });
    if (cached == null && cacheScope != null) {
      cached = await _postApi.restoreCachedPosts(
        token: token,
        cacheScope: cacheScope,
        limit: _pageSize,
        team: true,
      );
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      final restored = cached;
      if (restored != null) {
        setState(() {
          _replacePosts(restored.items);
          _nextCursor = restored.nextCursor;
          _hasMore = restored.nextCursor != null;
          _loading = false;
        });
      }
    }
    try {
      final postsFuture = _postApi.listPosts(
        token: token,
        limit: _pageSize,
        team: true,
        cacheScope: cacheScope,
      );
      final teamsFuture = _teamApi.listTeams(token: token);
      final page = await postsFuture;
      final teams = await teamsFuture;
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      final teamNames = <String, String>{};
      for (final team in teams) {
        for (final member in team.members) {
          teamNames.putIfAbsent(member.id, () => team.name);
        }
      }
      setState(() {
        _replacePosts(page.items);
        _likeOverrides.clear();
        _teamNameByAuthor
          ..clear()
          ..addAll(teamNames);
        _teamsEmpty = teams.isEmpty;
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _loading = false;
      });
      await precachePostImages(context, page.items, token);
    } on ApiException catch (error) {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      if (error.statusCode == 401) {
        _auth?.clearSession();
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
        _error = '加载照片流失败，请检查网络或稍后重试';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) {
      return;
    }
    final token = _loadedToken;
    final cursor = _nextCursor;
    if (token == null || cursor == null) {
      return;
    }
    final generation = _loadGeneration;
    setState(() {
      _loadingMore = true;
    });
    try {
      final page = await _postApi.listPosts(
        token: token,
        limit: _pageSize,
        cursor: cursor,
        team: true,
      );
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        final existing = _posts.map((post) => post.id).toSet();
        _posts.addAll(
          page.items.where((post) => !existing.contains(post.id)),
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
        _auth?.clearSession();
      }
      setState(() {
        _loadingMore = false;
      });
      _showSnack(error.displayMessage);
    } on Object {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _loadingMore = false;
      });
      _showSnack('加载更多失败，请稍后重试');
    }
  }

  void _onVerticalPageChanged(int index) {
    if (index >= 0 && index < _posts.length) {
      _currentPostId = _posts[index].id;
    }
    if (_hasMore && !_loadingMore && index >= _posts.length - 2) {
      unawaited(_loadMore());
    }
  }

  void _replacePosts(List<Post> posts) {
    final previousIndex = _verticalController.hasClients
        ? (_verticalController.page?.round() ?? 0)
        : 0;
    final currentPostId = _currentPostId ??
        (previousIndex >= 0 && previousIndex < _posts.length
            ? _posts[previousIndex].id
            : null);
    final retainedIndex = currentPostId == null
        ? -1
        : posts.indexWhere((post) => post.id == currentPostId);
    final int nextIndex;
    if (posts.isEmpty) {
      nextIndex = 0;
    } else if (retainedIndex >= 0) {
      nextIndex = retainedIndex;
    } else {
      nextIndex = previousIndex.clamp(0, posts.length - 1);
    }

    _posts
      ..clear()
      ..addAll(posts);
    _currentPostId = posts.isEmpty ? null : posts[nextIndex].id;

    if (_verticalController.hasClients &&
        _verticalController.page?.round() != nextIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_verticalController.hasClients || _posts.isEmpty) {
          return;
        }
        final currentIndex = _currentPostId == null
            ? -1
            : _posts.indexWhere((post) => post.id == _currentPostId);
        final int targetIndex;
        if (currentIndex >= 0) {
          targetIndex = currentIndex;
        } else {
          targetIndex = nextIndex.clamp(0, _posts.length - 1);
        }
        if (_verticalController.page?.round() != targetIndex) {
          _verticalController.jumpToPage(targetIndex);
        }
      });
    }
  }

  PostLikes _likesFor(Post post) => _likeOverrides[post.id] ?? post.likes;

  Future<void> _toggleLike(Post post) async {
    final token = _loadedToken;
    if (token == null || _likeBusy.contains(post.id)) {
      return;
    }
    final previous = _likesFor(post);
    final nextLiked = !previous.likedByMe;
    final optimistic = PostLikes(
      count: (previous.count + (nextLiked ? 1 : -1)).clamp(0, 1 << 31).toInt(),
      likedByMe: nextLiked,
    );
    setState(() {
      _likeBusy.add(post.id);
      _likeOverrides[post.id] = optimistic;
    });
    try {
      final likes = await _postApi.setLike(
        token: token,
        postId: post.id,
        liked: nextLiked,
      );
      if (!mounted) {
        return;
      }
      setState(() => _likeOverrides[post.id] = likes);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        _auth?.clearSession();
      }
      if (!mounted) {
        return;
      }
      setState(() => _likeOverrides[post.id] = previous);
      _showSnack(error.displayMessage);
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _likeOverrides[post.id] = previous);
      _showSnack('操作失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() => _likeBusy.remove(post.id));
      }
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _close() {
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Widget _buildBody() {
    if (_loadedToken == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.groups_outlined,
                size: 38,
                color: AsfalothColors.accentSoft,
              ),
              const SizedBox(height: 12),
              const Text(
                '登录后查看团队照片流',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                '加入团队后，这里会按时间倒序展示团队成员的餐食照片。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('feed-login-button'),
                onPressed: () => Navigator.of(context).push(AuthPage.route()),
                child: const Text('去登录'),
              ),
            ],
          ),
        ),
      );
    }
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
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('feed-retry'),
                onPressed: () => unawaited(_reload()),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    if (_posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.photo_camera_back_outlined,
                size: 38,
                color: AsfalothColors.accentSoft,
              ),
              const SizedBox(height: 12),
              Text(
                _teamsEmpty ? '加入或创建团队后查看团队照片流' : '团队还没有照片',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '发布一餐后，团队成员的餐食会出现在这里。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        PageView.builder(
          key: const Key('feed-vertical-pager'),
          controller: _verticalController,
          scrollDirection: Axis.vertical,
          itemCount: _posts.length,
          onPageChanged: _onVerticalPageChanged,
          itemBuilder: (context, index) {
            final post = _posts[index];
            return _FeedPostPage(
              key: ValueKey<String>(post.id),
              post: post,
              teamName: _teamNameByAuthor[post.author.id],
              token: _loadedToken,
              likes: _likesFor(post),
              targetKcal: widget.targetKcal,
              onToggleLike: () => unawaited(_toggleLike(post)),
            );
          },
        ),
        if (_loadingMore)
          const Positioned(
            top: 14,
            right: 14,
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('feed-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _buildBody(),
            Positioned(
              top: 8,
              left: 10,
              child: Material(
                color: Colors.black.withValues(alpha: 0.42),
                shape: const CircleBorder(),
                child: IconButton(
                  key: const Key('feed-close'),
                  tooltip: '返回拍摄',
                  onPressed: _close,
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white,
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

class _FeedPostPage extends StatefulWidget {
  const _FeedPostPage({
    super.key,
    required this.post,
    required this.teamName,
    required this.token,
    required this.likes,
    required this.targetKcal,
    required this.onToggleLike,
  });

  final Post post;
  final String? teamName;
  final String? token;
  final PostLikes likes;
  final int targetKcal;
  final VoidCallback onToggleLike;

  @override
  State<_FeedPostPage> createState() => _FeedPostPageState();
}

class _FeedPostPageState extends State<_FeedPostPage> {
  int _photoIndex = 0;

  PostPhoto? get _currentPhoto {
    final photos = widget.post.photos;
    if (photos.isEmpty) {
      return null;
    }
    return photos[_photoIndex.clamp(0, photos.length - 1)];
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final photos = post.photos;
    final currentPhoto = _currentPhoto;
    final username = post.author.displayName ?? '用户';

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(
          color: Colors.black,
          child: photos.isEmpty
              ? const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AsfalothColors.textSecondary,
                    size: 36,
                  ),
                )
              : PageView.builder(
                  key: Key('feed-photo-pager-${post.id}'),
                  itemCount: photos.length,
                  onPageChanged: (index) {
                    setState(() => _photoIndex = index);
                  },
                  itemBuilder: (context, index) {
                    return PostPhotoImage(
                      photo: photos[index],
                      token: widget.token,
                      fit: BoxFit.cover,
                    );
                  },
                ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 110,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.32),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.45, 0.72, 1.0],
                  colors: <Color>[
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.32),
                    Colors.black.withValues(alpha: 0.88),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 78,
          bottom: 16,
          child: Column(
            key: Key('feed-info-${post.id}'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  _FeedAvatar(
                    initial: post.author.avatar.initial,
                    bgColor: post.author.avatar.bgColor,
                    size: 34,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            shadows: <Shadow>[
                              Shadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                        ),
                        if (widget.teamName != null)
                          _TeamTag(name: widget.teamName!),
                        Text(
                          '${_formatFeedTime(post.createdAt)} · ${mealTypeLabel(post.mealType)}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    '${post.totalCalories}',
                    key: Key('feed-calories-${post.id}'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      letterSpacing: -1,
                      shadows: <Shadow>[
                        Shadow(color: Colors.black54, blurRadius: 10),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    '千卡',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      shadows: <Shadow>[
                        Shadow(color: Colors.black54, blurRadius: 6),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '占今日预算 ${_budgetPercent(post.totalCalories, widget.targetKcal)}%',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (currentPhoto != null) ...<Widget>[
                const SizedBox(height: 12),
                Wrap(
                  key: Key('feed-macro-pills-${post.id}'),
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final metric
                        in sampleNutritionForPhoto(currentPhoto).metrics)
                      if (metric.id == 'protein' ||
                          metric.id == 'carbs' ||
                          metric.id == 'fat')
                        _MacroPill(
                          key: Key('feed-macro-${metric.id}-${post.id}'),
                          label: switch (metric.id) {
                            'protein' => '蛋白',
                            'carbs' => '碳水',
                            'fat' => '脂肪',
                            _ => metric.label,
                          },
                          grams: metric.grams.round(),
                        ),
                  ],
                ),
              ],
              if (photos.length > 1) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  key: Key('feed-photo-slider-${post.id}'),
                  children: <Widget>[
                    for (var index = 0; index < photos.length; index += 1)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: EdgeInsets.only(
                            right: index == photos.length - 1 ? 0 : 4,
                          ),
                          decoration: BoxDecoration(
                            color: index == _photoIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Positioned(
          right: 12,
          bottom: 28,
          child: _FeedLikeButton(
            postId: post.id,
            likes: widget.likes,
            onTap: widget.onToggleLike,
          ),
        ),
      ],
    );
  }
}

class _FeedAvatar extends StatelessWidget {
  const _FeedAvatar({
    required this.initial,
    required this.bgColor,
    required this.size,
  });

  final String initial;
  final String bgColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _parseAvatarColor(bgColor),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: const Color(0xFF000000),
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

class _TeamTag extends StatelessWidget {
  const _TeamTag({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AsfalothColors.accent.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AsfalothColors.onAccent,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    super.key,
    required this.label,
    required this.grams,
  });

  final String label;
  final int grams;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
      ),
      child: Text(
        '$label $grams 克',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FeedLikeButton extends StatelessWidget {
  const _FeedLikeButton({
    required this.postId,
    required this.likes,
    required this.onTap,
  });

  final String postId;
  final PostLikes likes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GestureDetector(
          key: Key('feed-like-button-$postId'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: likes.likedByMe
                  ? const Color(0xFFFF3B5C)
                  : Colors.black.withValues(alpha: 0.42),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              likes.likedByMe
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${likes.count}',
          key: Key('feed-like-count-$postId'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            shadows: <Shadow>[
              Shadow(color: Colors.black54, blurRadius: 6),
            ],
          ),
        ),
      ],
    );
  }
}
