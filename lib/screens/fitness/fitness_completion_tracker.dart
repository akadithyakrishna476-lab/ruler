import '../../models/athlete_profile_models.dart';
import 'fitness_knowledge_data.dart';

/// Pure, Firebase-independent helper that resolves completion status,
/// latest saved results, and independent 1RM exercise tracking across
/// all five AthletiQ fitness assessment components.
class FitnessCompletionTracker {
  FitnessCompletionTracker(List<FitnessAssessmentRecord> records)
    : completedRecords = _sortedCompleted(records);

  final List<FitnessAssessmentRecord> completedRecords;

  static List<FitnessAssessmentRecord> _sortedCompleted(
    List<FitnessAssessmentRecord> records,
  ) {
    final filtered = records.where((r) => r.isCompleted).toList();
    filtered.sort((a, b) {
      final at =
          a.assessedAt ?? a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt =
          b.assessedAt ?? b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bt.compareTo(at);
    });
    return filtered;
  }

  static final Set<String> _validExerciseIds = FitnessKnowledgeData
      .strengthExercises
      .map((e) => e.id)
      .toSet();

  static String _slug(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  /// Resolves the canonical Firestore document ID for a test/exercise pair.
  static String documentIdFor(String category, {String? exerciseId}) {
    final base = _slug(category);
    if (exerciseId != null && exerciseId.trim().isNotEmpty) {
      final ex = _slug(exerciseId);
      if (ex.isNotEmpty) return '${base}_$ex';
    }
    return base;
  }

  /// Normalizes the exercise ID from a Strength record, falling back to parsing
  /// the document ID (e.g. `strength_biceps_curl`) for legacy records.
  String? _resolveExerciseId(FitnessAssessmentRecord record) {
    final explicit = record.exerciseId?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    final prefix = '${_slug('Strength')}_';
    if (record.id.startsWith(prefix)) {
      final inferred = record.id.substring(prefix.length).trim();
      if (inferred.isNotEmpty) return inferred;
    }
    return null;
  }

  /// Returns all completed records for a given assessment category.
  List<FitnessAssessmentRecord> recordsForCategory(String category) {
    return completedRecords.where((r) => r.category == category).toList();
  }

  /// Returns the latest completed record for one specific 1RM exercise,
  /// keeping all six exercises strictly independent.
  FitnessAssessmentRecord? latestForExercise(String exerciseId) {
    final normalized = exerciseId.trim();
    if (normalized.isEmpty) return null;
    for (final record in completedRecords) {
      if (record.category != 'Strength') continue;
      if (_resolveExerciseId(record) == normalized) {
        return record;
      }
    }
    return null;
  }

  /// Returns true if the specific 1RM exercise has a completed saved result.
  bool isExerciseCompleted(String exerciseId) {
    return latestForExercise(exerciseId) != null;
  }

  /// Returns the set of valid 1RM exercise IDs (out of 6) that are completed.
  Set<String> get completedExerciseIds {
    final result = <String>{};
    for (final record in completedRecords) {
      if (record.category != 'Strength') continue;
      final exId = _resolveExerciseId(record);
      if (exId != null && _validExerciseIds.contains(exId)) {
        result.add(exId);
      }
    }
    return result;
  }

  /// Number of completed 1RM exercises out of 6.
  int get completedExerciseCount => completedExerciseIds.length;

  /// Latest completed record for a test spec (and optional 1RM exercise).
  /// For `one_rm` with a null [exercise], returns the most recent completed
  /// Strength record across any exercise.
  FitnessAssessmentRecord? latestForTest(
    FitnessTestSpec spec, {
    StrengthExerciseSpec? exercise,
  }) {
    if (spec.id == 'one_rm' && exercise != null) {
      return latestForExercise(exercise.id);
    }
    final expectedId = documentIdFor(spec.category);
    for (final record in completedRecords) {
      if (spec.id != 'one_rm' && record.id == expectedId) {
        return record;
      }
      if (record.category == spec.category) {
        return record;
      }
    }
    return null;
  }

  /// Whether at least one completed result has been saved for [spec]
  /// (or for the specific [exercise] when provided on 1RM).
  bool isTestCompleted(FitnessTestSpec spec, {StrengthExerciseSpec? exercise}) {
    if (spec.id == 'one_rm') {
      if (exercise != null) {
        return isExerciseCompleted(exercise.id);
      }
      return completedExerciseCount > 0 ||
          recordsForCategory(spec.category).isNotEmpty;
    }
    return latestForTest(spec) != null;
  }

  /// Number of the 5 top-level assessment components that have at least one
  /// completed saved result.
  int get completedComponentCount {
    var count = 0;
    for (final spec in FitnessKnowledgeData.assessments) {
      if (isTestCompleted(spec)) {
        count++;
      }
    }
    return count;
  }

  /// Total number of top-level assessment components (5).
  int get totalComponentCount => FitnessKnowledgeData.assessments.length;

  /// Total number of 1RM strength exercises (6).
  int get totalExerciseCount => FitnessKnowledgeData.strengthExercises.length;

  /// Convenience label for the first completed 1RM exercise (if any).
  StrengthExerciseSpec? get firstCompletedExercise {
    for (final ex in FitnessKnowledgeData.strengthExercises) {
      if (isExerciseCompleted(ex.id)) {
        return ex;
      }
    }
    return null;
  }
}
