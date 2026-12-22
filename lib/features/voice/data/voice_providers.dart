import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'speech_service.dart';

/// Speech-to-text on the device. Tests replace it with a fake.
final speechServiceProvider = Provider<SpeechService>((ref) => DeviceSpeechService());
