/// Direction of a tilt gesture.
enum TiltDirection { left, right }

/// Turns gyroscope readings into "tilted left" / "tilted right" gestures.
///
/// The rotation speed around the phone's long axis (y) is added up over time
/// into an angle. When the angle passes [threshold] (about 25 degrees) a tilt
/// is reported, the angle is reset and further tilts are ignored for
/// [cooldown], so one movement gives one swipe. The angle slowly returns to
/// zero ([leakPerSecond]) so that holding the phone slightly tilted, or slow
/// drift, never triggers anything.
class TiltDetector {
  TiltDetector({
    this.threshold = 0.45,
    this.cooldown = const Duration(milliseconds: 900),
    this.leakPerSecond = 1.5,
  });

  /// Angle in radians that counts as a tilt.
  final double threshold;
  final Duration cooldown;
  final double leakPerSecond;

  double _angle = 0;
  DateTime? _last;
  DateTime? _blockedUntil;

  /// Current tilt from -1 (fully left) to 1 (fully right), for the on-screen
  /// indicator.
  double get progress => (_angle / threshold).clamp(-1.0, 1.0);

  /// True right after a tilt, while new tilts are ignored.
  bool coolingDown(DateTime now) => _blockedUntil != null && now.isBefore(_blockedUntil!);

  /// Adds one reading: [y] is the rotation speed around the long axis in
  /// rad/s (positive = right edge turning away). Returns a tilt or null.
  TiltDirection? add(double y, DateTime time) {
    final last = _last;
    _last = time;
    if (last == null) return null;
    final dt = time.difference(last).inMicroseconds / 1e6;
    if (dt <= 0 || dt > 0.5) return null; // first reading after a pause
    if (coolingDown(time)) {
      _angle = 0;
      return null;
    }
    _angle += y * dt;
    _angle -= _angle * (leakPerSecond * dt).clamp(0.0, 1.0);
    if (_angle.abs() < threshold) return null;
    final dir = _angle > 0 ? TiltDirection.right : TiltDirection.left;
    _angle = 0;
    _blockedUntil = time.add(cooldown);
    return dir;
  }

  void reset() {
    _angle = 0;
    _last = null;
    _blockedUntil = null;
  }
}

/// Recognises a shake: [peaks] strong movements (over [force] m/s², gravity
/// removed) within [window]. After a shake, new shakes are ignored for
/// [cooldown].
class ShakeDetector {
  ShakeDetector({
    this.force = 12,
    this.peaks = 3,
    this.window = const Duration(milliseconds: 800),
    this.cooldown = const Duration(milliseconds: 1500),
  });

  final double force;
  final int peaks;
  final Duration window;
  final Duration cooldown;

  final List<DateTime> _hits = [];
  DateTime? _blockedUntil;

  /// Adds one accelerometer reading. Returns true when it completes a shake.
  bool add(double x, double y, double z, DateTime time) {
    if (_blockedUntil != null && time.isBefore(_blockedUntil!)) return false;
    final strong = x * x + y * y + z * z > force * force;
    if (!strong) return false;
    // A peak lasts several readings; count each peak once.
    if (_hits.isNotEmpty && time.difference(_hits.last) < const Duration(milliseconds: 120)) {
      return false;
    }
    _hits
      ..add(time)
      ..removeWhere((t) => time.difference(t) > window);
    if (_hits.length < peaks) return false;
    _hits.clear();
    _blockedUntil = time.add(cooldown);
    return true;
  }
}
