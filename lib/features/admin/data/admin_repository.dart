import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../forums/data/forum_repository.dart';
import '../../forums/domain/forum_model.dart';

part 'admin_repository.g.dart';

class AdminRepository {
  AdminRepository({required ForumRepository forumRepository})
    : _forumRepository = forumRepository;

  final ForumRepository _forumRepository;

  Stream<List<Map<String, dynamic>>> watchPendingVerificationRequests() {
    return supabase
        .from(AppConstants.tableVerificationRequests)
        .stream(primaryKey: ['id'])
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .map(
          (rows) => rows.map((row) => Map<String, dynamic>.from(row)).toList(),
        );
  }

  Future<void> approveVerification(String requestId, String forumId) async {
    await supabase
        .from(AppConstants.tableVerificationRequests)
        .update({'status': 'approved'})
        .eq('id', requestId);

    await supabase
        .from(AppConstants.tableForums)
        .update({'is_verified': true})
        .eq('id', forumId);
  }

  Future<void> rejectVerification(String requestId) async {
    await supabase
        .from(AppConstants.tableVerificationRequests)
        .update({'status': 'rejected'})
        .eq('id', requestId);
  }

  Future<void> deleteForumAsAdmin(String forumId) async {
    await supabase
        .from(AppConstants.tableForums)
        .update({'is_closed': true})
        .eq('id', forumId);

    await _forumRepository.deleteForumImages(forumId);
  }

  Future<void> deleteMessageAsAdmin(String forumId, String messageId) async {
    await supabase
        .from(AppConstants.tableMessages)
        .delete()
        .eq('id', messageId)
        .eq('forum_id', forumId);
  }

  Stream<List<ForumModel>> watchAllActiveForums() {
    return supabase
        .from(AppConstants.tableForums)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map(
          (rows) => rows
              .where((row) => row['is_closed'] == false)
              .map((row) => ForumModel.fromMap(Map<String, dynamic>.from(row)))
              .toList(),
        );
  }
}

@riverpod
AdminRepository adminRepository(Ref ref) {
  final forumsRepository = ref.watch(forumRepositoryProvider);
  return AdminRepository(forumRepository: forumsRepository);
}
