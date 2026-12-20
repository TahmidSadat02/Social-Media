import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/initials.dart';
import '../../../core/utils/tab_navigation_service.dart';
import '../../../core/widgets/loading_widget.dart';
import '../../../models/post_model.dart';
import '../../../models/user_model.dart';
import '../../../supabase_config.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../feed/controllers/feed_controller.dart';
import '../../messages/controllers/messages_controller.dart';
import '../../messages/screens/chat_screen.dart';
import '../../search/controllers/search_controller.dart' as search_controller;
import '../../stories/controllers/story_controller.dart';
import '../controllers/profile_controller.dart';
import '../models/profile_customization.dart';
import '../widgets/profile_customizer_dock.dart';
import '../widgets/profile_sticker_view.dart';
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
  late final ScrollController _scrollController;
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0);

  bool _isCustomizing = false;
  CustomizerPanel _activePanel = CustomizerPanel.none;
  String? _draftGlassHex;
  List<ProfileSticker> _draftStickers = [];
  String? _selectedStickerId;
  bool _isSavingCustomization = false;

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

  void _handleScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final offset = _scrollController.offset;
    if ((offset - _scrollOffsetNotifier.value).abs() > 0.5) {
      _scrollOffsetNotifier.value = offset;
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _scrollOffsetNotifier.value = 0;
      _exitCustomizeMode();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _scrollOffsetNotifier.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final feedController = context.read<FeedController>();
    final profileController = context.read<ProfileController>();
    final messagesController = context.read<MessagesController>();
    final searchController = context.read<search_controller.SearchController>();
    final storyController = context.read<StoryController>();

    await context.read<AuthController>().logout();
    feedController.resetState();
    profileController.resetState();
    messagesController.resetState();
    searchController.clearSearch();
    storyController.resetState();
    TabNavigationService.setTabIndex(0);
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

  void _openChat(UserModel user) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ChatScreen(
              otherUserId: user.id,
              otherUserName: user.username,
            ),
      ),
    );
  }

  void _enterCustomizeMode(UserModel user, {CustomizerPanel initialPanel = CustomizerPanel.none}) {
    setState(() {
      _isCustomizing = true;
      _activePanel = initialPanel;
      _draftGlassHex = user.profileGlassColor;
      _draftStickers = List<ProfileSticker>.from(user.profileStickers);
      _selectedStickerId =
          _draftStickers.isNotEmpty ? _draftStickers.first.id : null;
    });
    if (initialPanel == CustomizerPanel.color) {
      _scrollToShowPostsGlass();
    }
  }

  void _exitCustomizeMode() {
    if (!mounted) return;
    setState(() {
      _isCustomizing = false;
      _activePanel = CustomizerPanel.none;
      _draftGlassHex = null;
      _draftStickers = [];
      _selectedStickerId = null;
    });
  }

  void _scrollToShowPostsGlass() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (maxExtent <= 0) return;
      final target = (maxExtent * 0.85).clamp(0.0, 260.0);
      _scrollController.animateTo(
        target.clamp(0.0, maxExtent),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _handlePanelChanged(CustomizerPanel nextPanel) {
    setState(() {
      _activePanel = nextPanel;
    });
    if (nextPanel == CustomizerPanel.color) {
      _scrollToShowPostsGlass();
    } else if (nextPanel == CustomizerPanel.stickers &&
        _scrollController.hasClients &&
        _scrollController.offset > 60) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _addDraftSticker(ProfileStickerType type, String value) {
    if (_draftStickers.length >= ProfileSticker.maxCount) return;
    final key = '${type.name}:${value.trim()}';
    if (_draftStickers.any((s) => s.uniqueKey == key)) return;

    const defaultSlots = [
      (0.79, 0.22, -0.08),
      (0.20, 0.28, 0.08),
      (0.76, 0.50, -0.04),
    ];

    var chosen = defaultSlots.first;
    double bestMinDist = -1;
    for (final slot in defaultSlots) {
      if (_draftStickers.isEmpty) {
        chosen = slot;
        break;
      }
      double minDist = double.infinity;
      for (final existing in _draftStickers) {
        final dx = existing.x - slot.$1;
        final dy = existing.y - slot.$2;
        final dist = dx * dx + dy * dy;
        if (dist < minDist) minDist = dist;
      }
      if (minDist > bestMinDist) {
        bestMinDist = minDist;
        chosen = slot;
      }
    }

    final newSticker = ProfileSticker(
      id: key,
      type: type,
      value: value.trim(),
      x: chosen.$1,
      y: chosen.$2,
      scale: 1.0,
      rotation: chosen.$3,
    );

    setState(() {
      _draftStickers = [..._draftStickers, newSticker];
      _selectedStickerId = newSticker.id;
    });
  }

  void _removeDraftSticker(String id) {
    setState(() {
      _draftStickers = _draftStickers.where((s) => s.id != id).toList();
      if (_selectedStickerId == id) {
        _selectedStickerId =
            _draftStickers.isNotEmpty ? _draftStickers.first.id : null;
      }
    });
  }

  void _updateDraftStickerPosition(
    String id,
    Offset delta,
    double canvasWidth,
    double canvasHeight,
  ) {
    final safeWidth = math.max(1.0, canvasWidth);
    final safeHeight = math.max(1.0, canvasHeight);
    setState(() {
      _draftStickers =
          _draftStickers.map((sticker) {
            if (sticker.id != id) return sticker;
            return sticker.copyWith(
              x: sticker.x + delta.dx / safeWidth,
              y: sticker.y + delta.dy / safeHeight,
            );
          }).toList();
    });
  }

  void _adjustSelectedSticker({double scaleDelta = 0, double rotationDelta = 0}) {
    final selectedId = _selectedStickerId;
    if (selectedId == null) return;
    setState(() {
      _draftStickers =
          _draftStickers.map((sticker) {
            if (sticker.id != selectedId) return sticker;
            return sticker.copyWith(
              scale: sticker.scale + scaleDelta,
              rotation: sticker.rotation + rotationDelta,
            );
          }).toList();
    });
  }

  void _resetCustomizationDraft() {
    setState(() {
      _draftGlassHex = null;
      _draftStickers = [];
      _selectedStickerId = null;
    });
  }

  bool _hasCustomizationChanges(UserModel user) {
    final colorChanged =
        ProfileGlassPalette.normalizeHex(_draftGlassHex) !=
        ProfileGlassPalette.normalizeHex(user.profileGlassColor);
    final stickersChanged =
        !ProfileSticker.listEquals(_draftStickers, user.profileStickers);
    return colorChanged || stickersChanged;
  }

  Future<void> _saveCustomization(UserModel user) async {
    final profileController = context.read<ProfileController>();
    setState(() => _isSavingCustomization = true);

    final ok = await profileController.updateProfileCustomization(
      userId: user.id,
      glassColorHex: _draftGlassHex,
      stickers: _draftStickers,
    );

    if (!mounted) return;
    setState(() => _isSavingCustomization = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            profileController.error ?? 'Failed to save profile customization',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    _exitCustomizeMode();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile design saved')),
    );
  }

  void _showSettingsSheet(UserModel user) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Customize Profile (Color & Stickers)'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _enterCustomizeMode(user, initialPanel: CustomizerPanel.color);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Change Profile Picture'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await _changeProfilePicture();
              },
            ),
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

  void _showOtherProfileSheet(UserModel user) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text('Message @${user.username}'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openChat(user);
              },
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Refresh Profile'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await _loadProfile();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _supabase.auth.currentUser?.id;
    final isOwnProfile = widget.userId == currentUserId;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Consumer<ProfileController>(
        builder: (context, profileController, _) {
          final loadedUser = profileController.user;
          final isInitialOrUserSwitchLoad =
              profileController.isLoading &&
              (loadedUser == null || loadedUser.id != widget.userId);

          if (isInitialOrUserSwitchLoad) {
            return const LoadingWidget(message: 'Loading profile...');
          }

          if (loadedUser == null) {
            return Center(
              child: Text(
                'User not found',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
              ),
            );
          }

          final user = loadedUser;
          final displayName =
              user.fullName.trim().isNotEmpty ? user.fullName : user.username;
          final initials = getInitials(displayName);
          final photoPosts =
              profileController.userPosts
                  .where((post) => post.primaryImage.trim().isNotEmpty)
                  .toList();
          final bottomInset = MediaQuery.paddingOf(context).bottom;
          final activeGlassHex =
              _isCustomizing ? _draftGlassHex : user.profileGlassColor;
          final activeGlassColor = ProfileGlassPalette.parseHex(activeGlassHex);
          final activeStickers =
              _isCustomizing ? _draftStickers : user.profileStickers;
          final extraBottomPadding = _isCustomizing ? 280.0 : 0.0;

          return LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final viewportHeight = constraints.maxHeight;
              final topSpacerHeight = (viewportHeight * 0.45).clamp(
                200.0,
                430.0,
              );
              final stickerCanvasHeight = math.max(
                viewportHeight,
                topSpacerHeight + 420.0,
              );

              return Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: _scrollOffsetNotifier,
                    builder: (context, scrollOffset, _) {
                      return _ProfileBackdrop(
                        key: ValueKey('profile_bg_${user.id}'),
                        userId: user.id,
                        imageUrl: user.avatarUrl,
                        initials: initials,
                        scrollOffset: scrollOffset,
                        topAreaHeight: topSpacerHeight,
                      );
                    },
                  ),
                  CustomScrollView(
                    controller: _scrollController,
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(height: topSpacerHeight),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _ProfileHeroDetails(
                            displayName: displayName,
                            username: user.username,
                            bio: user.bio,
                            followingCount: profileController.followingCount,
                            followersCount: profileController.followersCount,
                            creationsCount: profileController.postsCount,
                            isOwnProfile: isOwnProfile,
                            isFollowedByMe: profileController.isFollowedByMe,
                            isBusy: profileController.isLoading,
                            onPrimaryPressed: () {
                              if (isOwnProfile) {
                                _openEditProfile();
                                return;
                              }
                              if (currentUserId == null) {
                                return;
                              }
                              profileController.toggleFollow(
                                user.id,
                                currentUserId,
                              );
                            },
                            onSecondaryPressed: () {
                              if (isOwnProfile) {
                                _changeProfilePicture();
                                return;
                              }
                              _openChat(user);
                            },
                            onCustomizePressed:
                                isOwnProfile
                                    ? () => _enterCustomizeMode(
                                      user,
                                      initialPanel: CustomizerPanel.color,
                                    )
                                    : null,
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 18)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            0,
                            12,
                            24 + bottomInset + extraBottomPadding,
                          ),
                          child: _ProfilePostsGlassSection(
                            photoPosts: photoPosts,
                            glassColor: activeGlassColor,
                            onPostTap: (index) {
                              final post = photoPosts[index];
                              if (post.id.isEmpty) return;

                              final postsWithProfile =
                                  photoPosts
                                      .map(
                                        (p) =>
                                            p.profile == null &&
                                                    profileController.user !=
                                                        null
                                                ? p.copyWith(
                                                  profile:
                                                      profileController.user,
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
                                              .updateCommentCount(
                                                postId,
                                                count,
                                              );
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
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (activeStickers.isNotEmpty)
                    Positioned.fill(
                      child: ValueListenableBuilder<double>(
                        valueListenable: _scrollOffsetNotifier,
                        builder: (context, scrollOffset, _) {
                          return ClipRect(
                            child: Stack(
                              children:
                                  activeStickers.map((sticker) {
                                    final widgetSize =
                                        ProfileStickerView.baseSize *
                                            sticker.scale +
                                        (_isCustomizing ? 10.0 : 0.0);
                                    final half = widgetSize / 2;
                                    final left =
                                        (sticker.x * viewportWidth - half)
                                            .clamp(
                                              4.0,
                                              math.max(
                                                4.0,
                                                viewportWidth -
                                                    widgetSize -
                                                    4.0,
                                              ),
                                            )
                                            .toDouble();
                                    final top =
                                        sticker.y * stickerCanvasHeight -
                                        half -
                                        scrollOffset;

                                    final view = ProfileStickerView(
                                      sticker: sticker,
                                      isEditing: _isCustomizing,
                                      isSelected:
                                          _selectedStickerId == sticker.id,
                                      onRemove:
                                          _isCustomizing
                                              ? () => _removeDraftSticker(
                                                sticker.id,
                                              )
                                              : null,
                                    );

                                    return Positioned(
                                      left: left,
                                      top: top,
                                      child:
                                          _isCustomizing
                                              ? GestureDetector(
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTap: () {
                                                  setState(() {
                                                    _selectedStickerId =
                                                        sticker.id;
                                                    _activePanel =
                                                        CustomizerPanel.none;
                                                  });
                                                },
                                                onPanStart: (_) {
                                                  setState(() {
                                                    _selectedStickerId =
                                                        sticker.id;
                                                  });
                                                },
                                                onPanUpdate: (details) {
                                                  _updateDraftStickerPosition(
                                                    sticker.id,
                                                    details.delta,
                                                    viewportWidth,
                                                    stickerCanvasHeight,
                                                  );
                                                },
                                                child: view,
                                              )
                                              : IgnorePointer(child: view),
                                    );
                                  }).toList(),
                            ),
                          );
                        },
                      ),
                    ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _scrollOffsetNotifier,
                      builder: (context, scrollOffset, _) {
                        return _TopFloatingBar(
                          username: user.username,
                          scrollOffset: scrollOffset,
                          showCloseButton: canPop,
                          onClosePressed:
                              canPop
                                  ? () => Navigator.of(context).maybePop()
                                  : null,
                          onMorePressed:
                              isOwnProfile
                                  ? () => _showSettingsSheet(user)
                                  : () => _showOtherProfileSheet(user),
                        );
                      },
                    ),
                  ),
                  if (_isCustomizing && isOwnProfile)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ProfileCustomizerDock(
                        activePanel: _activePanel,
                        selectedGlassHex: _draftGlassHex,
                        stickers: _draftStickers,
                        selectedStickerId: _selectedStickerId,
                        isSaving: _isSavingCustomization,
                        hasChanges: _hasCustomizationChanges(user),
                        onPanelChanged: _handlePanelChanged,
                        onGlassColorChanged: (hex) {
                          setState(() => _draftGlassHex = hex);
                        },
                        onAddSticker: _addDraftSticker,
                        onRemoveSticker: _removeDraftSticker,
                        onSelectSticker: (id) {
                          setState(() => _selectedStickerId = id);
                        },
                        onSelectedStickerScaleDelta:
                            (delta) =>
                                _adjustSelectedSticker(scaleDelta: delta),
                        onSelectedStickerRotationDelta:
                            (delta) =>
                                _adjustSelectedSticker(rotationDelta: delta),
                        onReset: _resetCustomizationDraft,
                        onCancel: _exitCustomizeMode,
                        onSave: () => _saveCustomization(user),
                      ),
                    ),
                  if (profileController.isLoading && !_isSavingCustomization)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 58,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Updating profile...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ProfileBackdrop extends StatelessWidget {
  final String userId;
  final String? imageUrl;
  final String initials;
  final double scrollOffset;
  final double topAreaHeight;

  const _ProfileBackdrop({
    super.key,
    required this.userId,
    required this.imageUrl,
    required this.initials,
    required this.scrollOffset,
    required this.topAreaHeight,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = imageUrl?.trim() ?? '';
    final hasPhoto = avatar.isNotEmpty;
    final scrollProgress = (scrollOffset / 140.0).clamp(0.0, 1.0);
    final scrollBlurSigma = lerpDouble(0.0, 10.0, scrollProgress) ?? 0.0;

    final baseBackground = _ProfileBackgroundMedia(
      userId: userId,
      imageUrl: avatar,
      initials: initials,
      topAreaHeight: topAreaHeight,
      transparentPlaceholder: false,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: ImageFiltered(
            enabled: scrollBlurSigma > 0.05,
            imageFilter: ImageFilter.blur(
              sigmaX: scrollBlurSigma > 0.05 ? scrollBlurSigma : 0.0,
              sigmaY: scrollBlurSigma > 0.05 ? scrollBlurSigma : 0.0,
              tileMode: TileMode.clamp,
            ),
            child: baseBackground,
          ),
        ),
        if (hasPhoto)
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.36, 0.56, 1.0],
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Colors.white,
                    Colors.white,
                  ],
                ).createShader(bounds);
              },
              child: ClipRect(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: 16,
                    sigmaY: 16,
                    tileMode: TileMode.clamp,
                  ),
                  child: _ProfileBackgroundMedia(
                    userId: userId,
                    imageUrl: avatar,
                    initials: initials,
                    topAreaHeight: topAreaHeight,
                    transparentPlaceholder: true,
                  ),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.16, 0.37, 0.53, 0.72, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.24 + 0.16 * scrollProgress),
                  Colors.black.withValues(alpha: 0.02 + 0.16 * scrollProgress),
                  Colors.black.withValues(alpha: 0.04 + 0.18 * scrollProgress),
                  const Color(
                    0xFF0E0E14,
                  ).withValues(alpha: 0.52 + 0.16 * scrollProgress),
                  const Color(
                    0xFF0B0B10,
                  ).withValues(alpha: 0.78 + 0.10 * scrollProgress),
                  const Color(
                    0xFF08080C,
                  ).withValues(alpha: 0.90 + 0.06 * scrollProgress),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileBackgroundMedia extends StatelessWidget {
  final String userId;
  final String imageUrl;
  final String initials;
  final double topAreaHeight;
  final bool transparentPlaceholder;

  const _ProfileBackgroundMedia({
    required this.userId,
    required this.imageUrl,
    required this.initials,
    required this.topAreaHeight,
    required this.transparentPlaceholder,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      if (transparentPlaceholder) {
        return const SizedBox.shrink();
      }
      return _FallbackProfileBackdrop(
        initials: initials,
        topAreaHeight: topAreaHeight,
      );
    }

    return CachedNetworkImage(
      key: ValueKey('cached_bg_$userId'),
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.25),
      useOldImageOnUrlChange: true,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder:
          (_, __) =>
              transparentPlaceholder
                  ? const SizedBox.shrink()
                  : Container(color: AppColors.background),
      errorWidget:
          (_, __, ___) =>
              transparentPlaceholder
                  ? const SizedBox.shrink()
                  : _FallbackProfileBackdrop(
                    initials: initials,
                    topAreaHeight: topAreaHeight,
                  ),
    );
  }
}

class _FallbackProfileBackdrop extends StatelessWidget {
  final String initials;
  final double topAreaHeight;

  const _FallbackProfileBackdrop({
    required this.initials,
    required this.topAreaHeight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF202336), Color(0xFF13131A), AppColors.background],
        ),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: (topAreaHeight * 0.34).clamp(56.0, 180.0)),
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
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

class _TopFloatingBar extends StatelessWidget {
  final String username;
  final double scrollOffset;
  final bool showCloseButton;
  final VoidCallback? onClosePressed;
  final VoidCallback onMorePressed;

  const _TopFloatingBar({
    required this.username,
    required this.scrollOffset,
    required this.showCloseButton,
    required this.onClosePressed,
    required this.onMorePressed,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final titleOpacity = ((scrollOffset - 160.0) / 80.0).clamp(0.0, 1.0);
    final barBgOpacity = ((scrollOffset - 110.0) / 110.0).clamp(0.0, 1.0);

    return Container(
      padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 10),
      decoration: BoxDecoration(
        gradient:
            barBgOpacity > 0.01
                ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.background.withValues(alpha: 0.72 * barBgOpacity),
                    AppColors.background.withValues(alpha: 0.0),
                  ],
                )
                : null,
      ),
      child: Row(
        children: [
          if (showCloseButton)
            _FrostedCircleIconButton(
              icon: Icons.close,
              tooltip: 'Close',
              onTap: onClosePressed,
            )
          else
            const SizedBox(width: 40, height: 40),
          Expanded(
            child: Opacity(
              opacity: titleOpacity,
              child: Text(
                '@$username',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          _FrostedCircleIconButton(
            icon: Icons.more_horiz,
            tooltip: 'Options',
            onTap: onMorePressed,
          ),
        ],
      ),
    );
  }
}

class _FrostedCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  const _FrostedCircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: Colors.white.withValues(alpha: 0.16),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1,
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: size * 0.48),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileHeroDetails extends StatelessWidget {
  final String displayName;
  final String username;
  final String? bio;
  final int followingCount;
  final int followersCount;
  final int creationsCount;
  final bool isOwnProfile;
  final bool isFollowedByMe;
  final bool isBusy;
  final VoidCallback onPrimaryPressed;
  final VoidCallback onSecondaryPressed;
  final VoidCallback? onCustomizePressed;

  const _ProfileHeroDetails({
    required this.displayName,
    required this.username,
    required this.bio,
    required this.followingCount,
    required this.followersCount,
    required this.creationsCount,
    required this.isOwnProfile,
    required this.isFollowedByMe,
    required this.isBusy,
    required this.onPrimaryPressed,
    required this.onSecondaryPressed,
    this.onCustomizePressed,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedBio = (bio ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          displayName,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 33,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '@$username',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _PrimaryProfilePillButton(
                label:
                    isOwnProfile
                        ? 'Edit Profile'
                        : (isFollowedByMe ? 'Following' : 'Follow'),
                filledWhite: isOwnProfile || !isFollowedByMe,
                onTap: isBusy ? null : onPrimaryPressed,
              ),
            ),
            const SizedBox(width: 12),
            _FrostedCircleIconButton(
              icon:
                  isOwnProfile
                      ? Icons.photo_camera_outlined
                      : Icons.forum_rounded,
              tooltip: isOwnProfile ? 'Change Profile Picture' : 'Message',
              size: 50,
              onTap: isBusy ? null : onSecondaryPressed,
            ),
            if (isOwnProfile && onCustomizePressed != null) ...[
              const SizedBox(width: 10),
              _FrostedCircleIconButton(
                icon: Icons.palette_outlined,
                tooltip: 'Customize Profile',
                size: 50,
                onTap: isBusy ? null : onCustomizePressed,
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: _StatColumn(label: 'Following', value: followingCount),
            ),
            Expanded(
              child: _StatColumn(label: 'Followers', value: followersCount),
            ),
            Expanded(
              child: _StatColumn(label: 'Creations', value: creationsCount),
            ),
          ],
        ),
        if (trimmedBio.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1,
              ),
            ),
            child: Text(
              trimmedBio,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 13.5,
                height: 1.38,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PrimaryProfilePillButton extends StatelessWidget {
  final String label;
  final bool filledWhite;
  final VoidCallback? onTap;

  const _PrimaryProfilePillButton({
    required this.label,
    required this.filledWhite,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(999);

    return ClipRRect(
      borderRadius: borderRadius,
      child: Material(
        color:
            filledWhite
                ? Colors.white
                : Colors.white.withValues(alpha: 0.16),
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              border:
                  filledWhite
                      ? null
                      : Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                        width: 1,
                      ),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: filledWhite ? const Color(0xFF0A0A0F) : Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfilePostsGlassSection extends StatelessWidget {
  final List<PostModel> photoPosts;
  final Color? glassColor;
  final ValueChanged<int> onPostTap;

  const _ProfilePostsGlassSection({
    required this.photoPosts,
    required this.glassColor,
    required this.onPostTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = glassColor;
    final borderColor =
        tint == null
            ? Colors.white.withValues(alpha: 0.14)
            : Color.lerp(tint, Colors.white, 0.36)!.withValues(alpha: 0.50);
    final gradientColors =
        tint == null
            ? [
              const Color(0xFF1A1A26).withValues(alpha: 0.44),
              const Color(0xFF0E0E14).withValues(alpha: 0.62),
            ]
            : [
              Color.lerp(tint, Colors.white, 0.08)!.withValues(alpha: 0.42),
              tint.withValues(alpha: 0.28),
              Color.lerp(
                tint,
                const Color(0xFF0A0A0F),
                0.42,
              )!.withValues(alpha: 0.58),
            ];
    final pillColor =
        tint == null
            ? Colors.white.withValues(alpha: 0.10)
            : tint.withValues(alpha: 0.32);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow:
            tint == null
                ? null
                : [
                  BoxShadow(
                    color: tint.withValues(alpha: 0.24),
                    blurRadius: 28,
                    offset: const Offset(0, 6),
                  ),
                ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
              border: Border.all(color: borderColor, width: 1.25),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.grid_view_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'Posts',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: pillColor,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Text(
                          '${photoPosts.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (photoPosts.isNotEmpty)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: photoPosts.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.94,
                        ),
                    itemBuilder: (context, index) {
                      final post = photoPosts[index];
                      final imageUrl = post.primaryImage;

                      return GestureDetector(
                        onTap: () => onPostTap(index),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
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
                                  right: 8,
                                  top: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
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
                    },
                  )
                else
                  SizedBox(
                    height: 150,
                    child: Center(
                      child: Text(
                        'No photo posts yet',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final int value;

  const _StatColumn({required this.label, required this.value});

  String _formatCount(int count) {
    if (count >= 1000000) {
      final millions = count / 1000000;
      return '${millions.toStringAsFixed(millions >= 10 || count % 1000000 == 0 ? 0 : 1)}M';
    }
    if (count >= 1000) {
      final thousands = count / 1000;
      return '${thousands.toStringAsFixed(thousands >= 10 || count % 1000 == 0 ? 0 : 1)}K';
    }
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _formatCount(value),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.68),
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
