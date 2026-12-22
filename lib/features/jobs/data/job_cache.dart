import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/domain/domain.dart';

/// The last results shown, kept on the device for offline viewing.
class CachedJobs {
  const CachedJobs({required this.jobs, required this.savedAt, required this.label});

  final List<Job> jobs;
  final DateTime savedAt;

  /// What the results were for, e.g. "Erbil, Iraq · 25 km".
  final String label;
}

class JobCache {
  JobCache(this._prefs);

  final SharedPreferences _prefs;

  Future<void> save(String slot, List<Job> jobs, String label) => _prefs.setString(
    'job_cache_$slot',
    jsonEncode({
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'label': label,
      'jobs': jobs.map((j) => j.toMap()).toList(),
    }),
  );

  CachedJobs? load(String slot) {
    final raw = _prefs.getString('job_cache_$slot');
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, Object?>;
      return CachedJobs(
        jobs: (m['jobs']! as List).whereType<Map<String, Object?>>().map(Job.fromMap).toList(),
        savedAt: DateTime.parse(m['savedAt']! as String).toLocal(),
        label: (m['label'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}
