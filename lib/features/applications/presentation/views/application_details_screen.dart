import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../chat/presentation/widgets/start_chat_button.dart';
import '../viewmodels/application_details_view_model.dart';
import '../viewmodels/tracker_view_model.dart';
import '../widgets/application_widgets.dart';
import '../widgets/follow_up_message_sheet.dart';

/// Change status, dates and notes of one application.
class ApplicationDetailsScreen extends ConsumerStatefulWidget {
  const ApplicationDetailsScreen({super.key, required this.applicationId});

  final String applicationId;

  @override
  ConsumerState<ApplicationDetailsScreen> createState() => _ApplicationDetailsScreenState();
}

class _ApplicationDetailsScreenState extends ConsumerState<ApplicationDetailsScreen> {
  final _notes = TextEditingController();
  bool _notesLoaded = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  /// Saves the change; date and status changes also update reminders.
  Future<void> _save(JobApplication updated, {String? message, bool reminders = false}) async {
    final vm = ref.read(applicationDetailsViewModelProvider.notifier);
    final r = await vm.save(updated);
    if (!mounted) return;
    if (!r.isOk) {
      showAppSnackBar(context, 'Could not save the change.', error: true);
      return;
    }
    if (reminders) {
      final sync = await vm.syncReminders(updated);
      if (!mounted) return;
      showAppSnackBar(context, [?message, sync].join('. '));
    } else if (message != null) {
      showAppSnackBar(context, message);
    }
  }

  Future<void> _followUpIn(JobApplication a, int days) async {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day + days, 9);
    await _save(
      a.copyWith(followUpDate: d),
      message: 'Follow-up on ${Formatters.date(d)}',
      reminders: true,
    );
  }

  Future<DateTime?> _pickDateTime(DateTime? initial, {bool withTime = true}) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return null;
    if (!withTime) return DateTime(date.year, date.month, date.day, 9);
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? DateTime(now.year, now.month, now.day, 10)),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _delete(JobApplication a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove from tracker?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(applicationDetailsViewModelProvider.notifier).delete(a.applicationId);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(applicationByIdProvider(widget.applicationId));
    return Scaffold(
      appBar: AppBar(title: const Text('Application')),
      body: AsyncValueView<JobApplication?>(
        value: app,
        data: (a) {
          if (a == null) {
            return const EmptyView(icon: Icons.search_off_rounded, title: 'Application not found');
          }
          if (!_notesLoaded) {
            _notes.text = a.notes;
            _notesLoaded = true;
          }
          final text = Theme.of(context).textTheme;
          return ListView(
            padding: AppSpacing.page,
            children: [
              AppCard(
                onTap: () => context.push(Routes.jobDetails(a.jobId)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.jobSnapshot.title, style: text.titleMedium),
                    Text('${a.jobSnapshot.company} · ${a.jobSnapshot.location}'),
                  ],
                ),
              ),
              const SectionHeader('Status'),
              if (a.isInApp) ...[
                // Sent in the app: the employer sets the status; it updates live here.
                AppCard(
                  key: const Key('in_app_status'),
                  child: Row(
                    children: [
                      StatusPill(a.status),
                      AppSpacing.gapMd,
                      Expanded(
                        child: Text(
                          'Sent in the app. ${a.jobSnapshot.company} updates this status.',
                          style: text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.gapSm,
                StartChatButton(
                  job: a.jobSnapshot,
                  seekerId: a.userId,
                  seekerName: a.seekerName,
                  applicationId: a.applicationId,
                  label: 'Message the employer',
                ),
              ] else
                DropdownButtonFormField<ApplicationStatus>(
                  key: const Key('status_dropdown'),
                  initialValue: a.status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final s in ApplicationStatus.values)
                      DropdownMenuItem(value: s, child: StatusPill(s)),
                  ],
                  onChanged: (s) {
                    if (s == null || s == a.status) return;
                    final applied = s == ApplicationStatus.applied && a.applicationDate == null
                        ? DateTime.now()
                        : null;
                    _save(
                      a.copyWith(status: s, applicationDate: applied),
                      message: 'Status: ${s.label}',
                      reminders: true,
                    );
                  },
                ),
              const SectionHeader('Dates'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _DateTile(
                      icon: Icons.send_outlined,
                      label: 'Application date',
                      value: Formatters.date(a.applicationDate),
                      onTap: () async {
                        final d = await _pickDateTime(a.applicationDate, withTime: false);
                        if (d != null) await _save(a.copyWith(applicationDate: d));
                      },
                    ),
                    _DateTile(
                      key: const Key('interview_date_tile'),
                      icon: Icons.event_available_rounded,
                      label: 'Interview',
                      value: Formatters.dateTime(a.interviewDate),
                      onClear: a.interviewDate == null
                          ? null
                          : () => _save(a.copyWith(clearInterviewDate: true), reminders: true),
                      onTap: () async {
                        final d = await _pickDateTime(a.interviewDate);
                        if (d != null) {
                          await _save(
                            a.copyWith(
                              interviewDate: d,
                              status: ApplicationStatus.interviewScheduled,
                            ),
                            message: 'Interview date saved',
                            reminders: true,
                          );
                        }
                      },
                    ),
                    _DateTile(
                      icon: Icons.mark_email_unread_outlined,
                      label: 'Follow-up',
                      value: Formatters.dateTime(a.followUpDate),
                      onClear: a.followUpDate == null
                          ? null
                          : () => _save(a.copyWith(clearFollowUpDate: true), reminders: true),
                      onTap: () async {
                        final d = await _pickDateTime(a.followUpDate);
                        if (d != null) {
                          await _save(
                            a.copyWith(followUpDate: d),
                            message: 'Follow-up date saved',
                            reminders: true,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ActionChip(
                    key: const Key('follow_up_3_days'),
                    avatar: const Icon(Icons.alarm_add_outlined, size: 18),
                    label: const Text('Follow up in 3 days'),
                    onPressed: () => _followUpIn(a, 3),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.alarm_add_outlined, size: 18),
                    label: const Text('In 1 week'),
                    onPressed: () => _followUpIn(a, 7),
                  ),
                ],
              ),
              _ReminderSummary(applicationId: a.applicationId),
              const SectionHeader('Notes'),
              TextField(
                key: const Key('application_notes'),
                controller: _notes,
                maxLines: 5,
                minLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Contacts, questions to ask, salary notes…',
                ),
              ),
              AppSpacing.gapSm,
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  key: const Key('save_notes'),
                  onPressed: () => _save(a.copyWith(notes: _notes.text), message: 'Notes saved'),
                  child: const Text('Save notes'),
                ),
              ),
              const SectionHeader('Follow-up message'),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('write_follow_up'),
                  onPressed: () => showFollowUpMessageSheet(
                    context,
                    ref,
                    a,
                    onSaveToNotes: (m) async {
                      _notes.text = [_notes.text.trim(), m].where((t) => t.isNotEmpty).join('\n\n');
                      await _save(
                        a.copyWith(notes: _notes.text),
                        message: 'Message saved to notes',
                      );
                    },
                  ),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Write a follow-up message with AI'),
                ),
              ),
              AppSpacing.gapXl,
              TextButton.icon(
                onPressed: () => _delete(a),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Remove from tracker'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    subtitle: Text(value),
    onTap: onTap,
    trailing: onClear == null
        ? const Icon(Icons.edit_calendar_outlined)
        : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: onClear),
  );
}

/// Reminders currently scheduled for this application.
class _ReminderSummary extends ConsumerWidget {
  const _ReminderSummary({required this.applicationId});

  final String applicationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(applicationRemindersListProvider(applicationId));
    return ListTile(
      key: const Key('reminder_summary'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        items.isEmpty ? Icons.notifications_none_rounded : Icons.notifications_active_outlined,
      ),
      title: Text(
        items.isEmpty
            ? 'No reminders yet'
            : '${items.length} reminder${items.length == 1 ? '' : 's'} set',
      ),
      subtitle: items.isEmpty
          ? const Text('Set an interview or follow-up date to get reminded.')
          : Text(
              items
                  .map((n) => '${n.type.label}: ${Formatters.dateTime(n.scheduledDate)}')
                  .join('\n'),
            ),
    );
  }
}
