import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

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
  '😄',
  '🔥',
  '💜',
  '🎉',
  '👋',
  '🤔',
  '😂',
  '❤️',
  '🙌',
  '🎮',
  '🎵',
  '🌙',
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
    if (mounted) {
      setState(() {});
    }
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
      } catch (_) {
        // Dispose should never throw.
      }
    }());
    _msgController.removeListener(_onTextChanged);
    _msgController.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    await _sendMessage(type: 'text', content: text);
    if (!mounted) {
      return;
    }
    _msgController.clear();
    setState(() {
      _replyingTo = null;
    });
  }

  Future<void> _sendSticker(String emoji) async {
    await _sendMessage(type: 'sticker', content: emoji);
    if (!mounted) {
      return;
    }
    setState(() {
      _replyingTo = null;
    });
  }

  Future<void> _pickAndSendImage() async {
    if (_isSending) {
      return;
    }

    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) {
      return;
    }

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
    if (!mounted) {
      return;
    }
    setState(() {
      _replyingTo = null;
    });
  }

  Future<void> _sendMessage({
    required String type,
    required String content,
  }) async {
    if (_isSending) {
      return;
    }

    final authRepository = ref.read(authRepositoryProvider);
    final currentUserAsync = ref.read(currentUserProvider);
    final currentUser = switch (currentUserAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final currentUserId = authRepository.currentUserId;
    if (currentUserId == null || currentUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Please sign in again.')));
      }
      return;
    }

    setState(() {
      _isSending = true;
    });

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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _closeForum(ForumModel forum) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Close forum?'),
        content: const Text('This will close the forum for everyone nearby.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    await ref.read(forumRepositoryProvider).closeForum(forum.id);
    if (!mounted) {
      return;
    }
    await ref.read(forumRepositoryProvider).deleteForumImages(forum.id);
    if (!mounted) {
      return;
    }
    if (mounted) {
      context.go('/forums');
    }
  }

  Future<void> _showStickerPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            for (final emoji in _reactionEmojis)
              InkWell(
                onTap: () {
                  Navigator.of(context).pop();
                  _sendSticker(emoji);
                },
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 28)),
                ),
              ),
          ],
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
      error: (error, stackTrace) =>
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
            title: forum == null
                ? const Text('Loading forum...')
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
                            ),
                          ),
                          if (forum.isVerified) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified, size: 16),
                          ],
                        ],
                      ),
                      ForumActivityIndicator(
                        status: forum.computedStatus,
                        activityLabel: forum.activityLabel,
                        activityColor: forum.activityColor,
                        textStyle: TextStyle(
                          fontSize: 12,
                          color: forum.activityColor,
                        ),
                      ),
                    ],
                  ),
            actions: [
              if (forum != null && currentUserId == forum.hostUid)
                IconButton(
                  onPressed: () => _closeForum(forum),
                  icon: const Icon(Icons.meeting_room_outlined),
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
                      error: (error, stackTrace) =>
                          Center(child: Text(error.toString())),
                      data: (_) {
                        return ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(12),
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
                                isOwnMessage:
                                    message.senderUid == currentUserId,
                                onReply: () {
                                  setState(() {
                                    _replyingTo = message;
                                  });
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
                  if (_replyingTo != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      color: Colors.grey.shade800,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Replying to ${_replyingTo!.senderUsername}',
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _replyingTo!.content.length > 50
                                      ? '${_replyingTo!.content.substring(0, 50)}...'
                                      : _replyingTo!.content,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _replyingTo = null;
                              });
                            },
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _isSending ? null : _pickAndSendImage,
                            icon: const Icon(Icons.image_outlined),
                          ),
                          IconButton(
                            onPressed: _isSending ? null : _showStickerPicker,
                            icon: const Icon(Icons.emoji_emotions_outlined),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              minLines: 1,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                hintText: 'Say something...',
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _msgController.text.trim().isNotEmpty &&
                                    !_isSending
                                ? _sendText
                                : null,
                            icon: _isSending
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (isClosed)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.65),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'This forum has closed 🔒',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: () => context.go('/forums'),
                            child: const Text('Back'),
                          ),
                        ],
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
