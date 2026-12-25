import 'package:material_ui/material_ui.dart';

import '../../models/athlete_profile_models.dart';
import '../../services/fitness_service.dart';
import '../../theme/app_colors.dart';
import 'fitness_completion_widgets.dart';

/// Displays previously saved fitness assessments and attempt history for the athlete.
class FitnessHistoryScreen extends StatefulWidget {
  const FitnessHistoryScreen({
    super.key,
    required this.uid,
    this.initialDocId,
    this.fitnessService,
  });

  final String uid;
  final String? initialDocId;
  final FitnessService? fitnessService;

  @override
  State<FitnessHistoryScreen> createState() => _FitnessHistoryScreenState();
}

class _FitnessHistoryScreenState extends State<FitnessHistoryScreen> {
  late final FitnessService _service = widget.fitnessService ?? FitnessService();
  List<FitnessAssessmentRecord> _latest = const [];
  bool _isLoading = true;
  bool _openedInitial = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _notice = null;
    });
    try {
      final list = await _service.getCompletedAssessments(widget.uid);
      list.sort((a, b) {
        final at =
            a.assessedAt ?? a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt =
            b.assessedAt ?? b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
      if (!mounted) return;
      setState(() {
        _latest = list;
        _isLoading = false;
      });

      if (!_openedInitial && widget.initialDocId != null) {
        _openedInitial = true;
        final match = list.where((r) => r.id == widget.initialDocId).toList();
        if (match.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _openAttemptHistory(match.first);
            }
          });
        }
      }
    } catch (error) {
      debugPrint('Unable to load fitness history: $error');
      if (mounted) {
        setState(() {
          _notice = 'Could not load saved assessment history right now.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openAttemptHistory(FitnessAssessmentRecord record) async {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardNavy,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return FutureBuilder<List<FitnessAssessmentRecord>>(
          future: _service.getAssessmentHistory(
            widget.uid,
            docId: record.id,
          ),
          builder: (context, snapshot) {
            final attempts = snapshot.hasData && snapshot.data!.isNotEmpty
                ? snapshot.data!
                : (snapshot.connectionState == ConnectionState.done
                      ? [record]
                      : const <FitnessAssessmentRecord>[]);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${record.testName} – History',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const AssessmentStatusBadge(isCompleted: true),
                      ],
                    ),
                    if (snapshot.connectionState == ConnectionState.done &&
                        attempts.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${attempts.length} saved attempt${attempts.length == 1 ? '' : 's'}',
                        style: const TextStyle(
                          color: AppColors.hintWhite,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 360),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: attempts.length,
                          separatorBuilder: (_, _) => const Divider(
                            color: AppColors.inputBorder,
                            height: 12,
                          ),
                          itemBuilder: (_, index) {
                            final item = attempts[index];
                            final dateLabel = item.formattedAssessedAt;
                            return Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            '${item.formattedResult} ${item.unit}',
                                            style: const TextStyle(
                                              color: AppColors.electricBlueBright,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          if (index == 0) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.completedGreen
                                                    .withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: const Text(
                                                'Latest',
                                                style: TextStyle(
                                                  color:
                                                      AppColors.completedGreen,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (dateLabel != null)
                                        Text(
                                          dateLabel,
                                          style: const TextStyle(
                                            color: AppColors.hintWhite,
                                            fontSize: 12,
                                          ),
                                        ),
                                      if (item.notes != null &&
                                          item.notes!.trim().isNotEmpty)
                                        Text(
                                          item.notes!,
                                          style: const TextStyle(
                                            color: AppColors.mutedWhite,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (item.calibrationUsed == false)
                                  const Chip(
                                    label: Text('Uncalibrated'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.darkNavy,
        foregroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Assessment History'),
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
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: _latest.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const SizedBox(height: 60),
                          const Icon(
                            Icons.history_toggle_off_rounded,
                            color: AppColors.hintWhite,
                            size: 56,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _notice ?? 'No assessments saved yet.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.mutedWhite,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: _latest.length,
                        itemBuilder: (_, index) {
                          final rec = _latest[index];
                          final dateLabel = rec.formattedAssessedAt;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: AppColors.cardNavy,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppColors.completedGreen.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _openAttemptHistory(rec),
                              borderRadius: BorderRadius.circular(18),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            rec.category.toUpperCase(),
                                            style: const TextStyle(
                                              color: AppColors.electricBlueBright,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ),
                                        const AssessmentStatusBadge(
                                          isCompleted: true,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                rec.testName,
                                                style: const TextStyle(
                                                  color: AppColors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              if (dateLabel != null) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  dateLabel,
                                                  style: const TextStyle(
                                                    color: AppColors.mutedWhite,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${rec.formattedResult} ${rec.unit}',
                                              style: const TextStyle(
                                                color: AppColors
                                                    .electricBlueBright,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            const Text(
                                              'View history',
                                              style: TextStyle(
                                                color: AppColors.hintWhite,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
      ),
    );
  }
}
