import 'dart:async';
import 'dart:io';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/supabase/supabase_client.dart';
import '../domain/forum_model.dart';
import '../domain/message_model.dart';

part 'forum_repository.g.dart';

class ForumRepository {
  Stream<List<ForumModel>> watchNearbyForums(List<String> nearbyHostUids) {
    if (nearbyHostUids.isEmpty) {
      final controller = StreamController<List<ForumModel>>();
      controller.add(const []);
      controller.onCancel = () async {
        await controller.close();
      };
      return controller.stream;
    }

    return supabase
        .from(AppConstants.tableForums)
        .stream(primaryKey: ['id'])
        .inFilter('host_uid', nearbyHostUids)
        .map(
          (rows) => rows
              .where((row) => row['is_closed'] != true)
              .map((row) => ForumModel.fromMap(Map<String, dynamic>.from(row)))
              .toList(),
        );
  }

  Future<String> createForum(String hostUid, String name) async {
    final row = await supabase
        .from(AppConstants.tableForums)
        .insert({
          'host_uid': hostUid,
          'name': name,
          'is_verified': false,
          'member_count': 1,
          'last_activity_at': DateTime.now().toIso8601String(),
          'is_closed': false,
        })
        .select('id')
        .single();

    return row['id'] as String;
  }

  Future<void> closeForum(String forumId) async {
    await supabase
        .from(AppConstants.tableForums)
        .update({'is_closed': true}).eq('id', forumId);
  }

  Stream<List<MessageModel>> watchMessages(String forumId) {
    return supabase
        .from(AppConstants.tableMessages)
        .stream(primaryKey: ['id'])
        .eq('forum_id', forumId)
        .order('sent_at', ascending: true)
        .map(
          (rows) => rows
              .map(
                (row) => MessageModel.fromMap(Map<String, dynamic>.from(row)),
              )
              .toList(),
        );
  }

  Future<void> sendMessage(String forumId, MessageModel message) async {
    await supabase.from(AppConstants.tableMessages).insert(message.toMap());

    await supabase
        .from(AppConstants.tableForums)
        .update({'last_activity_at': DateTime.now().toIso8601String()}).eq(
            'id', forumId);
  }

  Future<void> addReaction(
    String forumId,
    String messageId,
    String emoji,
    String userId,
  ) async {
    final row = await supabase
        .from(AppConstants.tableMessages)
        .select('reactions')
        .eq('id', messageId)
        .eq('forum_id', forumId)
        .maybeSingle();

    if (row == null) {
      return;
    }

    final reactions = Map<String, dynamic>.from(
      row['reactions'] as Map<String, dynamic>? ?? {},
    );
    final emojiUsers = List<String>.from(reactions[emoji] as List? ?? const []);
    if (!emojiUsers.contains(userId)) {
      emojiUsers.add(userId);
    }
    reactions[emoji] = emojiUsers;

    await supabase
        .from(AppConstants.tableMessages)
        .update({'reactions': reactions})
        .eq('id', messageId)
        .eq('forum_id', forumId);
  }

  Future<String?> uploadForumImage(String forumId, File imageFile) async {
    try {
      final filename = '$forumId/${const Uuid().v4()}.jpg';
      final bucket = supabase.storage.from(AppConstants.bucketForumImages);

      await bucket.uploadBinary(filename, await imageFile.readAsBytes());

      return bucket.getPublicUrl(filename);
    } catch (_) {
      return null;
    }
  }

  Future<void> updateMemberCount(String forumId, int delta) async {
    final row = await supabase
        .from(AppConstants.tableForums)
        .select('member_count, is_closed')
        .eq('id', forumId)
        .maybeSingle();

    if (row == null) {
      return;
    }

    final currentCount = row['member_count'] as int? ?? 0;
    final isClosed = row['is_closed'] as bool? ?? false;
    var newCount = currentCount + delta;
    if (newCount < 0) {
      newCount = 0;
    }

    await supabase
        .from(AppConstants.tableForums)
        .update({'member_count': newCount}).eq('id', forumId);

    if (newCount <= 0 && !isClosed) {
      await closeForum(forumId);
    }
  }

  Future<void> deleteForumImages(String forumId) async {
    final bucket = supabase.storage.from(AppConstants.bucketForumImages);
    final files = await bucket.list(path: forumId);

    if (files.isEmpty) {
      return;
    }

    final paths = files.map((file) => '$forumId/${file.name}').toList();
    await bucket.remove(paths);
  }
}

@riverpod
ForumRepository forumRepository(Ref ref) {
  return ForumRepository();
}
