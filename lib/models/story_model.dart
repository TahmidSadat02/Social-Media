import 'user_model.dart';

class StoryModel {
  final String id;
  final String userId;
  final String imageUrl;
  final DateTime createdAt;
  final DateTime expiresAt;
  final UserModel? profile;

  StoryModel({
    required this.id,
    required this.userId,
    required this.imageUrl,
    required this.createdAt,
    required this.expiresAt,
    this.profile,
  });

  bool get isExpired => !expiresAt.toUtc().isAfter(DateTime.now().toUtc());

  Duration get remainingDuration {
    final diff = expiresAt.toUtc().difference(DateTime.now().toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  factory StoryModel.fromJson(Map<String, dynamic> json) {
    final profileJson = json['profile'] ?? json['profiles'];
    final createdAt = DateTime.parse(json['created_at'] as String);
    final expiresRaw = json['expires_at'] as String?;
    final expiresAt =
        expiresRaw != null
            ? DateTime.parse(expiresRaw)
            : createdAt.add(const Duration(hours: 24));

    return StoryModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      imageUrl: (json['image_url'] as String? ?? '').trim(),
      createdAt: createdAt,
      expiresAt: expiresAt,
      profile:
          profileJson != null
              ? UserModel.fromJson(Map<String, dynamic>.from(profileJson as Map))
              : null,
    );
  }
}

class UserStoriesGroup {
  final UserModel user;
  final List<StoryModel> stories;

  const UserStoriesGroup({required this.user, required this.stories});

  DateTime get latestCreatedAt => stories.last.createdAt;
}
