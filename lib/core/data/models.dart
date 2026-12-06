/// Domain models for the P0 features (F01-F07).
/// Server IDs are UUIDs in production; the mock backend generates simple ids.
library;

import 'package:material_ui/material_ui.dart' show IconData, Icons;

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.email,
    this.avatarColor,
  });

  final String id;
  final String displayName;
  final String email;
  final int? avatarColor;

  UserProfile copyWith({String? displayName}) => UserProfile(
    id: id,
    displayName: displayName ?? this.displayName,
    email: email,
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
  happy('Senang', '😊', 'peach'),
  calm('Tenang', '🌿', 'olive'),
  loved('Sayang', '🥰', 'rose'),
  tired('Lelah', '😴', 'honey'),
  sad('Sedih', '🌧️', 'outline'),
  angry('Kesal', '⚡', 'error');

  const MoodCode(this.label, this.emoji, this.token);
  final String label;
  final String emoji;
  final String token;
  IconData get icon => switch (this) {
    MoodCode.happy => Icons.sentiment_satisfied_alt,
    MoodCode.calm => Icons.spa_outlined,
    MoodCode.loved => Icons.favorite_border,
    MoodCode.tired => Icons.bedtime_outlined,
    MoodCode.sad => Icons.water_drop_outlined,
    MoodCode.angry => Icons.bolt_outlined,
  };
}

/// Notification categories for FR-12 / DS-08.
enum NotificationCategory { letters, moods, memories, doodles }
