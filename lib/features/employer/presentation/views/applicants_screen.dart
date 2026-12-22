import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';
import 'applicant_details_screen.dart';

/// Everyone who applied to the employer's jobs, filterable by job.
/// Tap an applicant to see their resume and change the status. On wide
/// screens (landscape) the chosen applicant is shown next to the list.
class ApplicantsScreen extends ConsumerStatefulWidget {
  const ApplicantsScreen({super.key});

  @override
  ConsumerState<ApplicantsScreen> createState() => _ApplicantsScreenState();
}

class _ApplicantsScreenState extends ConsumerState<ApplicantsScreen> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final twoPanes = useTwoPanes(context);
    final state = ref.watch(applicantsViewModelProvider);
    final posts = ref.watch(employerPostsProvider).value ?? const [];
    final filter = ref.watch(applicantsFilterProvider);
    final choices = <(String?, String)>[
      (null, 'All jobs'),
      for (final j in posts) (j.jobId, j.title),
    ];
    final open = _open ?? (twoPanes ? state.value?.firstOrNull?.applicationId : null);
    final list = Column(
      children: [
        if (posts.isNotEmpty)
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              children: [
                for (final (id, label) in choices)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm, top: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: filter == id,
                      onSelected: (_) => ref.read(applicantsFilterProvider.notifier).select(id),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: AsyncValueView(
            value: state,
            onRetry: () => ref.read(applicantsViewModelProvider.notifier).refresh(),
            data: (apps) => apps.isEmpty
                ? const EmptyView(
                    icon: Icons.people_outline_rounded,
                    title: 'No applicants yet',
                    message: 'When job seekers apply in the app, they appear here.',
                  )
                : RefreshIndicator(
                    onRefresh: () async => ref.read(applicantsViewModelProvider.notifier).refresh(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: AppSpacing.page,
                      children: [
                        for (final a in apps)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: ApplicantTile(
                              application: a,
                              onTap: () => twoPanes
                                  ? setState(() => _open = a.applicationId)
                                  : context.push(Routes.applicantDetails(a.applicationId)),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Applicants')),
      body: TwoPane(
        listWidth: 320,
        list: list,
        details: open == null
            ? const EmptyView(icon: Icons.person_search_outlined, title: 'Choose an applicant')
            : ApplicantDetailsScreen(key: ValueKey(open), applicationId: open, embedded: true),
      ),
    );
  }
}
