import '../../profile/domain/user_model.dart';

class NearbyUser {
  const NearbyUser({
    required this.shortUserId,
    required this.rssi,
    required this.proximityTier,
    this.broadcastStatus,
    this.pulseUser,
  });

  final String shortUserId;
  final int rssi;
  final String proximityTier;
  final String? broadcastStatus;
  final PulseUser? pulseUser;

  NearbyUser copyWith({
    String? shortUserId,
    int? rssi,
    String? proximityTier,
    String? broadcastStatus,
    PulseUser? pulseUser,
  }) {
    return NearbyUser(
      shortUserId: shortUserId ?? this.shortUserId,
      rssi: rssi ?? this.rssi,
      proximityTier: proximityTier ?? this.proximityTier,
      broadcastStatus: broadcastStatus ?? this.broadcastStatus,
      pulseUser: pulseUser ?? this.pulseUser,
    );
  }
}
