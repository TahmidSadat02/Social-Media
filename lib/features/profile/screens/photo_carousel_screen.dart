import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/utils/time_ago.dart';
import '../../../models/post_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../feed/controllers/feed_controller.dart';
import '../../comments/controllers/comments_controller.dart';
import '../../comments/screens/comments_screen.dart';

class PhotoCarouselScreen extends StatefulWidget {
  final List<PostModel> posts;
  final int initialIndex;
  final void Function(String postId, int count)? onCommentCountChanged;

  const PhotoCarouselScreen({
    super.key,
    required this.posts,
    this.initialIndex = 0,
    this.onCommentCountChanged,
  });

  @override
  State<PhotoCarouselScreen> createState() => _PhotoCarouselScreenState();
}

class _PhotoCarouselScreenState extends State<PhotoCarouselScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex =
        widget.posts.isEmpty
            ? 0
            : widget.initialIndex.clamp(0, widget.posts.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.posts.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          title: const Text('Post'),
          centerTitle: true,
        ),
        body: Center(
          child: Text('No post available', style: AppTextStyles.bodyMedium),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(
          '${_currentIndex + 1} of ${widget.posts.length}',
          style: AppTextStyles.heading3,
        ),
        centerTitle: true,
      ),
      body: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
          },
        ),
        child: PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          onPageChanged: (index) {
            if (!mounted) {
              return;
            }
            setState(() {
              _currentIndex = index;
            });
          },
          itemCount: widget.posts.length,
          itemBuilder: (context, index) {
            final post = widget.posts[index];
            return _PostDetailPage(
              post: post,
              onCommentCountChanged: widget.onCommentCountChanged,
            );
          },
        ),
      ),
    );
  }
}

class _PostDetailPage extends StatefulWidget {
  final PostModel post;
  final void Function(String postId, int count)? onCommentCountChanged;

  const _PostDetailPage({required this.post, this.onCommentCountChanged});

  @override
  State<_PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<_PostDetailPage> {
  late int _commentCount;
  late int _likesCount;
  late bool _isLikedByMe;
  late final PageController _mediaPageController;
  int _mediaIndex = 0;

  List<String> get _imageUrls {
    if (widget.post.imageUrls.isNotEmpty) {
      return widget.post.imageUrls;
    }
    final primary = widget.post.primaryImage.trim();
    return primary.isNotEmpty ? [primary] : const <String>[];
  }

  @override
  void initState() {
    super.initState();
    _commentCount = widget.post.commentCount;
    _likesCount = widget.post.likesCount;
    _isLikedByMe = widget.post.isLikedByMe;
    _mediaPageController = PageController();
  }

  Future<void> _toggleLike() async {
    final currentUserId = context.read<AuthController>().currentUser?.id;
    if (currentUserId == null) {
      return;
    }

    try {
      final wasLiked = _isLikedByMe;

      setState(() {
        _isLikedByMe = !wasLiked;
        _likesCount += wasLiked ? -1 : 1;
      });

      await context.read<FeedController>().toggleLike(
        widget.post.id,
        currentUserId,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLikedByMe = !_isLikedByMe;
        _likesCount += _isLikedByMe ? 1 : -1;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _openComments() async {
    final result = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder:
            (_) => ChangeNotifierProvider(
              create: (_) => CommentsController(),
              child: CommentsScreen(
                postId: widget.post.id,
                postImageUrl: widget.post.primaryImage,
              ),
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    if (result != null) {
      setState(() {
        _commentCount = result;
      });
      widget.onCommentCountChanged?.call(widget.post.id, result);
      return;
    }

    final count = await context.read<FeedController>().fetchCommentCount(
      widget.post.id,
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _commentCount = count;
    });
    widget.onCommentCountChanged?.call(widget.post.id, _commentCount);
  }

  @override
  void dispose() {
    _mediaPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.post.content?.trim() ?? '';
    final profile = widget.post.profile;

    return Builder(
      builder: (context) {
        try {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_imageUrls.isNotEmpty)
                Expanded(
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _mediaPageController,
                        itemCount: _imageUrls.length,
                        onPageChanged: (index) {
                          if (!mounted) {
                            return;
                          }
                          setState(() {
                            _mediaIndex = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final dpr =
                                  MediaQuery.of(context).devicePixelRatio;
                              final cacheWidth =
                                  (constraints.maxWidth * dpr).round();
                              final cacheHeight =
                                  (constraints.maxHeight * dpr).round();

                              return Container(
                                color: AppColors.background,
                                child: CachedNetworkImage(
                                  imageUrl: _imageUrls[index],
                                  fit: BoxFit.contain,
                                  memCacheWidth:
                                      cacheWidth > 0 ? cacheWidth : null,
                                  memCacheHeight:
                                      cacheHeight > 0 ? cacheHeight : null,
                                  placeholder:
                                      (_, __) =>
                                          Container(color: AppColors.surface),
                                  errorWidget:
                                      (_, __, ___) => Center(
                                        child: Text(
                                          'Image not found',
                                          style: AppTextStyles.bodySmall,
                                        ),
                                      ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                      if (_imageUrls.length > 1)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_mediaIndex + 1} / ${_imageUrls.length}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (_imageUrls.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_imageUrls.length, (index) {
                      final isActive = _mediaIndex == index;
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isActive ? 8 : 6,
                        height: isActive ? 8 : 6,
                        decoration: BoxDecoration(
                          color:
                              isActive
                                  ? AppColors.accent
                                  : AppColors.muted.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                      );
                    }),
                  ),
                ),
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap:
                          profile == null
                              ? null
                              : () {
                                Navigator.pop(context);
                                navigateToProfile(context, profile.id);
                              },
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        height: 44,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            profile?.username ?? 'Unknown',
                            style: AppTextStyles.bodyLarge,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _toggleLike,
                          child: Row(
                            children: [
                              Icon(
                                _isLikedByMe
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color:
                                    _isLikedByMe
                                        ? AppColors.error
                                        : AppColors.muted,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$_likesCount likes',
                                style: AppTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        GestureDetector(
                          onTap: _openComments,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.mode_comment_outlined,
                                size: 18,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$_commentCount comments',
                                style: AppTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      TimeAgoFormatter.format(widget.post.createdAt),
                      style: AppTextStyles.bodySmall,
                    ),
                    if (caption.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 96),
                        child: SingleChildScrollView(
                          child: Text(caption, style: AppTextStyles.bodyMedium),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        } catch (_) {
          return Center(
            child: Text('Unable to load post', style: AppTextStyles.bodyMedium),
          );
        }
      },
    );
  }
}
