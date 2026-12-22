/// Domain models for the P0/P1 features (F01–F11).
/// Server IDs are UUIDs in production; the mock backend generates simple ids.
library;

import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:material_ui/material_ui.dart' show IconData, Icons;

/// Plain hour/minute value for timed agenda entries. Kept framework-free so
/// the data layer does not depend on Flutter widgets (NFR-10).
class TimeOfDayValue {
  const TimeOfDayValue(this.hour, this.minute);
  final int hour;
  final int minute;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.email,
    this.username,
    this.avatarColor,
  });

  final String id;
  final String displayName;
  final String email;

  /// FR-28: unique, case-insensitive, not publicly searchable.
  final String? username;
  final int? avatarColor;

  UserProfile copyWith({String? displayName, String? username}) => UserProfile(
    id: id,
    displayName: displayName ?? this.displayName,
    email: email,
    username: username ?? this.username,
    avatarColor: avatarColor,
  );
}

/// BR-01: couple state lifecycle.
enum CoupleState { pending, active, revoked, purgePending, purged }

class Couple {
  const Couple({
    required this.id,
    required this.state,
    this.relationshipStartDate,
    this.partnerName,
    this.partnerId,
  });

  final String id;
  final CoupleState state;
  final DateTime? relationshipStartDate;
  final String? partnerName;
  final String? partnerId;
}

class MoodEntry {
  const MoodEntry({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.moodCode,
    required this.localDate,
    this.note,
    this.updatedAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String moodCode;
  final DateTime localDate;
  final String? note;
  final DateTime? updatedAt;
}

/// FR-10: delivery status; never claims read/delivered from push.
enum LetterStatus { pending, sent, failed }

class Letter {
  const Letter({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.body,
    required this.createdAt,
    this.status = LetterStatus.sent,
    this.read = false,
    this.operationUuid,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String body;
  final DateTime createdAt;
  final LetterStatus status;
  final bool read;
  final String? operationUuid;
}

/// Simplified activity feed entry for the Home screen.
class ActivityItem {
  const ActivityItem({
    required this.id,
    required this.icon,
    required this.label,
    required this.when,
  });

  final String id;
  final IconData icon;
  final String label;
  final DateTime when;
}

/// Six 2D mood expressions per PRD-Design section 4.4.
enum MoodCode {
  calm('Tenang', Icons.spa_outlined),
  happy('Senang', Icons.sentiment_satisfied_outlined),
  hug('Butuh pelukan', Icons.volunteer_activism_outlined),
  energy('Penuh energi', Icons.bolt_outlined),
  tired('Lelah', Icons.bed_outlined),
  sad('Sedih', Icons.cloud_outlined);

  const MoodCode(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Notification categories for FR-12 / DS-08.
enum NotificationCategory { letters, moods, memories, doodles }

/// F11 / SC-28–SC-30: a saved doodle. `private` is readable only by its
/// author (FR-27); `shared` is readable by both active members.
enum DoodleMode { private, shared }

class Doodle {
  const Doodle({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.authorName,
    required this.mode,
    required this.lines,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String authorId;
  final String authorName;
  final DoodleMode mode;

  /// Normalized stroke points (0..1) so the snapshot renders proportionally
  /// on any viewport (FR-18).
  final List<List<Offset>> lines;
  final DateTime createdAt;
}

/// F08 / SC-21–SC-23: a memory entry. 0–10 photos; a note-only memory must
/// carry text or a title (FR-26).
class Memory {
  const Memory({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.authorName,
    required this.memoryDate,
    required this.photos,
    this.title,
    this.caption,
    this.tags = const [],
    this.version = 1,
  });

  final String id;
  final String coupleId;
  final String authorId;
  final String authorName;
  final DateTime memoryDate;
  final List<Uint8List> photos;
  final String? title;
  final String? caption;
  final List<String> tags;
  final int version;
}

/// F09 / SC-24–SC-25: a shared calendar entry. All-day entries carry only a
/// date; timed entries carry a date plus a free time (FR-16, FR-31).
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.title,
    required this.localDate,
    this.note,
    this.startTime,
    this.allDay = true,
    this.reminderAt,
    this.version = 1,
  });

  final String id;
  final String coupleId;
  final String authorId;
  final String title;
  final DateTime localDate;
  final String? note;
  final TimeOfDayValue? startTime;
  final bool allDay;
  final DateTime? reminderAt;
  final int version;
}

/// F10 / SC-26–SC-27: a shared bucket-list plan.
class BucketItem {
  const BucketItem({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.title,
    this.completedAt,
    this.completedBy,
    this.version = 1,
  });

  final String id;
  final String coupleId;
  final String authorId;
  final String title;
  final DateTime? completedAt;
  final String? completedBy;
  final int version;

  bool get done => completedAt != null;
}

// ── Pairing / gallery helper types ──────────────────────────────────────────

class InviteInfo {
  const InviteInfo({required this.code, required this.expiresAt});
  final String code;
  final DateTime expiresAt;
}

class InvitePreview {
  const InvitePreview({required this.inviterName, required this.expiresAt});
  final String inviterName;
  final DateTime expiresAt;
}

/// SC-28 gallery filters (Pribadi = own items, Terkirim = own shared sends).
enum DoodleFilter { all, personal, sent }
