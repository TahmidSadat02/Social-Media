import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../models/story_model.dart';
import '../../../models/user_model.dart';
import '../../../supabase_config.dart';

class StoryController extends ChangeNotifier {
  final supabase = SupabaseConfig.client;

  List<UserStoriesGroup> _storyGroups = [];
  bool _isLoading = false;
  bool _isUploading = false;
  String? _error;

  List<UserStoriesGroup> get storyGroups => _storyGroups;
  bool get isLoading => _isLoading;
  bool get isUploading => _isUploading;
  String? get error => _error;

  UserStoriesGroup? ownStoryGroup(String currentUserId) {
    for (final group in _storyGroups) {
      if (group.user.id == currentUserId && group.stories.isNotEmpty) {
        return group;
      }
    }
    return null;
  }

  List<UserStoriesGroup> otherStoryGroups(String currentUserId) {
    return _storyGroups
        .where(
          (group) => group.user.id != currentUserId && group.stories.isNotEmpty,
        )
        .toList();
  }

  Future<void> loadStories(String currentUserId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final response = await supabase
          .from('stories')
          .select('*, profiles(*)')
          .gt('expires_at', nowIso)
          .order('created_at', ascending: true);

      final stories =
          (response as List)
              .map((row) => StoryModel.fromJson(Map<String, dynamic>.from(row)))
              .where((story) => story.imageUrl.isNotEmpty && !story.isExpired)
              .toList();

      _storyGroups = _groupStories(stories, currentUserId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> uploadStoryImages({
    required String userId,
    required List<Uint8List> imageBytesList,
  }) async {
    if (imageBytesList.isEmpty) {
      _error = 'Please select at least one image for your story';
      notifyListeners();
      return false;
    }

    try {
      _isUploading = true;
      _error = null;
      notifyListeners();

      for (int index = 0; index < imageBytesList.length; index++) {
        final fileName =
            'story_${userId}_${DateTime.now().millisecondsSinceEpoch}_$index.jpg';

        await supabase.storage
            .from('posts')
            .uploadBinary(
              fileName,
              imageBytesList[index],
              fileOptions: const FileOptions(contentType: 'image/jpeg'),
            );

        final imageUrl = supabase.storage.from('posts').getPublicUrl(fileName);

        await supabase.from('stories').insert({
          'user_id': userId,
          'image_url': imageUrl,
        });
      }

      await loadStories(userId);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteStory(String storyId, String currentUserId) async {
    try {
      String? imageUrl;
      for (final group in _storyGroups) {
        for (final story in group.stories) {
          if (story.id == storyId) {
            imageUrl = story.imageUrl;
            break;
          }
        }
      }

      await supabase.from('stories').delete().eq('id', storyId);

      if (imageUrl != null && imageUrl.isNotEmpty) {
        try {
          final uri = Uri.parse(imageUrl);
          if (uri.pathSegments.isNotEmpty) {
            await supabase.storage.from('posts').remove([
              uri.pathSegments.last,
            ]);
          }
        } catch (_) {
          // Best-effort storage cleanup.
        }
      }

      final updatedStories =
          _storyGroups
              .expand((group) => group.stories)
              .where((story) => story.id != storyId && !story.isExpired)
              .toList();
      _storyGroups = _groupStories(updatedStories, currentUserId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  void purgeExpiredLocally(String currentUserId) {
    final activeStories =
        _storyGroups
            .expand((group) => group.stories)
            .where((story) => !story.isExpired)
            .toList();
    _storyGroups = _groupStories(activeStories, currentUserId);
    notifyListeners();
  }

  List<UserStoriesGroup> _groupStories(
    List<StoryModel> stories,
    String currentUserId,
  ) {
    final Map<String, List<StoryModel>> byUser = {};
    final Map<String, UserModel> users = {};

    for (final story in stories) {
      if (story.profile != null) {
        users[story.userId] = story.profile!;
      }
      byUser.putIfAbsent(story.userId, () => []).add(story);
    }

    final groups = <UserStoriesGroup>[];
    for (final entry in byUser.entries) {
      final user = users[entry.key];
      if (user == null || entry.value.isEmpty) {
        continue;
      }
      entry.value.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      groups.add(UserStoriesGroup(user: user, stories: entry.value));
    }

    groups.sort((a, b) {
      if (a.user.id == currentUserId) return -1;
      if (b.user.id == currentUserId) return 1;
      return b.latestCreatedAt.compareTo(a.latestCreatedAt);
    });

    return groups;
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void resetState() {
    _storyGroups = [];
    _isLoading = false;
    _isUploading = false;
    _error = null;
    notifyListeners();
  }
}
