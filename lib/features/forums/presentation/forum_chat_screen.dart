import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../data/forum_repository.dart';
import '../domain/forum_model.dart';
import '../domain/message_model.dart';
import 'widgets/forum_card.dart';
import 'widgets/message_bubble.dart';

const _reactionEmojis = [
  '😄', '🔥', '💜', '🎉', '👋',
  '🤔', '😂', '❤️', '🙌', '🎮',
  '🎵', '🌙',
];

final messagesProvider = StreamProvider.family<List<MessageModel>, String>((
  ref,
  forumId,
) {
  return ref.watch(forumRepositoryProvider).watchMessages(forumId);
});

final forumDetailProvider = StreamProvider.family<ForumModel?, String>((
  ref,
  forumId,
) {
  return supabase
      .from(AppConstants.tableForums)
      .stream(primaryKey: ['id'])
      .eq('id', forumId)
      .map(
        (rows) => rows.isEmpty
            ? null
            : ForumModel.fromMap(Map<String, dynamic>.from(rows.first)),
      );
});

class ForumChatScreen extends ConsumerStatefulWidget {
  const ForumChatScreen({super.key, required this.forumId});

  final String forumId;

  @override
  ConsumerState<ForumChatScreen> createState() => _ForumChatScreenState();
}

class _ForumChatScreenState extends ConsumerState<ForumChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  bool _isSending = false;
  MessageModel? _replyingTo;

  @override
  void initState() {
    super.initState();
    _msgController.addListener(_onTextChanged);
    Future<void>.microtask(
      () => ref
          .read(forumRepositoryProvider)
          .updateMemberCount(widget.forumId, 1),
    );
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final forumAsync = ref.read(forumDetailProvider(widget.forumId));
    final forum = switch (forumAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };
    unawaited(() async {
      try {
        final repository = ref.read(forumRepositoryProvider);
        await repository.updateMemberCount(widget.forumId, -1);
        if (forum != null && forum.computedStatus == 'closed') {
          await repository.closeForum(widget.forumId);
          await repository.deleteForumImages(widget.forumId);
        }
      } catch (_) {}
    }());
    _msgController
      ..removeListener(_onTextChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _isSending) return;

    await _sendMessage(type: 'text', content: text);
    if (!mounted) return;
    _msgController.clear();
    setState(() => _replyingTo = null);
  }

  Future<void> _sendSticker(String emoji) async {
    await _sendMessage(type: 'sticker', content: emoji);
    if (!mounted) return;
    setState(() => _replyingTo = null);
  }

  Future<void> _pickAndSendImage() async {
    if (_isSending) return;
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    final imageUrl = await ref
        .read(forumRepositoryProvider)
        .uploadForumImage(widget.forumId, File(picked.path));

    if (imageUrl == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to upload image.')),
        );
      }
      return;
    }

    await _sendMessage(type: 'image', content: imageUrl);
    if (!mounted) return;
    setState(() => _replyingTo = null);
  }

  Future<void> _sendMessage({
    required String type,
    required String content,
  }) async {
    if (_isSending) return;

    final currentUser = switch (ref.read(currentUserProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final currentUserId = ref.read(authRepositoryProvider).currentUserId;
    if (currentUserId == null || currentUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in again.')),
        );
      }
      return;
    }

    setState(() => _isSending = true);

    try {
      final message = MessageModel(
        id: const Uuid().v4(),
        forumId: widget.forumId,
        senderUid: currentUserId,
        senderUsername: currentUser.username,
        type: type,
        content: content,
        replyToMessageId: _replyingTo?.id,
        reactions: const {},
        sentAt: DateTime.now(),
      );

      await ref
          .read(forumRepositoryProvider)
          .sendMessage(widget.forumId, message);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _closeForum(ForumModel forum) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Close forum?',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'This will close "${forum.name}" for everyone nearby.',
          style: GoogleFonts.inter(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Close Forum'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await ref.read(forumRepositoryProvider).closeForum(forum.id);
    if (!mounted) return;
    await ref.read(forumRepositoryProvider).deleteForumImages(forum.id);
    if (!mounted) return;
    context.go('/forums');
  }

  Future<void> _showStickerPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Pick a sticker',
                style: GoogleFonts.inter(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final emoji in _reactionEmojis)
                    InkWell(
                      onTap: () {
                        Navigator.of(context).pop();
                        _sendSticker(emoji);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 28),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final forumAsync = ref.watch(forumDetailProvider(widget.forumId));
    final messagesAsync = ref.watch(messagesProvider(widget.forumId));
    final currentUserId = ref.watch(authRepositoryProvider).currentUserId;

    return forumAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) =>
          Scaffold(body: Center(child: Text(error.toString()))),
      data: (forum) {
        final messages = switch (messagesAsync) {
          AsyncData(:final value) => value,
          _ => const <MessageModel>[],
        };
        final reversedMessages = messages.reversed.toList();
        final messageById = {for (final m in messages) m.id: m};
        final isClosed = forum != null &&
            (forum.isClosed || forum.computedStatus == 'closed');

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go('/forums'),
            ),
            title: forum == null
                ? const Text('Loading…')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              forum.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          if (forum.isVerified) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified, size: 15, color: AppColors.primary),
                          ],
                        ],
                      ),
                      ForumActivityIndicator(
                        status: forum.computedStatus,
                        activityLabel: forum.activityLabel,
                        activityColor: forum.activityColor,
                        textStyle: GoogleFonts.inter(
                          fontSize: 11,
                          color: forum.activityColor,
                        ),
                      ),
                    ],
                  ),
            actions: [
              if (forum != null && currentUserId == forum.hostUid)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    onPressed: () => _closeForum(forum),
                    icon: const Icon(Icons.meeting_room_outlined),
                    tooltip: 'Close forum',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.error.withOpacity(0.1),
                    ),
                  ),
                ),
            ],
          ),
          body: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: messagesAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) =>
                          Center(child: Text(error.toString())),
                      data: (_) {
                        if (reversedMessages.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline,
                                  size: 40,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Be the first to say something!',
                                  style: GoogleFonts.inter(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: _scrollController,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                          itemCount: reversedMessages.length,
                          itemBuilder: (context, index) {
                            final message = reversedMessages[index];
                            final repliedMessage =
                                message.replyToMessageId == null
                                    ? null
                                    : messageById[message.replyToMessageId!];

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: MessageBubble(
                                message: message,
                                repliedMessage: repliedMessage,
                                isOwnMessage: message.senderUid == currentUserId,
                                onReply: () {
                                  setState(() => _replyingTo = message);
                                },
                                onReact: (emoji) => ref
                                    .read(forumRepositoryProvider)
                                    .addReaction(
                                      widget.forumId,
                                      message.id,
                                      emoji,
                                      currentUserId ?? '',
                                    ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),

                  // Reply preview
                  if (_replyingTo != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceCard,
                        border: Border(
                          top: BorderSide(color: AppColors.borderSubtle),
                          left: const BorderSide(
                            color: AppColors.primary,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Replying to ${_replyingTo!.senderUsername}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _replyingTo!.content.length > 50
                                      ? '${_replyingTo!.content.substring(0, 50)}…'
                                      : _replyingTo!.content,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _replyingTo = null),
                            icon: const Icon(Icons.close, size: 18),
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),

                  // Input bar
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          top: BorderSide(color: AppColors.borderSubtle),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _isSending ? null : _pickAndSendImage,
                            icon: const Icon(Icons.image_outlined),
                            color: AppColors.textSecondary,
                          ),
                          IconButton(
                            onPressed: _isSending ? null : _showStickerPicker,
                            icon: const Icon(Icons.emoji_emotions_outlined),
                            color: AppColors.textSecondary,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendText(),
                              decoration: InputDecoration(
                                hintText: 'Say something…',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: BorderSide(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: BorderSide(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: const BorderSide(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            child: IconButton(
                              onPressed: _msgController.text.trim().isNotEmpty &&
                                      !_isSending
                                  ? _sendText
                                  : null,
                              icon: _isSending
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded),
                              color: _msgController.text.trim().isNotEmpty
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Forum closed overlay
              if (isClosed)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.7),
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.all(32),
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.lock_outline,
                              size: 48,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Forum Closed',
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'This forum is no longer active.',
                              style: GoogleFonts.inter(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: () => context.go('/forums'),
                              child: const Text('Back to Forums'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
