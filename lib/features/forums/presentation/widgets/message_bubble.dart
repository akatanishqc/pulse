import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/message_model.dart';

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

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.repliedMessage,
    required this.isOwnMessage,
    required this.onReply,
    required this.onReact,
  });

  final MessageModel message;
  final MessageModel? repliedMessage;
  final bool isOwnMessage;
  final VoidCallback onReply;
  final Future<void> Function(String emoji) onReact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bubbleColor = isOwnMessage
        ? theme.colorScheme.primary
        : theme.colorScheme.surface;
    final contentColor = isOwnMessage
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;

    return Align(
      alignment: isOwnMessage ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(context),
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null &&
              details.primaryVelocity! > 300) {
            onReply();
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Column(
            crossAxisAlignment: isOwnMessage
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.replyToMessageId != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '↩ ${repliedMessage?.senderUsername ?? 'Unknown'}: ${_previewContent(repliedMessage?.content ?? '')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: contentColor),
                        ),
                      ),
                    _buildContent(contentColor),
                  ],
                ),
              ),
              if (message.reactions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in message.reactions.entries)
                        InkWell(
                          onTap: () => onReact(entry.key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text('${entry.key} ${entry.value.length}'),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                DateFormat('HH:mm').format(message.sentAt),
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(Color contentColor) {
    switch (message.type) {
      case 'image':
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: message.content,
            fit: BoxFit.cover,
            height: 200,
            width: double.infinity,
          ),
        );
      case 'sticker':
        return Text(message.content, style: const TextStyle(fontSize: 48));
      default:
        return Text(message.content, style: TextStyle(color: contentColor));
    }
  }

  Future<void> _showMessageActions(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.reply),
                title: const Text('Reply'),
                onTap: () {
                  Navigator.of(context).pop();
                  onReply();
                },
              ),
              ListTile(
                leading: const Icon(Icons.emoji_emotions_outlined),
                title: const Text('React'),
                onTap: () {
                  Navigator.of(context).pop();
                  _showReactionPicker(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showReactionPicker(BuildContext context) async {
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
                  onReact(emoji);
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

  String _previewContent(String content) {
    if (content.length <= 50) {
      return content;
    }
    return '${content.substring(0, 50)}...';
  }
}
