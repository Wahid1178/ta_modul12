import 'package:flutter/material.dart';

const kLevels = ['Normal', 'Waspada', 'Siaga', 'Awas'];

Color levelColor(String level) => switch (level) {
      'Awas' => Colors.red,
      'Siaga' => Colors.orange,
      'Waspada' => Colors.amber.shade700,
      _ => Colors.green,
    };

class Pantauan {
  final String id;
  final String userId;
  final String title;     // nama sungai / lokasi
  final String content;   // status siaga / ketinggian air
  final String level;
  final String date;      // yyyy-MM-dd
  final bool dirty;       // true = belum tersinkron
  final bool deleted;     // soft delete
  final String updatedAt; // ISO-8601 UTC

  const Pantauan({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.level,
    required this.date,
    required this.dirty,
    required this.deleted,
    required this.updatedAt,
  });

  Pantauan copyWith({
    String? title,
    String? content,
    String? level,
    bool? dirty,
    bool? deleted,
    String? updatedAt,
  }) =>
      Pantauan(
        id: id,
        userId: userId,
        title: title ?? this.title,
        content: content ?? this.content,
        level: level ?? this.level,
        date: date,
        dirty: dirty ?? this.dirty,
        deleted: deleted ?? this.deleted,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  // ---- SQLite ----
  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'content': content,
        'level': level,
        'date': date,
        'dirty': dirty ? 1 : 0,
        'deleted': deleted ? 1 : 0,
        'updated_at': updatedAt,
      };

  factory Pantauan.fromMap(Map<String, Object?> m) => Pantauan(
        id: m['id'] as String,
        userId: m['user_id'] as String,
        title: m['title'] as String,
        content: m['content'] as String,
        level: m['level'] as String,
        date: m['date'] as String,
        dirty: (m['dirty'] as int) == 1,
        deleted: (m['deleted'] as int) == 1,
        updatedAt: m['updated_at'] as String,
      );

  // ---- Supabase ----
  Map<String, dynamic> toRemote() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'content': content,
        'level': level,
        'noted_at': date,
        'deleted': deleted,
        'updated_at': updatedAt,
      };

  factory Pantauan.fromRemote(Map<String, dynamic> m) => Pantauan(
        id: m['id'] as String,
        userId: m['user_id'] as String,
        title: m['title'] as String,
        content: m['content'] as String,
        level: m['level'] as String,
        date: (m['noted_at'] as String).substring(0, 10),
        dirty: false,
        deleted: m['deleted'] as bool,
        updatedAt: m['updated_at'] as String,
      );
}
