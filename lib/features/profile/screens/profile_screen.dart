import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/tab_navigation_service.dart';
import '../../../core/widgets/loading_widget.dart';
import '../../../supabase_config.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../feed/controllers/feed_controller.dart';
import '../../messages/controllers/messages_controller.dart';
import '../../search/controllers/search_controller.dart' as search_controller;
import '../controllers/profile_controller.dart';
import 'edit_profile_screen.dart';
import 'photo_carousel_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String userId;

  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _supabase = SupabaseConfig.client;
  final ImagePicker _imagePicker = ImagePicker();

  Future<void> _loadProfile() async {
    final profileController = context.read<ProfileController>();
    final authController = context.read<AuthController>();
    final currentUserId =
        authController.currentUser?.id ?? _supabase.auth.currentUser?.id;
    if (currentUserId == null) {
      return;
    }

    await profileController.loadProfile(
      viewedUserId: widget.userId,
      currentUserId: currentUserId,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
    }
  }

  Future<void> _logout() async {
    await context.read<AuthController>().logout();
    context.read<FeedController>().resetState();
    context.read<ProfileController>().resetState();
    context.read<MessagesController>().resetState();
    context.read<search_controller.SearchController>().clearSearch();
    TabNavigationService.setTabIndex(0);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  Future<void> _openEditProfile() async {
    final profileController = context.read<ProfileController>();
    final user = profileController.user;
    if (user == null) {
      return;
    }

    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder:
            (_) => EditProfileScreen(
              userId: user.id,
              initialFullName: user.fullName,
              initialBio: user.bio,
            ),
      ),
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
      await _loadProfile();
    }
  }

  Future<void> _changeProfilePicture() async {
    final profileController = context.read<ProfileController>();
    final user = profileController.user;
    if (user == null) {
      return;
    }

    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked == null) {
      return;
    }

    final bytes = await picked.readAsBytes();
    await profileController.updateProfileAvatar(
      userId: user.id,
      imageBytes: bytes,
    );

    if (!mounted) {
      return;
    }

    if (profileController.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(profileController.error!)));
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile picture updated successfully')),
    );
  }

  void _showSettingsSheet() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Profile'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await _openEditProfile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await _logout();
              },
            ),
          ],
        );
      },
    );
  }

  BorderRadius _tileRadius(int index, int total) {
    if (total == 0) {
      return BorderRadius.zero;
    }

    final columns = 3;
    final rows = ((total - 1) ~/ columns) + 1;
    final firstRowMaxIndex = math.min(columns, total) - 1;
    final bottomLeftIndex = (rows - 1) * columns;
    final bottomRightIndex = total - 1;

    return BorderRadius.only(
      topLeft: index == 0 ? const Radius.circular(20) : Radius.zero,
      topRight:
          index == firstRowMaxIndex ? const Radius.circular(20) : Radius.zero,
      bottomLeft:
          index == bottomLeftIndex ? const Radius.circular(20) : Radius.zero,
      bottomRight:
          index == bottomRightIndex ? const Radius.circular(20) : Radius.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _supabase.auth.currentUser?.id;
    final isOwnProfile = widget.userId == currentUserId;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Consumer<ProfileController>(
        builder: (context, profileController, _) {
          if (profileController.isLoading) {
            return const LoadingWidget(message: 'Loading profile...');
          }

          if (profileController.user == null) {
            return Center(
              child: Text(
                'User not found',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
              ),
            );
          }

          final user = profileController.user!;
          final displayName =
              user.fullName.trim().isNotEmpty ? user.fullName : user.username;
          final photoPosts =
              profileController.userPosts
                  .where((post) => post.primaryImage.trim().isNotEmpty)
                  .toList();

          return CustomScrollView(
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverAppBar(
                pinned: true,
                stretch: true,
                expandedHeight: 380,
                backgroundColor: AppColors.background,
                surfaceTintColor: Colors.transparent,
                iconTheme: const IconThemeData(color: Colors.white),
                title: Text(
                  '@${user.username}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  if (isOwnProfile)
                    IconButton(
                      icon: const Icon(Icons.settings, color: Colors.white),
                      onPressed: _showSettingsSheet,
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: _ProfileCoverHeader(imageUrl: user.avatarUrl),
                ),
              ),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -58),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _ProfileGlassCard(
                      userFullName: displayName,
                      username: user.username,
                      bio: user.bio,
                      postsCount: profileController.postsCount,
                      followersCount: profileController.followersCount,
                      followingCount: profileController.followingCount,
                      isOwnProfile: isOwnProfile,
                      isFollowedByMe: profileController.isFollowedByMe,
                      onEditAvatar:
                          profileController.isLoading
                              ? null
                              : _changeProfilePicture,
                      onActionPressed: () {
                        if (isOwnProfile) {
                          _openEditProfile();
                          return;
                        }
                        if (currentUserId == null) {
                          return;
                        }
                        profileController.toggleFollow(user.id, currentUserId);
                      },
                    ),
                  ),
                ),
              ),
              if (photoPosts.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 2,
                          mainAxisSpacing: 2,
                          childAspectRatio: 1,
                        ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final post = photoPosts[index];
                      final imageUrl = post.primaryImage;

                      return GestureDetector(
                        onTap: () {
                          if (post.id.isEmpty) {
                            return;
                          }

                          final postsWithProfile =
                              photoPosts
                                  .map(
                                    (p) =>
                                        p.profile == null &&
                                                profileController.user != null
                                            ? p.copyWith(
                                              profile: profileController.user,
                                            )
                                            : p,
                                  )
                                  .toList();

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => PhotoCarouselScreen(
                                    posts: postsWithProfile,
                                    initialIndex: index,
                                    onCommentCountChanged: (postId, count) {
                                      context
                                          .read<FeedController>()
                                          .updateCommentCount(postId, count);
                                      context
                                          .read<ProfileController>()
                                          .updateCommentCountLocally(
                                            postId,
                                            count,
                                          );
                                    },
                                  ),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: _tileRadius(index, photoPosts.length),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder:
                                      (_, __) =>
                                          Container(color: AppColors.surface),
                                  errorWidget:
                                      (_, __, ___) =>
                                          Container(color: AppColors.surface),
                                ),
                              ),
                              if (post.hasMultipleImages)
                                Positioned(
                                  right: 6,
                                  top: 6,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.collections_outlined,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }, childCount: photoPosts.length),
                  ),
                )
              else
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                      child: Text(
                        'No photo posts yet',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileCoverHeader extends StatelessWidget {
  final String? imageUrl;

  const _ProfileCoverHeader({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _ProfileBackgroundImage(imageUrl: imageUrl),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(color: Colors.black.withValues(alpha: 0.16)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.12),
                Colors.black.withValues(alpha: 0.36),
                AppColors.background.withValues(alpha: 0.9),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileBackgroundImage extends StatelessWidget {
  final String? imageUrl;

  const _ProfileBackgroundImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final avatar = imageUrl?.trim() ?? '';
    if (avatar.isEmpty) {
      return Container(color: AppColors.background);
    }

    return CachedNetworkImage(
      imageUrl: avatar,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: AppColors.background),
      errorWidget: (_, __, ___) => Container(color: AppColors.background),
    );
  }
}

class _ProfileGlassCard extends StatelessWidget {
  final String userFullName;
  final String username;
  final String? bio;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final bool isOwnProfile;
  final bool isFollowedByMe;
  final VoidCallback? onEditAvatar;
  final VoidCallback onActionPressed;

  const _ProfileGlassCard({
    required this.userFullName,
    required this.username,
    required this.bio,
    required this.postsCount,
    required this.followersCount,
    required this.followingCount,
    required this.isOwnProfile,
    required this.isFollowedByMe,
    required this.onEditAvatar,
    required this.onActionPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.44),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.center,
                child: Container(
                  width: 46,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 3),
                        Text(
                          userFullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 52,
                            fontWeight: FontWeight.w700,
                            height: 1.12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '@$username',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.76),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (isOwnProfile)
                    GestureDetector(
                      onTap: onEditAvatar,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.photo_camera_outlined,
                          size: 17,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              if ((bio ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  bio!.trim(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _StatValue(
                      label: 'Followers',
                      value: followersCount,
                    ),
                  ),
                  Expanded(
                    child: _StatValue(
                      label: 'Following',
                      value: followingCount,
                    ),
                  ),
                  Expanded(
                    child: _StatValue(label: 'Creations', value: postsCount),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _ProfileActionButton(
                isOwnProfile: isOwnProfile,
                isFollowedByMe: isFollowedByMe,
                onPressed: onActionPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatValue extends StatelessWidget {
  final String label;
  final int value;

  const _StatValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          value.toString(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ProfileActionButton extends StatelessWidget {
  final bool isOwnProfile;
  final bool isFollowedByMe;
  final VoidCallback onPressed;

  const _ProfileActionButton({
    required this.isOwnProfile,
    required this.isFollowedByMe,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(14);
    final label =
        isOwnProfile
            ? 'Edit Profile'
            : (isFollowedByMe ? 'Following' : 'Follow');

    final decoration =
        isOwnProfile
            ? BoxDecoration(
              color: Colors.black.withValues(alpha: 0.38),
              borderRadius: borderRadius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            )
            : BoxDecoration(
              borderRadius: borderRadius,
              gradient: const LinearGradient(
                colors: [Color(0xFFFF4D8D), Color(0xFFFF9A3C)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            );

    return DecoratedBox(
      decoration: decoration,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onPressed,
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
