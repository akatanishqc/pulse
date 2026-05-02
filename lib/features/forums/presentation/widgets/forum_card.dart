import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/forum_model.dart';

class ForumCard extends StatelessWidget {
  const ForumCard({super.key, required this.forum});

  final ForumModel forum;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/forums/${forum.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            forum.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (forum.isVerified) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.primary,
                                  AppColors.primaryLight,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '✓ Verified',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    _timeSinceCreated(forum.createdAt),
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Member count pill
                  _StatPill(
                    icon: Icons.people_alt_outlined,
                    label: '${forum.memberCount}',
                  ),
                  const SizedBox(width: 8),
                  ForumActivityIndicator(
                    status: forum.computedStatus,
                    activityLabel: forum.activityLabel,
                    activityColor: forum.activityColor,
                    textStyle: GoogleFonts.inter(
                      color: forum.activityColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeSinceCreated(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes < 0 ? 0 : diff.inMinutes;
      return '${NumberFormat.decimalPattern().format(mins)}m';
    }
    final hours = diff.inHours < 0 ? 0 : diff.inHours;
    return '${NumberFormat.decimalPattern().format(hours)}h';
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ForumActivityIndicator extends StatefulWidget {
  const ForumActivityIndicator({
    super.key,
    required this.status,
    required this.activityLabel,
    required this.activityColor,
    this.textStyle,
  });

  final String status;
  final String activityLabel;
  final Color activityColor;
  final TextStyle? textStyle;

  @override
  State<ForumActivityIndicator> createState() => _ForumActivityIndicatorState();
}

class _ForumActivityIndicatorState extends State<ForumActivityIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _syncAnimation(widget.status);
  }

  @override
  void didUpdateWidget(covariant ForumActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _syncAnimation(widget.status);
    }
  }

  void _syncAnimation(String status) {
    if (status == 'buzzing') {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBuzzing = widget.status == 'buzzing';

    return AnimatedBuilder(
      animation: _opacityAnimation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: isBuzzing ? _opacityAnimation.value : 1.0,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isBuzzing ? widget.activityColor : AppColors.textMuted,
                  shape: BoxShape.circle,
                  boxShadow: isBuzzing
                      ? [
                          BoxShadow(
                            color: widget.activityColor.withOpacity(0.5),
                            blurRadius: 4,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(widget.activityLabel, style: widget.textStyle),
          ],
        );
      },
    );
  }
}
