import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/permissions/permission_flow.dart';
import '../../../../core/permissions/permission_service.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ai/presentation/views/ai_consent_screen.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../viewmodels/scan_view_model.dart';
import 'camera_capture_screen.dart';
import '../../data/scanner_providers.dart';

/// Scan a paper resume: photograph pages (or pick photos), read the text on
/// the device, then review the organized sections.
class ScannerScreen extends ConsumerWidget {
  const ScannerScreen({super.key});

  Future<void> _camera(BuildContext context, WidgetRef ref, {int? replace}) async {
    if (!await ensurePermission(context, ref, AppPermission.camera) || !context.mounted) return;
    final path = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const CameraCaptureScreen(), fullscreenDialog: true),
    );
    if (path == null) return;
    final c = ref.read(scanControllerProvider.notifier);
    replace == null ? c.addPages([path]) : c.replacePage(replace, path);
  }

  Future<void> _gallery(WidgetRef ref) async {
    final paths = await ref.read(galleryPickerProvider).pickImages();
    if (paths.isNotEmpty) ref.read(scanControllerProvider.notifier).addPages(paths);
  }

  Future<void> _read(BuildContext context, WidgetRef ref, {bool anyway = false}) async {
    if (!await ensureAiConsent(context, ref) || !context.mounted) return;
    final ok = await ref.read(scanControllerProvider.notifier).read(anyway: anyway);
    if (ok && context.mounted) await context.push(Routes.scanReview);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(scanControllerProvider);
    final reading = s.stage == ScanStage.reading;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan a resume'),
        actions: [
          if (s.pages.isNotEmpty)
            TextButton(
              onPressed: () => ref.read(scanControllerProvider.notifier).reset(),
              child: const Text('Start over'),
            ),
        ],
      ),
      body: reading
          ? const AiLoadingView(message: 'Reading the text on your device…')
          : ListView(
              padding: AppSpacing.page,
              children: [
                Text(
                  'Photograph each page of a printed English resume. The text is read on your '
                  'phone; you review and edit everything before it is saved.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                AppSpacing.gapLg,
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('scan_camera'),
                        onPressed: () => _camera(context, ref),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Take photo'),
                      ),
                    ),
                    AppSpacing.gapMd,
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('scan_gallery'),
                        onPressed: () => _gallery(ref),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('From gallery'),
                      ),
                    ),
                  ],
                ),
                if (s.message != null) ...[
                  AppSpacing.gapLg,
                  AppCard(
                    color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.message!, key: const Key('scan_message')),
                        if (s.ocr != null && s.ocr!.wordCount > 0)
                          TextButton(
                            key: const Key('scan_continue_anyway'),
                            onPressed: () => _read(context, ref, anyway: true),
                            child: const Text('Continue anyway'),
                          ),
                      ],
                    ),
                  ),
                ],
                if (s.pages.isEmpty)
                  const EmptyView(
                    icon: Icons.document_scanner_outlined,
                    title: 'No pages yet',
                    message: 'Add one photo per page. You can add more pages later.',
                  )
                else ...[
                  SectionHeader('${s.pages.length} ${s.pages.length == 1 ? 'page' : 'pages'}'),
                  for (final (i, path) in s.pages.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.file(
                                File(path),
                                width: 56,
                                height: 72,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const SizedBox(
                                  width: 56,
                                  height: 72,
                                  child: Icon(Icons.image_outlined),
                                ),
                              ),
                            ),
                            AppSpacing.gapMd,
                            Expanded(child: Text('Page ${i + 1}')),
                            IconButton(
                              tooltip: 'Retake',
                              icon: const Icon(Icons.replay_rounded),
                              onPressed: () => _camera(context, ref, replace: i),
                            ),
                            IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () =>
                                  ref.read(scanControllerProvider.notifier).removePage(i),
                            ),
                          ],
                        ),
                      ),
                    ),
                  AppSpacing.gapLg,
                  PrimaryButton(
                    key: const Key('scan_read'),
                    label: 'Read text',
                    icon: Icons.text_snippet_outlined,
                    onPressed: () => _read(context, ref),
                  ),
                ],
              ],
            ),
    );
  }
}
