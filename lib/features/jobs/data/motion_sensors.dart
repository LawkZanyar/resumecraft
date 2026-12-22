import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// One reading of a three-axis motion sensor.
class MotionSample {
  const MotionSample(this.x, this.y, this.z, this.time);

  final double x;
  final double y;
  final double z;
  final DateTime time;
}

/// The phone's movement sensors, behind an interface so tests can drive them.
abstract interface class MotionSensors {
  /// Rotation speed around each axis, in radians per second.
  Stream<MotionSample> gyroscope();

  /// Acceleration without gravity, in m/s².
  Stream<MotionSample> userAccelerometer();

  /// True when the device reports gyroscope readings.
  Future<bool> hasGyroscope();
}

/// Real sensors through `sensors_plus`.
class DeviceMotionSensors implements MotionSensors {
  static const _period = Duration(milliseconds: 20); // about 50 readings a second

  @override
  Stream<MotionSample> gyroscope() => gyroscopeEventStream(
    samplingPeriod: _period,
  ).map((e) => MotionSample(e.x, e.y, e.z, e.timestamp));

  @override
  Stream<MotionSample> userAccelerometer() => userAccelerometerEventStream(
    samplingPeriod: _period,
  ).map((e) => MotionSample(e.x, e.y, e.z, e.timestamp));

  @override
  Future<bool> hasGyroscope() async {
    try {
      await gyroscopeEventStream().first.timeout(const Duration(seconds: 2));
      return true;
    } catch (_) {
      // No sensor: the stream fails, or never sends a reading.
      return false;
    }
  }
}

final motionSensorsProvider = Provider<MotionSensors>((ref) => DeviceMotionSensors());
