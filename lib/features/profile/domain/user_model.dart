class PulseUser {
  const PulseUser({
    required this.id,
    required this.username,
    this.photoUrl,
    this.status,
    this.tags = const [],
    this.isGhostMode = false,
    this.isAdmin = false,
    required this.createdAt,
  }) : assert(tags.length <= 3, 'tags max length is 3');

  final String id;
  final String username;
  final String? photoUrl;
  final String? status;
  final List<String> tags;
  final bool isGhostMode;
  final bool isAdmin;
  final DateTime createdAt;

  factory PulseUser.fromMap(Map<String, dynamic> map) {
    final rawCreatedAt = map['created_at'];
    return PulseUser(
      id: map['id'] as String,
      username: map['username'] as String,
      photoUrl: map['photo_url'] as String?,
      status: map['status'] as String?,
      tags: (map['tags'] as List<dynamic>? ?? const [])
          .map((tag) => tag.toString())
          .toList(),
      isGhostMode: (map['is_ghost_mode'] as bool?) ?? false,
      isAdmin: (map['is_admin'] as bool?) ?? false,
      createdAt: rawCreatedAt is DateTime
          ? rawCreatedAt
          : DateTime.parse(rawCreatedAt as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'photo_url': photoUrl,
      'status': status,
      'tags': tags,
      'is_ghost_mode': isGhostMode,
      'is_admin': isAdmin,
    };
  }

  PulseUser copyWith({
    String? id,
    String? username,
    String? photoUrl,
    String? status,
    List<String>? tags,
    bool? isGhostMode,
    bool? isAdmin,
    DateTime? createdAt,
  }) {
    return PulseUser(
      id: id ?? this.id,
      username: username ?? this.username,
      photoUrl: photoUrl ?? this.photoUrl,
      status: status ?? this.status,
      tags: tags ?? this.tags,
      isGhostMode: isGhostMode ?? this.isGhostMode,
      isAdmin: isAdmin ?? this.isAdmin,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
