import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/message_model.dart';

const _reactionEmojis = [
  '😄', '🔥', '💜', '🎉', '👋',
  '🤔', '😂', '❤️', '🙌', '🎮',
  '🎵', '🌙',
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
    final bubbleColor = isOwnMessage
        ? AppColors.primary
        : AppColors.surfaceCard;
    final contentColor = isOwnMessage
        ? Colors.white
        : AppColors.textPrimary;
    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: isOwnMessage
          ? const Radius.circular(16)
          : const Radius.circular(4),
      bottomRight: isOwnMessage
          ? const Radius.circular(4)
          : const Radius.circular(16),
    );

    return Align(
      alignment: isOwnMessage ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(context),
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! > 300) {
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
              // Sender name (other people only)
              if (!isOwnMessage) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 3),
                  child: Text(
                    message.senderUsername,
                    style: GoogleFonts.inter(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: borderRadius,
                  border: isOwnMessage
                      ? null
                      : Border.all(color: AppColors.borderSubtle, width: 0.8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reply preview
                    if (message.replyToMessageId != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: (isOwnMessage ? Colors.white : AppColors.primary)
                              .withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border(
                            left: BorderSide(
                              color: isOwnMessage
                                  ? Colors.white.withOpacity(0.6)
                                  : AppColors.primary.withOpacity(0.6),
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          '${repliedMessage?.senderUsername ?? 'Unknown'}: ${_previewContent(repliedMessage?.content ?? '')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: contentColor.withOpacity(0.75),
                          ),
                        ),
                      ),
                    ],
                    _buildContent(contentColor),
                  ],
                ),
              ),

              // Reactions
              if (message.reactions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final entry in message.reactions.entries)
                        InkWell(
                          onTap: () => onReact(entry.key),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Text(
                              '${entry.key} ${entry.value.length}',
                              style: GoogleFonts.inter(fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              const SizedBox(height: 3),
              Text(
                DateFormat('HH:mm').format(message.sentAt),
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: AppColors.textMuted,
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
          borderRadius: BorderRadius.circular(10),
          child: CachedNetworkImage(
            imageUrl: message.content,
            fit: BoxFit.cover,
            height: 200,
            width: double.infinity,
            placeholder: (_, __) => Container(
              height: 200,
              color: AppColors.surfaceElevated,
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        );
      case 'sticker':
        return Text(
          message.content,
          style: const TextStyle(fontSize: 48),
        );
      default:
        return Text(
          message.content,
          style: GoogleFonts.inter(color: contentColor, fontSize: 14, height: 1.4),
        );
    }
  }

  Future<void> _showMessageActions(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.reply_outlined),
                  title: Text('Reply', style: GoogleFonts.inter()),
                  onTap: () {
                    Navigator.of(context).pop();
                    onReply();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.emoji_emotions_outlined),
                  title: Text('Add Reaction', style: GoogleFonts.inter()),
                  onTap: () {
                    Navigator.of(context).pop();
                    _showReactionPicker(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showReactionPicker(BuildContext context) async {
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
              GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final emoji in _reactionEmojis)
                    InkWell(
                      onTap: () {
                        Navigator.of(context).pop();
                        onReact(emoji);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: Text(emoji, style: const TextStyle(fontSize: 28)),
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

  String _previewContent(String content) {
    return content.length <= 50 ? content : '${content.substring(0, 50)}...';
  }
}
