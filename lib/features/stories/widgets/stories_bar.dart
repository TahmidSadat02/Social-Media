import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/initials.dart';
import '../../../core/widgets/avatar_widget.dart';
import '../../../models/story_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/story_controller.dart';
import '../screens/create_story_screen.dart';
import '../screens/story_viewer_screen.dart';

class StoriesBar extends StatelessWidget {
  const StoriesBar({super.key});

  Future<void> _openAddStory(BuildContext context) async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
    if (picked.isEmpty || !context.mounted) {
      return;
    }

    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateStoryScreen(initialImages: picked),
      ),
    );

    if (uploaded == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story shared for 24 hours')),
      );
    }
  }

  void _openViewer(
    BuildContext context,
    List<UserStoriesGroup> groups,
    int initialGroupIndex,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => StoryViewerScreen(
              groups: groups,
              initialGroupIndex: initialGroupIndex,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<AuthController, StoryController, ProfileController>(
      builder: (context, authController, storyController, profileController, _) {
        final currentUser = authController.currentUser;
        if (currentUser == null) {
          return const SizedBox.shrink();
        }

        final ownGroup = storyController.ownStoryGroup(currentUser.id);
        final otherGroups = storyController.otherStoryGroups(currentUser.id);
        final allGroups = storyController.storyGroups;
        final ownAvatarUrl =
            profileController.user?.id == currentUser.id
                ? (profileController.user?.avatarUrl ?? currentUser.avatarUrl)
                : (ownGroup?.user.avatarUrl ?? currentUser.avatarUrl);
        final ownInitials = getInitials(
          currentUser.fullName.trim().isNotEmpty
              ? currentUser.fullName
              : currentUser.username,
        );

        return Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(vertical: 12),
          margin: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            height: 94,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: 1 + otherGroups.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final hasOwnStory = ownGroup != null;
                  return _StoryAvatarTile(
                    label: 'Your Story',
                    imageUrl: ownAvatarUrl,
                    initials: ownInitials,
                    hasActiveRing: hasOwnStory,
                    showAddBadge: true,
                    onTap: () {
                      if (hasOwnStory) {
                        final ownIdx = allGroups.indexWhere(
                          (g) => g.user.id == currentUser.id,
                        );
                        _openViewer(
                          context,
                          allGroups,
                          ownIdx >= 0 ? ownIdx : 0,
                        );
                      } else {
                        _openAddStory(context);
                      }
                    },
                    onAddBadgeTap: () => _openAddStory(context),
                  );
                }

                final group = otherGroups[index - 1];
                final groupIdx = allGroups.indexOf(group);
                final initials = getInitials(
                  group.user.fullName.trim().isNotEmpty
                      ? group.user.fullName
                      : group.user.username,
                );

                return _StoryAvatarTile(
                  label: group.user.username,
                  imageUrl: group.user.avatarUrl,
                  initials: initials,
                  hasActiveRing: true,
                  showAddBadge: false,
                  onTap:
                      () => _openViewer(
                        context,
                        allGroups,
                        groupIdx >= 0 ? groupIdx : 0,
                      ),
                );
              },
            ),
            ),
          ),
        );
      },
    );
  }
}

class _StoryAvatarTile extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final String initials;
  final bool hasActiveRing;
  final bool showAddBadge;
  final VoidCallback onTap;
  final VoidCallback? onAddBadgeTap;

  const _StoryAvatarTile({
    required this.label,
    required this.imageUrl,
    required this.initials,
    required this.hasActiveRing,
    required this.showAddBadge,
    required this.onTap,
    this.onAddBadgeTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                onTap: onTap,
                child: Container(
                  width: 66,
                  height: 66,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient:
                        hasActiveRing
                            ? const LinearGradient(
                              colors: [
                                Color(0xFFFF4D8D),
                                Color(0xFFFF9A3C),
                                AppColors.accent,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                            : null,
                    border:
                        hasActiveRing
                            ? null
                            : Border.all(
                              color: AppColors.muted.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                    ),
                    child: AvatarWidget(
                      imageUrl: imageUrl,
                      initials: initials,
                      size: 56,
                    ),
                  ),
                ),
              ),
              if (showAddBadge)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: GestureDetector(
                    onTap: onAddBadgeTap ?? onTap,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 14,
                        color: AppColors.background,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
