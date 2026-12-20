import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../messages/models/chat_sticker.dart';
import '../models/profile_customization.dart';

enum CustomizerPanel { none, color, stickers }

class ProfileCustomizerDock extends StatefulWidget {
  final CustomizerPanel activePanel;
  final String? selectedGlassHex;
  final List<ProfileSticker> stickers;
  final String? selectedStickerId;
  final bool isSaving;
  final bool hasChanges;
  final ValueChanged<CustomizerPanel> onPanelChanged;
  final ValueChanged<String?> onGlassColorChanged;
  final void Function(ProfileStickerType type, String value) onAddSticker;
  final ValueChanged<String> onRemoveSticker;
  final ValueChanged<String> onSelectSticker;
  final ValueChanged<double> onSelectedStickerScaleDelta;
  final ValueChanged<double> onSelectedStickerRotationDelta;
  final VoidCallback onReset;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  const ProfileCustomizerDock({
    super.key,
    required this.activePanel,
    required this.selectedGlassHex,
    required this.stickers,
    required this.selectedStickerId,
    required this.isSaving,
    required this.hasChanges,
    required this.onPanelChanged,
    required this.onGlassColorChanged,
    required this.onAddSticker,
    required this.onRemoveSticker,
    required this.onSelectSticker,
    required this.onSelectedStickerScaleDelta,
    required this.onSelectedStickerRotationDelta,
    required this.onReset,
    required this.onCancel,
    required this.onSave,
  });

  @override
  State<ProfileCustomizerDock> createState() => _ProfileCustomizerDockState();
}

class _ProfileCustomizerDockState extends State<ProfileCustomizerDock> {
  static const List<String> _emojiChoices = [
    '🔥', '✨', '⚡', '💫', '🌟', '💎', '👑', '🎯',
    '😍', '😎', '🥳', '😂', '🤩', '🥰', '🤯', '😇',
    '❤️', '💖', '💜', '🩵', '🖤', '❤️‍🔥', '🫶', '✌️',
    '🎉', '🚀', '🌈', '🦋', '🌸', '🍀', '🎵', '📸',
    '🎮', '🏆', '☕', '🌙',
  ];

  bool _showCustomPlate = false;
  int _stickerTabIndex = 0; // 0: Built-in, 1: Emoji, 2: Keyboard
  late HSVColor _hsvColor;
  late final TextEditingController _hexController;
  late final TextEditingController _keyboardStickerController;
  String? _stickerMessage;

  @override
  void initState() {
    super.initState();
    final initialColor =
        ProfileGlassPalette.parseHex(widget.selectedGlassHex) ??
        const Color(0xFF7C3AED);
    _hsvColor = HSVColor.fromColor(initialColor);
    _hexController = TextEditingController(
      text: widget.selectedGlassHex ?? ProfileGlassPalette.toHex(initialColor),
    );
    _keyboardStickerController = TextEditingController();
  }

  @override
  void didUpdateWidget(covariant ProfileCustomizerDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedGlassHex != widget.selectedGlassHex &&
        widget.selectedGlassHex != null) {
      final incomingHex = widget.selectedGlassHex!.toUpperCase();
      final currentHex = ProfileGlassPalette.toHex(_hsvColor.toColor());
      if (incomingHex != currentHex) {
        final parsed = ProfileGlassPalette.parseHex(incomingHex);
        if (parsed != null) {
          _hsvColor = HSVColor.fromColor(parsed);
        }
      }
      if (_hexController.text.toUpperCase() != incomingHex) {
        _hexController.text = incomingHex;
      }
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    _keyboardStickerController.dispose();
    super.dispose();
  }

  void _applyHsv(HSVColor nextHsv) {
    setState(() {
      _hsvColor = nextHsv;
    });
    final hex = ProfileGlassPalette.toHex(nextHsv.toColor());
    if (_hexController.text.toUpperCase() != hex) {
      _hexController.value = TextEditingValue(
        text: hex,
        selection: TextSelection.collapsed(offset: hex.length),
      );
    }
    widget.onGlassColorChanged(hex);
  }

  void _applyPreset(String? hex) {
    if (hex != null) {
      final parsed = ProfileGlassPalette.parseHex(hex);
      if (parsed != null) {
        setState(() {
          _hsvColor = HSVColor.fromColor(parsed);
        });
        _hexController.text = hex;
      }
    }
    widget.onGlassColorChanged(hex);
  }

  void _onHexSubmitted(String value) {
    final normalized = ProfileGlassPalette.normalizeHex(value);
    if (normalized == null) return;
    final parsed = ProfileGlassPalette.parseHex(normalized);
    if (parsed == null) return;
    setState(() {
      _hsvColor = HSVColor.fromColor(parsed);
    });
    _hexController.text = normalized;
    widget.onGlassColorChanged(normalized);
  }

  void _tryAddSticker(ProfileStickerType type, String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() => _stickerMessage = 'Enter or pick a sticker first.');
      return;
    }

    final key = '${type.name}:$trimmed';
    if (widget.stickers.any((s) => s.uniqueKey == key)) {
      setState(
        () =>
            _stickerMessage =
                'That sticker is already placed. Choose a different one.',
      );
      return;
    }

    if (widget.stickers.length >= ProfileSticker.maxCount) {
      setState(
        () =>
            _stickerMessage =
                'Maximum ${ProfileSticker.maxCount} stickers reached. Remove one to add another.',
      );
      return;
    }

    setState(() => _stickerMessage = null);
    widget.onAddSticker(type, trimmed);
  }

  void _addKeyboardEmoji() {
    final raw = _keyboardStickerController.text.trim();
    if (raw.isEmpty) {
      setState(() => _stickerMessage = 'Type or paste an emoji from keyboard.');
      return;
    }

    final token = _extractFirstStickerToken(raw);
    _tryAddSticker(ProfileStickerType.emoji, token);
    _keyboardStickerController.clear();
  }

  String _extractFirstStickerToken(String input) {
    final trimmed = input.trim();
    final runes = trimmed.runes.toList();
    if (runes.isEmpty) return '';

    final buffer = StringBuffer();
    buffer.writeCharCode(runes[0]);
    for (int i = 1; i < runes.length; i++) {
      final rune = runes[i];
      if (rune == 0xFE0F ||
          rune == 0x200D ||
          (rune >= 0x1F3FB && rune <= 0x1F3FF)) {
        buffer.writeCharCode(rune);
        if (rune == 0x200D && i + 1 < runes.length) {
          i++;
          buffer.writeCharCode(runes[i]);
        }
        continue;
      }
      // Include a second rune for regional indicator flags.
      if (i == 1 &&
          runes[0] >= 0x1F1E6 &&
          runes[0] <= 0x1F1FF &&
          rune >= 0x1F1E6 &&
          rune <= 0x1F1FF) {
        buffer.writeCharCode(rune);
      }
      break;
    }
    return buffer.toString();
  }

  ProfileSticker? get _selectedSticker {
    if (widget.selectedStickerId == null) return null;
    for (final s in widget.stickers) {
      if (s.id == widget.selectedStickerId) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final activeColor = ProfileGlassPalette.parseHex(widget.selectedGlassHex);
    final selectedSticker = _selectedSticker;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.activePanel == CustomizerPanel.color)
            _buildGlassContainer(child: _buildColorPanel(activeColor)),
          if (widget.activePanel == CustomizerPanel.stickers)
            _buildGlassContainer(child: _buildStickersPanel()),
          if (widget.activePanel == CustomizerPanel.none &&
              selectedSticker != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildSelectedStickerControls(selectedSticker),
            ),
          if (widget.activePanel != CustomizerPanel.none)
            const SizedBox(height: 8),
          _buildGlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _DockModeButton(
                        label: 'Glass Color',
                        icon: Icons.palette_outlined,
                        selected: widget.activePanel == CustomizerPanel.color,
                        swatchColor: activeColor,
                        onTap:
                            () => widget.onPanelChanged(
                              widget.activePanel == CustomizerPanel.color
                                  ? CustomizerPanel.none
                                  : CustomizerPanel.color,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DockModeButton(
                        label:
                            'Stickers (${widget.stickers.length}/${ProfileSticker.maxCount})',
                        icon: Icons.auto_awesome_outlined,
                        selected:
                            widget.activePanel == CustomizerPanel.stickers,
                        onTap:
                            () => widget.onPanelChanged(
                              widget.activePanel == CustomizerPanel.stickers
                                  ? CustomizerPanel.none
                                  : CustomizerPanel.stickers,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton(
                      onPressed: widget.isSaving ? null : widget.onCancel,
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    TextButton(
                      onPressed: widget.isSaving ? null : widget.onReset,
                      child: const Text(
                        'Reset',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed:
                          widget.isSaving || !widget.hasChanges
                              ? null
                              : widget.onSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.background,
                        disabledBackgroundColor: Colors.white.withValues(
                          alpha: 0.14,
                        ),
                        disabledForegroundColor: Colors.white38,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child:
                          widget.isSaving
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.background,
                                ),
                              )
                              : const Text(
                                'Save',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassContainer({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(14),
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xFF101018).withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildSelectedStickerControls(ProfileSticker sticker) {
    final label =
        sticker.type == ProfileStickerType.sticker
            ? (ChatStickers.byId(sticker.value)?.label ?? sticker.value)
            : sticker.value;

    return _buildGlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Flexible(
            child: Text(
              'Drag "$label"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.label.copyWith(color: AppColors.accent),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Smaller',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onSelectedStickerScaleDelta(-0.15),
            icon: const Icon(Icons.remove_circle_outline, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Larger',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onSelectedStickerScaleDelta(0.15),
            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Rotate left',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onSelectedStickerRotationDelta(-0.18),
            icon: const Icon(Icons.rotate_left, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Rotate right',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onSelectedStickerRotationDelta(0.18),
            icon: const Icon(Icons.rotate_right, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Remove sticker',
            visualDensity: VisualDensity.compact,
            onPressed: () => widget.onRemoveSticker(sticker.id),
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
          ),
        ],
      ),
    );
  }

  Widget _buildColorPanel(Color? activeColor) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 290),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Posts Glass Color',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Only tints the glass section behind your posts',
                        style: TextStyle(color: Colors.white60, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (activeColor ?? const Color(0xFF1A1A26)).withValues(
                      alpha: 0.55,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (activeColor ?? Colors.white).withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                  child: Text(
                    widget.selectedGlassHex ?? 'Default',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Done picking',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onPanelChanged(CustomizerPanel.none),
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ProfileGlassPalette.presets.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.86,
              ),
              itemBuilder: (context, index) {
                final option = ProfileGlassPalette.presets[index];
                final isSelected =
                    (option.hex == null && widget.selectedGlassHex == null) ||
                    (option.hex != null &&
                        widget.selectedGlassHex?.toUpperCase() ==
                            option.hex!.toUpperCase());
                final swatchColor = option.color;

                return GestureDetector(
                  onTap: () => _applyPreset(option.hex),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient:
                              swatchColor == null
                                  ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF28283A),
                                      Color(0xFF101018),
                                    ],
                                  )
                                  : RadialGradient(
                                    center: const Alignment(-0.3, -0.35),
                                    radius: 0.9,
                                    colors: [
                                      Color.lerp(
                                        swatchColor,
                                        Colors.white,
                                        0.32,
                                      )!,
                                      swatchColor,
                                      Color.lerp(
                                        swatchColor,
                                        Colors.black,
                                        0.28,
                                      )!,
                                    ],
                                  ),
                          border: Border.all(
                            color:
                                isSelected
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.22),
                            width: isSelected ? 2.4 : 1,
                          ),
                          boxShadow:
                              isSelected && swatchColor != null
                                  ? [
                                    BoxShadow(
                                      color: swatchColor.withValues(alpha: 0.5),
                                      blurRadius: 10,
                                    ),
                                  ]
                                  : null,
                        ),
                        child:
                            isSelected
                                ? const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: Colors.white,
                                )
                                : (swatchColor == null
                                    ? const Icon(
                                      Icons.block,
                                      size: 14,
                                      color: Colors.white54,
                                    )
                                    : null),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        option.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white60,
                          fontSize: 10,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _showCustomPlate = !_showCustomPlate),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _showCustomPlate
                            ? AppColors.accent.withValues(alpha: 0.6)
                            : Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.colorize,
                      size: 16,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Custom Color Plate',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      _showCustomPlate
                          ? Icons.expand_less
                          : Icons.expand_more,
                      color: Colors.white70,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            if (_showCustomPlate) ...[
              const SizedBox(height: 10),
              _HsvColorPlate(
                hsvColor: _hsvColor,
                onChanged: _applyHsv,
              ),
              const SizedBox(height: 10),
              _HueSliderBar(
                hue: _hsvColor.hue,
                onChanged:
                    (hue) => _applyHsv(_hsvColor.withHue(hue.clamp(0.0, 360.0))),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _hsvColor.toColor(),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _hexController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          letterSpacing: 0.8,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Hex',
                          labelStyle: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                          hintText: '#7C3AED',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.black.withValues(alpha: 0.35),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        onSubmitted: _onHexSubmitted,
                        onChanged: (value) {
                          if (ProfileGlassPalette.normalizeHex(value) != null) {
                            _onHexSubmitted(value);
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStickersPanel() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'Profile Stickers (${widget.stickers.length}/${ProfileSticker.maxCount})',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Done picking — drag on profile',
                visualDensity: VisualDensity.compact,
                onPressed: () => widget.onPanelChanged(CustomizerPanel.none),
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          if (widget.stickers.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  widget.stickers.map((s) {
                    final label =
                        s.type == ProfileStickerType.sticker
                            ? '${ChatStickers.byId(s.value)?.emoji ?? '✨'} ${ChatStickers.byId(s.value)?.label ?? s.value}'
                            : s.value;
                    final isSelected = s.id == widget.selectedStickerId;
                    return InputChip(
                      selected: isSelected,
                      onPressed: () => widget.onSelectSticker(s.id),
                      onDeleted: () => widget.onRemoveSticker(s.id),
                      deleteIconColor: Colors.white70,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      selectedColor: AppColors.accent.withValues(alpha: 0.24),
                      side: BorderSide(
                        color:
                            isSelected
                                ? AppColors.accent
                                : Colors.white.withValues(alpha: 0.16),
                      ),
                      label: Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                        ),
                      ),
                    );
                  }).toList(),
            ),
            const SizedBox(height: 8),
          ],
          if (_stickerMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                _stickerMessage!,
                style: const TextStyle(color: AppColors.error, fontSize: 11.5),
              ),
            ),
          Row(
            children: [
              _SubTabChip(
                label: 'Stickers',
                selected: _stickerTabIndex == 0,
                onTap: () => setState(() => _stickerTabIndex = 0),
              ),
              const SizedBox(width: 6),
              _SubTabChip(
                label: 'Emoji',
                selected: _stickerTabIndex == 1,
                onTap: () => setState(() => _stickerTabIndex = 1),
              ),
              const SizedBox(width: 6),
              _SubTabChip(
                label: 'Keyboard',
                selected: _stickerTabIndex == 2,
                onTap: () => setState(() => _stickerTabIndex = 2),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child:
                _stickerTabIndex == 0
                    ? _buildBuiltInStickerGrid()
                    : (_stickerTabIndex == 1
                        ? _buildEmojiStickerGrid()
                        : _buildKeyboardEmojiInput()),
          ),
        ],
      ),
    );
  }

  Widget _buildBuiltInStickerGrid() {
    return GridView.builder(
      itemCount: ChatStickers.all.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 86,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final sticker = ChatStickers.all[index];
        final isAdded = widget.stickers.any(
          (s) =>
              s.type == ProfileStickerType.sticker && s.value == sticker.id,
        );

        return GestureDetector(
          onTap: () => _tryAddSticker(ProfileStickerType.sticker, sticker.id),
          child: Stack(
            children: [
              Center(
                child: Opacity(
                  opacity: isAdded ? 0.45 : 1.0,
                  child: ChatStickerBadge(sticker: sticker, size: 70),
                ),
              ),
              if (isAdded)
                const Positioned(
                  right: 2,
                  top: 2,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: AppColors.accent,
                    child: Icon(
                      Icons.check,
                      size: 13,
                      color: AppColors.background,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmojiStickerGrid() {
    return GridView.builder(
      itemCount: _emojiChoices.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 48,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemBuilder: (context, index) {
        final emoji = _emojiChoices[index];
        final isAdded = widget.stickers.any(
          (s) => s.type == ProfileStickerType.emoji && s.value == emoji,
        );

        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _tryAddSticker(ProfileStickerType.emoji, emoji),
          child: Container(
            decoration: BoxDecoration(
              color:
                  isAdded
                      ? AppColors.accent.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    isAdded
                        ? AppColors.accent
                        : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
          ),
        );
      },
    );
  }

  Widget _buildKeyboardEmojiInput() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Open your keyboard emoji/sticker picker and add up to 3 unique stickers, then drag them anywhere on your profile.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _keyboardStickerController,
                  style: const TextStyle(color: Colors.white, fontSize: 22),
                  decoration: InputDecoration(
                    hintText: 'Tap here to pick emoji...',
                    hintStyle: const TextStyle(
                      color: Colors.white38,
                      fontSize: 13.5,
                    ),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.35),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.accent),
                    ),
                  ),
                  onSubmitted: (_) => _addKeyboardEmoji(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _addKeyboardEmoji,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Add',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DockModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color? swatchColor;
  final VoidCallback onTap;

  const _DockModeButton({
    required this.label,
    required this.icon,
    required this.selected,
    this.swatchColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color:
              selected
                  ? AppColors.accent.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                selected
                    ? AppColors.accent
                    : Colors.white.withValues(alpha: 0.14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (swatchColor != null) ...[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: swatchColor,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
              ),
              const SizedBox(width: 6),
            ] else ...[
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.accent : Colors.white,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.accent : Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SubTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              selected
                  ? AppColors.accent
                  : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.background : Colors.white70,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HsvColorPlate extends StatelessWidget {
  final HSVColor hsvColor;
  final ValueChanged<HSVColor> onChanged;

  const _HsvColorPlate({required this.hsvColor, required this.onChanged});

  void _updateFromOffset(Offset localPosition, Size size) {
    final s = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final v = (1.0 - localPosition.dy / size.height).clamp(0.0, 1.0);
    onChanged(hsvColor.withSaturation(s).withValue(v));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, 128);
        final thumbX = hsvColor.saturation * size.width;
        final thumbY = (1.0 - hsvColor.value) * size.height;

        return GestureDetector(
          onPanDown: (details) => _updateFromOffset(details.localPosition, size),
          onPanUpdate:
              (details) => _updateFromOffset(details.localPosition, size),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SatValPlatePainter(hue: hsvColor.hue),
                    ),
                  ),
                  Positioned(
                    left: (thumbX - 10).clamp(0.0, size.width - 20),
                    top: (thumbY - 10).clamp(0.0, size.height - 20),
                    child: IgnorePointer(
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hsvColor.toColor(),
                          border: Border.all(color: Colors.white, width: 2.2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black54, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SatValPlatePainter extends CustomPainter {
  final double hue;

  _SatValPlatePainter({required this.hue});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final pureHue = HSVColor.fromAHSV(1.0, hue, 1.0, 1.0).toColor();

    final satPaint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Colors.white, pureHue],
          ).createShader(rect);
    canvas.drawRect(rect, satPaint);

    final valPaint =
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black],
          ).createShader(rect);
    canvas.drawRect(rect, valPaint);
  }

  @override
  bool shouldRepaint(covariant _SatValPlatePainter oldDelegate) {
    return oldDelegate.hue != hue;
  }
}

class _HueSliderBar extends StatelessWidget {
  final double hue;
  final ValueChanged<double> onChanged;

  const _HueSliderBar({required this.hue, required this.onChanged});

  void _updateFromOffset(Offset localPosition, double width) {
    final nextHue = (localPosition.dx / width).clamp(0.0, 1.0) * 360.0;
    onChanged(nextHue);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const height = 22.0;
        final thumbX = (hue / 360.0) * width;

        return GestureDetector(
          onPanDown:
              (details) => _updateFromOffset(details.localPosition, width),
          onPanUpdate:
              (details) => _updateFromOffset(details.localPosition, width),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 14,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: List.generate(
                          7,
                          (i) =>
                              HSVColor.fromAHSV(1.0, i * 60.0, 1.0, 1.0)
                                  .toColor(),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (thumbX - 10).clamp(0.0, width - 20),
                  child: IgnorePointer(
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: HSVColor.fromAHSV(1.0, hue, 1.0, 1.0).toColor(),
                        border: Border.all(color: Colors.white, width: 2.2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
