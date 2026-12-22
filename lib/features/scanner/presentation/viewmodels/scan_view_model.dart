import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../data/ocr_service.dart';
import '../../data/scanner_providers.dart';
import '../../../ai/domain/ai_service.dart';
import '../../domain/scan_merge.dart';
import '../../../resume/data/resume_providers.dart';

enum ScanStage { capturing, reading, done }

class ScanState {
  const ScanState({
    this.pages = const [],
    this.stage = ScanStage.capturing,
    this.ocr,
    this.parsed,
    this.message,
  });

  /// Photo file paths, one per page, in order.
  final List<String> pages;
  final ScanStage stage;
  final OcrResult? ocr;
  final ParsedResume? parsed;

  /// Guidance after a poor or empty scan.
  final String? message;

  ScanState copyWith({
    List<String>? pages,
    ScanStage? stage,
    OcrResult? ocr,
    ParsedResume? parsed,
    String? message,
  }) => ScanState(
    pages: pages ?? this.pages,
    stage: stage ?? this.stage,
    ocr: ocr ?? this.ocr,
    parsed: parsed ?? this.parsed,
    message: message,
  );
}

/// ViewModel of one scanning session: pages -> OCR on device -> parsed
/// resume sections.
class ScanViewModel extends Notifier<ScanState> {
  @override
  ScanState build() => const ScanState();

  void addPages(List<String> paths) =>
      state = state.copyWith(pages: [...state.pages, ...paths], stage: ScanStage.capturing);

  void replacePage(int index, String path) =>
      state = state.copyWith(pages: [...state.pages]..[index] = path);

  void removePage(int index) => state = state.copyWith(pages: [...state.pages]..removeAt(index));

  void reorder(int from, int to) {
    final p = [...state.pages];
    final item = p.removeAt(from);
    p.insert(to > from ? to - 1 : to, item);
    state = state.copyWith(pages: p);
  }

  void reset() => state = const ScanState();

  /// Reads all pages. Returns true when there is a parsed resume to review.
  /// A poor read stops with advice unless [anyway] is true.
  Future<bool> read({bool anyway = false}) async {
    if (state.pages.isEmpty) return false;
    state = state.copyWith(stage: ScanStage.reading);
    final ocr = await ref.read(ocrServiceProvider).recognize(state.pages);
    final result = ocr.valueOrNull;
    if (result == null) {
      state = state.copyWith(stage: ScanStage.capturing, message: ocr.failureOrNull!.message);
      return false;
    }
    if (result.wordCount == 0) {
      state = state.copyWith(
        stage: ScanStage.capturing,
        ocr: result,
        message:
            'No text was found. Make sure the whole page is in the photo, in good light, '
            'and that the resume is printed in English.',
      );
      return false;
    }
    if (result.looksPoor && !anyway) {
      state = state.copyWith(
        stage: ScanStage.capturing,
        ocr: result,
        message:
            'Only ${result.wordCount} words could be read. For better results, retake the '
            'photo flat, in good light, with the page filling the frame.',
      );
      return false;
    }
    final parsed = await ref.read(aiServiceProvider).parseResumeText(result.text);
    state = parsed.when(
      ok: (p) => state.copyWith(stage: ScanStage.done, ocr: result, parsed: p),
      err: (f) => state.copyWith(stage: ScanStage.capturing, ocr: result, message: f.message),
    );
    return parsed.isOk;
  }
}

/// Auto-disposed: leaving the scanner discards the session, so an old scan is
/// never mixed into a new one.
final scanControllerProvider = NotifierProvider.autoDispose<ScanViewModel, ScanState>(
  ScanViewModel.new,
);

/// ViewModel of the scan review: AI analysis, rewrite and "Apply these
/// suggestions" on the draft, then saving it as a new resume or merging it
/// into an existing one.
class ScanReviewViewModel extends Notifier<void> {
  @override
  void build() {}

  AiService get _ai => ref.read(aiServiceProvider);

  bool get isSample => _ai.isSample;

  Future<Result<ResumeAnalysis>> analyze(Resume draft) => _ai.analyzeResume(draft);

  Future<Result<Resume>> rewrite(Resume draft) => _ai.rewriteResume(draft);

  Future<Result<ResumeRevision>> applySuggestions(Resume draft, List<String> suggestions) =>
      _ai.applySuggestions(draft, suggestions);

  /// Saves [draft] as a new resume, or merges it into [mergeInto]. Ends the
  /// scanning session when it worked.
  Future<Result<Resume>> save(Resume draft, {Resume? mergeInto}) async {
    final toSave = mergeInto == null ? draft : mergeScanned(mergeInto, draft);
    final r = await ref.read(resumeRepositoryProvider).saveResume(toSave);
    if (r.isOk) ref.read(scanControllerProvider.notifier).reset();
    return r;
  }
}

final scanReviewViewModelProvider = NotifierProvider<ScanReviewViewModel, void>(
  ScanReviewViewModel.new,
);
