import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

class PulseAvatar extends StatelessWidget {
  const PulseAvatar({
    super.key,
    required this.photoUrl,
    required this.username,
    required this.radius,
    this.showBorder = false,
  });

  final String? photoUrl;
  final String username;
  final double radius;
  final bool showBorder;

  static const List<Color> _avatarColors = [
    Color(0xFF5C6BC0),
    Color(0xFF26A69A),
    Color(0xFFEF5350),
    Color(0xFFAB47BC),
    Color(0xFF42A5F5),
    Color(0xFF7E57C2),
    Color(0xFFFF7043),
    Color(0xFF66BB6A),
  ];

  @override
  Widget build(BuildContext context) {
    final colorIndex =
        username.codeUnits.fold<int>(0, (a, b) => a + b) % _avatarColors.length;
    final trimmed = username.trim();
    final initials = trimmed.isEmpty
        ? '?'
        : trimmed
            .substring(0, trimmed.length >= 2 ? 2 : 1)
            .toUpperCase();

    Widget avatar;

    if (photoUrl != null) {
      avatar = CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(photoUrl!),
        backgroundColor: AppColors.surfaceCard,
      );
    } else {
      avatar = CircleAvatar(
        radius: radius,
        backgroundColor: _avatarColors[colorIndex],
        child: Text(
          initials,
          style: TextStyle(
            color: Colors.white,
            fontSize: radius * 0.68,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    if (showBorder) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.primary.withOpacity(0.4),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.2),
              blurRadius: 12,
            ),
          ],
        ),
        child: avatar,
      );
    }

    return avatar;
  }
}
