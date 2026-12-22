import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/router.dart';
import 'package:resumecraft/app/routes.dart';
import 'package:resumecraft/features/employer/presentation/views/applicant_details_screen.dart';

import '../../helpers/landscape.dart';

/// Job, tracker and employer screens on a landscape phone.
void main() {
  for (final r in [
    Routes.jobs,
    Routes.jobSearch,
    Routes.savedJobs,
    Routes.jobDeck,
    Routes.tracker,
    Routes.trackerStats,
    Routes.jobDetails('sample-01'),
    Routes.jobDetails('nova-01'),
    Routes.applicationDetails('sample-inapp-sara-1'),
  ]) {
    testWidgets('landscape fits: $r', (tester) async {
      setLandscapePhone(tester);
      final c = await pumpSignedInApp(tester);
      await expectFitsAt(tester, c, r);
    });
  }

  for (final r in [
    Routes.dashboard,
    Routes.myJobs,
    Routes.applicants,
    Routes.jobPostNew,
    Routes.jobPostDetails('nova-01'),
    Routes.jobPostEdit('nova-01'),
    Routes.applicantDetails('sample-inapp-lana-1'),
  ]) {
    testWidgets('landscape fits (employer): $r', (tester) async {
      setLandscapePhone(tester);
      final c = await pumpSignedInApp(tester, employer: true);
      await expectFitsAt(tester, c, r);
    });
  }

  testWidgets('landscape Applicants: tapping an applicant shows them beside the list', (
    tester,
  ) async {
    setLandscapePhone(tester);
    final c = await pumpSignedInApp(tester, employer: true);
    await expectFitsAt(tester, c, Routes.applicants);
    final tile = find.text('Ahmed Saleh (Sample)', skipOffstage: false).first;
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    // Still on the Applicants page, with the applicant open on the right.
    expect(c.read(routerProvider).state.uri.path, Routes.applicants);
    final details = tester.widget<ApplicantDetailsScreen>(find.byType(ApplicantDetailsScreen));
    expect(details.applicationId, 'sample-inapp-ahmed-1');
    expect(tester.takeException(), isNull);
  });
}
