import 'package:flutter/material.dart';

enum ProfileStickerType {
  sticker,
  emoji;

  static ProfileStickerType fromString(String? value) {
    switch (value) {
      case 'emoji':
        return ProfileStickerType.emoji;
      case 'sticker':
      default:
        return ProfileStickerType.sticker;
    }
  }
}

class ProfileSticker {
  static const int maxCount = 3;
  static const double minX = 0.06;
  static const double maxX = 0.94;
  static const double minY = 0.05;
  static const double maxY = 1.65;
  static const double minScale = 0.65;
  static const double maxScale = 1.6;
  static const double minRotation = -0.6;
  static const double maxRotation = 0.6;

  final String id;
  final ProfileStickerType type;
  final String value;
  final double x;
  final double y;
  final double scale;
  final double rotation;

  const ProfileSticker({
    required this.id,
    required this.type,
    required this.value,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.rotation = 0.0,
  });

  String get uniqueKey => '${type.name}:${value.trim()}';

  factory ProfileSticker.fromJson(Map<String, dynamic> json) {
    final type = ProfileStickerType.fromString(json['type'] as String?);
    final value = (json['value'] as String? ?? '').trim();
    final rawId = (json['id'] as String? ?? '').trim();
    return ProfileSticker(
      id: rawId.isNotEmpty ? rawId : '${type.name}:$value',
      type: type,
      value: value,
      x: ((json['x'] as num?)?.toDouble() ?? 0.5).clamp(minX, maxX),
      y: ((json['y'] as num?)?.toDouble() ?? 0.25).clamp(minY, maxY),
      scale: ((json['scale'] as num?)?.toDouble() ?? 1.0).clamp(
        minScale,
        maxScale,
      ),
      rotation: ((json['rotation'] as num?)?.toDouble() ?? 0.0).clamp(
        minRotation,
        maxRotation,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'value': value,
      'x': double.parse(x.clamp(minX, maxX).toStringAsFixed(4)),
      'y': double.parse(y.clamp(minY, maxY).toStringAsFixed(4)),
      'scale': double.parse(scale.clamp(minScale, maxScale).toStringAsFixed(3)),
      'rotation': double.parse(
        rotation.clamp(minRotation, maxRotation).toStringAsFixed(3),
      ),
    };
  }

  ProfileSticker copyWith({
    String? id,
    ProfileStickerType? type,
    String? value,
    double? x,
    double? y,
    double? scale,
    double? rotation,
  }) {
    return ProfileSticker(
      id: id ?? this.id,
      type: type ?? this.type,
      value: value ?? this.value,
      x: (x ?? this.x).clamp(minX, maxX),
      y: (y ?? this.y).clamp(minY, maxY),
      scale: (scale ?? this.scale).clamp(minScale, maxScale),
      rotation: (rotation ?? this.rotation).clamp(minRotation, maxRotation),
    );
  }

  static List<ProfileSticker> parseList(dynamic raw) {
    if (raw is! List) return const [];
    final result = <ProfileSticker>[];
    final seenKeys = <String>{};

    for (final item in raw) {
      if (item is! Map) continue;
      final sticker = ProfileSticker.fromJson(
        Map<String, dynamic>.from(item),
      );
      if (sticker.value.isEmpty) continue;
      if (!seenKeys.add(sticker.uniqueKey)) continue;
      result.add(sticker);
      if (result.length >= maxCount) break;
    }
    return result;
  }

  static List<ProfileSticker> sanitizeList(List<ProfileSticker> stickers) {
    final result = <ProfileSticker>[];
    final seenKeys = <String>{};
    for (final sticker in stickers) {
      if (sticker.value.trim().isEmpty) continue;
      if (!seenKeys.add(sticker.uniqueKey)) continue;
      result.add(sticker);
      if (result.length >= maxCount) break;
    }
    return result;
  }

  static bool listEquals(List<ProfileSticker> a, List<ProfileSticker> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      final sa = a[i];
      final sb = b[i];
      if (sa.id != sb.id ||
          sa.type != sb.type ||
          sa.value != sb.value ||
          (sa.x - sb.x).abs() > 0.0005 ||
          (sa.y - sb.y).abs() > 0.0005 ||
          (sa.scale - sb.scale).abs() > 0.005 ||
          (sa.rotation - sb.rotation).abs() > 0.005) {
        return false;
      }
    }
    return true;
  }
}

class ProfileGlassColorOption {
  final String name;
  final String? hex;

  const ProfileGlassColorOption({required this.name, required this.hex});

  Color? get color => ProfileGlassPalette.parseHex(hex);
}

class ProfileGlassPalette {
  static final RegExp _hexPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

  static const List<ProfileGlassColorOption> presets = [
    ProfileGlassColorOption(name: 'Default', hex: null),
    ProfileGlassColorOption(name: 'Lime', hex: '#C8E628'),
    ProfileGlassColorOption(name: 'Cyan', hex: '#06B6D4'),
    ProfileGlassColorOption(name: 'Ocean', hex: '#2563EB'),
    ProfileGlassColorOption(name: 'Violet', hex: '#7C3AED'),
    ProfileGlassColorOption(name: 'Orchid', hex: '#A855F7'),
    ProfileGlassColorOption(name: 'Rose', hex: '#EC4899'),
    ProfileGlassColorOption(name: 'Ruby', hex: '#E11D48'),
    ProfileGlassColorOption(name: 'Sunset', hex: '#EA580C'),
    ProfileGlassColorOption(name: 'Amber', hex: '#D97706'),
    ProfileGlassColorOption(name: 'Emerald', hex: '#10B981'),
    ProfileGlassColorOption(name: 'Teal', hex: '#0D9488'),
  ];

  static String? normalizeHex(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final candidate = trimmed.startsWith('#') ? trimmed : '#$trimmed';
    if (!_hexPattern.hasMatch(candidate)) return null;
    return candidate.toUpperCase();
  }

  static Color? parseHex(String? raw) {
    final normalized = normalizeHex(raw);
    if (normalized == null) return null;
    final value = int.tryParse(normalized.substring(1), radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }

  static String toHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
