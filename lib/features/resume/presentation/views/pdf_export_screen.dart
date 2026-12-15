import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../data/resume_pdf_builder.dart';
import '../viewmodels/resume_list_view_model.dart';

/// File name safe for every platform, e.g. "Product_Designer.pdf".
String pdfFileName(Resume r) {
  final base = r.title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return '${base.isEmpty ? 'resume' : base}.pdf';
}

/// Saves the PDF in the app's documents folder and returns the file.
Future<File> savePdfToDevice(Resume r) async {
  final bytes = await ResumePdfBuilder(r).build();
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}${pdfFileName(r)}');
  return file.writeAsBytes(bytes, flush: true);
}

/// Preview, save and share the on-device PDF.
class PdfExportScreen extends ConsumerWidget {
  const PdfExportScreen({super.key, required this.resumeId});

  final String resumeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resume = ref.watch(resumeByIdProvider(resumeId));
    return Scaffold(
      appBar: AppBar(title: const Text('Export PDF')),
      body: AsyncValueView<Resume?>(
        value: resume,
        data: (r) {
          if (r == null) {
            return const EmptyView(icon: Icons.search_off_rounded, title: 'Resume not found');
          }
          return PdfPreview(
            build: (_) => ResumePdfBuilder(r).build(),
            pdfFileName: pdfFileName(r),
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
            allowPrinting: true,
            allowSharing: true,
            loadingWidget: const LoadingView(message: 'Building your PDF…'),
            onError: (context, error) =>
                const ErrorView(error: Failure.unknown('The PDF could not be created.')),
            actions: [
              PdfPreviewAction(
                icon: const Icon(Icons.download_rounded, key: Key('pdf_save')),
                onPressed: (context, build, format) async {
                  try {
                    final f = await savePdfToDevice(r);
                    if (context.mounted) showAppSnackBar(context, 'Saved to ${f.path}');
                  } catch (_) {
                    if (context.mounted) {
                      showAppSnackBar(context, 'Could not save the PDF.', error: true);
                    }
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
