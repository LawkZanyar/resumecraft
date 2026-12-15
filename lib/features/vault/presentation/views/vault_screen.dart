import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';
import '../../data/vault_providers.dart';
import '../viewmodels/vault_view_model.dart';
import '../widgets/vault_auto_lock.dart';
import '../widgets/vault_unlock.dart';

/// Secure resume vault: locked until the user authenticates, and locked
/// again when they leave this section or the app goes to the background.
class VaultScreen extends ConsumerWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(vaultUnlockedProvider);
    return VaultAutoLock(
      lockOnDispose: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Secure vault'),
          actions: [
            IconButton(
              tooltip: 'Vault settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push(Routes.biometricSettings),
            ),
            if (unlocked)
              IconButton(
                key: const Key('vault_lock'),
                tooltip: 'Lock now',
                icon: const Icon(Icons.lock_outline_rounded),
                onPressed: () => ref.read(vaultViewModelProvider.notifier).lock(),
              ),
          ],
        ),
        floatingActionButton: unlocked
            ? FloatingActionButton.extended(
                key: const Key('vault_add'),
                onPressed: () => _addResume(context, ref),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Save a resume'),
              )
            : null,
        body: unlocked ? const _VaultContents() : const _LockedView(),
      ),
    );
  }

  Future<void> _addResume(BuildContext context, WidgetRef ref) async {
    final resumes = ref.read(userResumesProvider).value ?? const <Resume>[];
    if (resumes.isEmpty) {
      showAppSnackBar(context, 'Create a resume first.');
      return;
    }
    final picked = await showDialog<(Resume, String)>(
      context: context,
      builder: (_) => _AddDialog(resumes: resumes),
    );
    if (picked == null) return;
    final r = await ref.read(vaultViewModelProvider.notifier).saveResume(picked.$1, picked.$2);
    if (!context.mounted) return;
    r.when(
      ok: (item) => showAppSnackBar(context, 'Saved "${item.title}" as version ${item.version}'),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }
}

class _LockedView extends ConsumerWidget {
  const _LockedView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final method = ref.watch(vaultUnlockMethodProvider);
    final (label, icon) = switch (method) {
      VaultUnlockMethod.biometrics => (
        'Unlock with fingerprint or face',
        Icons.fingerprint_rounded,
      ),
      VaultUnlockMethod.screenLock => ('Unlock with screen lock', Icons.lock_open_rounded),
      _ => ('Unlock with vault PIN', Icons.pin_outlined),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 48,
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.lock_rounded, size: 44, color: scheme.primary),
            ),
            AppSpacing.gapXl,
            Text('Your vault is locked', style: Theme.of(context).textTheme.titleLarge),
            AppSpacing.gapSm,
            Text(
              'Saved resume versions are encrypted on this device. Authenticate to open them.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            AppSpacing.gapXl,
            FilledButton.icon(
              key: const Key('vault_unlock'),
              onPressed: method == null ? null : () => unlockVault(context, ref),
              icon: Icon(icon),
              label: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaultContents extends ConsumerStatefulWidget {
  const _VaultContents();

  @override
  ConsumerState<_VaultContents> createState() => _VaultContentsState();
}

class _VaultContentsState extends ConsumerState<_VaultContents> {
  String? _folder;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(vaultItemsProvider);
    return AsyncValueView<List<VaultItem>>(
      value: items,
      onRetry: () => ref.invalidate(vaultItemsProvider),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyView(
            icon: Icons.inventory_2_outlined,
            title: 'Your vault is empty',
            message: 'Save a resume version here to keep an encrypted copy on this device.',
          );
        }
        final folders = {for (final i in list) i.folder}.toList()..sort();
        final shown = _folder == null ? list : list.where((i) => i.folder == _folder).toList();
        return ListView(
          padding: AppSpacing.page.copyWith(bottom: 96),
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _folder == null,
                  onSelected: (_) => setState(() => _folder = null),
                ),
                for (final f in folders)
                  ChoiceChip(
                    label: Text(f),
                    selected: _folder == f,
                    onSelected: (_) => setState(() => _folder = f),
                  ),
              ],
            ),
            AppSpacing.gapMd,
            for (final i in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  onTap: () => context.push(Routes.vaultItem(i.id)),
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(i.title),
                    subtitle: Text(
                      '${i.folder} · version ${i.version} · ${Formatters.date(i.createdAt)}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.resumes});

  final List<Resume> resumes;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  late Resume _resume = widget.resumes.first;
  final _folder = TextEditingController(text: 'General');

  @override
  void dispose() {
    _folder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save to vault'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<Resume>(
            initialValue: _resume,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Resume'),
            items: [
              for (final r in widget.resumes)
                DropdownMenuItem(
                  value: r,
                  child: Text(r.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (r) => setState(() => _resume = r ?? _resume),
          ),
          AppSpacing.gapMd,
          TextField(
            key: const Key('vault_folder'),
            controller: _folder,
            decoration: const InputDecoration(
              labelText: 'Folder',
              hintText: 'For example: Design jobs',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('vault_add_confirm'),
          onPressed: () => Navigator.pop(context, (_resume, _folder.text)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
