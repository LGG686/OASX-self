import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/home/models/script_statistics_models.dart';
import 'package:oasx/modules/home/widgets/statistics_detail_section.dart';

void main() {
  testWidgets('run detail distinguishes exits and preserves old payloads', (
    tester,
  ) async {
    ScriptTaskRunRecord run(String? status) => ScriptTaskRunRecord.fromJson({
      'start_time': '2026-12-13 18:22:16.555',
      'end_time': '2026-12-13 18:22:33.507',
      'duration_seconds': 16.952,
      if (status != null) 'status': status,
    });
    expect(run('abnormal').selectionKey, isNot(run('stopped').selectionKey));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ScriptStatisticsDetailSection(
              taskName: 'Test',
              runs: [run('stopped'), run('abnormal'), run(null)],
            ),
          ),
        ),
      ),
    );
    expect(find.text('已停止'), findsOneWidget);
    expect(find.text('异常终止'), findsOneWidget);
    expect(find.text('异常终止 1 次 · 停止 1 次'), findsOneWidget);
  });
}
