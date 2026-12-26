import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Offset;

import 'models.dart';

/// Repository seam (NFR-10): screens depend only on this, not the backend.
abstract interface class DuodleBackend {
  bool get moodVisible;
  set moodVisible(bool value);
  bool get notificationPreview;
  set notificationPreview(bool value);
  bool get vibration;
  set vibration(bool value);
  bool get appLockEnabled;
  set appLockEnabled(bool value);

  void updateProfile(UserProfile user);

  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
  });
  Future<UserProfile> login({required String email, required String password});

  /// Null when no session is persisted across starts.
  Future<UserProfile?> restoredUser();
  Future<void> resetPassword(String email);
  Future<void> changePassword({
    required String email,
    required String current,
    required String next,
  });
  Future<void> logout();

  Future<InviteInfo> createInvite(UserProfile creator);
  InviteInfo? pendingInviteOf(String userId);
  Future<InvitePreview> previewInvite(String code);
  Future<Couple> acceptInvite({
    required UserProfile acceptor,
    required String code,
  });
  void cancelInvite(String code, String creatorId);

  /// Refreshes the local cache before the sync reads below.
  Future<void> syncRoom();

  Couple? coupleOf(String userId);
  UserProfile? userOf(String userId);
  int daysTogether(Couple couple);
  List<MoodEntry> todaysMoods(Couple couple);

  Future<MoodEntry> upsertMood({
    required UserProfile author,
    required Couple couple,
    required MoodCode mood,
    String? note,
  });
  Future<void> deleteMood({
    required UserProfile author,
    required Couple couple,
  });

  Future<Letter> sendLetter({
    required UserProfile sender,
    required Couple couple,
    required String body,
    String? operationUuid,
  });
  List<Letter> lettersOf(Couple couple);
  Letter? letterById(String letterId);
  Future<void> deleteLetter({
    required UserProfile user,
    required String letterId,
  });
  void markRead(String letterId);

  Set<NotificationCategory> preferencesOf(String userId);
  void setPreference(
    String userId,
    NotificationCategory category,
    bool enabled,
  );

  bool get memoryReadFailed;
  List<Memory> memoriesOf(Couple couple);
  Memory? memoryById(String id);
  Future<Memory> addMemory({
    required UserProfile author,
    required Couple couple,
    required DateTime memoryDate,
    String? title,
    String? caption,
    List<Uint8List> photos = const [],
    bool share = false,
    List<String> tags = const [],
  });
  Future<Memory> updateMemory({
    required UserProfile user,
    required String memoryId,
    required int expectedVersion,
    DateTime? memoryDate,
    String? title,
    String? caption,
    List<Uint8List>? photos,
    bool share = false,
    List<String>? tags,
  });
  Future<void> deleteMemory({
    required UserProfile user,
    required String memoryId,
  });

  List<CalendarEvent> eventsOf(Couple couple);
  CalendarEvent? eventById(String id);
  Future<CalendarEvent> upsertEvent({
    required UserProfile author,
    required Couple couple,
    required String title,
    required DateTime localDate,
    String? note,
    TimeOfDayValue? startTime,
    DateTime? reminderAt,
    String? eventId,
    int? expectedVersion,
  });
  Future<void> deleteEvent({required String eventId});

  List<BucketItem> bucketItemsOf(Couple couple);
  BucketItem? bucketById(String id);
  Future<BucketItem> addBucketItem({
    required UserProfile author,
    required Couple couple,
    required String title,
  });
  Future<BucketItem> updateBucketItem({
    required String itemId,
    required int expectedVersion,
    String? title,
    bool? completed,
    String? completedBy,
  });
  Future<void> deleteBucketItem({required String itemId});

  List<Doodle> doodlesOf(
    Couple couple,
    String userId, {
    DoodleFilter? filter,
  });
  Doodle? doodleById(String id);
  Future<Doodle> saveDoodle({
    required UserProfile author,
    required Couple couple,
    required List<List<Offset>> lines,
    required DoodleMode mode,
  });
  Future<void> deleteDoodle({
    required UserProfile user,
    required String doodleId,
  });

  Future<List<LiveLocation>> fetchLiveLocations(String coupleId);
  Future<void> upsertLiveLocation(LiveLocation location);
  Future<void> clearLiveLocation({
    required String coupleId,
    required String userId,
  });
  Stream<List<LiveLocation>> watchLiveLocations(String coupleId);

  Future<void> unpair(UserProfile user);
  Future<String> requestAccountDeletion(UserProfile user);
}
