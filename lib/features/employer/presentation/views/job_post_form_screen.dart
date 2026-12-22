import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../jobs/domain/geo.dart';
import '../../../jobs/presentation/views/job_location_screen.dart';
import '../viewmodels/job_post_view_models.dart';
import '../widgets/skill_tags_field.dart';

/// Create a job post, or edit one when [jobId] is given.
class JobPostFormScreen extends ConsumerStatefulWidget {
  const JobPostFormScreen({super.key, this.jobId});

  final String? jobId;

  @override
  ConsumerState<JobPostFormScreen> createState() => _JobPostFormScreenState();
}

class _JobPostFormScreenState extends ConsumerState<JobPostFormScreen> {
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  String _type = jobTypes.first;
  List<String> _required = [];
  List<String> _nice = [];
  Job? _existing;
  GeoPoint? _pin;
  bool _loaded = false;

  @override
  void dispose() {
    for (final c in [_title, _location, _description, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Job j) {
    _existing = j;
    _title.text = j.title;
    _location.text = j.location;
    _description.text = j.description;
    _min.text = j.salaryMin?.toString() ?? '';
    _max.text = j.salaryMax?.toString() ?? '';
    _type = jobTypes.contains(j.employmentType) ? j.employmentType : jobTypes.first;
    _required = [...j.requirements];
    _nice = [...j.niceToHave];
    _pin = j.hasPosition && !j.locationIsApproximate ? GeoPoint(j.latitude!, j.longitude!) : null;
    _loaded = true;
  }

  Future<void> _save() async {
    final id = await ref
        .read(jobPostFormViewModelProvider.notifier)
        .save(
          JobPostInput(
            title: _title.text,
            location: _location.text,
            employmentType: _type,
            description: _description.text,
            requiredSkills: _required,
            niceToHave: _nice,
            salaryMin: int.tryParse(_min.text.trim()),
            salaryMax: int.tryParse(_max.text.trim()),
            latitude: _pin?.latitude,
            longitude: _pin?.longitude,
          ),
          existing: _existing,
        );
    if (!mounted || id == null) return;
    showAppSnackBar(context, _existing == null ? 'Job posted' : 'Changes saved');
    if (_existing == null) {
      context.pushReplacement(Routes.jobPostDetails(id));
    } else {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(jobPostFormViewModelProvider).isLoading;
    ref.listen(jobPostFormViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    final editing = widget.jobId != null;
    if (editing && !_loaded) {
      final post = ref.watch(employerPostProvider(widget.jobId!));
      if (post.value case final j?) {
        _fill(j);
      } else {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit job')),
          body: post.isLoading
              ? const LoadingView()
              : const EmptyView(icon: Icons.work_off_outlined, title: 'This job no longer exists'),
        );
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit job' : 'Post a job')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          TextField(
            key: const Key('post_title'),
            controller: _title,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Job title'),
          ),
          AppSpacing.gapLg,
          TextField(
            key: const Key('post_location'),
            controller: _location,
            decoration: const InputDecoration(
              labelText: 'City',
              hintText: 'For example: Erbil, Iraq',
            ),
          ),
          AppSpacing.gapSm,
          ListTile(
            key: const Key('post_map_pin'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              _pin == null ? Icons.add_location_alt_outlined : Icons.location_on_rounded,
            ),
            title: Text(_pin == null ? 'Add a map pin (optional)' : 'Map pin set'),
            subtitle: Text(
              _pin == null
                  ? 'Job seekers see the exact place on the jobs map.'
                  : '${_pin!.latitude.toStringAsFixed(4)}, ${_pin!.longitude.toStringAsFixed(4)}',
            ),
            trailing: _pin == null
                ? null
                : IconButton(
                    tooltip: 'Remove the pin',
                    onPressed: () => setState(() => _pin = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
            onTap: () async {
              final p = await pickJobLocation(context, initial: _pin);
              if (p != null && mounted) setState(() => _pin = p);
            },
          ),
          AppSpacing.gapLg,
          DropdownButtonFormField<String>(
            key: const Key('post_type'),
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Job type'),
            items: [for (final t in jobTypes) DropdownMenuItem(value: t, child: Text(t))],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          AppSpacing.gapLg,
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('post_salary_min'),
                  controller: _min,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Salary from (USD/month)'),
                ),
              ),
              AppSpacing.gapMd,
              Expanded(
                child: TextField(
                  key: const Key('post_salary_max'),
                  controller: _max,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Salary to (optional)'),
                ),
              ),
            ],
          ),
          AppSpacing.gapLg,
          TextField(
            key: const Key('post_description'),
            controller: _description,
            minLines: 4,
            maxLines: 10,
            maxLength: 2000,
            decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true),
          ),
          AppSpacing.gapMd,
          SkillTagsField(
            fieldKey: const Key('post_required'),
            label: 'Required skills',
            tags: _required,
            onChanged: (v) => setState(() => _required = v),
          ),
          AppSpacing.gapLg,
          SkillTagsField(
            fieldKey: const Key('post_nice'),
            label: 'Nice-to-have skills (optional)',
            tags: _nice,
            onChanged: (v) => setState(() => _nice = v),
          ),
          AppSpacing.gapXl,
          PrimaryButton(
            key: const Key('post_save'),
            label: editing ? 'Save changes' : 'Publish job',
            loading: busy,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
