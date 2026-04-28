class AppConstants {
  // BLE
  static const String pulseServiceUUID = '12345678-1234-1234-1234-123456789ABC';

  // Forum lifecycle (minutes)
  static const int forumInactivityMinutes = 120;
  static const int forumDyingThresholdMinutes = 60;
  static const int forumColdThresholdMinutes = 30;
  static const int forumBuzzingThresholdMinutes = 15;

  // Profile
  static const int maxStatusTags = 3;
  static const int maxStatusLength = 60;
  static const int maxForumNameLength = 40;

  // Supabase table names
  static const String tableUsers = 'users';
  static const String tableForums = 'forums';
  static const String tableMessages = 'messages';
  static const String tableVerificationRequests = 'verification_requests';

  // Supabase storage buckets
  static const String bucketProfilePhotos = 'profile_photos';
  static const String bucketForumImages = 'forum_images';
}
