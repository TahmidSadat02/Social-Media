import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/initials.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/avatar_widget.dart';
import '../../../models/story_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/story_controller.dart';
import 'create_story_screen.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<UserStoriesGroup> groups;
  final int initialGroupIndex;

  const StoryViewerScreen({
    super.key,
    required this.groups,
    this.initialGroupIndex = 0,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late final PageController _groupPageController;
  late final AnimationController _progressController;
  late List<UserStoriesGroup> _groups;
  late int _groupIndex;
  int _storyIndex = 0;

  @override
  void initState() {
    super.initState();
    _groups = List<UserStoriesGroup>.from(widget.groups);
    _groupIndex =
        _groups.isEmpty
            ? 0
            : widget.initialGroupIndex.clamp(0, _groups.length - 1);
    _groupPageController = PageController(initialPage: _groupIndex);
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStory();
      }
    });

    if (_groups.isNotEmpty) {
      _startStoryTimer();
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    _groupPageController.dispose();
    super.dispose();
  }

  void _startStoryTimer() {
    _progressController.stop();
    _progressController.value = 0;
    _progressController.forward();
  }

  void _pauseTimer() {
    _progressController.stop();
  }

  void _resumeTimer() {
    if (_groups.isEmpty) {
      return;
    }
    _progressController.forward();
  }

  void _nextStory() {
    if (!mounted || _groups.isEmpty) {
      return;
    }

    final currentGroup = _groups[_groupIndex];
    if (_storyIndex < currentGroup.stories.length - 1) {
      setState(() {
        _storyIndex++;
      });
      _startStoryTimer();
      return;
    }

    if (_groupIndex < _groups.length - 1) {
      _groupPageController.nextPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
      return;
    }

    Navigator.of(context).pop();
  }

  void _previousStory() {
    if (!mounted || _groups.isEmpty) {
      return;
    }

    if (_storyIndex > 0) {
      setState(() {
        _storyIndex--;
      });
      _startStoryTimer();
      return;
    }

    if (_groupIndex > 0) {
      final previousGroupStories = _groups[_groupIndex - 1].stories.length;
      _storyIndex = (previousGroupStories - 1).clamp(0, 999);
      _groupPageController.previousPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
      return;
    }

    _startStoryTimer();
  }

  Future<void> _addAnotherStory() async {
    _pauseTimer();
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
    if (!mounted) {
      return;
    }
    if (picked.isEmpty) {
      _resumeTimer();
      return;
    }

    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateStoryScreen(initialImages: picked),
      ),
    );

    if (!mounted) {
      return;
    }

    if (uploaded == true) {
      final currentUserId = context.read<AuthController>().currentUser?.id;
      final refreshedGroups = context.read<StoryController>().storyGroups;
      if (refreshedGroups.isNotEmpty) {
        final ownIndex = refreshedGroups.indexWhere(
          (g) => g.user.id == currentUserId,
        );
        setState(() {
          _groups = List<UserStoriesGroup>.from(refreshedGroups);
          _groupIndex = ownIndex >= 0 ? ownIndex : 0;
          _storyIndex = _groups[_groupIndex].stories.length - 1;
        });
        _groupPageController.jumpToPage(_groupIndex);
      }
    }
    _startStoryTimer();
  }

  Future<void> _deleteCurrentStory(StoryModel story) async {
    _pauseTimer();
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Delete Story'),
            content: const Text(
              'Remove this story image? Others will no longer see it.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ],
          ),
    );

    if (confirmed != true || !mounted) {
      _resumeTimer();
      return;
    }

    final currentUserId = context.read<AuthController>().currentUser?.id;
    if (currentUserId == null) {
      _resumeTimer();
      return;
    }

    final deleted = await context.read<StoryController>().deleteStory(
      story.id,
      currentUserId,
    );
    if (!mounted) {
      return;
    }

    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete story')),
      );
      _resumeTimer();
      return;
    }

    final updatedGroups = context.read<StoryController>().storyGroups;
    if (updatedGroups.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _groups = List<UserStoriesGroup>.from(updatedGroups);
      if (_groupIndex >= _groups.length) {
        _groupIndex = _groups.length - 1;
      }
      final len = _groups[_groupIndex].stories.length;
      if (_storyIndex >= len) {
        _storyIndex = (len - 1).clamp(0, len);
      }
    });
    _startStoryTimer();
  }

  String _formatRemaining(Duration remaining) {
    if (remaining.inHours >= 1) {
      return '${remaining.inHours}h left';
    }
    final minutes = remaining.inMinutes.clamp(1, 59);
    return '${minutes}m left';
  }

  @override
  Widget build(BuildContext context) {
    if (_groups.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('No active stories', style: TextStyle(color: Colors.white)),
        ),
      );
    }

    final currentUserId = context.read<AuthController>().currentUser?.id;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
              PointerDeviceKind.stylus,
            },
          ),
          child: PageView.builder(
          controller: _groupPageController,
          itemCount: _groups.length,
          onPageChanged: (index) {
            setState(() {
              _groupIndex = index;
              _storyIndex = _storyIndex.clamp(
                0,
                _groups[index].stories.length - 1,
              );
            });
            _startStoryTimer();
          },
          itemBuilder: (context, groupIdx) {
            final group = _groups[groupIdx];
            final activeIdx =
                groupIdx == _groupIndex
                    ? _storyIndex.clamp(0, group.stories.length - 1)
                    : 0;
            final story = group.stories[activeIdx];
            final isOwnStory = story.userId == currentUserId;
            final initials = getInitials(
              group.user.fullName.trim().isNotEmpty
                  ? group.user.fullName
                  : group.user.username,
            );

            return GestureDetector(
              onLongPressStart: (_) => _pauseTimer(),
              onLongPressEnd: (_) => _resumeTimer(),
              onTapUp: (details) {
                final width = MediaQuery.sizeOf(context).width;
                if (details.localPosition.dx < width * 0.33) {
                  _previousStory();
                } else {
                  _nextStory();
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: CachedNetworkImage(
                      imageUrl: story.imageUrl,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                      placeholder:
                          (_, __) => const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          ),
                      errorWidget:
                          (_, __, ___) => const Center(
                            child: Text(
                              'Unable to load story image',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _progressController,
                            builder: (context, _) {
                              return Row(
                                children: List.generate(group.stories.length, (
                                  barIdx,
                                ) {
                                  double value;
                                  if (barIdx < activeIdx) {
                                    value = 1.0;
                                  } else if (barIdx == activeIdx &&
                                      groupIdx == _groupIndex) {
                                    value = _progressController.value;
                                  } else {
                                    value = 0.0;
                                  }
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: LinearProgressIndicator(
                                          value: value,
                                          minHeight: 3,
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.28),
                                          valueColor:
                                              const AlwaysStoppedAnimation<
                                                Color
                                              >(Colors.white),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  _pauseTimer();
                                  Navigator.of(context).pop();
                                  navigateToProfile(context, group.user.id);
                                },
                                child: Row(
                                  children: [
                                    AvatarWidget(
                                      imageUrl: group.user.avatarUrl,
                                      initials: initials,
                                      size: 36,
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          group.user.username,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '${TimeAgoFormatter.format(story.createdAt)} • ${_formatRemaining(story.remainingDuration)}',
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.72,
                                            ),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              if (isOwnStory) ...[
                                IconButton(
                                  tooltip: 'Add story image',
                                  onPressed: _addAnotherStory,
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    color: Colors.white,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete story',
                                  onPressed: () => _deleteCurrentStory(story),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        ),
      ),
    );
  }
}
