import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/utils/time_ago.dart';
import '../../../models/post_model.dart';
import '../../comments/controllers/comments_controller.dart';
import '../../comments/screens/comments_screen.dart';
import '../../feed/controllers/feed_controller.dart';
import '../controllers/profile_controller.dart';

class PhotoPostDetailScreen extends StatefulWidget {
  final PostModel post;

  const PhotoPostDetailScreen({super.key, required this.post});

  @override
  State<PhotoPostDetailScreen> createState() => _PhotoPostDetailScreenState();
}

class _PhotoPostDetailScreenState extends State<PhotoPostDetailScreen> {
  late final PageController _pageController;
  int _currentImageIndex = 0;
  late int _commentCount;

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
    _pageController = PageController();
    _commentCount = widget.post.commentCount;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
      context.read<FeedController>().updateCommentCount(widget.post.id, result);
      context.read<ProfileController>().updateCommentCountLocally(
        widget.post.id,
        result,
      );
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
    context.read<ProfileController>().updateCommentCountLocally(
      widget.post.id,
      count,
    );
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.post.content?.trim() ?? '';
    final profile = widget.post.profile;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text('Post', style: AppTextStyles.heading3),
      ),
      body: Builder(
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
                          controller: _pageController,
                          itemCount: _imageUrls.length,
                          onPageChanged: (index) {
                            if (!mounted) {
                              return;
                            }
                            setState(() {
                              _currentImageIndex = index;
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
                                '${_currentImageIndex + 1} / ${_imageUrls.length}',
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
                        final isActive = _currentImageIndex == index;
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
                    children: [
                      InkWell(
                        onTap:
                            profile == null
                                ? null
                                : () => navigateToProfile(context, profile.id),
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
                      Text(
                        '${widget.post.likesCount} likes',
                        style: AppTextStyles.bodyMedium,
                      ),
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 6),
                      Text(
                        TimeAgoFormatter.format(widget.post.createdAt),
                        style: AppTextStyles.bodySmall,
                      ),
                      if (caption.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(caption, style: AppTextStyles.bodyMedium),
                      ],
                    ],
                  ),
                ),
              ],
            );
          } catch (_) {
            return Center(
              child: Text(
                'Unable to load post',
                style: AppTextStyles.bodyMedium,
              ),
            );
          }
        },
      ),
    );
  }
}
