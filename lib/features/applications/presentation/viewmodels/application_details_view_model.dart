import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../data/application_providers.dart';

/// ViewModel of one tracked application: save changes and remove it from
/// the tracker.
class ApplicationDetailsViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<Result<void>> save(JobApplication updated) =>
      ref.read(applicationRepositoryProvider).updateApplication(updated);

  Future<Result<void>> delete(String applicationId) =>
      ref.read(applicationRepositoryProvider).deleteApplication(applicationId);
}

final applicationDetailsViewModelProvider = NotifierProvider<ApplicationDetailsViewModel, void>(
  ApplicationDetailsViewModel.new,
);
