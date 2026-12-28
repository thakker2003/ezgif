import 'package:flutter/foundation.dart';

/// A GIF the user has already worked on. Mock data for now; the shape is what
/// a real project record would look like once the editor exists.
@immutable
class RecentGif {
  const RecentGif({
    required this.id,
    required this.title,
    required this.dateLabel,
    required this.duration,
    required this.thumbnail,
    this.filePath,
    this.createdAt,
  });

  final String id;
  final String title;
  final String dateLabel;

  /// Pre-formatted mm:ss badge, e.g. `00:03`.
  final String duration;

  /// Bundled asset key for the design samples.
  final String thumbnail;

  /// Set for GIFs this app exported — the card then shows the real animation.
  final String? filePath;

  /// When it was made. [dateLabel] is derived from this on every launch, so a
  /// GIF exported last week does not still read "Just now".
  final DateTime? createdAt;

  bool get isExported => filePath != null;

  RecentGif copyWith({String? title, String? dateLabel, String? duration}) => RecentGif(
    id: id,
    title: title ?? this.title,
    dateLabel: dateLabel ?? this.dateLabel,
    duration: duration ?? this.duration,
    thumbnail: thumbnail,
    filePath: filePath,
    createdAt: createdAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'duration': duration,
    'filePath': filePath,
    'createdAt': (createdAt ?? DateTime.now()).toIso8601String(),
  };

  static RecentGif? fromJson(Map<String, Object?> json) {
    final String? path = json['filePath'] as String?;
    final String? id = json['id'] as String?;
    if (path == null || id == null) return null;
    final DateTime created =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();
    return RecentGif(
      id: id,
      title: json['title'] as String? ?? 'GIF',
      dateLabel: relativeLabel(created),
      duration: json['duration'] as String? ?? '00:00',
      thumbnail: path,
      filePath: path,
      createdAt: created,
    );
  }

  /// "Just now" / "Today" / "3 days ago" — how the Recent card reads.
  static String relativeLabel(DateTime when) {
    final Duration age = DateTime.now().difference(when);
    if (age.inMinutes < 2) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes} min ago';
    if (age.inHours < 24) return '${age.inHours}h ago';
    if (age.inDays == 1) return 'Yesterday';
    if (age.inDays < 7) return '${age.inDays} days ago';
    if (age.inDays < 30) return '${(age.inDays / 7).floor()}w ago';
    return '${when.day}/${when.month}/${when.year}';
  }
}
