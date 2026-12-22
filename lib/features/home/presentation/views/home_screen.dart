import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/sprint_label.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../../../applications/presentation/widgets/application_widgets.dart';
import '../../../chat/presentation/widgets/chat_widgets.dart';
import '../../../jobs/presentation/widgets/job_card.dart';
import '../viewmodels/home_view_model.dart';
import '../widgets/home_widgets.dart';
import '../widgets/resume_status_row.dart';

/// Job seeker dashboard: resume status, quick actions, recent applications,
/// jobs, activity and AI tips.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = ref.watch(homeFirstNameProvider);
    final activity = ref.watch(recentActivityProvider);
    final tips = ref.watch(homeTipsProvider);
    final apps = ref.watch(homeRecentApplicationsProvider);
    final posts = ref.watch(homeOpenPostsProvider);
    final unread = ref.watch(homeUnreadMessagesProvider);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async =>
              ref.read(homeViewModelProvider.notifier).refresh(),
          child: ListView(
            padding: AppSpacing.page,
            children: [
              WelcomeHeader(firstName: first),
              AppSpacing.gapLg,
              const ResumeStatusRow(),
              const SectionHeader('Quick actions'),
              QuickActionsGrid(
                actions: [
                  QuickAction(
                    Icons.note_add_outlined,
                    'Create resume',
                    () => context.push(Routes.resumeNew),
                  ),
                  // The scanner arrives in Sprint 3.
                  QuickAction(
                    Icons.document_scanner_outlined,
                    'Scan resume',
                    () => showAppSnackBar(
                      context,
                      'Scanning a paper resume is available in Sprint 3.',
                    ),
                  ),
                  QuickAction(
                    Icons.mic_none_rounded,
                    'Voice to resume',
                    () => context.push(Routes.voice),
                  ),
                  QuickAction(
                    Icons.travel_explore_rounded,
                    'Find jobs',
                    () => context.go(Routes.jobs),
                  ),
                ],
              ),
              AppSpacing.gapSm,

              const Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [Text('Scan resume'), SprintLabel(3)],
              ),

              AppSpacing.gapLg,
              InterviewEntryCard(onTap: () => context.push(Routes.interview)),
              AppSpacing.gapMd,
              AppCard(
                key: const Key('home_messages'),
                onTap: () => context.push(Routes.inbox),
                child: Row(
                  children: [
                    const Icon(Icons.forum_outlined),
                    AppSpacing.gapMd,
                    const Expanded(child: Text('Messages with employers')),
                    UnreadBadge(unread),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
              SectionHeader(
                'Recent applications',
                action: TextButton(
                  onPressed: () => context.push(Routes.tracker),
                  child: const Text('Tracker'),
                ),
              ),
              apps.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => ErrorView(error: e),
                data: (list) => list.isEmpty
                    ? const AppCard(
                        child: Text(
                          'Jobs you apply to or track will appear here.',
                        ),
                      )
                    : Column(
                        children: [
                          for (final a in list)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: ApplicationCard(application: a),
                            ),
                        ],
                      ),
              ),
              const SectionHeader(
                'Jobs you may like',
                trailing: SprintLabel(4),
              ),
              Text(
                'Newest jobs posted in the app. Personal matching to your skills '
                'arrives in Sprint 4.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              AppSpacing.gapSm,
              posts.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => ErrorView(error: e),
                data: (list) => list.isEmpty
                    ? const AppCard(
                        child: Text('No jobs have been posted in the app yet.'),
                      )
                    : Column(
                        children: [
                          for (final j in list.take(3))
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: JobCard(job: j),
                            ),
                        ],
                      ),
              ),
              const SectionHeader('Recent activity'),
              AnimatedSwitcher(
                duration: AppSpacing.animMedium,
                child: activity.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => ErrorView(error: e),
                  data: (items) => items.isEmpty
                      ? const AppCard(
                          child: Text(
                            'Your recent resumes, applications and practice will appear here.',
                          ),
                        )
                      : AppCard(
                          key: ValueKey(items.length),
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final a in items)
                                ActivityTile(
                                  icon: a.icon,
                                  title: a.title,
                                  time: Formatters.relative(a.when),
                                  onTap: () => context.push(a.route),
                                ),
                            ],
                          ),
                        ),
                ),
              ),
              SectionHeader(
                'AI recommendations',
                trailing: tips.value?.isSampleAi ?? false
                    ? const SampleAiLabel()
                    : null,
              ),
              tips.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const AiTipCard(
                  tip: 'Recommendations are unavailable right now.',
                ),
                data: (t) {
                  if (t == null) {
                    return AiTipCard(
                      tip: 'Create a resume to get personal recommendations.',
                      onTap: () => context.push(Routes.resumeNew),
                    );
                  }
                  if (t.tips.isEmpty) {
                    return const AiTipCard(
                      tip:
                          'Your latest resume covers all the essentials. Nice work!',
                    );
                  }
                  return Column(
                    children: [
                      for (final tip in t.tips)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: AiTipCard(
                            tip: tip,
                            onTap: () => context.push(Routes.analysis),
                          ),
                        ),
                      if (!t.fromAi)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => context.push(Routes.analysis),
                            child: const Text('Get AI recommendations'),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
