import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/core_providers.dart';
import '../../ai/domain/ai_models.dart';

/// Keeps the AI explanations of the top recommendations for one resume and
/// one day, so the AI is asked at most once a day per resume.
class ExplanationCache {
  ExplanationCache(this._prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  String _key(String resumeId) {
    final d = _clock();
    final day =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return 'rec_explain_${resumeId}_$day';
  }

  /// Today's explanations for [resumeId], or null.
  List<MatchExplanation>? load(String resumeId) {
    final raw = _prefs.getString(_key(resumeId));
    if (raw == null) return null;
    try {
      return [
        for (final m in jsonDecode(raw) as List)
          MatchExplanation.fromMap(Map<String, Object?>.from(m as Map)),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String resumeId, List<MatchExplanation> list) async {
    // Older days are no longer needed.
    for (final k in _prefs.getKeys().where((k) => k.startsWith('rec_explain_$resumeId'))) {
      await _prefs.remove(k);
    }
    await _prefs.setString(_key(resumeId), jsonEncode([for (final e in list) e.toMap()]));
  }
}

final explanationCacheProvider = Provider<ExplanationCache>(
  (ref) => ExplanationCache(ref.watch(sharedPreferencesProvider)),
);
