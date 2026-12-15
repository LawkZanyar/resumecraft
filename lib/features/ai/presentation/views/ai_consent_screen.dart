import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/ai_consent_view_model.dart';

/// Asks for consent before resume text is sent to AI. Returns true when the
/// user already agreed or agrees now.
Future<bool> ensureAiConsent(BuildContext context, WidgetRef ref) async {
  if (await ref.read(aiConsentViewModelProvider.notifier).hasConsent()) return true;
  if (!context.mounted) return false;
  final agreed = await context.push<bool>(Routes.aiConsent);
  return agreed ?? false;
}

/// The AI data notice and consent screen (Task 2.3).
class AiConsentScreen extends ConsumerStatefulWidget {
  const AiConsentScreen({super.key});

  @override
  ConsumerState<AiConsentScreen> createState() => _AiConsentScreenState();
}

class _AiConsentScreenState extends ConsumerState<AiConsentScreen> {
  Future<void> _agree() async {
    final ok = await ref.read(aiConsentViewModelProvider.notifier).agree();
    if (!mounted) return;
    if (ok) {
      await Navigator.of(context).maybePop(true);
    } else {
      showAppSnackBar(context, 'Could not save your choice. Please try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(aiConsentViewModelProvider).isLoading;
    final isSample = ref.read(aiConsentViewModelProvider.notifier).isSample;
    final profileLoaded = ref.watch(aiConsentReadyProvider);
    final text = Theme.of(context).textTheme;
    Widget point(IconData icon, String body) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22),
          AppSpacing.gapMd,
          Expanded(child: Text(body)),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Before you use AI')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          Text('How AI uses your resume', style: text.headlineSmall),
          AppSpacing.gapLg,
          point(
            Icons.upload_outlined,
            'When you use an AI feature, the text you choose (resume sections, transcripts or answers) is sent to Google Gemini through Firebase AI Logic.',
          ),
          point(
            Icons.visibility_outlined,
            'On the free tier, Google may use inputs and outputs to improve its products, and people may review them. Use made-up details if you are only trying the app.',
          ),
          point(
            Icons.verified_user_outlined,
            'AI only improves what you wrote. It never adds jobs, degrees, dates or results, and you review every change before it is saved.',
          ),
          point(Icons.undo_rounded, 'You can withdraw consent at any time in Profile → Privacy.'),
          if (isSample)
            AppCard(
              child: Text(
                'This build uses the offline sample engine, so nothing leaves your device yet. '
                'Your choice will apply when live AI is connected.',
                style: text.bodySmall,
              ),
            ),
          AppSpacing.gapXl,
          PrimaryButton(
            key: const Key('ai_consent_agree'),
            label: 'I agree',
            loading: saving,
            onPressed: profileLoaded ? _agree : null,
          ),
          AppSpacing.gapSm,
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(false),
            child: const Text('Not now'),
          ),
        ],
      ),
    );
  }
}
