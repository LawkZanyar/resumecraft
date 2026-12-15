// Regenerates scripts/sample_jobs.json from lib/shared/data/sample/sample_jobs.dart
// so the seed script and the app use exactly the same labeled sample jobs.
// Run from the project root:  dart run scripts/export_sample_jobs.dart
import 'dart:convert';
import 'dart:io';

import 'package:resumecraft/shared/data/sample/sample_jobs.dart';

void main() {
  final jobs = sampleJobs.map((j) => j.toMap()).toList();
  File(
    'scripts/sample_jobs.json',
  ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(jobs)}\n');
  stdout.writeln('Wrote ${jobs.length} sample jobs to scripts/sample_jobs.json');
}
