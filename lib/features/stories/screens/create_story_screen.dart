import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/story_controller.dart';

class CreateStoryScreen extends StatefulWidget {
  final List<XFile> initialImages;

  const CreateStoryScreen({super.key, this.initialImages = const []});

  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _PickedStoryPhoto {
  final XFile file;
  Uint8List? bytes;

  _PickedStoryPhoto(this.file);
}

class _CreateStoryScreenState extends State<CreateStoryScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final List<_PickedStoryPhoto> _selectedPhotos;
  int _previewIndex = 0;

  @override
  void initState() {
    super.initState();
    _selectedPhotos =
        widget.initialImages.take(10).map((f) => _PickedStoryPhoto(f)).toList();
    if (_selectedPhotos.isNotEmpty) {
      _preloadBytes(_selectedPhotos);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickImages());
    }
  }

  Future<void> _preloadBytes(List<_PickedStoryPhoto> photos) async {
    for (final photo in photos) {
      if (photo.bytes != null) {
        continue;
      }
      try {
        final bytes = await photo.file.readAsBytes();
        if (!mounted || !_selectedPhotos.contains(photo)) {
          continue;
        }
        setState(() {
          photo.bytes = bytes;
        });
      } catch (_) {
        // Keep trying remaining selected images.
      }
    }
  }

  Future<void> _pickImages() async {
    final remaining = 10 - _selectedPhotos.length;
    if (remaining <= 0) {
      return;
    }

    final picked = await _imagePicker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) {
      return;
    }

    final existingPaths =
        _selectedPhotos
            .map((p) => p.file.path)
            .where((path) => path.isNotEmpty)
            .toSet();
    final newPhotos =
        picked
            .where((x) => x.path.isEmpty || !existingPaths.contains(x.path))
            .take(remaining)
            .map((x) => _PickedStoryPhoto(x))
            .toList();
    if (newPhotos.isEmpty) {
      return;
    }

    setState(() {
      _selectedPhotos.addAll(newPhotos);
    });
    await _preloadBytes(newPhotos);
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _selectedPhotos.length) {
      return;
    }
    setState(() {
      _selectedPhotos.removeAt(index);
      if (_selectedPhotos.isEmpty) {
        _previewIndex = 0;
      } else if (_previewIndex >= _selectedPhotos.length) {
        _previewIndex = _selectedPhotos.length - 1;
      }
    });
  }

  Future<void> _shareStory() async {
    final user = context.read<AuthController>().currentUser;
    if (user == null || _selectedPhotos.isEmpty) {
      return;
    }

    final storyController = context.read<StoryController>();
    final imageBytesList = <Uint8List>[];
    for (final entry in _selectedPhotos) {
      final bytes = entry.bytes ?? await entry.file.readAsBytes();
      entry.bytes = bytes;
      imageBytesList.add(bytes);
    }

    final uploaded = await storyController.uploadStoryImages(
      userId: user.id,
      imageBytesList: imageBytesList,
    );

    if (!mounted) {
      return;
    }

    if (uploaded) {
      Navigator.of(context).pop(true);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(storyController.error ?? 'Failed to upload story'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activePhoto =
        _selectedPhotos.isNotEmpty
            ? _selectedPhotos[_previewIndex.clamp(0, _selectedPhotos.length - 1)]
            : null;

    return Consumer<StoryController>(
      builder: (context, storyController, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            title: Text('Add Story', style: AppTextStyles.heading3),
            actions: [
              TextButton(
                onPressed:
                    storyController.isUploading || _selectedPhotos.isEmpty
                        ? null
                        : _shareStory,
                child: Text(
                  'Share Story',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 16,
                        color: AppColors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Image-only story • Visible for 24 hours',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child:
                      activePhoto == null
                          ? InkWell(
                            onTap: _pickImages,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 44,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Select image(s) for your story',
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          )
                          : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              color: Colors.black,
                              child: _StoryPreviewImage(photo: activePhoto),
                            ),
                          ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '${_selectedPhotos.length}/10 images',
                      style: AppTextStyles.bodySmall,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed:
                          storyController.isUploading ||
                                  _selectedPhotos.length >= 10
                              ? null
                              : _pickImages,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 18,
                      ),
                      label: const Text('Add images'),
                    ),
                  ],
                ),
                if (_selectedPhotos.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 70,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _selectedPhotos.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final photo = _selectedPhotos[index];
                        return Stack(
                          children: [
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _previewIndex = index;
                                });
                              },
                              child: Container(
                                width: 70,
                                height: 70,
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
                                  child: _StoryPreviewImage(
                                    photo: photo,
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
                                    color: Colors.black.withValues(alpha: 0.65),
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
                ],
                if (storyController.isUploading) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(minHeight: 2),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StoryPreviewImage extends StatelessWidget {
  final _PickedStoryPhoto photo;
  final BoxFit fit;

  const _StoryPreviewImage({required this.photo, this.fit = BoxFit.contain});

  @override
  Widget build(BuildContext context) {
    final bytes = photo.bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
      );
    }

    if (kIsWeb && photo.file.path.isNotEmpty) {
      return Image.network(
        photo.file.path,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
      );
    }

    return Container(
      color: AppColors.surface,
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
