import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/pulse_avatar.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/user_model.dart';
import '../data/ble_service.dart';
import '../data/radar_repository.dart';
import '../domain/nearby_user.dart';
import 'widgets/sonar_painter.dart';
import 'widgets/user_bubble.dart';

final radarNotifierProvider =
    AsyncNotifierProvider<RadarNotifier, List<NearbyUser>>(RadarNotifier.new);

class RadarNotifier extends AsyncNotifier<List<NearbyUser>> {
  StreamSubscription<List<NearbyUser>>? _scanSubscription;
  String? _advertisingKey;

  @override
  Future<List<NearbyUser>> build() async {
    final currentUser = ref.watch(currentUserProvider).value;
    final bleService = ref.read(bleServiceProvider);
    final radarRepository = ref.read(radarRepositoryProvider);

    ref.onDispose(() {
      _scanSubscription?.cancel();
      bleService.stopScanning();
      bleService.stopAdvertising();
    });

    _syncAdvertising(currentUser, bleService);

    _scanSubscription ??= bleService.startScanning().listen(
      (rawUsers) {
        unawaited(_enrichAndPublish(rawUsers, radarRepository));
      },
      onError: (Object error, StackTrace stackTrace) {
        state = const AsyncData(<NearbyUser>[]);
      },
    );

    return [];
  }

  void _syncAdvertising(PulseUser? currentUser, BleService bleService) {
    if (currentUser == null || currentUser.isGhostMode) {
      if (_advertisingKey != null) {
        unawaited(bleService.stopAdvertising());
        _advertisingKey = null;
      }
      return;
    }

    final shortUserId = currentUser.id.substring(0, 8);
    final key = '$shortUserId|${currentUser.status ?? ''}';
    if (_advertisingKey == key) return;

    _advertisingKey = key;
    unawaited(bleService.startAdvertising(shortUserId, currentUser.status));
  }

  Future<void> _enrichAndPublish(
    List<NearbyUser> rawUsers,
    RadarRepository radarRepository,
  ) async {
    final enrichedUsers = await radarRepository.enrichNearbyUsers(rawUsers);
    state = AsyncData(enrichedUsers);
  }
}

class RadarScreen extends ConsumerStatefulWidget {
  const RadarScreen({super.key});

  @override
  ConsumerState<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends ConsumerState<RadarScreen> {
  @override
  Widget build(BuildContext context) {
    final radarAsync = ref.watch(radarNotifierProvider);
    final currentUserAsync = ref.watch(currentUserProvider);
    final currentUser = currentUserAsync.value;
    final nearbyUsers = switch (radarAsync) {
      AsyncData(:final value) => value,
      _ => const <NearbyUser>[],
    };
    final isLoading = switch (radarAsync) {
      AsyncLoading() => true,
      _ => false,
    };

    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SizedBox.expand(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cx = constraints.maxWidth / 2;
                final cy = constraints.maxHeight / 2;
                final count = nearbyUsers.length;

                return Stack(
                  children: [
                    const Positioned.fill(child: _RadarBackgroundLayer()),

                    for (var i = 0; i < nearbyUsers.length; i++)
                      Positioned(
                        left: _xForUser(cx, count, i, nearbyUsers[i]),
                        top: _yForUser(cy, count, i, nearbyUsers[i]),
                        child: UserBubble(
                          nearbyUser: nearbyUsers[i],
                          onTap: () => _showUserProfile(context, nearbyUsers[i]),
                        ),
                      ),

                    // Top header
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PULSE RADAR',
                                    style: GoogleFonts.inter(
                                      color: AppColors.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      if (isLoading) ...[
                                        SizedBox(
                                          width: 8,
                                          height: 8,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color:
                                                AppColors.primary.withOpacity(0.7),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ] else ...[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: AppColors.success,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.success
                                                    .withOpacity(0.5),
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        isLoading ? 'initializing...' : 'scanning',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textMuted,
                                          fontSize: 10,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Spacer(),
                              _GhostModeButton(
                                currentUser: currentUser,
                                onToggle: (user) => _toggleGhostMode(user),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Bottom status bar
                    Positioned(
                      bottom: 16,
                      left: 40,
                      right: 40,
                      child: SafeArea(
                        top: false,
                        child: _StatusBar(
                          nearbyCount: nearbyUsers.length,
                          isLoading: isLoading,
                          isGhostMode: currentUser?.isGhostMode ?? false,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  double _xForUser(double cx, int count, int index, NearbyUser nearbyUser) {
    final angle = (index / math.max(count, 1)) * 2 * math.pi;
    final distance = switch (nearbyUser.proximityTier) {
      'immediate' => 90.0,
      'near' => 170.0,
      _ => 250.0,
    };
    return cx + distance * math.cos(angle) - 30;
  }

  double _yForUser(double cy, int count, int index, NearbyUser nearbyUser) {
    final angle = (index / math.max(count, 1)) * 2 * math.pi;
    final distance = switch (nearbyUser.proximityTier) {
      'immediate' => 90.0,
      'near' => 170.0,
      _ => 250.0,
    };
    return cy + distance * math.sin(angle) - 30;
  }

  Future<void> _toggleGhostMode(PulseUser currentUser) async {
    final nextGhostMode = !currentUser.isGhostMode;
    await ref
        .read(profileRepositoryProvider)
        .updateGhostMode(currentUser.id, nextGhostMode);
    if (!mounted) return;

    final bleService = ref.read(bleServiceProvider);
    if (nextGhostMode) {
      await bleService.stopAdvertising();
    } else {
      await bleService.startAdvertising(
        currentUser.id.substring(0, 8),
        currentUser.status,
      );
    }
    if (!mounted) return;
    ref.invalidate(currentUserProvider);
  }

  Future<void> _showUserProfile(BuildContext context, NearbyUser nearbyUser) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final user = nearbyUser.pulseUser;
        final displayName = user?.username ?? nearbyUser.shortUserId;
        final status = nearbyUser.broadcastStatus ?? user?.status;
        final tags = user?.tags ?? const <String>[];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                PulseAvatar(
                  photoUrl: user?.photoUrl,
                  username: displayName,
                  radius: 42,
                ),
                const SizedBox(height: 14),
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (status != null && status.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.primary.withOpacity(0.3),
                      ),
                    ),
                    child: Text(
                      status,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: AppColors.primaryLight,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final tag in tags)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            '#$tag',
                            style: GoogleFonts.inter(
                              color: AppColors.primaryLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),

                // Proximity badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _tierColor(nearbyUser.proximityTier).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _tierColor(nearbyUser.proximityTier).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bluetooth_searching,
                        size: 12,
                        color: _tierColor(nearbyUser.proximityTier),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        nearbyUser.proximityTier.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: _tierColor(nearbyUser.proximityTier),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _tierColor(String tier) {
    switch (tier) {
      case 'immediate':
        return AppColors.primary;
      case 'near':
        return AppColors.primaryLight;
      default:
        return AppColors.textMuted;
    }
  }
}

class _GhostModeButton extends StatelessWidget {
  const _GhostModeButton({
    required this.currentUser,
    required this.onToggle,
  });

  final PulseUser? currentUser;
  final void Function(PulseUser user) onToggle;

  @override
  Widget build(BuildContext context) {
    final isGhost = currentUser?.isGhostMode ?? false;

    return GestureDetector(
      onTap: currentUser == null ? null : () => onToggle(currentUser!),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isGhost
              ? AppColors.surfaceCard
              : AppColors.primary.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isGhost ? AppColors.borderSubtle : AppColors.primary.withOpacity(0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isGhost ? Icons.visibility_off : Icons.visibility,
              size: 16,
              color: isGhost ? AppColors.textMuted : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              isGhost ? 'Hidden' : 'Visible',
              style: GoogleFonts.inter(
                color: isGhost ? AppColors.textMuted : AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.nearbyCount,
    required this.isLoading,
    required this.isGhostMode,
  });

  final int nearbyCount;
  final bool isLoading;
  final bool isGhostMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isGhostMode) ...[
            Icon(Icons.visibility_off, size: 13, color: AppColors.textMuted),
            const SizedBox(width: 7),
            Text(
              'Ghost mode — you are hidden',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ] else ...[
            Icon(Icons.bluetooth_searching, size: 13, color: AppColors.primary),
            const SizedBox(width: 7),
            Text(
              nearbyCount == 0 && !isLoading
                  ? 'No one nearby yet'
                  : nearbyCount == 0
                      ? 'Searching...'
                      : '$nearbyCount ${nearbyCount == 1 ? 'person' : 'people'} nearby',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: nearbyCount > 0
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RadarBackgroundLayer extends StatelessWidget {
  const _RadarBackgroundLayer();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: SonarBackground()),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.8,
                  colors: [
                    AppColors.primary.withOpacity(0.04),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
