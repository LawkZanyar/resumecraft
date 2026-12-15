import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../resume/data/resume_pdf_builder.dart';
import '../../../resume/presentation/templates/resume_document.dart';
import '../../../resume/presentation/views/pdf_export_screen.dart';
import '../../data/vault_providers.dart';
import '../viewmodels/vault_view_model.dart';
import '../widgets/vault_auto_lock.dart';

final _vaultResumeProvider = FutureProvider.autoDispose.family<Resume, String>(
  (ref, id) async => (await ref.watch(vaultRepositoryProvider).openItem(id)).unwrap(),
);

enum _Action { sharePdf, exportJson, restore, move, delete }

/// One decrypted vault version. Only reachable while the vault is unlocked.
class VaultItemScreen extends ConsumerWidget {
  const VaultItemScreen({super.key, required this.itemId});

  final String itemId;

  Future<void> _act(BuildContext context, WidgetRef ref, _Action a, Resume r) async {
    final vm = ref.read(vaultViewModelProvider.notifier);
    switch (a) {
      case _Action.sharePdf:
        await Printing.sharePdf(bytes: await ResumePdfBuilder(r).build(), filename: pdfFileName(r));
      case _Action.exportJson:
        final path = await vm.export(itemId);
        if (context.mounted) {
          showAppSnackBar(context, path.when(ok: (p) => 'Exported to $p', err: (f) => f.message));
        }
      case _Action.restore:
        final saved = await vm.restore(r);
        if (context.mounted) {
          showAppSnackBar(
            context,
            saved.isOk ? 'Copied to My Resumes' : 'Could not copy the resume',
          );
        }
      case _Action.move:
        final c = TextEditingController();
        final folder = await showDialog<String>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Move to folder'),
            content: TextField(
              controller: c,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Folder'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Navigator.pop(d, c.text.trim()),
                child: const Text('Move'),
              ),
            ],
          ),
        );
        if (folder != null && folder.isNotEmpty) {
          await vm.move(itemId, folder);
          if (context.mounted) showAppSnackBar(context, 'Moved to $folder');
        }
      case _Action.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Delete this version?'),
            content: const Text('The encrypted copy is removed from this device.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) {
          await vm.delete(itemId);
          if (context.mounted) context.pop();
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(vaultUnlockedProvider);
    if (!unlocked) {
      // Locked (for example after the app went to the background): go back.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(Routes.vault);
      });
      return const Scaffold(body: LoadingView());
    }
    final resume = ref.watch(_vaultResumeProvider(itemId));
    return VaultAutoLock(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Vault copy'),
          actions: [
            if (resume.value case final r?)
              PopupMenuButton<_Action>(
                onSelected: (a) => _act(context, ref, a, r),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Action.sharePdf, child: Text('Share as PDF')),
                  PopupMenuItem(value: _Action.exportJson, child: Text('Export data file')),
                  PopupMenuItem(value: _Action.restore, child: Text('Copy to My Resumes')),
                  PopupMenuItem(value: _Action.move, child: Text('Move to folder')),
                  PopupMenuItem(value: _Action.delete, child: Text('Delete')),
                ],
              ),
          ],
        ),
        body: AsyncValueView<Resume>(
          value: resume,
          data: (r) => ListView(
            padding: AppSpacing.page,
            children: [
              Text(r.title, style: Theme.of(context).textTheme.titleMedium),
              AppSpacing.gapMd,
              Material(elevation: 3, child: ResumeDocument(resume: r)),
            ],
          ),
        ),
      ),
    );
  }
}
