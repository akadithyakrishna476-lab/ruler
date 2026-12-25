import 'package:athletiq/models/athlete_profile_models.dart';
import 'package:athletiq/screens/fitness/fitness_completion_tracker.dart';
import 'package:athletiq/screens/fitness/fitness_completion_widgets.dart';
import 'package:athletiq/screens/fitness/fitness_instructions_screen.dart';
import 'package:athletiq/screens/fitness/fitness_intro_screen.dart';
import 'package:athletiq/screens/fitness/fitness_knowledge_data.dart';
import 'package:athletiq/screens/fitness/fitness_result_screen.dart';
import 'package:athletiq/services/fitness_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeFitnessService extends FitnessService {
  _FakeFitnessService({
    List<FitnessAssessmentRecord>? initialRecords,
    this.shouldFailSave = false,
  }) : _store = List<FitnessAssessmentRecord>.from(initialRecords ?? const []) {
    for (final rec in _store) {
      if (rec.id.isNotEmpty) {
        _history.putIfAbsent(rec.id, () => []).add(rec);
      }
    }
  }

  final List<FitnessAssessmentRecord> _store;
  final Map<String, List<FitnessAssessmentRecord>> _history = {};
  final bool shouldFailSave;
  int saveCalls = 0;

  @override
  Future<List<FitnessAssessmentRecord>> getAssessments(String uid) async {
    return List<FitnessAssessmentRecord>.from(_store);
  }

  @override
  Future<List<FitnessAssessmentRecord>> getCompletedAssessments(
    String uid,
  ) async {
    return _store.where((r) => r.isCompleted).toList();
  }

  @override
  Future<List<FitnessAssessmentRecord>> getAssessmentHistory(
    String uid, {
    required String docId,
  }) async {
    return List<FitnessAssessmentRecord>.from(_history[docId] ?? const []);
  }

  @override
  Future<FitnessAssessmentRecord> saveAssessment(
    FitnessAssessmentRecord record,
  ) async {
    saveCalls++;
    if (shouldFailSave) {
      throw Exception('save failed');
    }
    final id = record.id.isNotEmpty
        ? record.id
        : FitnessCompletionTracker.documentIdFor(
            record.category,
            exerciseId: record.exerciseId,
          );
    final saved = FitnessAssessmentRecord(
      id: id,
      uid: record.uid,
      category: record.category,
      testName: record.testName,
      resultValue: record.resultValue,
      unit: record.unit,
      notes: record.notes,
      exerciseId: record.exerciseId,
      calibrationUsed: record.calibrationUsed,
      secondaryMetrics: record.secondaryMetrics,
      feedback: record.feedback,
      assessmentSource: record.assessmentSource,
      status: 'completed',
      isDraft: false,
      assessedAt: DateTime(2026, 12, 25, 14, 0),
    );
    _store.removeWhere((r) => r.id == id);
    _store.add(saved);
    _history.putIfAbsent(id, () => []).insert(0, saved);
    return saved;
  }
}

void main() {
  group('FitnessAssessmentRecord completion metadata', () {
    test('treats completed and legacy records as completed, drafts as not', () {
      final completed = FitnessAssessmentRecord.fromJson({
        'id': 'explosive_power',
        'uid': 'u1',
        'category': 'Explosive Power',
        'test_name': 'Vertical Jump Test',
        'result_value': 42.34,
        'unit': 'cm',
        'status': 'completed',
        'is_draft': false,
      });
      final legacy = FitnessAssessmentRecord.fromJson({
        'id': 'flexibility',
        'uid': 'u1',
        'category': 'Flexibility',
        'test_name': 'Sit and Reach Test',
        'result_value': 24.5,
        'unit': 'cm',
      });
      final draft = FitnessAssessmentRecord.fromJson({
        'id': 'balance',
        'uid': 'u1',
        'category': 'Balance',
        'test_name': 'Y-Balance Test',
        'result_value': 80,
        'unit': '% LL',
        'is_draft': true,
      });
      final inProgress = FitnessAssessmentRecord.fromJson({
        'id': 'reaction_time',
        'uid': 'u1',
        'category': 'Reaction Time',
        'test_name': 'Ruler Drop Test',
        'result_value': 210,
        'unit': 'ms',
        'status': 'in_progress',
      });

      expect(completed.isCompleted, isTrue);
      expect(completed.formattedResult, '42.3');
      expect(legacy.isCompleted, isTrue);
      expect(draft.isCompleted, isFalse);
      expect(inProgress.isCompleted, isFalse);
    });
  });

  group('FitnessCompletionTracker', () {
    test('tracks all 5 assessments and all 6 1RM exercises independently', () {
      final trackerEmpty = FitnessCompletionTracker(const []);
      expect(trackerEmpty.completedComponentCount, 0);
      expect(trackerEmpty.completedExerciseCount, 0);
      for (final spec in FitnessKnowledgeData.assessments) {
        expect(trackerEmpty.isTestCompleted(spec), isFalse);
      }

      // Complete ONLY Biceps Curl for 1RM and Vertical Jump.
      final bicepsCurl = FitnessAssessmentRecord(
        id: 'strength_biceps_curl',
        uid: 'u1',
        category: 'Strength',
        testName: '1RM – Biceps Curl',
        resultValue: 22.5,
        unit: 'kg',
        exerciseId: 'biceps_curl',
        status: 'completed',
        assessedAt: DateTime(2026, 12, 20, 10, 0),
      );
      final jump = FitnessAssessmentRecord(
        id: 'explosive_power',
        uid: 'u1',
        category: 'Explosive Power',
        testName: 'Vertical Jump Test',
        resultValue: 48.2,
        unit: 'cm',
        status: 'completed',
        assessedAt: DateTime(2026, 12, 21, 9, 0),
      );
      final draftSitReach = FitnessAssessmentRecord(
        id: 'flexibility',
        uid: 'u1',
        category: 'Flexibility',
        testName: 'Sit and Reach Test',
        resultValue: 10.0,
        unit: 'cm',
        status: 'draft',
        isDraft: true,
      );

      final tracker = FitnessCompletionTracker([
        bicepsCurl,
        jump,
        draftSitReach,
      ]);

      expect(tracker.completedComponentCount, 2);
      expect(tracker.completedExerciseCount, 1);
      expect(tracker.isExerciseCompleted('biceps_curl'), isTrue);
      expect(tracker.isExerciseCompleted('bench_press'), isFalse);
      expect(tracker.isExerciseCompleted('triceps_pushdown'), isFalse);
      expect(tracker.isExerciseCompleted('squat'), isFalse);
      expect(tracker.isExerciseCompleted('calf_raise'), isFalse);
      expect(tracker.isExerciseCompleted('deadlift'), isFalse);

      expect(
        tracker.isTestCompleted(FitnessKnowledgeData.byId('vertical_jump')),
        isTrue,
      );
      expect(
        tracker.isTestCompleted(FitnessKnowledgeData.byId('one_rm')),
        isTrue,
      );
      expect(
        tracker.isTestCompleted(FitnessKnowledgeData.byId('sit_and_reach')),
        isFalse,
      );
      expect(
        tracker.isTestCompleted(FitnessKnowledgeData.byId('ruler_drop')),
        isFalse,
      );
      expect(
        tracker.isTestCompleted(FitnessKnowledgeData.byId('y_balance')),
        isFalse,
      );
      expect(tracker.totalComponentCount, 5);
    });

    test('infers 1RM exercise ID from doc ID for legacy records', () {
      const legacyDeadlift = FitnessAssessmentRecord(
        id: 'strength_deadlift',
        uid: 'u1',
        category: 'Strength',
        testName: '1RM – Deadlift',
        resultValue: 120,
        unit: 'kg',
      );
      final tracker = FitnessCompletionTracker([legacyDeadlift]);
      expect(tracker.isExerciseCompleted('deadlift'), isTrue);
      expect(tracker.isExerciseCompleted('squat'), isFalse);
      expect(tracker.completedExerciseCount, 1);
    });

    test('selects latest result when multiple records exist', () {
      final older = FitnessAssessmentRecord(
        id: 'explosive_power',
        uid: 'u1',
        category: 'Explosive Power',
        testName: 'Vertical Jump Test',
        resultValue: 40.0,
        unit: 'cm',
        status: 'completed',
        assessedAt: DateTime(2026, 12, 1),
      );
      final newer = FitnessAssessmentRecord(
        id: 'explosive_power',
        uid: 'u1',
        category: 'Explosive Power',
        testName: 'Vertical Jump Test',
        resultValue: 45.5,
        unit: 'cm',
        status: 'completed',
        assessedAt: DateTime(2026, 12, 24),
      );
      final tracker = FitnessCompletionTracker([older, newer]);
      expect(
        tracker.latestForTest(FitnessKnowledgeData.byId('vertical_jump'))?.resultValue,
        45.5,
      );
    });
  });

  group('Fitness assessment UI completion & retest', () {
    testWidgets(
      'FitnessIntroScreen shows Not Started, Completed badges, 1RM chips, and Retest',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fake = _FakeFitnessService(
          initialRecords: [
            FitnessAssessmentRecord(
              id: 'explosive_power',
              uid: 'u1',
              category: 'Explosive Power',
              testName: 'Vertical Jump Test',
              resultValue: 50.2,
              unit: 'cm',
              status: 'completed',
              assessedAt: DateTime(2026, 12, 24, 15, 30),
            ),
            FitnessAssessmentRecord(
              id: 'strength_biceps_curl',
              uid: 'u1',
              category: 'Strength',
              testName: '1RM – Biceps Curl',
              resultValue: 20.0,
              unit: 'kg',
              exerciseId: 'biceps_curl',
              status: 'completed',
              assessedAt: DateTime(2026, 12, 24, 16, 0),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: FitnessIntroScreen(uid: 'u1', fitnessService: fake),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 of 5 components completed'), findsOneWidget);
        expect(find.text('1RM exercises: 1/6 completed'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Completed (1/6)'), findsOneWidget);
        expect(find.text('Not Started'), findsNWidgets(3));
        expect(find.text('Retest'), findsNWidgets(2));
        expect(find.text('View Result'), findsNWidgets(2));
        expect(find.text('Biceps Curl · 20.0 kg'), findsOneWidget);
      },
    );

    testWidgets(
      'FitnessInstructionsScreen displays PreviousResultCard for completed test',
      (tester) async {
        final previous = FitnessAssessmentRecord(
          id: 'reaction_time',
          uid: 'u1',
          category: 'Reaction Time',
          testName: 'Ruler Drop Test',
          resultValue: 185.0,
          unit: 'ms',
          notes: 'Felt sharp today',
          status: 'completed',
          assessedAt: DateTime(2026, 12, 24, 12, 0),
        );
        final fake = _FakeFitnessService(initialRecords: [previous]);

        await tester.pumpWidget(
          MaterialApp(
            home: FitnessInstructionsScreen(
              uid: 'u1',
              spec: FitnessKnowledgeData.byId('ruler_drop'),
              initialRecords: [previous],
              fitnessService: fake,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PreviousResultCard), findsOneWidget);
        expect(find.text('185.0'), findsOneWidget);
        expect(find.text('Note: Felt sharp today'), findsOneWidget);
        expect(find.text('Retest'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
      },
    );

    testWidgets(
      'FitnessInstructionsScreen switches 1RM previous result independently per exercise',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final biceps = FitnessAssessmentRecord(
          id: 'strength_biceps_curl',
          uid: 'u1',
          category: 'Strength',
          testName: '1RM – Biceps Curl',
          resultValue: 25.0,
          unit: 'kg',
          exerciseId: 'biceps_curl',
          status: 'completed',
          assessedAt: DateTime(2026, 12, 24, 12, 0),
        );
        final fake = _FakeFitnessService(initialRecords: [biceps]);

        await tester.pumpWidget(
          MaterialApp(
            home: FitnessInstructionsScreen(
              uid: 'u1',
              spec: FitnessKnowledgeData.byId('one_rm'),
              initialExercise: FitnessKnowledgeData.exerciseById('biceps_curl'),
              initialRecords: [biceps],
              fitnessService: fake,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PreviousResultCard), findsOneWidget);
        expect(find.text('25.0'), findsOneWidget);

        // Tap Bench Press chip (not started) -> previous result card disappears.
        await tester.ensureVisible(find.text('Chest · Bench Press'));
        await tester.tap(find.text('Chest · Bench Press'));
        await tester.pumpAndSettle();

        expect(find.byType(PreviousResultCard), findsNothing);
      },
    );

    testWidgets(
      'FitnessResultScreen shows retest comparison, pops back, and preserves history on save',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final previous = FitnessAssessmentRecord(
          id: 'explosive_power',
          uid: 'u1',
          category: 'Explosive Power',
          testName: 'Vertical Jump Test',
          resultValue: 40.0,
          unit: 'cm',
          status: 'completed',
          assessedAt: DateTime(2026, 12, 20, 9, 0),
        );
        final fake = _FakeFitnessService(initialRecords: [previous]);

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FitnessResultScreen(
                            uid: 'u1',
                            spec: FitnessKnowledgeData.byId('vertical_jump'),
                            resultValue: 44.5,
                            unit: 'cm',
                            calibrated: true,
                            assessmentSource: 'MediaPipe Pose',
                            feedback: const ['Strong takeoff'],
                            previousRecord: previous,
                            returnPopCount: 1,
                            fitnessService: fake,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Result'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Result'));
        await tester.pumpAndSettle();

        expect(find.text('Retest Comparison'), findsOneWidget);
        expect(find.text('+4.5 cm'), findsOneWidget);

        await tester.tap(find.text('Save Result'));
        await tester.pumpAndSettle();

        expect(fake.saveCalls, 1);
        expect(find.text('Open Result'), findsOneWidget);
        expect(
          find.text('Retest saved • Completed ✓ (previous history preserved)'),
          findsOneWidget,
        );
        final updated = await fake.getCompletedAssessments('u1');
        expect(updated.single.resultValue, 44.5);
        expect(updated.single.isCompleted, isTrue);
        final history = await fake.getAssessmentHistory(
          'u1',
          docId: 'explosive_power',
        );
        expect(history.length, 2);
        expect(history.first.resultValue, 44.5);
        expect(history.last.resultValue, 40.0);
      },
    );

    testWidgets(
      'FitnessResultScreen does not mark completed when save fails',
      (tester) async {
        final fake = _FakeFitnessService(shouldFailSave: true);

        await tester.pumpWidget(
          MaterialApp(
            home: FitnessResultScreen(
              uid: 'u1',
              spec: FitnessKnowledgeData.byId('ruler_drop'),
              resultValue: 185.0,
              unit: 'ms',
              calibrated: true,
              assessmentSource: 'Camera Tracking',
              feedback: const ['Quick catch'],
              fitnessService: fake,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save Result'));
        await tester.pumpAndSettle();

        expect(fake.saveCalls, 1);
        expect(await fake.getCompletedAssessments('u1'), isEmpty);
        expect(
          find.text('Could not save right now. Please try again.'),
          findsOneWidget,
        );
      },
    );
  });
}
