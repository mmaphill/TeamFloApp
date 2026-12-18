import 'package:flutter/material.dart';

class SubmissionCounterWidget extends StatefulWidget {
  final int initialRounds;
  final int initialSuccessful;
  final int initialAttempted;
  final int initialTimesSubmitted;
  final Widget? afterSuccessful;
  final Widget? afterTimesSubmitted;
  final Function(int rounds, int submissions, int submissionAttempts,
      int timesSubmitted) onChanged;

  const SubmissionCounterWidget({
    super.key,
    required this.initialRounds,
    required this.initialSuccessful,
    required this.initialAttempted,
    required this.initialTimesSubmitted,
    this.afterSuccessful,
    this.afterTimesSubmitted,
    required this.onChanged,
  });

  @override
  State<SubmissionCounterWidget> createState() =>
      _SubmissionCounterWidgetState();
}

class _SubmissionCounterWidgetState extends State<SubmissionCounterWidget> {
  late int rounds;
  late int submissions;
  late int attempted;
  late int timesSubmitted;

  @override
  void initState() {
    super.initState();
    rounds = widget.initialRounds;
    submissions = widget.initialSuccessful;
    attempted = widget.initialAttempted;
    timesSubmitted = widget.initialTimesSubmitted;
  }

  void _updateParent() {
    widget.onChanged(rounds, submissions, attempted, timesSubmitted);
  }

  void _incrementRounds() {
    setState(() {
      rounds++;
      _updateParent();
    });
  }

  void _decrementRounds() {
    setState(() {
      rounds--;
      _updateParent();
    });
  }

  void _incrementSubmissions() {
    setState(() {
      submissions++;
      _updateParent();
    });
  }

  void _decrementSubmissions() {
    setState(() {
      if (submissions > 0) submissions--;
      _updateParent();
    });
  }

  void _incrementTimesSubmitted() {
    setState(() {
      timesSubmitted++;
      _updateParent();
    });
  }

  void _decrementTimesSubmitted() {
    setState(() {
      if (timesSubmitted > 0) timesSubmitted--;
      _updateParent();
    });
  }

  void _incrementAttempted() {
    setState(() {
      attempted++;
      _updateParent();
    });
  }

  void _decrementAttempted() {
    setState(() {
      attempted--;
      _updateParent();
    });
  }

  Widget _buildCounter({
    required String label,
    required String description,
    required int value,
    required VoidCallback onIncrement,
    required VoidCallback onDecrement,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        Text(
          description,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.color
                    ?.withValues(alpha: 0.6),
              ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: onDecrement,
                iconSize: 20,
              ),
              SizedBox(
                width: 50,
                child: Center(
                  child: Text(
                    '$value',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: onIncrement,
                iconSize: 20,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rounds',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        // Number of Rounds trained
        _buildCounter(
            label: 'Rounds',
            description: 'How many rounds you trained',
            value: rounds,
            onIncrement: _incrementRounds,
            onDecrement: _decrementRounds),
        const SizedBox(height: 16),

        Text(
          'Submissions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),

        // Successful Submissions
        _buildCounter(
            label: 'Submissions',
            description: 'Successful Submissions',
            value: submissions,
            onIncrement: _incrementSubmissions,
            onDecrement: _decrementSubmissions),
        const SizedBox(height: 8),

        // Successful Submissions List
        widget.afterSuccessful!,

        // Attempted Submissions
        _buildCounter(
            label: 'Attempted',
            description: 'Total Attempted Submissions',
            value: attempted,
            onIncrement: _incrementAttempted,
            onDecrement: _decrementAttempted),
        const SizedBox(height: 16),

        // Times Submitted
        _buildCounter(
            label: 'Submitted',
            description: 'Times Submitted by Opponent',
            value: timesSubmitted,
            onIncrement: _incrementTimesSubmitted,
            onDecrement: _decrementTimesSubmitted),
        const SizedBox(height: 16),

        // Submissions you got Caught with
        widget.afterTimesSubmitted!,
      ],
    );
  }
}
