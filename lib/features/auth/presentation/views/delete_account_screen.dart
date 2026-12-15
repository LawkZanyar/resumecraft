import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/delete_account_view_model.dart';
import '../widgets/password_field.dart';

/// Permanently deletes the account, cloud data and local data.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _understood = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_form.currentState!.validate()) return;
    final ok = await ref
        .read(deleteAccountViewModelProvider.notifier)
        .deleteEverything(_password.text);
    if (!mounted || !ok) return;
    showAppSnackBar(context, 'Your account and data were deleted.');
    context.go(Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(deleteAccountViewModelProvider).isLoading;
    ref.listen(deleteAccountViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: Form(
        key: _form,
        child: ListView(
          padding: AppSpacing.page,
          children: [
            const Icon(Icons.warning_amber_rounded, size: 56, color: AppColors.error),
            AppSpacing.gapLg,
            const Text(
              'This permanently deletes your account, resumes, applications, saved jobs, '
              'interview sessions and profile from the cloud, and the app data on this '
              'device. It cannot be undone.',
            ),
            AppSpacing.gapXl,
            PasswordField(
              key: const Key('delete_password'),
              controller: _password,
              label: 'Confirm your password',
              validator: (v) => Validators.required(v, field: 'Password'),
            ),
            CheckboxListTile(
              key: const Key('delete_understood'),
              contentPadding: EdgeInsets.zero,
              value: _understood,
              onChanged: (v) => setState(() => _understood = v ?? false),
              title: const Text('I understand this cannot be undone'),
            ),
            AppSpacing.gapLg,
            PrimaryButton(
              key: const Key('delete_confirm'),
              label: 'Delete my account and data',
              icon: Icons.delete_forever_outlined,
              loading: busy,
              onPressed: _understood ? _delete : null,
            ),
          ],
        ),
      ),
    );
  }
}
