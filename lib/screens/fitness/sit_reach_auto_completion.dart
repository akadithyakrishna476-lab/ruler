import 'dart:math' as math;

class SitReachProfileScaleEstimate {
  const SitReachProfileScaleEstimate({
    required this.profileHeightCm,
    required this.modelChainLengthCm,
    required this.correctionFactor,
  });

  final double profileHeightCm;
  final double modelChainLengthCm;
  final double correctionFactor;

  String get confidence => 'low';
  String get confidenceNote =>
      'Profile-height-adjusted MediaPipe 3D estimate; not physically validated.';
}

class SitReachProfileScaleEstimator {
  static const double minProfileHeightCm = 100;
  static const double maxProfileHeightCm = 230;
  static const double minScaleFactor = 0.75;
  static const double maxScaleFactor = 1.25;
  static const double minVisibility = 0.55;

  static SitReachProfileScaleEstimate? estimate(
    Map<String, Map<String, double>> landmarks,
    double? profileHeightCm,
  ) {
    if (profileHeightCm == null ||
        !profileHeightCm.isFinite ||
        profileHeightCm < minProfileHeightCm ||
        profileHeightCm > maxProfileHeightCm) {
      return null;
    }

    final nose = _worldPoint(landmarks, 'nose');
    final shoulders = _midpoint(landmarks, 'left_shoulder', 'right_shoulder');
    final hips = _midpoint(landmarks, 'left_hip', 'right_hip');
    final knees = _midpoint(landmarks, 'left_knee', 'right_knee');
    final ankles = _midpoint(landmarks, 'left_ankle', 'right_ankle');
    final feet = _midpoint(landmarks, 'left_foot_index', 'right_foot_index');
    if ([
      nose,
      shoulders,
      hips,
      knees,
      ankles,
      feet,
    ].any((point) => point == null)) {
      return null;
    }

    final chainLengthMeters =
        _distance(nose!, shoulders!) +
        _distance(shoulders, hips!) +
        _distance(hips, knees!) +
        _distance(knees, ankles!) +
        _distance(ankles, feet!);
    if (!chainLengthMeters.isFinite || chainLengthMeters <= 0) return null;

    final modelChainLengthCm = chainLengthMeters * 100;
    final correctionFactor = profileHeightCm / modelChainLengthCm;
    if (!correctionFactor.isFinite ||
        correctionFactor < minScaleFactor ||
        correctionFactor > maxScaleFactor) {
      return null;
    }
    return SitReachProfileScaleEstimate(
      profileHeightCm: profileHeightCm,
      modelChainLengthCm: modelChainLengthCm,
      correctionFactor: correctionFactor,
    );
  }

  static double? reachCm(
    Map<String, Map<String, double>> landmarks,
    String side,
    SitReachProfileScaleEstimate scale,
  ) {
    final hip = _worldPoint(landmarks, '${side}_hip');
    final toe = _worldPoint(landmarks, '${side}_foot_index');
    if (hip == null || toe == null) return null;

    final axisX = toe.x - hip.x;
    final axisZ = toe.z - hip.z;
    final axisLength = math.sqrt(axisX * axisX + axisZ * axisZ);
    if (!axisLength.isFinite || axisLength < 0.05) return null;

    final wrists = [
      _worldPoint(landmarks, 'left_wrist'),
      _worldPoint(landmarks, 'right_wrist'),
    ].whereType<_WorldPoint>().toList();
    if (wrists.isEmpty) return null;
    if (wrists.length == 2 &&
        _distance(wrists[0], wrists[1]) * scale.correctionFactor > 8) {
      return null;
    }

    final wristX =
        wrists.map((point) => point.x).reduce((a, b) => a + b) / wrists.length;
    final wristZ =
        wrists.map((point) => point.z).reduce((a, b) => a + b) / wrists.length;
    final reachMeters =
        ((wristX - toe.x) * axisX + (wristZ - toe.z) * axisZ) / axisLength;
    final reachCm = reachMeters * 100 * scale.correctionFactor;
    return reachCm.isFinite ? reachCm : null;
  }

  static _WorldPoint? _midpoint(
    Map<String, Map<String, double>> landmarks,
    String left,
    String right,
  ) {
    final first = _worldPoint(landmarks, left);
    final second = _worldPoint(landmarks, right);
    if (first == null) return second;
    if (second == null) return first;
    return _WorldPoint(
      (first.x + second.x) / 2,
      (first.y + second.y) / 2,
      (first.z + second.z) / 2,
    );
  }

  static _WorldPoint? _worldPoint(
    Map<String, Map<String, double>> landmarks,
    String name,
  ) {
    final point = landmarks[name];
    if (point == null || (point['visibility'] ?? 0) < minVisibility) {
      return null;
    }
    final x = point['world_x'];
    final y = point['world_y'];
    final z = point['world_z'];
    if (x == null ||
        y == null ||
        z == null ||
        !x.isFinite ||
        !y.isFinite ||
        !z.isFinite) {
      return null;
    }
    return _WorldPoint(x, y, z);
  }

  static double _distance(_WorldPoint first, _WorldPoint second) => math.sqrt(
    math.pow(first.x - second.x, 2) +
        math.pow(first.y - second.y, 2) +
        math.pow(first.z - second.z, 2),
  );
}

class _WorldPoint {
  const _WorldPoint(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

enum SitReachAutoCompletionPhase {
  waitingForLandmarks,
  scaleUnavailable,
  establishingBaseline,
  reaching,
  holdingMaximum,
  completed,
}

class SitReachAutoCompletionUpdate {
  const SitReachAutoCompletionUpdate({
    required this.phase,
    required this.maximumReachCm,
    required this.measurementConfidence,
  });

  final SitReachAutoCompletionPhase phase;
  final double? maximumReachCm;
  final String measurementConfidence;

  bool get shouldSubmit => phase == SitReachAutoCompletionPhase.completed;

  String get diagnostic {
    switch (phase) {
      case SitReachAutoCompletionPhase.waitingForLandmarks:
        return 'Tracking paused: keep the side profile and at least one wrist visible.';
      case SitReachAutoCompletionPhase.scaleUnavailable:
        return '3D scale unavailable. Reposition or use the optional ruler reference.';
      case SitReachAutoCompletionPhase.establishingBaseline:
        return 'Recording the initial seated reach position.';
      case SitReachAutoCompletionPhase.reaching:
        return 'Recording: reach forward slowly; the wrist is used as a hand proxy.';
      case SitReachAutoCompletionPhase.holdingMaximum:
        final maximum = maximumReachCm?.toStringAsFixed(1);
        return 'Forward movement detected${maximum == null ? '' : ' ($maximum cm, $measurementConfidence confidence)'}. Hold your maximum comfortable reach.';
      case SitReachAutoCompletionPhase.completed:
        return measurementConfidence == 'low'
            ? 'Maximum reach held. Submitting the low-confidence profile-height estimate for analysis.'
            : 'Maximum reach held. Submitting the reference-calibrated result.';
    }
  }
}

class SitReachAutoCompletionDetector {
  SitReachAutoCompletionDetector({
    double? rulerZeroX,
    double? rulerMarkX,
    double? rulerSpanCm,
    Map<String, Map<String, double>> calibrationAnchors = const {},
    double? profileHeightCm,
    required this.mirrorX,
  }) : _profileHeightCm = profileHeightCm,
       _rulerDirection =
           rulerZeroX != null && rulerMarkX != null && rulerMarkX > rulerZeroX
           ? 1.0
           : -1.0,
       _cmPerNormalizedX =
           rulerZeroX != null &&
               rulerMarkX != null &&
               rulerSpanCm != null &&
               rulerMarkX != rulerZeroX
           ? rulerSpanCm / (rulerMarkX - rulerZeroX).abs()
           : null,
       trackedSide = _findTrackedSide(calibrationAnchors) {
    final hasAnyRulerValue =
        rulerZeroX != null || rulerMarkX != null || rulerSpanCm != null;
    final hasRuler =
        rulerZeroX != null &&
        rulerMarkX != null &&
        rulerSpanCm != null &&
        calibrationAnchors.isNotEmpty;
    if (hasAnyRulerValue &&
        (!hasRuler ||
            (rulerMarkX - rulerZeroX).abs() < 0.015 ||
            rulerSpanCm <= 0 ||
            rulerSpanCm > 100)) {
      throw ArgumentError('Sit and Reach ruler calibration is invalid.');
    }
    if (!hasRuler &&
        (profileHeightCm == null ||
            !profileHeightCm.isFinite ||
            profileHeightCm <
                SitReachProfileScaleEstimator.minProfileHeightCm ||
            profileHeightCm >
                SitReachProfileScaleEstimator.maxProfileHeightCm)) {
      throw ArgumentError('Sit and Reach profile height is unavailable.');
    }
    if (hasRuler && trackedSide == null) {
      throw ArgumentError('Sit and Reach side-profile calibration is missing.');
    }
  }

  static const double _minimumVisibility = 0.55;
  static const double _minimumMovementCm = 2.0;
  static const double _holdToleranceCm = 1.5;
  static const int _minimumHoldMs = 250;
  static const int _minimumHoldFrames = 3;
  static const List<String> _requiredParts = [
    'shoulder',
    'hip',
    'knee',
    'ankle',
    'foot_index',
  ];

  final String? trackedSide;
  final bool mirrorX;
  final double? _profileHeightCm;
  final double _rulerDirection;
  final double? _cmPerNormalizedX;
  final List<double> _baselineSamples = [];
  final List<double> _heldFrameTimes = [];
  double? _startingReachCm;
  double? _maximumReachCm;
  bool _completed = false;

  static String? _findTrackedSide(
    Map<String, Map<String, double>> calibrationAnchors,
  ) {
    for (final side in const ['left', 'right']) {
      if (calibrationAnchors.containsKey('${side}_ankle') &&
          calibrationAnchors.containsKey('${side}_foot_index')) {
        return side;
      }
    }
    return null;
  }

  SitReachAutoCompletionUpdate addFrame(
    Map<String, Map<String, double>> landmarks, {
    required double timestampMs,
    required bool frameValid,
  }) {
    if (_completed) {
      return _update(SitReachAutoCompletionPhase.completed);
    }

    if (!frameValid) {
      _heldFrameTimes.clear();
      return _update(SitReachAutoCompletionPhase.waitingForLandmarks);
    }

    String? side = trackedSide;
    if (side == null) {
      for (final candidate in const ['left', 'right']) {
        if (_requiredParts.every(
          (part) => _reliablePoint(landmarks, '${candidate}_$part') != null,
        )) {
          side = candidate;
          break;
        }
      }
    }
    if (side == null) {
      _heldFrameTimes.clear();
      return _update(SitReachAutoCompletionPhase.waitingForLandmarks);
    }

    final points = <String, (double, double)>{};
    for (final part in _requiredParts) {
      final point = _reliablePoint(landmarks, '${side}_$part');
      if (point == null) {
        _heldFrameTimes.clear();
        return _update(SitReachAutoCompletionPhase.waitingForLandmarks);
      }
      points[part] = point;
    }

    final wrists = [
      _reliablePoint(landmarks, 'left_wrist'),
      _reliablePoint(landmarks, 'right_wrist'),
    ].whereType<(double, double)>().toList();
    if (wrists.isEmpty ||
        (wrists.length == 2 && _distance(wrists[0], wrists[1]) > 0.04)) {
      _heldFrameTimes.clear();
      return _update(SitReachAutoCompletionPhase.waitingForLandmarks);
    }

    final wristX =
        wrists.map((point) => point.$1).reduce((a, b) => a + b) / wrists.length;
    final double? reachCm;
    if (_cmPerNormalizedX != null) {
      reachCm =
          (wristX - points['foot_index']!.$1) *
          _rulerDirection *
          _cmPerNormalizedX;
    } else {
      final scale = SitReachProfileScaleEstimator.estimate(
        landmarks,
        _profileHeightCm,
      );
      reachCm = scale == null
          ? null
          : SitReachProfileScaleEstimator.reachCm(landmarks, side, scale);
      if (reachCm == null) {
        _heldFrameTimes.clear();
        return _update(SitReachAutoCompletionPhase.scaleUnavailable);
      }
    }

    if (_startingReachCm == null) {
      _baselineSamples.add(reachCm);
      if (_baselineSamples.length < _minimumHoldFrames) {
        return _update(SitReachAutoCompletionPhase.establishingBaseline);
      }
      final sortedBaseline = [..._baselineSamples]..sort();
      _startingReachCm = sortedBaseline[sortedBaseline.length ~/ 2];
      _maximumReachCm = _startingReachCm;
      _heldFrameTimes
        ..clear()
        ..add(timestampMs);
      return _update(SitReachAutoCompletionPhase.reaching);
    }

    if (reachCm > _maximumReachCm!) {
      _maximumReachCm = reachCm;
      _heldFrameTimes
        ..clear()
        ..add(timestampMs);
    } else if (_maximumReachCm! - reachCm <= _holdToleranceCm) {
      _heldFrameTimes.add(timestampMs);
    } else {
      _heldFrameTimes.clear();
    }

    final movementDetected =
        _maximumReachCm! - _startingReachCm! >= _minimumMovementCm;
    final holdDetected =
        movementDetected &&
        _heldFrameTimes.length >= _minimumHoldFrames &&
        _heldFrameTimes.last - _heldFrameTimes.first >= _minimumHoldMs;
    if (holdDetected) _completed = true;

    return _update(
      _completed
          ? SitReachAutoCompletionPhase.completed
          : movementDetected
          ? SitReachAutoCompletionPhase.holdingMaximum
          : SitReachAutoCompletionPhase.reaching,
    );
  }

  (double, double)? _reliablePoint(
    Map<String, Map<String, double>> landmarks,
    String name,
  ) {
    final point = landmarks[name];
    if (point == null ||
        (point['visibility'] ?? 0) < _minimumVisibility ||
        point['x'] == null ||
        point['y'] == null) {
      return null;
    }
    final x = point['x']!;
    final y = point['y']!;
    if (!x.isFinite || !y.isFinite || x < 0 || x > 1 || y < 0 || y > 1) {
      return null;
    }
    return (mirrorX ? 1 - x : x, y);
  }

  double _distance((double, double) first, (double, double) second) =>
      math.sqrt(
        ((first.$1 - second.$1) * (first.$1 - second.$1)) +
            ((first.$2 - second.$2) * (first.$2 - second.$2)),
      );

  SitReachAutoCompletionUpdate _update(SitReachAutoCompletionPhase phase) =>
      SitReachAutoCompletionUpdate(
        phase: phase,
        maximumReachCm: _maximumReachCm,
        measurementConfidence: _cmPerNormalizedX == null ? 'low' : 'reference',
      );
}
