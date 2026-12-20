import '../features/profile/models/profile_customization.dart';

class UserModel {
  final String id;
  final String username;
  final String fullName;
  final String? avatarUrl;
  final String? bio;
  final String? profileGlassColor;
  final List<ProfileSticker> profileStickers;
  final DateTime createdAt;

  UserModel({
    required this.id,
    required this.username,
    required this.fullName,
    this.avatarUrl,
    this.bio,
    this.profileGlassColor,
    this.profileStickers = const [],
    required this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      username: json['username'] as String,
      fullName: json['full_name'] as String,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      profileGlassColor: ProfileGlassPalette.normalizeHex(
        json['profile_glass_color'] as String?,
      ),
      profileStickers: ProfileSticker.parseList(json['profile_stickers']),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'bio': bio,
      'profile_glass_color': profileGlassColor,
      'profile_stickers': profileStickers.map((s) => s.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? id,
    String? username,
    String? fullName,
    String? avatarUrl,
    String? bio,
    String? profileGlassColor,
    bool clearProfileGlassColor = false,
    List<ProfileSticker>? profileStickers,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      fullName: fullName ?? this.fullName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
      profileGlassColor:
          clearProfileGlassColor
              ? null
              : (profileGlassColor ?? this.profileGlassColor),
      profileStickers: profileStickers ?? this.profileStickers,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
