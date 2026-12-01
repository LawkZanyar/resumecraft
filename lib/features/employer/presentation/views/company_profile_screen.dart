import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/company_profile_view_model.dart';

/// Employer company details: shown on job posts and in chats.
class CompanyProfileScreen extends ConsumerStatefulWidget {
  const CompanyProfileScreen({super.key});

  @override
  ConsumerState<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends ConsumerState<CompanyProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    for (final c in [_name, _location, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(UserProfile p) async {
    if (!_form.currentState!.validate()) return;
    final ok = await ref
        .read(companyProfileViewModelProvider.notifier)
        .save(
          profile: p,
          companyName: _name.text,
          companyLocation: _location.text,
          companyDescription: _description.text,
        );
    if (!mounted || !ok) return;
    showAppSnackBar(context, 'Company details saved');
    await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(companyProfileProvider);
    final busy = ref.watch(companyProfileViewModelProvider).isLoading;
    ref.listen(companyProfileViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Company details')),
      body: AsyncValueView(
        value: profile,
        data: (p) {
          if (p == null) {
            return const EmptyView(icon: Icons.person_off_outlined, title: 'Not signed in');
          }
          if (!_loaded) {
            _name.text = p.companyName;
            _location.text = p.companyLocation;
            _description.text = p.companyDescription;
            _loaded = true;
          }
          return Form(
            key: _form,
            child: ListView(
              padding: AppSpacing.page,
              children: [
                Text(
                  'Job seekers see these details on your job posts and in chats. '
                  'Your profile picture is used as the company logo.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('company_name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Company name'),
                  validator: (v) => Validators.required(v, field: 'Company name'),
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('company_location'),
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: 'Company location',
                    hintText: 'For example: Erbil, Iraq',
                  ),
                  validator: (v) => Validators.maxLength(v, 80),
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('company_description'),
                  controller: _description,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 400,
                  decoration: const InputDecoration(
                    labelText: 'Short company description',
                    alignLabelWithHint: true,
                  ),
                ),
                AppSpacing.gapLg,
                PrimaryButton(
                  key: const Key('company_save'),
                  label: 'Save company details',
                  loading: busy,
                  onPressed: () => _save(p),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
