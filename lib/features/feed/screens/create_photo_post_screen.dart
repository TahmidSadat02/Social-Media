import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/feed_controller.dart';

class CreatePhotoPostScreen extends StatefulWidget {
  final List<String> imagePaths;

  const CreatePhotoPostScreen({super.key, required this.imagePaths});

  @override
  State<CreatePhotoPostScreen> createState() => _CreatePhotoPostScreenState();
}

class _CreatePhotoPostScreenState extends State<CreatePhotoPostScreen> {
  late final TextEditingController _captionController;
  final ImagePicker _imagePicker = ImagePicker();
  late final List<String> _selectedImagePaths;
  late final PageController _previewPageController;
  int _previewIndex = 0;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController();
    _selectedImagePaths = widget.imagePaths.take(10).toList();
    _previewPageController = PageController();
  }

  @override
  void dispose() {
    _captionController.dispose();
    _previewPageController.dispose();
    super.dispose();
  }

  Future<void> _pickMoreImages() async {
    final remainingSlots = 10 - _selectedImagePaths.length;
    if (remainingSlots <= 0) {
      return;
    }

    final picked = await _imagePicker.pickMultiImage(imageQuality: 80);
    if (picked.isEmpty) {
      return;
    }

    final existing = _selectedImagePaths.toSet();
    final newPaths = picked
        .map((x) => x.path)
        .where((p) => !existing.contains(p));
    setState(() {
      _selectedImagePaths.addAll(newPaths.take(remainingSlots));
    });
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _selectedImagePaths.length) {
      return;
    }

    setState(() {
      _selectedImagePaths.removeAt(index);
      if (_selectedImagePaths.isEmpty) {
        _previewIndex = 0;
      } else if (_previewIndex >= _selectedImagePaths.length) {
        _previewIndex = _selectedImagePaths.length - 1;
      }
    });

    if (_selectedImagePaths.isNotEmpty) {
      _previewPageController.jumpToPage(_previewIndex);
    }
  }

  Future<void> _handleShare() async {
    final authController = context.read<AuthController>();
    final feedController = context.read<FeedController>();

    final user = authController.currentUser;
    if (user == null) {
      return;
    }

    if (_selectedImagePaths.isEmpty) {
      return;
    }

    final imageBytesList = <Uint8List>[];
    for (final path in _selectedImagePaths) {
      imageBytesList.add(await File(path).readAsBytes());
    }

    final createdPost = await feedController.createPhotoPost(
      userId: user.id,
      imageBytesList: imageBytesList,
      caption: _captionController.text.trim(),
    );

    if (!mounted) {
      return;
    }

    if (createdPost != null) {
      context.read<ProfileController>().addPostLocally(createdPost);
      Navigator.of(context).pop(true);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(feedController.error ?? 'Failed to share post')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FeedController>(
      builder: (context, feedController, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            title: Text('New Post', style: AppTextStyles.heading3),
            actions: [
              TextButton(
                onPressed:
                    feedController.isComposing || _selectedImagePaths.isEmpty
                        ? null
                        : _handleShare,
                child: Text(
                  'Share',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child:
                      _selectedImagePaths.isEmpty
                          ? Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Select up to 10 images',
                              style: AppTextStyles.bodyMedium,
                            ),
                          )
                          : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: PageView.builder(
                              controller: _previewPageController,
                              itemCount: _selectedImagePaths.length,
                              onPageChanged: (index) {
                                setState(() {
                                  _previewIndex = index;
                                });
                              },
                              itemBuilder: (context, index) {
                                return Image.file(
                                  File(_selectedImagePaths[index]),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                );
                              },
                            ),
                          ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _captionController,
                  maxLines: 1,
                  style: AppTextStyles.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Add a caption (optional)',
                    hintStyle: AppTextStyles.bodySmall,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.muted),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.muted),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.accent),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${_selectedImagePaths.length}/10',
                      style: AppTextStyles.bodySmall,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed:
                          _selectedImagePaths.length >= 10
                              ? null
                              : _pickMoreImages,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Add images'),
                    ),
                  ],
                ),
                SizedBox(
                  height: 80,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedImagePaths.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final path = _selectedImagePaths[index];
                      return Stack(
                        children: [
                          GestureDetector(
                            onTap: () {
                              _previewPageController.animateToPage(
                                index,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                              );
                            },
                            child: Container(
                              width: 80,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      _previewIndex == index
                                          ? AppColors.accent
                                          : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.file(
                                  File(path),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 2,
                            top: 2,
                            child: GestureDetector(
                              onTap: () => _removeImageAt(index),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                padding: const EdgeInsets.all(2),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (feedController.isComposing)
                  const LinearProgressIndicator(minHeight: 2),
              ],
            ),
          ),
        );
      },
    );
  }
}
