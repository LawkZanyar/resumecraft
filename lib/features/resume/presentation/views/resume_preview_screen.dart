import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../templates/resume_document.dart';
import '../viewmodels/resume_list_view_model.dart';

/// Live preview of a resume exactly as its template renders it.
class ResumePreviewScreen extends ConsumerWidget {
  const ResumePreviewScreen({super.key, required this.resumeId});

  final String resumeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resume = ref.watch(resumeByIdProvider(resumeId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Preview'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.resumeEdit(resumeId)),
          ),
          IconButton(
            tooltip: 'Customize',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => context.push(Routes.resumeCustomize(resumeId)),
          ),
        ],
      ),
      body: AsyncValueView(
        value: resume,
        data: (r) {
          if (r == null) {
            return const EmptyView(icon: Icons.search_off_rounded, title: 'Resume not found');
          }
          return ListView(
            padding: AppSpacing.page,
            children: [
              Row(
                children: [
                  Expanded(child: Text(r.title, style: Theme.of(context).textTheme.titleMedium)),
                  if (r.isSample) const SampleBadge(),
                ],
              ),
              AppSpacing.gapMd,
              Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(4),
                clipBehavior: Clip.antiAlias,
                child: ZoomablePage(child: ResumeDocument(resume: r)),
              ),
              AppSpacing.gapXs,
              Text(
                'Pinch to zoom, double-tap to reset.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              AppSpacing.gapLg,
              FilledButton.icon(
                key: const Key('preview_export_pdf'),
                onPressed: () => context.push(Routes.resumePdf(r.resumeId)),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Export PDF'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Pinch to zoom into the page (up to 4x) and drag around while zoomed.
/// At normal size, dragging scrolls the screen as usual; double-tap resets.
class ZoomablePage extends StatefulWidget {
  const ZoomablePage({super.key, required this.child});

  final Widget child;

  @override
  State<ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<ZoomablePage> {
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTap: () => _transform.value = Matrix4.identity(),
    child: InteractiveViewer(
      key: const Key('preview_zoom'),
      transformationController: _transform,
      minScale: 1,
      maxScale: 4,
      panEnabled: _zoomed,
      child: widget.child,
    ),
  );
}
