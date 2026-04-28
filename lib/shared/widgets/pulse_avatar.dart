import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class PulseAvatar extends StatelessWidget {
  const PulseAvatar({
    super.key,
    required this.photoUrl,
    required this.username,
    required this.radius,
  });

  final String? photoUrl;
  final String username;
  final double radius;

  static const List<Color> avatarColors = [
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
    if (photoUrl != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(photoUrl!),
      );
    }

    final colorIndex =
        username.codeUnits.fold<int>(0, (a, b) => a + b) % avatarColors.length;
    final trimmed = username.trim();
    final initials = trimmed.isEmpty
        ? '?'
        : trimmed.substring(0, trimmed.length >= 2 ? 2 : 1).toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: avatarColors[colorIndex],
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.7,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
