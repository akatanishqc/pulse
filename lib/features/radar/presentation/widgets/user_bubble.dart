import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../domain/nearby_user.dart';

class UserBubble extends StatelessWidget {
  const UserBubble({super.key, required this.nearbyUser, required this.onTap});

  final NearbyUser nearbyUser;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = _radiusForTier(nearbyUser.proximityTier);
    final borderColor = _borderColorForTier(nearbyUser.proximityTier);
    final borderWidth = _borderWidthForTier(nearbyUser.proximityTier);
    final glowShadow = _shadowForTier(nearbyUser.proximityTier);

    final username = nearbyUser.pulseUser?.username ?? nearbyUser.shortUserId;
    final status = nearbyUser.broadcastStatus;
    final photoUrl = nearbyUser.pulseUser?.photoUrl;
    final initials = _buildInitials(nearbyUser.pulseUser?.username);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: glowShadow == null ? null : [glowShadow],
            ),
            child: CircleAvatar(
              radius: radius,
              backgroundColor: const Color(0xFF1A1A2E),
              backgroundImage: photoUrl != null
                  ? CachedNetworkImageProvider(photoUrl)
                  : null,
              child: photoUrl == null
                  ? Text(
                      initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 96,
            child: Text(
              username,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (status != null) ...[
            const SizedBox(height: 2),
            SizedBox(
              width: 96,
              child: Text(
                status,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFA09EFF),
                  fontSize: 9,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  double _radiusForTier(String tier) {
    switch (tier) {
      case 'immediate':
        return 30;
      case 'near':
        return 22;
      default:
        return 16;
    }
  }

  Color _borderColorForTier(String tier) {
    switch (tier) {
      case 'immediate':
        return const Color(0xFF7C6FFF);
      case 'near':
        return const Color(0xFFA09EFF);
      default:
        return const Color(0xFF555577);
    }
  }

  double _borderWidthForTier(String tier) {
    switch (tier) {
      case 'immediate':
        return 3;
      case 'near':
        return 2;
      default:
        return 1;
    }
  }

  BoxShadow? _shadowForTier(String tier) {
    switch (tier) {
      case 'immediate':
        return BoxShadow(
          color: const Color(0xFF7C6FFF).withOpacity(0.6),
          blurRadius: 8,
        );
      case 'near':
        return BoxShadow(
          color: const Color(0xFFA09EFF).withOpacity(0.4),
          blurRadius: 4,
        );
      default:
        return null;
    }
  }

  String _buildInitials(String? username) {
    if (username == null || username.trim().isEmpty) {
      return '?';
    }

    final trimmed = username.trim();
    final end = trimmed.length >= 2 ? 2 : trimmed.length;
    return trimmed.substring(0, end).toUpperCase();
  }
}
