import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

class ForumModel {
  const ForumModel({
    required this.id,
    required this.hostUid,
    required this.name,
    required this.isVerified,
    required this.memberCount,
    required this.lastActivityAt,
    required this.createdAt,
    required this.isClosed,
  });

  final String id;
  final String hostUid;
  final String name;
  final bool isVerified;
  final int memberCount;
  final DateTime lastActivityAt;
  final DateTime createdAt;
  final bool isClosed;

  factory ForumModel.fromMap(Map<String, dynamic> map) {
    return ForumModel(
      id: map['id'] as String,
      hostUid: map['host_uid'] as String,
      name: map['name'] as String,
      isVerified: map['is_verified'] as bool,
      memberCount: map['member_count'] as int,
      lastActivityAt: DateTime.parse(map['last_activity_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      isClosed: map['is_closed'] as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'host_uid': hostUid,
      'name': name,
      'is_verified': isVerified,
      'member_count': memberCount,
      'last_activity_at': lastActivityAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'is_closed': isClosed,
    };
  }

  ForumModel copyWith({
    String? id,
    String? hostUid,
    String? name,
    bool? isVerified,
    int? memberCount,
    DateTime? lastActivityAt,
    DateTime? createdAt,
    bool? isClosed,
  }) {
    return ForumModel(
      id: id ?? this.id,
      hostUid: hostUid ?? this.hostUid,
      name: name ?? this.name,
      isVerified: isVerified ?? this.isVerified,
      memberCount: memberCount ?? this.memberCount,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      createdAt: createdAt ?? this.createdAt,
      isClosed: isClosed ?? this.isClosed,
    );
  }

  String get computedStatus {
    if (isClosed) {
      return 'closed';
    }

    final minutesSince = DateTime.now().difference(lastActivityAt).inMinutes;
    if (minutesSince < 15) {
      return 'buzzing';
    }
    if (minutesSince < 30) {
      return 'getting_cold';
    }
    if (minutesSince < 120) {
      return 'dying';
    }
    return 'closed';
  }

  String get activityLabel {
    switch (computedStatus) {
      case 'buzzing':
        return 'Buzzing 🔥';
      case 'getting_cold':
        return 'Getting Cold 🥶';
      case 'dying':
        return 'Dying 💀';
      default:
        return 'Closed';
    }
  }

  Color get activityColor {
    switch (computedStatus) {
      case 'buzzing':
        return AppColors.primary;
      case 'getting_cold':
        return AppColors.primaryLight;
      case 'dying':
        return AppColors.textMuted;
      default:
        return AppColors.textMuted;
    }
  }
}
