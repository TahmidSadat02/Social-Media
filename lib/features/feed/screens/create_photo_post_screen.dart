import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/feed_controller.dart';

enum _CropAspectOption {
  original('Actual', null),
  square('1:1', 1.0),
  portrait('4:5', 4 / 5),
  landscape('16:9', 16 / 9);

  final String label;
  final double? aspectRatio;

  const _CropAspectOption(this.label, this.aspectRatio);
}

class CreatePhotoPostScreen extends StatefulWidget {
  final List<XFile> images;
  final List<String> imagePaths;

  const CreatePhotoPostScreen({
    super.key,
    this.images = const [],
    this.imagePaths = const [],
  });

  @override
  State<CreatePhotoPostScreen> createState() => _CreatePhotoPostScreenState();
}

class _PickedPhoto {
  final XFile file;
  final TransformationController transformController =
      TransformationController();
  Uint8List? bytes;
  ui.Image? decodedImage;
  _CropAspectOption aspectOption = _CropAspectOption.original;
  double zoom = 1.0;
  bool hasCustomTransform = false;
  Size? lastFrameSize;

  _PickedPhoto(this.file);

  bool get needsCropExport =>
      aspectOption != _CropAspectOption.original || hasCustomTransform;

  void dispose() {
    transformController.dispose();
    decodedImage?.dispose();
    decodedImage = null;
  }
}

class _CreatePhotoPostScreenState extends State<CreatePhotoPostScreen> {
  static const double _minZoom = 0.5;
  static const double _maxZoom = 4.0;

  late final TextEditingController _captionController;
  final ImagePicker _imagePicker = ImagePicker();
  late final List<_PickedPhoto> _selectedPhotos;
  int _previewIndex = 0;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController();
    final initialFiles =
        widget.images.isNotEmpty
            ? widget.images.take(10)
            : widget.imagePaths.take(10).map((path) => XFile(path));
    _selectedPhotos = initialFiles.map((file) => _PickedPhoto(file)).toList();
    _preloadPhotos(_selectedPhotos);
  }

  Future<void> _preloadPhotos(List<_PickedPhoto> photos) async {
    for (final photo in photos) {
      if (photo.bytes != null && photo.decodedImage != null) {
        continue;
      }
      try {
        final bytes = photo.bytes ?? await photo.file.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();

        if (!mounted || !_selectedPhotos.contains(photo)) {
          frame.image.dispose();
          continue;
        }
        setState(() {
          photo.bytes = bytes;
          photo.decodedImage?.dispose();
          photo.decodedImage = frame.image;
        });
      } catch (_) {
        // Keep trying remaining photos if one fails to decode.
      }
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    for (final photo in _selectedPhotos) {
      photo.dispose();
    }
    super.dispose();
  }

  void _syncTransformState(_PickedPhoto photo) {
    final matrix = photo.transformController.value;
    final currentScale = matrix.getMaxScaleOnAxis().clamp(_minZoom, _maxZoom);
    final translation = matrix.getTranslation();
    final moved = translation.x.abs() > 0.5 || translation.y.abs() > 0.5;
    final scaled = (currentScale - 1.0).abs() > 0.01;
    final changed = moved || scaled;

    if ((photo.zoom - currentScale).abs() > 0.005 ||
        photo.hasCustomTransform != changed) {
      setState(() {
        photo.zoom = currentScale;
        photo.hasCustomTransform = changed;
      });
    }
  }

  void _setZoom(_PickedPhoto photo, double targetZoom) {
    final nextZoom = targetZoom.clamp(_minZoom, _maxZoom);
    final frameSize = photo.lastFrameSize;
    if (frameSize == null || frameSize.isEmpty) {
      setState(() {
        photo.zoom = nextZoom;
        photo.hasCustomTransform = (nextZoom - 1.0).abs() > 0.01;
      });
      return;
    }

    final current = photo.transformController.value;
    final currentScale = current.getMaxScaleOnAxis();
    final safeCurrentScale = currentScale <= 0 ? 1.0 : currentScale;
    final ratio = nextZoom / safeCurrentScale;
    final currentTranslation = current.getTranslation();
    final cx = frameSize.width / 2;
    final cy = frameSize.height / 2;
    final newTx = cx - ratio * (cx - currentTranslation.x);
    final newTy = cy - ratio * (cy - currentTranslation.y);

    final updated =
        Matrix4.translationValues(newTx, newTy, 0)
          ..scale(nextZoom, nextZoom, 1.0);
    photo.transformController.value = updated;
    _syncTransformState(photo);
  }

  void _resetPhotoTransform(_PickedPhoto photo, {_CropAspectOption? aspect}) {
    setState(() {
      if (aspect != null) {
        photo.aspectOption = aspect;
      }
      photo.transformController.value = Matrix4.identity();
      photo.zoom = 1.0;
      photo.hasCustomTransform = false;
    });
  }

  Future<void> _pickMoreImages() async {
    final remainingSlots = 10 - _selectedPhotos.length;
    if (remainingSlots <= 0) {
      return;
    }

    final picked = await _imagePicker.pickMultiImage(imageQuality: 80);
    if (picked.isEmpty) {
      return;
    }

    final existingPaths =
        _selectedPhotos
            .map((entry) => entry.file.path)
            .where((path) => path.isNotEmpty)
            .toSet();
    final newPhotos =
        picked
            .where((x) => x.path.isEmpty || !existingPaths.contains(x.path))
            .take(remainingSlots)
            .map((x) => _PickedPhoto(x))
            .toList();
    if (newPhotos.isEmpty) {
      return;
    }

    setState(() {
      _selectedPhotos.addAll(newPhotos);
    });
    await _preloadPhotos(newPhotos);
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _selectedPhotos.length) {
      return;
    }

    setState(() {
      final removed = _selectedPhotos.removeAt(index);
      removed.dispose();
      if (_selectedPhotos.isEmpty) {
        _previewIndex = 0;
      } else if (_previewIndex >= _selectedPhotos.length) {
        _previewIndex = _selectedPhotos.length - 1;
      }
    });
  }

  Future<Uint8List> _exportPhotoBytes(_PickedPhoto photo) async {
    final originalBytes = photo.bytes ?? await photo.file.readAsBytes();
    photo.bytes = originalBytes;

    // Upload the untouched original image bytes when keeping actual size.
    if (!photo.needsCropExport) {
      return originalBytes;
    }

    var srcImage = photo.decodedImage;
    var ownsDecodedImage = false;
    if (srcImage == null) {
      final codec = await ui.instantiateImageCodec(originalBytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      srcImage = frame.image;
      ownsDecodedImage = true;
    }

    try {
      final srcWidth = srcImage.width.toDouble();
      final srcHeight = srcImage.height.toDouble();
      final frameSize = photo.lastFrameSize;
      final frameAspect =
          frameSize != null && !frameSize.isEmpty
              ? frameSize.width / frameSize.height
              : (photo.aspectOption.aspectRatio ?? (srcWidth / srcHeight));
      final frameW =
          frameSize != null && !frameSize.isEmpty ? frameSize.width : 360.0;
      final frameH =
          frameSize != null && !frameSize.isEmpty
              ? frameSize.height
              : (frameW / frameAspect);

      final maxSide = math.max(srcImage.width, srcImage.height).clamp(720, 1440);
      final int outW;
      final int outH;
      if (frameAspect >= 1.0) {
        outW = maxSide;
        outH = math.max(1, (maxSide / frameAspect).round());
      } else {
        outH = maxSide;
        outW = math.max(1, (maxSide * frameAspect).round());
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        Paint()..color = AppColors.background,
      );

      final scaleToOutput = outW / frameW;
      canvas.save();
      canvas.scale(scaleToOutput, scaleToOutput);
      canvas.transform(photo.transformController.value.storage);

      final fitted = applyBoxFit(
        BoxFit.contain,
        Size(srcWidth, srcHeight),
        Size(frameW, frameH),
      );
      final destRect = Alignment.center.inscribe(
        fitted.destination,
        Offset.zero & Size(frameW, frameH),
      );
      final srcRect = Rect.fromLTWH(0, 0, srcWidth, srcHeight);
      canvas.drawImageRect(
        srcImage,
        srcRect,
        destRect,
        Paint()..filterQuality = FilterQuality.high,
      );
      canvas.restore();

      final rendered = await recorder.endRecording().toImage(outW, outH);
      try {
        final byteData = await rendered.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (byteData != null) {
          return byteData.buffer.asUint8List();
        }
      } finally {
        rendered.dispose();
      }

      return originalBytes;
    } finally {
      if (ownsDecodedImage) {
        srcImage.dispose();
      }
    }
  }

  Future<void> _handleShare() async {
    final authController = context.read<AuthController>();
    final feedController = context.read<FeedController>();

    final user = authController.currentUser;
    if (user == null || _selectedPhotos.isEmpty) {
      return;
    }

    final imageBytesList = <Uint8List>[];
    for (final entry in _selectedPhotos) {
      imageBytesList.add(await _exportPhotoBytes(entry));
    }

    if (!mounted) {
      return;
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
    final activePhoto =
        _selectedPhotos.isNotEmpty
            ? _selectedPhotos[_previewIndex.clamp(0, _selectedPhotos.length - 1)]
            : null;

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
                    feedController.isComposing || _selectedPhotos.isEmpty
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
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isCompactHeight = constraints.maxHeight < 620;
              final thumbSize = isCompactHeight ? 60.0 : 72.0;

              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child:
                          activePhoto == null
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
                              : _InteractivePhotoCropper(
                                photo: activePhoto,
                                minZoom: _minZoom,
                                maxZoom: _maxZoom,
                                onInteraction:
                                    () => _syncTransformState(activePhoto),
                              ),
                    ),
                    if (activePhoto != null) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 32,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final option in _CropAspectOption.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _AspectChip(
                                  label: option.label,
                                  selected: activePhoto.aspectOption == option,
                                  onTap:
                                      () => _resetPhotoTransform(
                                        activePhoto,
                                        aspect: option,
                                      ),
                                ),
                              ),
                            if (activePhoto.needsCropExport)
                              _AspectChip(
                                label: 'Reset',
                                selected: false,
                                icon: Icons.refresh,
                                onTap:
                                    () => _resetPhotoTransform(
                                      activePhoto,
                                      aspect: _CropAspectOption.original,
                                    ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 34,
                        child: Row(
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: 'Zoom out',
                              onPressed:
                                  () => _setZoom(
                                    activePhoto,
                                    activePhoto.zoom - 0.2,
                                  ),
                              icon: const Icon(
                                Icons.zoom_out,
                                size: 20,
                                color: AppColors.muted,
                              ),
                            ),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 7,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 14,
                                  ),
                                  activeTrackColor: AppColors.accent,
                                  inactiveTrackColor: AppColors.surface,
                                  thumbColor: AppColors.accent,
                                ),
                                child: Slider(
                                  value: activePhoto.zoom.clamp(
                                    _minZoom,
                                    _maxZoom,
                                  ),
                                  min: _minZoom,
                                  max: _maxZoom,
                                  onChanged:
                                      (value) => _setZoom(activePhoto, value),
                                ),
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: 'Zoom in',
                              onPressed:
                                  () => _setZoom(
                                    activePhoto,
                                    activePhoto.zoom + 0.2,
                                  ),
                              icon: const Icon(
                                Icons.zoom_in,
                                size: 20,
                                color: AppColors.muted,
                              ),
                            ),
                            SizedBox(
                              width: 40,
                              child: Text(
                                '${activePhoto.zoom.toStringAsFixed(1)}x',
                                textAlign: TextAlign.right,
                                style: AppTextStyles.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _captionController,
                      maxLines: 1,
                      style: AppTextStyles.bodyMedium,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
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
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '${_selectedPhotos.length}/10 • Drag or zoom to resize',
                          style: AppTextStyles.bodySmall,
                        ),
                        const Spacer(),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed:
                              _selectedPhotos.length >= 10
                                  ? null
                                  : _pickMoreImages,
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 18,
                          ),
                          label: const Text('Add images'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: thumbSize,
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
                                  width: thumbSize,
                                  height: thumbSize,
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
                                    child: _PickedPhotoThumbnail(photo: photo),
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
                                      color: Colors.black.withValues(
                                        alpha: 0.6,
                                      ),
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
                    if (feedController.isComposing) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _InteractivePhotoCropper extends StatelessWidget {
  final _PickedPhoto photo;
  final double minZoom;
  final double maxZoom;
  final VoidCallback onInteraction;

  const _InteractivePhotoCropper({
    required this.photo,
    required this.minZoom,
    required this.maxZoom,
    required this.onInteraction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final maxHeight = constraints.maxHeight;
          final decoded = photo.decodedImage;
          final targetAspect =
              photo.aspectOption.aspectRatio ??
              (decoded != null && decoded.height > 0
                  ? decoded.width / decoded.height
                  : (maxWidth / maxHeight));

          double frameWidth = maxWidth;
          double frameHeight = frameWidth / targetAspect;
          if (frameHeight > maxHeight) {
            frameHeight = maxHeight;
            frameWidth = frameHeight * targetAspect;
          }

          photo.lastFrameSize = Size(frameWidth, frameHeight);

          return Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: frameWidth,
                height: frameHeight,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRect(
                  child: InteractiveViewer(
                    key: ValueKey(
                      'cropper_${photo.file.path}_${photo.aspectOption.name}',
                    ),
                    transformationController: photo.transformController,
                    minScale: minZoom,
                    maxScale: maxZoom,
                    panEnabled: true,
                    scaleEnabled: true,
                    boundaryMargin: EdgeInsets.symmetric(
                      horizontal: frameWidth * 0.45,
                      vertical: frameHeight * 0.45,
                    ),
                    onInteractionUpdate: (_) => onInteraction(),
                    onInteractionEnd: (_) => onInteraction(),
                    child: SizedBox(
                      width: frameWidth,
                      height: frameHeight,
                      child: _PhotoBytesImage(photo: photo),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AspectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  const _AspectChip({
    required this.label,
    required this.selected,
    this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color:
                selected
                    ? AppColors.accent
                    : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? AppColors.background : AppColors.text,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.background : AppColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickedPhotoThumbnail extends StatelessWidget {
  final _PickedPhoto photo;

  const _PickedPhotoThumbnail({required this.photo});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: double.infinity,
      child: _PhotoBytesImage(photo: photo, fit: BoxFit.cover),
    );
  }
}

class _PhotoBytesImage extends StatelessWidget {
  final _PickedPhoto photo;
  final BoxFit fit;

  const _PhotoBytesImage({required this.photo, this.fit = BoxFit.contain});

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
