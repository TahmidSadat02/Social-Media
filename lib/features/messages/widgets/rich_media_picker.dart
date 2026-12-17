import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../models/chat_sticker.dart';

class _EmojiCategory {
  final String label;
  final String icon;
  final List<String> emojis;

  const _EmojiCategory({
    required this.label,
    required this.icon,
    required this.emojis,
  });
}

class RichMediaPicker extends StatefulWidget {
  final ValueChanged<String> onEmojiSelected;
  final ValueChanged<ChatSticker> onStickerSelected;
  final VoidCallback onBackspace;

  const RichMediaPicker({
    super.key,
    required this.onEmojiSelected,
    required this.onStickerSelected,
    required this.onBackspace,
  });

  @override
  State<RichMediaPicker> createState() => _RichMediaPickerState();
}

class _RichMediaPickerState extends State<RichMediaPicker>
    with SingleTickerProviderStateMixin {
  static const List<_EmojiCategory> _categories = [
    _EmojiCategory(
      label: 'Smileys',
      icon: '😀',
      emojis: [
        '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂',
        '🙂', '😉', '😊', '😇', '🥰', '😍', '🤩', '😘',
        '😋', '😛', '😜', '🤪', '😎', '🥳', '😏', '😌',
        '😴', '🤔', '🤨', '😮', '😲', '😳', '🥺', '😭',
        '😤', '😡', '🤯', '🫠',
      ],
    ),
    _EmojiCategory(
      label: 'Gestures',
      icon: '👍',
      emojis: [
        '👋', '🤚', '🖐️', '✌️', '🤞', '🤟', '🤘', '🤙',
        '👌', '🤌', '👍', '👎', '👏', '🙌', '🫶', '🤝',
        '🙏', '💪', '✍️', '👀',
      ],
    ),
    _EmojiCategory(
      label: 'Hearts',
      icon: '❤️',
      emojis: [
        '❤️', '🧡', '💛', '💚', '🩵', '💙', '💜', '🖤',
        '🤍', '💖', '💗', '💓', '💞', '💕', '💘', '💝',
        '❤️‍🔥', '💔',
      ],
    ),
    _EmojiCategory(
      label: 'Vibes',
      icon: '🔥',
      emojis: [
        '🔥', '✨', '⚡', '💥', '💫', '🌟', '🎉', '🎊',
        '🥳', '🎈', '🏆', '🥇', '🎯', '💯', '🚀', '🌈',
        '☀️', '🌙', '⭐', '🎵',
      ],
    ),
    _EmojiCategory(
      label: 'Objects',
      icon: '📷',
      emojis: [
        '📷', '📸', '🎬', '🎧', '🎮', '📱', '💻', '☕',
        '🍕', '🍔', '🍟', '🍩', '🍰', '🥤', '🍿', '🎁',
        '💎', '👑', '🕶️', '🌹',
      ],
    ),
  ];

  late final TabController _tabController;
  int _selectedCategoryIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 272,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.muted.withValues(alpha: 0.25)),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      labelColor: AppColors.background,
                      unselectedLabelColor: AppColors.muted,
                      labelStyle: AppTextStyles.label.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      tabs: const [
                        Tab(text: 'Emojis'),
                        Tab(text: 'Stickers'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Backspace',
                  onPressed: widget.onBackspace,
                  icon: const Icon(
                    Icons.backspace_outlined,
                    color: AppColors.muted,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildEmojiTab(), _buildStickerTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmojiTab() {
    final activeCategory = _categories[_selectedCategoryIndex];

    return Column(
      children: [
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = _categories[index];
              final isSelected = index == _selectedCategoryIndex;
              return ChoiceChip(
                selected: isSelected,
                onSelected: (_) {
                  setState(() => _selectedCategoryIndex = index);
                },
                backgroundColor: AppColors.background,
                selectedColor: AppColors.accent.withValues(alpha: 0.2),
                side: BorderSide(
                  color:
                      isSelected
                          ? AppColors.accent
                          : AppColors.muted.withValues(alpha: 0.25),
                ),
                label: Text(
                  '${category.icon} ${category.label}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: isSelected ? AppColors.accent : AppColors.text,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 48,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: activeCategory.emojis.length,
            itemBuilder: (context, index) {
              final emoji = activeCategory.emojis[index];
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onEmojiSelected(emoji),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStickerTab() {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 104,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: ChatStickers.all.length,
      itemBuilder: (context, index) {
        final sticker = ChatStickers.all[index];
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => widget.onStickerSelected(sticker),
          child: Center(child: ChatStickerBadge(sticker: sticker, size: 84)),
        );
      },
    );
  }
}
