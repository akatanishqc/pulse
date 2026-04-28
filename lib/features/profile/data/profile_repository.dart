import 'dart:io';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/user_model.dart';

part 'profile_repository.g.dart';

class ProfileRepository {
  Future<PulseUser?> getUser(String userId) async {
    final data = await supabase
        .from(AppConstants.tableUsers)
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (data == null) {
      return null;
    }

    return PulseUser.fromMap(data);
  }

  Future<bool> usernameExists(String username) async {
    final data = await supabase
        .from(AppConstants.tableUsers)
        .select('id')
        .eq('username', username)
        .maybeSingle();

    return data != null;
  }

  Future<void> createUser(PulseUser user) async {
    await supabase.from(AppConstants.tableUsers).insert({
      'id': user.id,
      ...user.toMap(),
    });
  }

  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    await supabase.from(AppConstants.tableUsers).update(data).eq('id', userId);
  }

  Future<String?> uploadProfilePhoto(String userId, File imageFile) async {
    try {
      await supabase.storage
          .from(AppConstants.bucketProfilePhotos)
          .uploadBinary('$userId.jpg', await imageFile.readAsBytes());

      return supabase.storage
          .from(AppConstants.bucketProfilePhotos)
          .getPublicUrl('$userId.jpg');
    } catch (_) {
      return null;
    }
  }

  Future<void> updateGhostMode(String userId, bool isGhostMode) async {
    await updateUser(userId, {'is_ghost_mode': isGhostMode});
  }
}

@riverpod
ProfileRepository profileRepository(Ref ref) {
  return ProfileRepository();
}

@riverpod
Future<PulseUser?> currentUser(Ref ref) async {
  final authRepository = ref.watch(authRepositoryProvider);
  final userId = authRepository.currentUserId;
  if (userId == null) {
    return null;
  }

  final repository = ref.watch(profileRepositoryProvider);
  return repository.getUser(userId);
}
