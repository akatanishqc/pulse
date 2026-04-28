import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../profile/domain/user_model.dart';
import '../domain/nearby_user.dart';

part 'radar_repository.g.dart';

class RadarRepository {
  final Map<String, PulseUser?> _cache = {};

  Future<PulseUser?> getUserByShortId(String shortUserId) async {
    if (_cache.containsKey(shortUserId)) {
      return _cache[shortUserId];
    }

    final data = await supabase
        .from(AppConstants.tableUsers)
        .select()
        .filter('id', 'like', '$shortUserId%')
        .maybeSingle();

    final user = data == null ? null : PulseUser.fromMap(data);
    _cache[shortUserId] = user;
    return user;
  }

  Future<List<NearbyUser>> enrichNearbyUsers(List<NearbyUser> rawUsers) async {
    final enriched = <NearbyUser>[];

    for (final user in rawUsers) {
      final pulseUser = await getUserByShortId(user.shortUserId);
      enriched.add(user.copyWith(pulseUser: pulseUser));
    }

    return enriched;
  }
}

@riverpod
RadarRepository radarRepository(Ref ref) {
  return RadarRepository();
}
