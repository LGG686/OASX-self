import 'package:oasx/modules/log/log_browser_models.dart';
import 'package:oasx/modules/log/models/log_task_context.dart';

enum ScriptActionKind { click, swipe }

class ScriptActionPoint {
  const ScriptActionPoint(this.x, this.y);

  final double x;
  final double y;
}

class ScriptActionEvent {
  const ScriptActionEvent({
    required this.time,
    required this.kind,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
    required this.task,
    required this.control,
    this.trail = const <ScriptActionPoint>[],
  });

  final DateTime time;
  final ScriptActionKind kind;
  final double startX;
  final double startY;
  final double endX;
  final double endY;
  final String task;
  final String control;
  final List<ScriptActionPoint> trail;

  bool get isRandomClick =>
      kind == ScriptActionKind.click &&
      control.toLowerCase().contains('random');

  bool get hasTrail => trail.length >= 2;
}

class ScriptAnalysisSnapshot {
  const ScriptAnalysisSnapshot(this.events);

  final List<ScriptActionEvent> events;

  int get clickCount =>
      events.where((event) => event.kind == ScriptActionKind.click).length;
  int get randomClickCount =>
      events.where((event) => event.isRandomClick).length;
  int get taskCount => clicksByTask.length;

  List<String> get tasks =>
      events.map((event) => event.task).toSet().toList()..sort();

  ScriptAnalysisSnapshot filteredByTask(String? task) {
    if (task == null || task.isEmpty) return this;
    return ScriptAnalysisSnapshot(
      events.where((event) => event.task == task).toList(),
    );
  }

  Map<String, int> get clicksByTask {
    final values = <String, int>{};
    for (final event in events.where((e) => e.kind == ScriptActionKind.click)) {
      values.update(event.task, (value) => value + 1, ifAbsent: () => 1);
    }
    return values;
  }

  List<int> get clicksPerFourHours {
    return _clicksPerFourHours(
      events.where((event) => event.kind == ScriptActionKind.click),
    );
  }

  List<int> get randomClicksPerFourHours {
    return _clicksPerFourHours(events.where((event) => event.isRandomClick));
  }

  List<int> _clicksPerFourHours(Iterable<ScriptActionEvent> source) {
    final values = List<int>.filled(6, 0);
    for (final event in source) {
      values[event.time.hour ~/ 4]++;
    }
    return values;
  }
}

final RegExp _fullTimestamp = RegExp(
  r'^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3})',
);
final RegExp _compactTimestamp = RegExp(r'^(\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3})');
final RegExp _clickPattern = RegExp(
  r'Click\s+\(\s*(\d+),\s*(\d+)\)\s+@\s+(.+?)\s*$',
);
final RegExp _swipePattern = RegExp(
  r'Swipe\s+\(\s*(\d+),\s*(\d+)\)\s*->\s*\(\s*(\d+),\s*(\d+)\)',
);
final RegExp _humanTrailPattern = RegExp(
  r'HumanTrail\s+\(\s*(\d+),\s*(\d+)\)\s*->\s*\(\s*(\d+),\s*(\d+)\).*?\btrail=([0-9,;\s]+)',
);
final RegExp _humanTrailContinuationPattern = RegExp(
  r'^(?:trail=)?[0-9,; ]+$',
);

class _PendingTrail {
  const _PendingTrail({
    required this.fileDate,
    required this.time,
    required this.task,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
  });

  final String fileDate;
  final DateTime time;
  final String task;
  final double startX;
  final double startY;
  final double endX;
  final double endY;

  bool matches({
    required String fileDate,
    required DateTime time,
    required String task,
    required double startX,
    required double startY,
    required double endX,
    required double endY,
  }) {
    if (this.fileDate != fileDate || this.task != task) return false;
    final delta =
        time.millisecondsSinceEpoch - this.time.millisecondsSinceEpoch;
    if (delta < -1000 || delta > 10000) return false;
    return (this.startX - startX).abs() <= 5 &&
        (this.startY - startY).abs() <= 5 &&
        (this.endX - endX).abs() <= 5 &&
        (this.endY - endY).abs() <= 5;
  }
}

List<ScriptActionPoint>? _parseHumanTrailPoints(
  String trailText,
  double endX,
  double endY,
) {
  final points = <ScriptActionPoint>[];
  for (final part in trailText.split(';')) {
    final pair = part.split(',');
    if (pair.length != 2) continue;
    final x = int.tryParse(pair[0].trim());
    final y = int.tryParse(pair[1].trim());
    if (x == null || y == null) continue;
    points.add(ScriptActionPoint(x.toDouble(), y.toDouble()));
  }
  if (points.length < 2) return null;
  final last = points.last;
  // A truncated log line can cut off the tail; fall back to a straight line.
  if (last.x != endX || last.y != endY) return null;
  return points;
}

/// Parses one pass over [lines] and builds a snapshot per requested date.
///
/// The analysis panel needs the selected day plus the recent-trend days;
/// running the previous per-date parse 8 times over the same lines compiled
/// millions of regexes on the UI isolate and froze the app. One pass that
/// files events into per-date buckets produces identical results because
/// [LogTaskContext] advances over every line exactly as before.
Map<String, ScriptAnalysisSnapshot> parseScriptAnalysisByDates(
  Iterable<ScriptLogLine> lines,
  Set<String> dateKeys, {
  String? fallbackTask,
  Map<String, String>? taskCanonicalIndex,
}) {
  final taskContext = LogTaskContext(taskCanonicalIndex: taskCanonicalIndex);
  final eventsByDate = <String, List<ScriptActionEvent>>{
    for (final date in dateKeys) date: <ScriptActionEvent>[],
  };
  final pendingTrails = <_PendingTrail>[];
  ScriptLogLine? pendingTrailHeader;
  String? pendingTrailText;
  for (final rawLine in lines) {
    var line = rawLine;
    if (pendingTrailHeader != null) {
      final trimmed = line.text.trim();
      if (trimmed.isNotEmpty &&
          _humanTrailContinuationPattern.hasMatch(trimmed)) {
        final pending = pendingTrailText!;
        final needsSpace = !pending.endsWith(' ') && trimmed.startsWith('trail=');
        pendingTrailText = '$pending${needsSpace ? ' ' : ''}${line.text}';
        final match = _humanTrailPattern.firstMatch(pendingTrailText!);
        final points = match == null
            ? null
            : _parseHumanTrailPoints(
                match.group(5)!,
                double.parse(match.group(3)!),
                double.parse(match.group(4)!),
              );
        if (points == null) continue;
        final header = pendingTrailHeader!;
        line = ScriptLogLine(
          fileName: header.fileName,
          lineNo: header.lineNo,
          offset: header.offset,
          byteLength: pendingTrailText!.length,
          text: pendingTrailText!,
          lineTruncated: header.lineTruncated,
        );
        pendingTrailHeader = null;
        pendingTrailText = null;
      } else {
        pendingTrailHeader = null;
        pendingTrailText = null;
      }
    }
    final fileDate = line.fileName.length >= 10
        ? line.fileName.substring(0, 10)
        : '';
    final text = line.text;
    taskContext.consume(text);
    final events = eventsByDate[fileDate];
    if (events == null) continue;
    final hasClick = text.contains('Click');
    final hasSwipe = text.contains('Swipe');
    final hasHumanTrail = text.contains('HumanTrail');
    if (!hasClick && !hasSwipe && !hasHumanTrail) continue;
    final task =
        taskContext.task ??
        taskContext.fallbackTask ??
        fallbackTask ??
        'Unknown';
    final fullTimeMatch = _fullTimestamp.firstMatch(text);
    final compactTimeMatch = fullTimeMatch == null
        ? _compactTimestamp.firstMatch(text)
        : null;
    final timestampText = fullTimeMatch?.group(1) ??
        (compactTimeMatch == null || fileDate.length < 4
            ? null
            : '${fileDate.substring(0, 4)}-${compactTimeMatch.group(1)}');
    final time = timestampText == null
        ? null
        : DateTime.tryParse(timestampText.replaceFirst(' ', 'T'));
    if (time == null) continue;

    if (hasHumanTrail) {
      final trail = _humanTrailPattern.firstMatch(text);
      if (trail != null) {
        final startX = double.parse(trail.group(1)!);
        final startY = double.parse(trail.group(2)!);
        final endX = double.parse(trail.group(3)!);
        final endY = double.parse(trail.group(4)!);
        final points = _parseHumanTrailPoints(trail.group(5)!, endX, endY);
        if (points != null) {
          events.add(
            ScriptActionEvent(
              time: time,
              kind: ScriptActionKind.swipe,
              startX: startX,
              startY: startY,
              endX: endX,
              endY: endY,
              task: task,
              control: 'HumanSwipe',
              trail: points,
            ),
          );
          pendingTrails.removeWhere(
            (pending) =>
                time.millisecondsSinceEpoch -
                    pending.time.millisecondsSinceEpoch >
                30000,
          );
          if (pendingTrails.length > 64) pendingTrails.removeAt(0);
          pendingTrails.add(
            _PendingTrail(
              fileDate: fileDate,
              time: time,
              task: task,
              startX: startX,
              startY: startY,
              endX: endX,
              endY: endY,
            ),
          );
          continue;
        }
      }
      // Rich wraps long trail tokens at the 160-column file log width.
      // Keep the header until the continuation line(s) complete the trail.
      pendingTrailHeader = line;
      pendingTrailText = text;
      continue;
    }

    if (hasClick) {
      final click = _clickPattern.firstMatch(text);
      if (click != null) {
        events.add(
          ScriptActionEvent(
            time: time,
            kind: ScriptActionKind.click,
            startX: double.parse(click.group(1)!),
            startY: double.parse(click.group(2)!),
            endX: double.parse(click.group(1)!),
            endY: double.parse(click.group(2)!),
            task: task,
            control: click.group(3)!.trim(),
          ),
        );
        continue;
      }
    }
    if (hasSwipe) {
      final swipe = _swipePattern.firstMatch(text);
      if (swipe != null) {
        final startX = double.parse(swipe.group(1)!);
        final startY = double.parse(swipe.group(2)!);
        final endX = double.parse(swipe.group(3)!);
        final endY = double.parse(swipe.group(4)!);
        final pendingIndex = pendingTrails.indexWhere(
          (pending) => pending.matches(
            fileDate: fileDate,
            time: time,
            task: task,
            startX: startX,
            startY: startY,
            endX: endX,
            endY: endY,
          ),
        );
        if (pendingIndex >= 0) {
          pendingTrails.removeAt(pendingIndex);
          continue;
        }
        events.add(
          ScriptActionEvent(
            time: time,
            kind: ScriptActionKind.swipe,
            startX: startX,
            startY: startY,
            endX: endX,
            endY: endY,
            task: task,
            control: 'Swipe',
          ),
        );
      }
    }
  }
  return {
    for (final entry in eventsByDate.entries)
      entry.key: ScriptAnalysisSnapshot(entry.value),
  };
}

ScriptAnalysisSnapshot parseScriptAnalysis(
  Iterable<ScriptLogLine> lines,
  String dateKey, {
  String? fallbackTask,
}) {
  return parseScriptAnalysisByDates(
    lines,
    {dateKey},
    fallbackTask: fallbackTask,
  )[dateKey] ??
  const ScriptAnalysisSnapshot([]);
}
