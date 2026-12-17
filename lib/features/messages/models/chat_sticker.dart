import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

class ChatSticker {
  final String id;
  final String label;
  final String emoji;
  final List<Color> gradientColors;
  final Color textColor;

  const ChatSticker({
    required this.id,
    required this.label,
    required this.emoji,
    required this.gradientColors,
    this.textColor = AppColors.text,
  });
}

class ChatStickers {
  static const List<ChatSticker> all = [
    ChatSticker(
      id: 'hype',
      label: 'HYPE',
      emoji: '⚡',
      gradientColors: [Color(0xFF2B330E), Color(0xFF171B09)],
      textColor: AppColors.accent,
    ),
    ChatSticker(
      id: 'fire',
      label: 'FIRE',
      emoji: '🔥',
      gradientColors: [Color(0xFF3E1810), Color(0xFF1E0D0A)],
      textColor: Color(0xFFFF8A5B),
    ),
    ChatSticker(
      id: 'love',
      label: 'LOVE',
      emoji: '😍',
      gradientColors: [Color(0xFF3B1226), Color(0xFF1D0B16)],
      textColor: Color(0xFFFF7AA2),
    ),
    ChatSticker(
      id: 'lol',
      label: 'LOL',
      emoji: '😂',
      gradientColors: [Color(0xFF352C0F), Color(0xFF1B170A)],
      textColor: Color(0xFFFFD166),
    ),
    ChatSticker(
      id: 'gg',
      label: 'GG',
      emoji: '🎮',
      gradientColors: [Color(0xFF132C38), Color(0xFF0C1821)],
      textColor: Color(0xFF56CFE1),
    ),
    ChatSticker(
      id: 'cool',
      label: 'COOL',
      emoji: '😎',
      gradientColors: [Color(0xFF172840), Color(0xFF0D1524)],
      textColor: Color(0xFF72EFDD),
    ),
    ChatSticker(
      id: 'hundred',
      label: '100%',
      emoji: '💯',
      gradientColors: [Color(0xFF3D131C), Color(0xFF1E0B10)],
      textColor: Color(0xFFFF6B6B),
    ),
    ChatSticker(
      id: 'party',
      label: 'PARTY',
      emoji: '🥳',
      gradientColors: [Color(0xFF281942), Color(0xFF150E24)],
      textColor: Color(0xFFC77DFF),
    ),
    ChatSticker(
      id: 'vibe',
      label: 'VIBE',
      emoji: '✨',
      gradientColors: [Color(0xFF1B3324), Color(0xFF0E1B14)],
      textColor: Color(0xFF80ED99),
    ),
    ChatSticker(
      id: 'omg',
      label: 'OMG',
      emoji: '🤯',
      gradientColors: [Color(0xFF3B2110), Color(0xFF1D1109)],
      textColor: Color(0xFFFFB703),
    ),
    ChatSticker(
      id: 'heart',
      label: 'XOXO',
      emoji: '💖',
      gradientColors: [Color(0xFF3C142B), Color(0xFF1F0B17)],
      textColor: Color(0xFFFF85A1),
    ),
    ChatSticker(
      id: 'clap',
      label: 'BRAVO',
      emoji: '👏',
      gradientColors: [Color(0xFF1D2E2E), Color(0xFF10191A)],
      textColor: Color(0xFF64DFDF),
    ),
  ];

  static ChatSticker? byId(String? id) {
    if (id == null) return null;
    for (final sticker in all) {
      if (sticker.id == id) return sticker;
    }
    return null;
  }
}

class ChatStickerBadge extends StatelessWidget {
  final ChatSticker? sticker;
  final String? fallbackLabel;
  final double size;

  const ChatStickerBadge({
    super.key,
    required this.sticker,
    this.fallbackLabel,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = sticker;
    final colors =
        resolved?.gradientColors ??
        const [Color(0xFF1E1E2A), Color(0xFF13131A)];
    final textColor = resolved?.textColor ?? AppColors.accent;
    final emoji = resolved?.emoji ?? '✨';
    final label = resolved?.label ?? (fallbackLabel ?? 'STICKER');

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: textColor.withValues(alpha: 0.45), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: textColor.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            emoji,
            style: TextStyle(fontSize: size * 0.42, height: 1.05),
          ),
          SizedBox(height: size * 0.06),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: size * 0.1,
              vertical: size * 0.03,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: size * 0.125,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
