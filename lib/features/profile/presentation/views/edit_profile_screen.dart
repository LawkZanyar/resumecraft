import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../data/avatar_service.dart';
import '../viewmodels/profile_view_models.dart';
import '../widgets/profile_avatar.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    super.dispose();
  }

  EditProfileViewModel get _vm => ref.read(editProfileViewModelProvider.notifier);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final ok = await _vm.saveDetails(fullName: _name.text, location: _location.text);
    if (!mounted || !ok) return;
    showAppSnackBar(context, 'Profile saved');
    await Navigator.of(context).maybePop();
  }

  Future<void> _photo(AvatarSource source) async {
    final ok = await _vm.pickPhoto(source);
    if (mounted && ok) showAppSnackBar(context, 'Profile picture updated');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileViewModelProvider);
    final busy = ref.watch(editProfileViewModelProvider).isLoading;
    ref.listen(editProfileViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: AsyncValueView(
        value: profile,
        data: (p) {
          if (p == null) {
            return const EmptyView(icon: Icons.person_off_outlined, title: 'Not signed in');
          }
          if (!_loaded) {
            _name.text = p.fullName;
            _location.text = p.location ?? '';
            _loaded = true;
          }
          return Form(
            key: _form,
            child: ListView(
              padding: AppSpacing.page,
              children: [
                _AvatarEditor(
                  profile: p,
                  busy: busy,
                  onPhoto: _photo,
                  onPreset: _vm.choosePreset,
                  onRemove: _vm.removeAvatar,
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('edit_name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: Validators.name,
                ),
                AppSpacing.gapLg,
                TextFormField(
                  initialValue: p.email,
                  enabled: false,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('edit_location'),
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: 'City or country',
                    hintText: 'For example: Erbil, Iraq',
                  ),
                  validator: (v) => Validators.maxLength(v, 80),
                ),
                AppSpacing.gapXl,
                PrimaryButton(
                  key: const Key('edit_save'),
                  label: 'Save changes',
                  loading: busy,
                  onPressed: _save,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Current avatar with camera, gallery, preset and remove options.
class _AvatarEditor extends StatelessWidget {
  const _AvatarEditor({
    required this.profile,
    required this.busy,
    required this.onPhoto,
    required this.onPreset,
    required this.onRemove,
  });

  final UserProfile profile;
  final bool busy;
  final ValueChanged<AvatarSource> onPhoto;
  final ValueChanged<int> onPreset;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final current = AvatarPresets.indexOf(profile.profileImage);
    return AppCard(
      child: Column(
        children: [
          ProfileAvatar(name: profile.fullName, image: profile.profileImage, radius: 48),
          AppSpacing.gapSm,
          Text(
            profile.isEmployer ? 'Profile picture and company logo' : 'Profile picture',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          AppSpacing.gapMd,
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                key: const Key('avatar_camera'),
                onPressed: busy ? null : () => onPhoto(AvatarSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Take photo'),
              ),
              OutlinedButton.icon(
                key: const Key('avatar_gallery'),
                onPressed: busy ? null : () => onPhoto(AvatarSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Gallery'),
              ),
              if (profile.profileImage != null)
                TextButton(
                  key: const Key('avatar_remove'),
                  onPressed: busy ? null : onRemove,
                  child: const Text('Remove'),
                ),
            ],
          ),
          AppSpacing.gapMd,
          Text('Or choose one', style: Theme.of(context).textTheme.bodySmall),
          AppSpacing.gapSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < AvatarPresets.count; i++)
                Semantics(
                  button: true,
                  selected: current == i,
                  label: 'Preset avatar ${i + 1}',
                  child: InkResponse(
                    key: Key('avatar_preset_$i'),
                    onTap: busy ? null : () => onPreset(i),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 2,
                          color: current == i
                              ? Theme.of(context).colorScheme.primary
                              : Colors.transparent,
                        ),
                      ),
                      child: ProfileAvatar(
                        name: profile.fullName,
                        image: AvatarPresets.id(i),
                        radius: 20,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (busy) ...[AppSpacing.gapMd, const LinearProgressIndicator()],
        ],
      ),
    );
  }
}
