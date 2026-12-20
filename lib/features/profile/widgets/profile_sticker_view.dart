import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../messages/models/chat_sticker.dart';
import '../models/profile_customization.dart';

class ProfileStickerView extends StatelessWidget {
  static const double baseSize = 78.0;

  final ProfileSticker sticker;
  final bool isEditing;
  final bool isSelected;
  final VoidCallback? onRemove;

  const ProfileStickerView({
    super.key,
    required this.sticker,
    this.isEditing = false,
    this.isSelected = false,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final size = baseSize * sticker.scale;

    final Widget artwork =
        sticker.type == ProfileStickerType.sticker
            ? ChatStickerBadge(
              sticker: ChatStickers.byId(sticker.value),
              fallbackLabel: sticker.value.toUpperCase(),
              size: size,
            )
            : _EmojiStickerBadge(emoji: sticker.value, size: size);

    final rotated = Transform.rotate(angle: sticker.rotation, child: artwork);

    if (!isEditing) {
      return rotated;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color:
                  isSelected
                      ? AppColors.accent
                      : Colors.white.withValues(alpha: 0.45),
              width: isSelected ? 2 : 1.2,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.28),
                        blurRadius: 16,
                      ),
                    ]
                    : null,
          ),
          child: rotated,
        ),
        if (onRemove != null)
          Positioned(
            top: -8,
            right: -8,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmojiStickerBadge extends StatelessWidget {
  final String emoji;
  final double size;

  const _EmojiStickerBadge({required this.emoji, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: Text(
          emoji,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: size * 0.56, height: 1.05),
        ),
      ),
    );
  }
}
