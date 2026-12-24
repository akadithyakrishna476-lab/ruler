import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:athletiq/screens/fitness/hands_free_auto_start.dart';
import 'package:athletiq/screens/fitness/sit_reach_auto_completion.dart';

void main() {
  const calibrationAnchors = {
    'left_ankle': {'x': 0.75, 'y': 0.62},
    'left_foot_index': {'x': 0.8, 'y': 0.63},
  };

  Map<String, Map<String, double>> pose(
    double wristX, {
    double wristVisibility = 0.9,
  }) => {
    'left_shoulder': {'x': 0.3, 'y': 0.3, 'visibility': 0.9},
    'left_hip': {'x': 0.4, 'y': 0.6, 'visibility': 0.9},
    'left_knee': {'x': 0.6, 'y': 0.61, 'visibility': 0.9},
    'left_ankle': {'x': 0.75, 'y': 0.62, 'visibility': 0.9},
    'left_foot_index': {'x': 0.8, 'y': 0.63, 'visibility': 0.9},
    'left_wrist': {'x': wristX, 'y': 0.63, 'visibility': wristVisibility},
  };

  Map<String, Map<String, double>> worldPose(double wristReachMeters) {
    const toeX = 0.6;
    const toeZ = 1.05;
    final axisLength = math.sqrt(toeX * toeX + toeZ * toeZ);
    final wristX = toeX + wristReachMeters * toeX / axisLength;
    final wristZ = toeZ + wristReachMeters * toeZ / axisLength;
    final landmarks = <String, Map<String, double>>{
      'nose': {'x': 0.4, 'y': 0.18, 'visibility': 0.95},
    };
    for (final side in ['left', 'right']) {
      for (final (part, x, y, z) in [
        ('shoulder', 0.0, 0.45, 0.0),
        ('hip', 0.0, 0.0, 0.0),
        ('knee', 0.0, 0.0, 0.5),
        ('ankle', 0.0, 0.0, 0.95),
        ('foot_index', toeX, 0.0, toeZ),
        ('wrist', wristX, 0.0, wristZ),
      ]) {
        landmarks['${side}_$part'] = {
          'x': part == 'wrist' ? 0.7 : 0.4,
          'y': part == 'wrist' ? 0.63 : 0.5,
          'visibility': 0.95,
          'world_x': x,
          'world_y': y,
          'world_z': z,
        };
      }
    }
    landmarks['nose']!.addAll({'world_x': 0.0, 'world_y': 0.6, 'world_z': 0.0});
    return landmarks;
  }

  SitReachAutoCompletionDetector detector() => SitReachAutoCompletionDetector(
    rulerZeroX: 0.5,
    rulerMarkX: 0.7,
    rulerSpanCm: 10,
    calibrationAnchors: calibrationAnchors,
    mirrorX: false,
  );

  test('submits only after calibrated forward movement and a held maximum', () {
    final reachDetector = detector();
    final frames = [
      (0, 0.80),
      (100, 0.80),
      (200, 0.80),
      (300, 0.84),
      (400, 0.88),
      (500, 0.88),
      (600, 0.88),
      (700, 0.88),
    ];

    SitReachAutoCompletionUpdate? update;
    for (final (timestamp, wristX) in frames) {
      update = reachDetector.addFrame(
        pose(wristX),
        timestampMs: timestamp.toDouble(),
        frameValid: true,
      );
    }

    expect(update?.shouldSubmit, isTrue);
    expect(update?.maximumReachCm, closeTo(4.0, 1e-9));
    expect(update?.diagnostic, contains('Submitting'));
  });

  test(
    'verified countdown starts capture and auto-submits one held reach',
    () async {
      final countdown = HandsFreeAutoStart();
      final reachDetector = detector();
      final countdownValues = <int>[];
      var positionVerified = true;
      var cameraStreamActive = true;
      var recordingStarted = false;
      var analysisSubmissions = 0;
      var submissionTriggered = false;

      final started = await countdown.run(
        isValid: () => positionVerified && cameraStreamActive,
        onCountdown: (seconds) async => countdownValues.add(seconds),
        onStart: () async {
          recordingStarted = true;
          return true;
        },
        minimumStepDuration: Duration.zero,
      );

      expect(started, isTrue);
      expect(countdownValues, [3, 2, 1]);
      expect(recordingStarted, isTrue);

      for (final (timestamp, wristX) in [
        (0, 0.80),
        (100, 0.80),
        (200, 0.80),
        (300, 0.84),
        (400, 0.88),
        (500, 0.88),
        (600, 0.88),
        (700, 0.88),
        (800, 0.88),
      ]) {
        final update = reachDetector.addFrame(
          pose(wristX),
          timestampMs: timestamp.toDouble(),
          frameValid: true,
        );
        if (recordingStarted && update.shouldSubmit && !submissionTriggered) {
          submissionTriggered = true;
          analysisSubmissions++;
        }
      }

      expect(positionVerified, isTrue);
      expect(cameraStreamActive, isTrue);
      expect(submissionTriggered, isTrue);
      expect(analysisSubmissions, 1);
    },
  );

  test('does not submit without the required calibrated movement', () {
    final reachDetector = detector();
    SitReachAutoCompletionUpdate? update;
    for (final (timestamp, wristX) in [
      (0, 0.80),
      (100, 0.80),
      (200, 0.80),
      (300, 0.82),
      (400, 0.82),
      (500, 0.82),
      (600, 0.82),
    ]) {
      update = reachDetector.addFrame(
        pose(wristX),
        timestampMs: timestamp.toDouble(),
        frameValid: true,
      );
    }

    expect(update?.shouldSubmit, isFalse);
  });

  test('does not count low-visibility wrists toward a hold', () {
    final reachDetector = detector();
    final updates = <SitReachAutoCompletionUpdate>[];
    for (final (timestamp, wristX) in [
      (0, 0.80),
      (100, 0.80),
      (200, 0.80),
      (300, 0.84),
      (400, 0.88),
      (500, 0.88),
      (600, 0.88),
      (700, 0.88),
    ]) {
      updates.add(
        reachDetector.addFrame(
          pose(wristX, wristVisibility: timestamp == 600 ? 0.2 : 0.9),
          timestampMs: timestamp.toDouble(),
          frameValid: true,
        ),
      );
    }

    expect(updates.last.shouldSubmit, isFalse);
    expect(updates.last.phase, isNot(SitReachAutoCompletionPhase.completed));
  });

  test('restarts the hold timer after the wrist moves away from maximum', () {
    final reachDetector = detector();
    SitReachAutoCompletionUpdate? update;
    for (final (timestamp, wristX) in [
      (0, 0.80),
      (100, 0.80),
      (200, 0.80),
      (300, 0.84),
      (400, 0.88),
      (500, 0.88),
      (600, 0.84),
      (700, 0.88),
      (800, 0.88),
      (900, 0.88),
    ]) {
      update = reachDetector.addFrame(
        pose(wristX),
        timestampMs: timestamp.toDouble(),
        frameValid: true,
      );
    }

    expect(update?.shouldSubmit, isFalse);

    update = reachDetector.addFrame(
      pose(0.88),
      timestampMs: 1000,
      frameValid: true,
    );
    expect(update.shouldSubmit, isTrue);
  });

  test('profile-height scale projects reach onto the 3D floor axis', () {
    final landmarks = worldPose(0.2);
    final scale = SitReachProfileScaleEstimator.estimate(landmarks, 220);

    expect(scale, isNotNull);
    expect(scale!.confidence, 'low');
    expect(scale.confidenceNote, contains('not physically validated'));
    expect(
      SitReachProfileScaleEstimator.reachCm(landmarks, 'left', scale),
      closeTo(20 * scale.correctionFactor, 1e-8),
    );
  });

  test(
    'profile estimate requires usable 3D landmarks and height agreement',
    () {
      final landmarks = worldPose(0.2);
      expect(SitReachProfileScaleEstimator.estimate(landmarks, 250), isNull);
      landmarks['left_knee']!.remove('world_z');
      landmarks['right_knee']!.remove('world_z');
      expect(SitReachProfileScaleEstimator.estimate(landmarks, 170), isNull);
    },
  );

  test('profile-height attempt auto-completes only after a held reach', () {
    final reachDetector = SitReachAutoCompletionDetector(
      profileHeightCm: 220,
      mirrorX: false,
    );
    SitReachAutoCompletionUpdate? update;
    for (final (timestamp, reach) in [
      (0, 0.0),
      (100, 0.0),
      (200, 0.0),
      (300, 0.05),
      (400, 0.1),
      (500, 0.1),
      (600, 0.1),
      (700, 0.1),
    ]) {
      update = reachDetector.addFrame(
        worldPose(reach),
        timestampMs: timestamp.toDouble(),
        frameValid: true,
      );
    }
    expect(update?.shouldSubmit, isTrue);
    expect(update?.measurementConfidence, 'low');
  });

  test('profile estimate pauses when 3D scale landmarks are missing', () {
    final reachDetector = SitReachAutoCompletionDetector(
      profileHeightCm: 170,
      mirrorX: false,
    );
    final landmarks = worldPose(0.2)
      ..['left_knee']!.remove('world_z')
      ..['right_knee']!.remove('world_z');
    final update = reachDetector.addFrame(
      landmarks,
      timestampMs: 100,
      frameValid: true,
    );
    expect(update.shouldSubmit, isFalse);
    expect(update.phase, SitReachAutoCompletionPhase.scaleUnavailable);
  });
}
