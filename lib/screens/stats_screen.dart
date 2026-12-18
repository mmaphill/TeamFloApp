import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../config/colors.dart';
import '../models/class_history_model.dart';
import '../services/analytics_service.dart';
import '../services/attendance_stats_service.dart';
import '../services/schedule_service.dart';
import '../widgets/attendance_stats_section.dart';
import '../utils/log.dart';
import '../widgets/sparkline.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final AnalyticsService _analyticsService = AnalyticsService();
  static const int _maxSummaries = 3;

  late Future<Map<String, dynamic>> statsFuture;
  List<String> selectedSummaries = [
    'Classes',
    'Submissions',
    'Submission Success Rate'
  ];

  final availableSummaries = [
    'Classes',
    'Submissions',
    'Submission Success Rate',
    'Win Rate', // for competitors only
    // any other ideas will be added to the list here
  ];

  // Live attendance data
  StreamSubscription<List<ClassHistoryRecord>>? _historySubscription;
  AttendanceStats? _attendance;
  bool _attendanceError = false;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid != null) {
      _analyticsService.getSummaryPreference(uid).then((prefs) {
        if (!mounted) return;
        // Ignore old/renamed entries that no longer match a card
        final valid = prefs
            .where((p) => availableSummaries.contains(p))
            .take(_maxSummaries)
            .toList();
        if (valid.isEmpty) return;
        setState(() => selectedSummaries = valid);
      });

      _historySubscription = ScheduleService().getUserHistoryStream(uid).listen(
        (records) {
          if (!mounted) return;
          setState(() {
            _attendance = AttendanceStats.fromRecords(records);
            _attendanceError = false;
          });
        },
        onError: (e) {
          log('Error loading attendance history: $e');
          if (!mounted) return;
          setState(() => _attendanceError = true);
        },
      );
    }

    statsFuture = _loadStats();
  }

  @override
  void dispose() {
    _historySubscription?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _loadStats() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      throw Exception('User not authenticated');
    }

    final journalEntries = await _analyticsService.getJournalEntries(uid);
    final userProfile = await _analyticsService.getUserProfile(uid);

    final types = _analyticsService.aggregateTypes(journalEntries);
    final submissions = _analyticsService.aggregateSubmissions(journalEntries);
    final topSubmissions =
        _analyticsService.getTopSubmissions(journalEntries, limit: 5);
    final topCaughtWith =
        _analyticsService.getTopCaughtWith(journalEntries, limit: 5);
    final positions = _analyticsService.getPositionFrequency(journalEntries);
    final techniques = _analyticsService.aggregateTechniques(journalEntries);
    final topTechniques =
        _analyticsService.getTopTechniques(journalEntries, limit: 5);
    final metrics = _analyticsService.getAverageMetrics(journalEntries);

    final competitionStats =
        _analyticsService.parseCompetitionStats(userProfile);
    final overallWinRate =
        _analyticsService.calculateOverallWinRate(competitionStats);
    final totalMatches = _analyticsService.getTotalMatches(competitionStats);
    final winBreakdown = _analyticsService.getWinBreakdown(competitionStats);
    final lossBreakdown = _analyticsService.getLossBreakdown(competitionStats);
    final statsByFormat = _analyticsService.getStatsByFormat(competitionStats);
    final statsByRank = _analyticsService.getStatsByRank(competitionStats);
    final submissionSuccessRate =
        _analyticsService.calculateSubmissionSuccessRate(submissions);

    return {
      'journalEntries': journalEntries,
      'types': types,
      'submissions': (
        totalSubmissions: submissions.totalSubmissions,
        submissionAttempts: submissions.submissionAttempts,
        timesSubmitted: submissions.timesSubmitted,
      ),
      'topSubmissions': topSubmissions,
      'topCaughtWith': topCaughtWith,
      'positions': positions,
      'techniques': (
        techniquesByType: techniques.techniquesByType,
        techniqueFrequency: techniques.techniqueFrequency,
        mostUsedTechnique: techniques.mostUsedTechnique,
        techniqueDiversity: techniques.techniqueDiversity,
      ),
      'topTechniques': topTechniques.isNotEmpty ? topTechniques : [],
      'metrics': metrics,
      'competitionStats': competitionStats,
      'overallWinRate': overallWinRate,
      'totalMatches': totalMatches,
      'winBreakdown': winBreakdown,
      'lossBreakdown': lossBreakdown,
      'statsByFormat': statsByFormat,
      'statsByRank': statsByRank,
      'submissionSuccessRate': submissionSuccessRate,
    };
  }

  Future<void> _toggleSummarySelection(String summary) async {
    if (selectedSummaries.contains(summary)) {
      if (selectedSummaries.length <= 1) return; // Keep at least one
      setState(() => selectedSummaries.remove(summary));
    } else {
      if (selectedSummaries.length >= _maxSummaries) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Max $_maxSummaries summaries allowed')),
        );
        return;
      }
      setState(() => selectedSummaries.add(summary));
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await _analyticsService.saveSummaryPreference(uid, selectedSummaries);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Stats'),
        centerTitle: true,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.tune),
            onSelected: _toggleSummarySelection,
            itemBuilder: (BuildContext context) {
              return availableSummaries.map((summary) {
                return CheckedPopupMenuItem<String>(
                  value: summary,
                  checked: selectedSummaries.contains(summary),
                  child: Text(summary),
                );
              }).toList();
            },
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: statsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error loading stats: ${snapshot.error}'),
            );
          }

          final stats = snapshot.data!;
          // journals
          final types = stats['types'] as Map<String, int>;
          final submissions = stats['submissions'] as ({
            int totalSubmissions,
            int submissionAttempts,
            int timesSubmitted
          });
          final positions = stats['positions'] as Map<String, int>;
          final techniques = stats['techniques'] as ({
            Map<String, Map<String, int>> techniquesByType,
            Map<String, int> techniqueFrequency,
            String? mostUsedTechnique,
            double techniqueDiversity,
          });
          final topTechniquesRaw = (stats['topTechniques'] as List);
          final topTechniques = topTechniquesRaw.cast<Map<String, dynamic>>();
          final metrics = stats['metrics'] as AverageMetrics;
          final submissionSuccessRate =
              stats['submissionSuccessRate'] as double;
          final topSubmissions = stats['topSubmissions'] as List<RankedItem>;
          final entries = stats['journalEntries'] as List<Map<String, dynamic>>;
          final topCaughtWith = stats['topCaughtWith'] as List<RankedItem>;
          // competitions
          final overallWinRate = stats['overallWinRate'] as double;
          final totalMatches = stats['totalMatches'] as int;
          final winBreakdown = stats['winBreakdown'] as MethodBreakdown;
          final lossBreakdown = stats['lossBreakdown'] as MethodBreakdown;
          final statsByFormat =
              stats['statsByFormat'] as Map<String, ({int wins, int losses})>;
          final statsByRank =
              stats['statsByRank'] as Map<String, ({int wins, int losses})>;

          // attendance
          final String classesValue =
              _attendance == null ? '–' : '${_attendance!.classesThisMonth}';

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                statsFuture = _loadStats();
              });
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // Training Stats Summaries
                    Text(
                      'Class Stats',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selectedSummaries.contains('Classes'))
                          _summaryItem('Classes', classesValue, 'this month'),
                        if (selectedSummaries.contains('Submissions'))
                          _summaryItem(
                            'Submissions',
                            '${submissions.totalSubmissions}',
                            '${submissions.submissionAttempts} attempted',
                          ),
                        if (selectedSummaries
                            .contains('Submission Success Rate'))
                          _summaryItem(
                            'Sub Success Rate',
                            '${(submissionSuccessRate * 100).toStringAsFixed(0)} %',
                            '${(submissions.submissionAttempts - submissions.totalSubmissions)} missed subs',
                          ),
                        if (selectedSummaries.contains('Win Rate'))
                          _summaryItem(
                            'Win Rate',
                            '${(overallWinRate * 100).toStringAsFixed(0)}%',
                            '$totalMatches matches',
                          ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Attendance (from class history)
                    _buildAttendanceSection(),
                    const SizedBox(height: 32),

                    // Training Analytics
                    Text(
                      'Training Analytics',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 16),

                    // Top positions
                    if (positions.isNotEmpty) _buildTopPositions(positions),
                    const SizedBox(height: 24),

                    // Top Submissions
                    if (topSubmissions.isNotEmpty) ...[
                      _buildRankedChips(
                          'Top Submissions', topSubmissions, AppColors.success),
                      const SizedBox(height: 24),
                    ],

                    // Top Submitted
                    if (topCaughtWith.isNotEmpty) ...[
                      _buildRankedChips('Top Submissions Caught With',
                          topCaughtWith, AppColors.error),
                      const SizedBox(height: 24),
                    ],

                    // Type breakdown
                    if (types.isNotEmpty) _buildTypeBreakdown(types),
                    const SizedBox(height: 24),

                    // Top techniques
                    if (topTechniques.isNotEmpty)
                      _buildTopTechniques(
                          topTechniques, techniques.mostUsedTechnique),
                    const SizedBox(height: 24),

                    // Techniques by type
                    if (techniques.techniquesByType.isNotEmpty)
                      _buildTechniquesByType(techniques.techniquesByType),
                    const SizedBox(height: 24),

                    // Average metrics
                    _buildAverageMetrics(metrics, entries),
                    const SizedBox(height: 32),

                    // Competition Analytics
                    if (totalMatches > 0) ...[
                      Text(
                        'Competition Analytics',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 16),

                      // Win breakdown
                      _buildWinBreakdown(winBreakdown),
                      const SizedBox(height: 24),

                      // Loss breakdown
                      _buildLossBreakdown(lossBreakdown),
                      const SizedBox(height: 24),

                      // Stats by format
                      if (statsByFormat.isNotEmpty)
                        _buildStatsByFormat(statsByFormat),
                      const SizedBox(height: 24),

                      // Stats by rank
                      if (statsByRank.isNotEmpty)
                        _buildStatsByRank(statsByRank),
                    ] else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32.0),
                        child: Center(
                          child: Text(
                            'No competition data yet',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAttendanceSection() {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (_attendanceError) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Could not load attendance history'),
      );
    }
    if (_attendance == null || uid == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return AttendanceStatsSection(stats: _attendance!, userId: uid);
  }

  /// Summary card that shares the row width evenly, so cards never overflow.
  Widget _summaryItem(String title, String value, String subtitle) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: _buildSummaryCard(title, value, subtitle),
      ),
    );
  }

  Widget _buildSummaryCard(String title, String value, String subtitle) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.color
                        ?.withValues(alpha: 0.6),
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeBreakdown(Map<String, int> types) {
    final total = types.values.fold<int>(0, (total, v) => total + v);
    if (total == 0) return const SizedBox.shrink();

    // Sort by count descending
    final sorted = types.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Types Logged',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 16),
        ...sorted.map((entry) {
          final label = entry.key;
          final count = entry.value;
          final percentage = total > 0 ? (count / total) : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: percentage,
                      minHeight: 24,
                      backgroundColor: Theme.of(context).dividerColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Theme.of(context).primaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 40,
                  child: Text(
                    '$count',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTopPositions(Map<String, int> positions) {
    // Get top 5 positions
    final sorted = positions.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top5 = sorted.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Top Positions',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: top5.map((entry) {
            return Chip(
              label: Text('${entry.key} (${entry.value})'),
              backgroundColor:
                  Theme.of(context).primaryColor.withValues(alpha: 0.1),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildAverageMetrics(
      AverageMetrics metrics, List<Map<String, dynamic>> entries) {
    final energyHistory = last30Days(entries, 'energy');
    final sleepHistory = last30Days(entries, 'sleep');
    final waterHistory = last30Days(entries, 'water');
    final foodHistory = last30Days(entries, 'food');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Average Session Metrics',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildMetricCard(
                context,
                'Energy',
                metrics.avgEnergy.toStringAsFixed(1),
                energyHistory,
                AppColors.chartEnergy),
            _buildMetricCard(
                context,
                'Sleep',
                metrics.avgSleep.toStringAsFixed(1),
                sleepHistory,
                AppColors.chartSleep),
            _buildMetricCard(
                context,
                'Water',
                metrics.avgWater.toStringAsFixed(1),
                waterHistory,
                AppColors.chartWater),
            _buildMetricCard(
                context,
                'Food',
                metrics.avgFood.toStringAsFixed(1),
                foodHistory,
                AppColors.chartFood),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard(BuildContext context, String label, String value,
      List<double> history, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Sparkline(values: history, color: color),
          )
        ],
      ),
    );
  }

  List<double> last30Days(List<Map<String, dynamic>> entries, String key) {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final recent = <MapEntry<DateTime, double>>[];

    for (final e in entries) {
      final date = _toDate(e['date']);
      final value = e[key];
      if (date == null || value is! num) continue; // skip incomplete entries
      if (date.isAfter(cutoff)) {
        recent.add(MapEntry(date, value.toDouble()));
      }
    }

    recent.sort((a, b) => a.key.compareTo(b.key)); // oldest → newest
    return recent.map((e) => e.value).toList();
  }

  DateTime? _toDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Widget _buildWinBreakdown(MethodBreakdown winBreakdown) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Wins by Method',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildMethodCard('Submission', winBreakdown.submissions,
                AppColors.chartWinSubmission),
            _buildMethodCard(
                'Points', winBreakdown.points, AppColors.chartWinPoints),
            _buildMethodCard('Ref Decision', winBreakdown.refDecisions,
                AppColors.chartWinDecision),
          ],
        ),
      ],
    );
  }

  Widget _buildLossBreakdown(MethodBreakdown lossBreakdown) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Losses by Method',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildMethodCard('Submission', lossBreakdown.submissions,
                AppColors.chartLossSubmission),
            _buildMethodCard(
                'Points', lossBreakdown.points, AppColors.chartLossPoints),
            _buildMethodCard('Ref Decision', lossBreakdown.refDecisions,
                AppColors.chartLossDecision),
          ],
        ),
      ],
    );
  }

  Widget _buildMethodCard(String label, int count, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsByFormat(
      Map<String, ({int wins, int losses})> statsByFormat) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Stats by Format',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        ...statsByFormat.entries.map((entry) {
          final format = entry.key;
          final wins = entry.value.wins;
          final losses = entry.value.losses;
          final total = wins + losses;
          final winRate = total > 0 ? (wins / total) : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      format,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$wins-$losses',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        Text(
                          '${(winRate * 100).toStringAsFixed(0)}%',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStatsByRank(Map<String, ({int wins, int losses})> statsByRank) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Stats by Rank',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        ...statsByRank.entries.map((entry) {
          final rank = entry.key;
          final wins = entry.value.wins;
          final losses = entry.value.losses;
          final total = wins + losses;
          final winRate = total > 0 ? (wins / total) : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rank,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$wins-$losses',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        Text(
                          '${(winRate * 100).toStringAsFixed(0)}%',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTopTechniques(
      List<Map<String, dynamic>> topTechniques, String? mostUsed) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Top Techniques',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: topTechniques.map((t) {
            final technique = t['technique'] as String;
            final count = t['count'] as int;
            final isMostUsed = technique == mostUsed;
            return Chip(
              label: Text('$technique ($count)'),
              backgroundColor: isMostUsed
                  ? Theme.of(context).primaryColor.withValues(alpha: 0.2)
                  : Theme.of(context).dividerColor,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTechniquesByType(
      Map<String, Map<String, int>> techniquesByType) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Techniques by Type',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        ...techniquesByType.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: entry.value.entries.map((technique) {
                      return Chip(
                        label: Text('${technique.key} (${technique.value})'),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRankedChips(String title, List<RankedItem> items, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < items.length; i++)
              Chip(
                label: Text('${_titleCase(items[i].name)} (${items[i].count})'),
                backgroundColor: color.withValues(alpha: i == 0 ? 0.25 : 0.1),
                side: BorderSide(color: color.withValues(alpha: 0.3)),
              ),
          ],
        ),
      ],
    );
  }

  String _titleCase(String text) {
    return text
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }
}
