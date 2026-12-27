import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum RecentActivityKind { folder, file, app }

class RecentActivity {
  const RecentActivity({
    required this.kind,
    required this.name,
    required this.path,
    required this.timestamp,
    this.packageName = '',
  });

  final RecentActivityKind kind;
  final String name;
  final String path;
  final String packageName;
  final DateTime timestamp;

  String get key => '${kind.name}|${packageName.isEmpty ? path : packageName}';

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'name': name,
        'path': path,
        'packageName': packageName,
        'timestamp': timestamp.toIso8601String(),
      };

  factory RecentActivity.fromJson(Map<String, Object?> json) => RecentActivity(
        kind: RecentActivityKind.values.firstWhere(
          (kind) => kind.name == json['kind'],
          orElse: () => RecentActivityKind.file,
        ),
        name: json['name'] as String? ?? '',
        path: json['path'] as String? ?? '',
        packageName: json['packageName'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// A small, persistent history for the drawer's clock tab.
class RecentActivityStore {
  RecentActivityStore._();

  static const _key = 'recent_activity_v1';
  static const maxItems = 60;

  static final ValueNotifier<List<RecentActivity>> list =
      ValueNotifier(const []);
  static bool _loaded = false;

  static Future<List<RecentActivity>> load() async {
    if (_loaded) return list.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) {
        list.value = const [];
      } else {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          list.value = List.unmodifiable([
            for (final item in decoded)
              if (item is Map)
                RecentActivity.fromJson(Map<String, Object?>.from(item)),
          ]);
        }
      }
    } catch (_) {
      list.value = const [];
    }
    _loaded = true;
    return list.value;
  }

  static Future<void> recordFolder(String path, String name) =>
      _record(RecentActivity(
        kind: RecentActivityKind.folder,
        name: name.isEmpty ? path : name,
        path: path,
        timestamp: DateTime.now(),
      ));

  static Future<void> recordFile(String path, String name) =>
      _record(RecentActivity(
        kind: RecentActivityKind.file,
        name: name.isEmpty ? path : name,
        path: path,
        timestamp: DateTime.now(),
      ));

  static Future<void> recordApp(String packageName, String name) =>
      _record(RecentActivity(
        kind: RecentActivityKind.app,
        name: name.isEmpty ? packageName : name,
        path: '',
        packageName: packageName,
        timestamp: DateTime.now(),
      ));

  static Future<void> _record(RecentActivity activity) async {
    final current = await load();
    final next = <RecentActivity>[
      activity,
      ...current.where((entry) => entry.key != activity.key),
    ].take(maxItems).toList(growable: false);
    list.value = List.unmodifiable(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final entry in next) entry.toJson()]),
      );
    } catch (_) {}
  }

  static Future<void> clear() async {
    list.value = const [];
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
