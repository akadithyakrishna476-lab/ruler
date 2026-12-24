import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:athletiq/screens/fitness/hands_free_auto_start.dart';

void main() {
  test('verified position counts down three seconds and starts once', () async {
    final countdown = HandsFreeAutoStart();
    final steps = <int>[];
    var starts = 0;
    final stopwatch = Stopwatch()..start();

    final started = await countdown.run(
      isValid: () => true,
      onCountdown: (seconds) async => steps.add(seconds),
      onStart: () async {
        starts++;
        return true;
      },
    );

    expect(started, isTrue);
    expect(steps, [3, 2, 1]);
    expect(starts, 1);
    expect(
      stopwatch.elapsed,
      greaterThanOrEqualTo(const Duration(milliseconds: 2850)),
    );
    expect(countdown.isRunning, isFalse);
  });

  test('invalid positioning cancels before starting', () async {
    final countdown = HandsFreeAutoStart();
    final steps = <int>[];
    var positionValid = true;
    var starts = 0;

    final started = await countdown.run(
      isValid: () => positionValid,
      onCountdown: (seconds) async {
        steps.add(seconds);
        positionValid = false;
      },
      onStart: () async {
        starts++;
        return true;
      },
      minimumStepDuration: Duration.zero,
    );

    expect(started, isFalse);
    expect(steps, [3]);
    expect(starts, 0);
    expect(countdown.isRunning, isFalse);
  });

  test(
    'a second countdown cannot overlap and cancellation releases the latch',
    () async {
      final countdown = HandsFreeAutoStart();
      final firstStep = Completer<void>();
      var starts = 0;
      final firstRun = countdown.run(
        isValid: () => true,
        onCountdown: (seconds) async {
          if (seconds == 3) await firstStep.future;
        },
        onStart: () async {
          starts++;
          return true;
        },
        minimumStepDuration: Duration.zero,
      );
      await Future<void>.delayed(Duration.zero);

      expect(countdown.isRunning, isTrue);
      final duplicateRun = await countdown.run(
        isValid: () => true,
        onCountdown: (_) async {},
        onStart: () async => true,
        minimumStepDuration: Duration.zero,
      );
      expect(duplicateRun, isFalse);

      countdown.cancel();
      firstStep.complete();
      expect(await firstRun, isFalse);
      expect(starts, 0);
      expect(countdown.isRunning, isFalse);
    },
  );

  test('an early invalidation does not strand a later countdown', () async {
    final countdown = HandsFreeAutoStart();
    var positionValid = true;
    var starts = 0;

    final cancelled = await countdown.run(
      isValid: () => positionValid,
      beforeStart: () async => positionValid = false,
      onCountdown: (_) async {},
      onStart: () async {
        starts++;
        return true;
      },
      minimumStepDuration: Duration.zero,
    );
    expect(cancelled, isFalse);
    expect(countdown.isRunning, isFalse);

    positionValid = true;
    final started = await countdown.run(
      isValid: () => positionValid,
      onCountdown: (_) async {},
      onStart: () async {
        starts++;
        return true;
      },
      minimumStepDuration: Duration.zero,
    );
    expect(started, isTrue);
    expect(starts, 1);
  });
}
