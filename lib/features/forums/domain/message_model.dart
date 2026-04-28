class MessageModel {
  const MessageModel({
    required this.id,
    required this.forumId,
    required this.senderUid,
    required this.senderUsername,
    required this.type,
    required this.content,
    this.replyToMessageId,
    required this.reactions,
    required this.sentAt,
  });

  final String id;
  final String forumId;
  final String senderUid;
  final String senderUsername;
  final String type;
  final String content;
  final String? replyToMessageId;
  final Map<String, List<String>> reactions;
  final DateTime sentAt;

  factory MessageModel.fromMap(Map<String, dynamic> map) {
    return MessageModel(
      id: map['id'] as String,
      forumId: map['forum_id'] as String,
      senderUid: map['sender_uid'] as String,
      senderUsername: map['sender_username'] as String,
      type: map['type'] as String,
      content: map['content'] as String,
      replyToMessageId: map['reply_to_message_id'] as String?,
      reactions: (map['reactions'] as Map<String, dynamic>? ?? {}).map(
        (k, v) => MapEntry(k, List<String>.from(v as List)),
      ),
      sentAt: DateTime.parse(map['sent_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'forum_id': forumId,
      'sender_uid': senderUid,
      'sender_username': senderUsername,
      'type': type,
      'content': content,
      'reply_to_message_id': replyToMessageId,
      'reactions': reactions,
      'sent_at': sentAt.toIso8601String(),
    };
  }

  MessageModel copyWith({
    String? id,
    String? forumId,
    String? senderUid,
    String? senderUsername,
    String? type,
    String? content,
    String? replyToMessageId,
    Map<String, List<String>>? reactions,
    DateTime? sentAt,
  }) {
    return MessageModel(
      id: id ?? this.id,
      forumId: forumId ?? this.forumId,
      senderUid: senderUid ?? this.senderUid,
      senderUsername: senderUsername ?? this.senderUsername,
      type: type ?? this.type,
      content: content ?? this.content,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      reactions: reactions ?? this.reactions,
      sentAt: sentAt ?? this.sentAt,
    );
  }
}
