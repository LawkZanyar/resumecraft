import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/routes.dart';

import '../../helpers/landscape.dart';

/// AI assistant, interview, voice and profile screens on a landscape phone.
void main() {
  for (final r in [
    Routes.assistant,
    Routes.improveResume,
    Routes.analysis,
    Routes.skills,
    Routes.voice,
    Routes.interview,
    Routes.compatibility('nova-01'),
    Routes.profile,
    Routes.editProfile,
    Routes.settings,
  ]) {
    testWidgets('landscape fits: $r', (tester) async {
      setLandscapePhone(tester);
      final c = await pumpSignedInApp(tester);
      await expectFitsAt(tester, c, r);
    });
  }

  testWidgets('landscape fits: employer profile and company details', (tester) async {
    setLandscapePhone(tester);
    final c = await pumpSignedInApp(tester, employer: true);
    await expectFitsAt(tester, c, Routes.profile);
    await expectFitsAt(tester, c, Routes.companyProfile);
  });
}
