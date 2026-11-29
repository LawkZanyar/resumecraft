import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/register_view_model.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/password_field.dart';
import '../widgets/role_choice.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  UserRole? _role;
  bool _roleMissing = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final formOk = _form.currentState!.validate();
    setState(() => _roleMissing = _role == null);
    if (!formOk || _role == null) return;
    final ok = await ref
        .read(registerViewModelProvider.notifier)
        .register(fullName: _name.text, email: _email.text, password: _password.text, role: _role!);
    // The splash screen opens the home of the chosen role.
    if (ok && mounted) context.go(Routes.splash);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registerViewModelProvider);
    ref.listen(registerViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    final scheme = Theme.of(context).colorScheme;
    return AuthScaffold(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Choose how you will use ResumeCraft. This cannot be changed later.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RoleChoice(
              value: _role,
              onChanged: (r) => setState(() {
                _role = r;
                _roleMissing = false;
              }),
            ),
            if (_roleMissing)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'Choose job seeker or employer.',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            AppSpacing.gapLg,
            TextFormField(
              key: const Key('register_name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: Validators.name,
            ),
            AppSpacing.gapLg,
            TextFormField(
              key: const Key('register_email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              // Stop Android keyboards from capitalizing the first letter.
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: Validators.email,
            ),
            AppSpacing.gapLg,
            PasswordField(
              key: const Key('register_password'),
              controller: _password,
              newPassword: true,
              validator: Validators.password,
            ),
            AppSpacing.gapLg,
            PasswordField(
              key: const Key('register_confirm'),
              controller: _confirm,
              label: 'Confirm password',
              newPassword: true,
              validator: (v) => Validators.confirmPassword(v, _password.text),
              onSubmitted: (_) => _submit(),
            ),
            AppSpacing.gapSm,
            Text(
              'At least 8 characters, with letters and numbers.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            AppSpacing.gapXl,
            PrimaryButton(
              key: const Key('register_submit'),
              label: 'Create account',
              loading: state.isLoading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
