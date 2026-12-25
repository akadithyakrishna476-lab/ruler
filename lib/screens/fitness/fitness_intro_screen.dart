import 'package:material_ui/material_ui.dart';

import '../../models/athlete_profile_models.dart';
import '../../services/fitness_service.dart';
import '../../theme/app_colors.dart';
import 'fitness_camera_screen.dart';
import 'fitness_completion_tracker.dart';
import 'fitness_completion_widgets.dart';
import 'fitness_history_screen.dart';
import 'fitness_instructions_screen.dart';
import 'fitness_knowledge_data.dart';

/// Fitness Assessment Test Selection Screen listing all 5 components with
/// persistent completion tracking, independent 1RM exercise statuses, and
/// voluntary retest actions.
class FitnessIntroScreen extends StatefulWidget {
  const FitnessIntroScreen({
    super.key,
    required this.uid,
    this.fitnessService,
  });

  final String uid;
  final FitnessService? fitnessService;

  @override
  State<FitnessIntroScreen> createState() => _FitnessIntroScreenState();
}

class _FitnessIntroScreenState extends State<FitnessIntroScreen> {
  late final FitnessService _service = widget.fitnessService ?? FitnessService();
  List<FitnessAssessmentRecord> _records = const [];
  bool _isLoading = true;
  String? _loadNotice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadNotice = null;
    });
    try {
      final list = await _service.getAssessments(widget.uid);
      if (mounted) {
        setState(() {
          _records = list;
          _isLoading = false;
        });
      }
    } catch (error) {
      debugPrint('Unable to load fitness assessments: $error');
      if (mounted) {
        setState(() {
          _loadNotice =
              'Could not load previous results right now. You can still start any assessment.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openInstructions(
    FitnessTestSpec spec, {
    StrengthExerciseSpec? initialExercise,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FitnessInstructionsScreen(
          uid: widget.uid,
          spec: spec,
          initialExercise: initialExercise,
          initialRecords: _records,
          fitnessService: widget.fitnessService,
        ),
      ),
    );
    _load();
  }

  Future<void> _retestAssessment(
    FitnessTestSpec spec,
    FitnessCompletionTracker tracker,
  ) async {
    if (spec.id == 'one_rm') {
      // Open the 1RM screen focused on a completed exercise so the athlete
      // can review its previous result or pick any of the 6 lifts to retest.
      await _openInstructions(
        spec,
        initialExercise:
            tracker.firstCompletedExercise ??
            FitnessKnowledgeData.strengthExercises.first,
      );
      return;
    }

    final previous = tracker.latestForTest(spec);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FitnessCameraScreen(
          uid: widget.uid,
          spec: spec,
          previousRecord: previous,
          returnPopCount: 2,
        ),
      ),
    );
    _load();
  }

  Future<void> _openHistory({String? initialDocId}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FitnessHistoryScreen(
          uid: widget.uid,
          initialDocId: initialDocId,
          fitnessService: widget.fitnessService,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final tracker = FitnessCompletionTracker(_records);
    final completedComponents = tracker.completedComponentCount;
    final totalComponents = tracker.totalComponentCount;
    final completedOneRm = tracker.completedExerciseCount;
    final totalOneRm = tracker.totalExerciseCount;
    final progressValue = totalComponents == 0
        ? 0.0
        : completedComponents / totalComponents;

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.darkNavy,
        foregroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Fitness Assessment'),
        actions: [
          IconButton(
            tooltip: 'Assessment History',
            onPressed: () => _openHistory(),
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.darkNavy, AppColors.navySurface],
          ),
        ),
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.electricBlueBright,
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                color: AppColors.electricBlueBright,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _ProgressSummaryCard(
                      completedComponents: completedComponents,
                      totalComponents: totalComponents,
                      completedOneRm: completedOneRm,
                      totalOneRm: totalOneRm,
                      progressValue: progressValue,
                    ),
                    if (_loadNotice != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.cardNavy,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.inputBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.electricBlueBright,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _loadNotice!,
                                style: const TextStyle(
                                  color: AppColors.mutedWhite,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ...FitnessKnowledgeData.assessments.map((spec) {
                      final isOneRm = spec.id == 'one_rm';
                      final isCompleted = tracker.isTestCompleted(spec);
                      final latest = tracker.latestForTest(spec);
                      final badgeLabel = isOneRm && isCompleted
                          ? (completedOneRm == totalOneRm
                                ? 'Completed'
                                : 'Completed ($completedOneRm/$totalOneRm)')
                          : 'Completed';

                      final summaryLine = !isCompleted
                          ? 'Not Started • Tap to view instructions'
                          : isOneRm
                          ? '$completedOneRm of $totalOneRm exercises completed'
                          : _formatLatestLine(latest);

                      return _AssessmentCard(
                        spec: spec,
                        isCompleted: isCompleted,
                        completedBadgeLabel: badgeLabel,
                        summaryLine: summaryLine,
                        tracker: tracker,
                        onOpen: () => _openInstructions(spec),
                        onRetest: () => _retestAssessment(spec, tracker),
                        onSelectExercise: (ex) =>
                            _openInstructions(spec, initialExercise: ex),
                      );
                    }),
                  ],
                ),
              ),
      ),
    );
  }

  String _formatLatestLine(FitnessAssessmentRecord? latest) {
    if (latest == null) return 'Not Started • Tap to view instructions';
    final base = 'Latest: ${latest.formattedResult} ${latest.unit}';
    final date = latest.formattedAssessedAt;
    return date == null ? base : '$base • $date';
  }
}

class _ProgressSummaryCard extends StatelessWidget {
  const _ProgressSummaryCard({
    required this.completedComponents,
    required this.totalComponents,
    required this.completedOneRm,
    required this.totalOneRm,
    required this.progressValue,
  });

  final int completedComponents;
  final int totalComponents;
  final int completedOneRm;
  final int totalOneRm;
  final double progressValue;

  @override
  Widget build(BuildContext context) {
    final allDone = completedComponents >= totalComponents && totalComponents > 0;
    final accent = allDone
        ? AppColors.completedGreen
        : AppColors.electricBlueBright;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (allDone ? AppColors.completedGreen : AppColors.electricBlue)
              .withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  allDone
                      ? Icons.verified_rounded
                      : Icons.analytics_outlined,
                  color: accent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI-Guided Field Athletics Testing',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$completedComponents of $totalComponents components completed',
                      style: TextStyle(
                        color: accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progressValue,
              minHeight: 7,
              backgroundColor: AppColors.inputFill,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                completedOneRm == totalOneRm
                    ? Icons.check_circle_rounded
                    : Icons.fitness_center_rounded,
                size: 14,
                color: completedOneRm == totalOneRm
                    ? AppColors.completedGreen
                    : completedOneRm > 0
                    ? AppColors.electricBlueBright
                    : AppColors.hintWhite,
              ),
              const SizedBox(width: 6),
              Text(
                '1RM exercises: $completedOneRm/$totalOneRm completed',
                style: const TextStyle(
                  color: AppColors.mutedWhite,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              const Text(
                'Retest anytime',
                style: TextStyle(
                  color: AppColors.hintWhite,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssessmentCard extends StatelessWidget {
  const _AssessmentCard({
    required this.spec,
    required this.isCompleted,
    required this.completedBadgeLabel,
    required this.summaryLine,
    required this.tracker,
    required this.onOpen,
    required this.onRetest,
    required this.onSelectExercise,
  });

  final FitnessTestSpec spec;
  final bool isCompleted;
  final String completedBadgeLabel;
  final String summaryLine;
  final FitnessCompletionTracker tracker;
  final VoidCallback onOpen;
  final VoidCallback onRetest;
  final ValueChanged<StrengthExerciseSpec> onSelectExercise;

  @override
  Widget build(BuildContext context) {
    final isOneRm = spec.id == 'one_rm';
    final borderColor = isCompleted
        ? AppColors.completedGreen.withValues(alpha: 0.55)
        : AppColors.inputBorder.withValues(alpha: 0.75);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: isCompleted ? 1.2 : 1.0),
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? AppColors.completedGreen.withValues(alpha: 0.14)
                          : AppColors.inputFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCompleted
                            ? AppColors.completedGreen.withValues(alpha: 0.45)
                            : AppColors.inputBorder,
                      ),
                    ),
                    child: Icon(
                      spec.icon,
                      color: isCompleted
                          ? AppColors.completedGreen
                          : AppColors.electricBlueBright,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                spec.category.toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.electricBlueBright,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            AssessmentStatusBadge(
                              isCompleted: isCompleted,
                              completedLabel: completedBadgeLabel,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          spec.name,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summaryLine,
                          style: TextStyle(
                            color: isCompleted
                                ? AppColors.mutedWhite
                                : AppColors.hintWhite,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isCompleted)
                    const Padding(
                      padding: EdgeInsets.only(top: 12, left: 4),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.mutedWhite,
                      ),
                    ),
                ],
              ),
              if (isOneRm) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: FitnessKnowledgeData.strengthExercises.map((ex) {
                    final exDone = tracker.isExerciseCompleted(ex.id);
                    final exRecord = tracker.latestForExercise(ex.id);
                    final chipLabel = exDone && exRecord != null
                        ? '${ex.name} · ${exRecord.formattedResult} ${exRecord.unit}'
                        : ex.name;
                    return InkWell(
                      onTap: () => onSelectExercise(ex),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: exDone
                              ? AppColors.completedGreen.withValues(alpha: 0.14)
                              : AppColors.inputFill,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: exDone
                                ? AppColors.completedGreen.withValues(
                                    alpha: 0.5,
                                  )
                                : AppColors.inputBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              exDone
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 13,
                              color: exDone
                                  ? AppColors.completedGreen
                                  : AppColors.hintWhite,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              chipLabel,
                              style: TextStyle(
                                color: exDone
                                    ? AppColors.white
                                    : AppColors.mutedWhite,
                                fontSize: 11.5,
                                fontWeight: exDone
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (isCompleted) ...[
                const SizedBox(height: 12),
                const Divider(color: AppColors.inputBorder, height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onOpen,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mutedWhite,
                          side: const BorderSide(color: AppColors.inputBorder),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        label: const Text(
                          'View Result',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onRetest,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.electricBlue,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text(
                          'Retest',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
