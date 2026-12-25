import 'package:material_ui/material_ui.dart';

import '../../models/athlete_profile_models.dart';
import '../../theme/app_colors.dart';

/// Compact status pill displaying either a green `Completed ✓` badge
/// or a subtle `Not Started` badge.
class AssessmentStatusBadge extends StatelessWidget {
  const AssessmentStatusBadge({
    super.key,
    required this.isCompleted,
    this.completedLabel = 'Completed',
    this.notStartedLabel = 'Not Started',
  });

  final bool isCompleted;
  final String completedLabel;
  final String notStartedLabel;

  @override
  Widget build(BuildContext context) {
    final fg = isCompleted ? AppColors.completedGreen : AppColors.hintWhite;
    final bg = isCompleted
        ? AppColors.completedGreen.withValues(alpha: 0.14)
        : AppColors.inputFill;
    final borderColor = isCompleted
        ? AppColors.completedGreen.withValues(alpha: 0.5)
        : AppColors.inputBorder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            isCompleted ? completedLabel : notStartedLabel,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card showing the latest saved result for an already-completed assessment,
/// with direct actions to view history or voluntarily retest.
class PreviousResultCard extends StatelessWidget {
  const PreviousResultCard({
    super.key,
    required this.title,
    required this.record,
    required this.onRetest,
    this.onViewHistory,
  });

  final String title;
  final FitnessAssessmentRecord record;
  final VoidCallback onRetest;
  final VoidCallback? onViewHistory;

  @override
  Widget build(BuildContext context) {
    final formattedDate = record.formattedAssessedAt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.completedGreen.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AssessmentStatusBadge(isCompleted: true),
              const SizedBox(width: 8),
              if (formattedDate != null)
                Expanded(
                  child: Text(
                    formattedDate,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.hintWhite,
                      fontSize: 11.5,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Previous Result · $title',
                      style: const TextStyle(
                        color: AppColors.mutedWhite,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          record.formattedResult,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          record.unit,
                          style: const TextStyle(
                            color: AppColors.electricBlueBright,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (record.calibrationUsed == false)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amberAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.amberAccent.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Text(
                    'Uncalibrated',
                    style: TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (record.assessmentSource != null &&
              record.assessmentSource!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Method: ${record.assessmentSource}',
              style: const TextStyle(
                color: AppColors.hintWhite,
                fontSize: 12,
              ),
            ),
          ],
          if (record.notes != null && record.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${record.notes!.trim()}',
              style: const TextStyle(
                color: AppColors.mutedWhite,
                fontSize: 12.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (onViewHistory != null) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onViewHistory,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mutedWhite,
                      side: const BorderSide(color: AppColors.inputBorder),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.history_rounded, size: 17),
                    label: const Text(
                      'History',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: onRetest,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.electricBlue,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Retest',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
