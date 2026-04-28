import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/widgets/pulse_avatar.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/user_model.dart';
import '../data/ble_service.dart';
import '../data/radar_repository.dart';
import '../domain/nearby_user.dart';
import 'widgets/sonar_painter.dart';
import 'widgets/user_bubble.dart';

part 'radar_screen.g.dart';

@riverpod
class RadarNotifier extends _$RadarNotifier {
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
    if (_advertisingKey == key) {
      return;
    }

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
    final AsyncValue<List<NearbyUser>> radarAsync = ref.watch(
      radarNotifierProvider,
    );
    final currentUserAsync = ref.watch(currentUserProvider);
    final currentUser = currentUserAsync.value;
    final nearbyUsers = switch (ref.watch(radarNotifierProvider)) {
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
      backgroundColor: const Color(0xFF05050F),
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
                    const Positioned.fill(
                      child: _RadarBackgroundLayer(),
                    ),
                    for (var index = 0; index < nearbyUsers.length; index++)
                      Positioned(
                        left: _xForUser(
                          cx,
                          count,
                          index,
                          nearbyUsers[index],
                        ),
                        top: _yForUser(
                          cy,
                          count,
                          index,
                          nearbyUsers[index],
                        ),
                        child: UserBubble(
                          nearbyUser: nearbyUsers[index],
                          onTap: () => _showUserProfile(
                            context,
                            nearbyUsers[index],
                          ),
                        ),
                      ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PULSE RADAR',
                                    style: TextStyle(
                                      color: Color(0xFF7C6FFF),
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 3,
                                    ),
                                  ),
                                  Text(
                                    'scanning...',
                                    style: TextStyle(
                                      color: Color(0xFF555577),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A1A2E),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFF7C6FFF)
                                        .withOpacity(0.3),
                                  ),
                                ),
                                padding: const EdgeInsets.all(8),
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: Icon(
                                    currentUser?.isGhostMode == true
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                  color: currentUser?.isGhostMode == true
                                      ? Colors.grey
                                      : const Color(0xFF7C6FFF),
                                  onPressed: currentUser == null
                                      ? null
                                      : () => _toggleGhostMode(currentUser),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 16,
                      left: 40,
                      right: 40,
                      child: SafeArea(
                        top: false,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A2E).withOpacity(0.9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF7C6FFF).withOpacity(0.2),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.bluetooth_searching,
                                size: 12,
                                color: Color(0xFF7C6FFF),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                nearbyUsers.isEmpty && !isLoading
                                    ? 'No one nearby yet 👻'
                                    : 'BLE active • ${nearbyUsers.length} user(s) nearby',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF888899),
                                ),
                              ),
                            ],
                          ),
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

  double _xForUser(
    double cx,
    int count,
    int index,
    NearbyUser nearbyUser,
  ) {
    final angle = (index / math.max(count, 1)) * 2 * math.pi;
    final distance = switch (nearbyUser.proximityTier) {
      'immediate' => 90.0,
      'near' => 170.0,
      _ => 250.0,
    };
    return cx + distance * math.cos(angle) - 30;
  }

  double _yForUser(
    double cy,
    int count,
    int index,
    NearbyUser nearbyUser,
  ) {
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
    await ref.read(profileRepositoryProvider).updateGhostMode(
          currentUser.id,
          nextGhostMode,
        );
    if (!mounted) {
      return;
    }

    final bleService = ref.read(bleServiceProvider);
    if (nextGhostMode) {
      await bleService.stopAdvertising();
    } else {
      await bleService.startAdvertising(
          currentUser.id.substring(0, 8), currentUser.status);
    }
    if (!mounted) {
      return;
    }

    ref.invalidate(currentUserProvider);
  }

  Future<void> _showUserProfile(
    BuildContext context,
    NearbyUser nearbyUser,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141427),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final user = nearbyUser.pulseUser;
        final displayName = user?.username ?? nearbyUser.shortUserId;
        final status = nearbyUser.broadcastStatus ?? user?.status;
        final tags = user?.tags ?? const <String>[];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PulseAvatar(
                  photoUrl: user?.photoUrl,
                  username: displayName,
                  radius: 40,
                ),
                const SizedBox(height: 16),
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (status != null && status.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFA09EFF),
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final tag in tags)
                        Chip(
                          label: Text('#$tag'),
                          backgroundColor: const Color(0xFF1D1D33),
                          labelStyle: const TextStyle(color: Colors.white),
                        ),
                    ],
                  ),
                ],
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
}

final radarNotifierProvider = radarProvider;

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
                    const Color(0xFF7C6FFF).withOpacity(0.05),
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
