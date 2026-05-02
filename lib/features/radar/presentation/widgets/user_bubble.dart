import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/nearby_user.dart';

class UserBubble extends StatefulWidget {
  const UserBubble({
    super.key,
    required this.nearbyUser,
    required this.onTap,
  });

  final NearbyUser nearbyUser;
  final VoidCallback onTap;

  @override
  State<UserBubble> createState() => _UserBubbleState();
}

class _UserBubbleState extends State<UserBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;
  late final Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _glowAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    if (widget.nearbyUser.proximityTier == 'immediate') {
      _glowController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant UserBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nearbyUser.proximityTier == 'immediate') {
      if (!_glowController.isAnimating) _glowController.repeat(reverse: true);
    } else {
      _glowController.stop();
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = widget.nearbyUser.proximityTier;
    final radius = _radiusForTier(tier);
    final borderColor = _borderColorForTier(tier);
    final borderWidth = _borderWidthForTier(tier);
    final username =
        widget.nearbyUser.pulseUser?.username ?? widget.nearbyUser.shortUserId;
    final status = widget.nearbyUser.broadcastStatus;
    final photoUrl = widget.nearbyUser.pulseUser?.photoUrl;
    final initials = _buildInitials(widget.nearbyUser.pulseUser?.username);

    return GestureDetector(
      onTap: widget.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _glowAnimation,
            builder: (context, child) {
              final glowOpacity =
                  tier == 'immediate' ? _glowAnimation.value * 0.7 : 0.0;
              return Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: borderWidth),
                  boxShadow: glowOpacity > 0
                      ? [
                          BoxShadow(
                            color: borderColor.withOpacity(glowOpacity),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ]
                      : tier == 'near'
                          ? [
                              BoxShadow(
                                color: borderColor.withOpacity(0.3),
                                blurRadius: 6,
                              ),
                            ]
                          : null,
                ),
                child: child,
              );
            },
            child: CircleAvatar(
              radius: radius,
              backgroundColor: AppColors.surfaceCard,
              backgroundImage: photoUrl != null
                  ? CachedNetworkImageProvider(photoUrl)
                  : null,
              child: photoUrl == null
                  ? Text(
                      initials,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: radius * 0.55,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 88,
            child: Text(
              username,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (status != null && status.isNotEmpty) ...[
            const SizedBox(height: 2),
            SizedBox(
              width: 88,
              child: Text(
                status,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: AppColors.primaryLight,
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
        return AppColors.primary;
      case 'near':
        return AppColors.primaryLight;
      default:
        return AppColors.textMuted;
    }
  }

  double _borderWidthForTier(String tier) {
    switch (tier) {
      case 'immediate':
        return 2.5;
      case 'near':
        return 1.5;
      default:
        return 1.0;
    }
  }

  String _buildInitials(String? username) {
    if (username == null || username.trim().isEmpty) return '?';
    final trimmed = username.trim();
    return trimmed
        .substring(0, trimmed.length >= 2 ? 2 : trimmed.length)
        .toUpperCase();
  }
}
