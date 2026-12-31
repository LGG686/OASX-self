import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/home/models/script_analysis_models.dart';
import 'package:oasx/modules/log/log_browser_models.dart';

ScriptLogLine line(
  int number,
  String text, {
  String fileName = '2026-09-03_demo.txt',
}) =>
    ScriptLogLine(
      fileName: fileName,
      lineNo: number,
      offset: number * 100,
      byteLength: text.length,
      text: text,
      lineTruncated: false,
    );

void main() {
  test('parses clicks, swipes, tasks, and four-hour click density', () {
    final result = parseScriptAnalysis([
      line(1, '2026-09-03 08:24:44.378 | logger.py | INFO | [Task] AreaBoss (Enable, 5, now)'),
      line(2, '2026-09-03 08:25:05.667 | control.py | INFO | [0.05s] Click ( 664,  409) @ SAFE_RANDOM_CLICK'),
      line(3, '2026-09-03 08:25:20.000 | control.py | INFO | [0.05s] Click ( 100,  200) @ CONFIRM'),
      line(4, '2026-09-03 08:26:20.000 | control.py | INFO | [0.20s] Swipe (100, 200) -> (300, 400)'),
      line(
        5,
        '2026-09-02 08:26:20.000 | control.py | INFO | [0.05s] Click (1, 2) @ OLD',
        fileName: '2026-09-02_demo.txt',
      ),
    ], '2026-09-03');

    expect(result.clickCount, 2);
    expect(result.randomClickCount, 1);
    expect(result.taskCount, 1);
    expect(result.clicksByTask['AreaBoss'], 2);
    expect(result.events.last.kind, ScriptActionKind.swipe);
    expect(result.clicksPerFourHours, [0, 0, 2, 0, 0, 0]);
    expect(result.randomClicksPerFourHours, [0, 0, 1, 0, 0, 0]);
  });

  test('parses compact timestamps returned by the log API', () {
    final result = parseScriptAnalysis([
      line(
        1,
        '09-03 12:46:12.194 |     INFO | [Task] KekkaiUtilize (Enable, 2, now)',
      ),
      line(
        2,
        '09-03 12:46:13.224 |     INFO | [0.05s] Click ( 579,  628) @ PAGE_MAIN_GOTO_GUILD',
      ),
      line(
        3,
        '09-03 12:46:20.989 |     INFO | [0.35s] Swipe ( 175,  180) -> ( 184,  518)',
      ),
    ], '2026-09-03');

    expect(result.events, hasLength(2));
    expect(result.clicksByTask['KekkaiUtilize'], 1);
    expect(result.events.first.time.year, 2026);
    expect(result.events.last.kind, ScriptActionKind.swipe);
  });

  test('parses HumanTrail points and merges the following Swipe line', () {
    final result = parseScriptAnalysis([
      line(1, '[Task] AreaBoss (Enable, 5, now)'),
      line(
        2,
        '2026-09-03 08:26:20.000 | human_swipe.py | INFO | '
        'HumanTrail (100,200) -> (300,400) duration=0.200s points=3 '
        'trail=100,200;200,250;300,400',
      ),
      line(
        3,
        '2026-09-03 08:26:20.205 | control.py | INFO | '
        '[0.21s] Swipe ( 100,  200) -> ( 300,  400)',
      ),
    ], '2026-09-03');

    expect(result.events, hasLength(1));
    final swipe = result.events.single;
    expect(swipe.kind, ScriptActionKind.swipe);
    expect(swipe.control, 'HumanSwipe');
    expect(swipe.hasTrail, isTrue);
    expect(swipe.trail.map((point) => point.x).toList(), [100, 200, 300]);
    expect(swipe.trail.map((point) => point.y).toList(), [200, 250, 400]);
  });

  test('parses HumanTrail trail wrapped onto continuation lines', () {
    final result = parseScriptAnalysis([
      line(1, '[Task] ActivityShikigami (Enable, 5, now)'),
      line(
        2,
        '2026-09-03 08:26:20.000 | human_swipe.py:0023 | INFO | '
        'HumanTrail (1171,200) -> (1165,342) duration=0.111s points=3'
        '                                                        ',
      ),
      line(
        3,
        'trail=1171,202;1167,247;1165,342'
        '                                                        ',
      ),
      line(
        4,
        '2026-09-03 08:26:20.205 | control.py:0179 | INFO | '
        '[0.17s] Swipe (1171,  200) -> (1165,  342)',
      ),
    ], '2026-09-03');

    expect(result.events, hasLength(1));
    final swipe = result.events.single;
    expect(swipe.control, 'HumanSwipe');
    expect(swipe.hasTrail, isTrue);
    expect(swipe.trail.map((point) => point.x).toList(), [1171, 1167, 1165]);
    expect(swipe.trail.map((point) => point.y).toList(), [202, 247, 342]);
  });

  test('rejoins HumanTrail continuation split inside a coordinate', () {
    final result = parseScriptAnalysis([
      line(1, '[Task] ActivityShikigami (Enable, 5, now)'),
      line(
        2,
        '2026-09-03 08:26:20.000 | human_swipe.py:0023 | INFO | '
        'HumanTrail (100,200) -> (300,400) duration=0.200s points=3'
        '                                                        ',
      ),
      line(3, 'trail=100,200;200,250;30'),
      line(4, '0,400'),
    ], '2026-09-03');

    expect(result.events, hasLength(1));
    final swipe = result.events.single;
    expect(swipe.hasTrail, isTrue);
    expect(swipe.trail.map((point) => point.x).toList(), [100, 200, 300]);
    expect(swipe.trail.map((point) => point.y).toList(), [200, 250, 400]);
  });

  test('filters analysis events by task', () {
    final result = parseScriptAnalysis([
      line(1, '[Task] AreaBoss (Enable, 5, now)'),
      line(
        2,
        '2026-09-03 08:25:05.000 | control.py | INFO | '
        '[0.05s] Click ( 100,  200) @ SAFE_RANDOM_CLICK',
      ),
      line(3, '[Task] Chess (Enable)'),
      line(
        4,
        '2026-09-03 08:25:06.000 | control.py | INFO | '
        '[0.05s] Click ( 300,  400) @ SAFE_RANDOM_CLICK',
      ),
    ], '2026-09-03');

    expect(result.tasks, ['AreaBoss', 'Chess']);
    expect(result.filteredByTask('Chess').clickCount, 1);
    expect(result.filteredByTask('Chess').events.single.startX, 300);
    expect(result.filteredByTask('').events, hasLength(2));
  });
}
