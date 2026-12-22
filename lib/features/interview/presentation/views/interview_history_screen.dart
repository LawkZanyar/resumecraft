import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/interview_view_model.dart';

/// Past practice interviews, newest first, with their scores and whether the
/// score is going up. Tap one to see its report.
class InterviewHistoryScreen extends ConsumerWidget {
  const InterviewHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Interview history')),
      body: AsyncValueView<List<InterviewSession>>(
        value: ref.watch(interviewSessionsProvider),
        data: (all) {
          final done = all.where((s) => s.isComplete && s.overallScore != null).toList();
          if (done.isEmpty) {
            return EmptyView(
              icon: Icons.history_rounded,
              title: 'No finished interviews yet',
              message: 'Practise an interview; its report is kept here.',
              action: FilledButton(
                onPressed: () => context.pushReplacement(Routes.interview),
                child: const Text('Start practising'),
              ),
            );
          }
          final trend = interviewTrend(done);
          return ListView(
            padding: AppSpacing.page,
            children: [
              AppCard(
                key: const Key('interview_trend'),
                child: Row(
                  children: [
                    Icon(
                      trend > 0
                          ? Icons.trending_up_rounded
                          : trend < 0
                          ? Icons.trending_down_rounded
                          : Icons.trending_flat_rounded,
                      color: trend >= 0 ? AppColors.success : AppColors.warning,
                    ),
                    AppSpacing.gapMd,
                    Expanded(
                      child: Text(
                        done.length < 2
                            ? 'Practise again to see how your score changes.'
                            : trend == 0
                            ? 'Your average score is steady over your last interviews.'
                            : 'Your latest interviews average ${trend.abs()} points '
                                  '${trend > 0 ? 'higher' : 'lower'} than the ones before.',
                      ),
                    ),
                  ],
                ),
              ),
              const SectionHeader('Past interviews'),
              for (final s in done)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    key: Key('history_${s.sessionId}'),
                    onTap: () => context.push('${Routes.interviewReport}?id=${s.sessionId}'),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.jobTitle, style: text.titleSmall),
                              Text(
                                '${s.category} · ${s.answers.length} answers · '
                                '${Formatters.date(s.createdAt)}',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (s.isSample) const SampleBadge(),
                        AppSpacing.gapSm,
                        Pill(
                          text: '${s.overallScore}/100',
                          color: AppColors.scoreColor(s.overallScore!),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Points between the average of the latest half of [sessions] (newest
/// first) and the older half. 0 with fewer than two sessions.
int interviewTrend(List<InterviewSession> sessions) {
  final scores = [
    for (final s in sessions)
      if (s.overallScore != null) s.overallScore!,
  ];
  if (scores.length < 2) return 0;
  final half = scores.length ~/ 2;
  double avg(Iterable<int> x) => x.reduce((a, b) => a + b) / x.length;
  return (avg(scores.take(half)) - avg(scores.skip(half))).round();
}
