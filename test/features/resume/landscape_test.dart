import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/routes.dart';

import '../../helpers/landscape.dart';

/// Home and resume screens on a landscape phone.
void main() {
  const id = 'sample-resume-designer-sample-user';
  for (final r in [
    Routes.home,
    Routes.resumes,
    Routes.resumeNew,
    Routes.templates,
    Routes.scanner,
    Routes.resumeEdit(id),
    Routes.resumePreview(id),
    Routes.resumeCustomize(id),
  ]) {
    testWidgets('landscape fits: $r', (tester) async {
      setLandscapePhone(tester);
      final c = await pumpSignedInApp(tester);
      await expectFitsAt(tester, c, r);
    });
  }
}
