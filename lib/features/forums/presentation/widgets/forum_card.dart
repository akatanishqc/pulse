import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../domain/forum_model.dart';

class ForumCard extends StatelessWidget {
  const ForumCard({super.key, required this.forum});

  final ForumModel forum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/forums/${forum.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            forum.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (forum.isVerified)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7C6FFF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '✓ Verified',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${forum.memberCount} members',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withOpacity(0.75),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ForumActivityIndicator(
                      status: forum.computedStatus,
                      activityLabel: forum.activityLabel,
                      activityColor: forum.activityColor,
                      textStyle: TextStyle(
                        color: forum.activityColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _timeSinceCreated(forum.createdAt),
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withOpacity(0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeSinceCreated(DateTime createdAt) {
    final now = DateTime.now();
    final diff = now.difference(createdAt);
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes < 0 ? 0 : diff.inMinutes;
      return '${NumberFormat.decimalPattern().format(mins)}m ago';
    }

    final hours = diff.inHours < 0 ? 0 : diff.inHours;
    return '${NumberFormat.decimalPattern().format(hours)}h ago';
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
      duration: const Duration(milliseconds: 1500),
    );
    _opacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.3,
    ).animate(_controller);
    _syncAnimationWithStatus(widget.status);
  }

  @override
  void didUpdateWidget(covariant ForumActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _syncAnimationWithStatus(widget.status);
    }
  }

  void _syncAnimationWithStatus(String status) {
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
    final dotColor = isBuzzing ? widget.activityColor : const Color(0xFF888888);

    return AnimatedBuilder(
      animation: _opacityAnimation,
      builder: (context, child) {
        final opacity = isBuzzing ? _opacityAnimation.value : 1.0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: opacity,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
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
