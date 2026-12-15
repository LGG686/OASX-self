import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/args/index.dart';

void main() {
  for (final (refresh, api) in [(false, false), (true, false), (true, true)]) {
    testWidgets(
      'draft field stays focused across typing with refresh=$refresh and api=$api',
      (tester) async {
        final editor = ArgsController();
        await editor.loadGroups(
          config: 'CDB',
          task: 'Task',
          stagingMode: true,
          initialGroups: {
            if (api)
              'display': [
                {
                  'name': 'enabled',
                  'type': 'boolean',
                  'value': true,
                  'ui_hidden': true,
                  'ui_layout': {
                    'version': 1,
                    'sections': [
                      {
                        'id': 'main',
                        'title': 'Test settings',
                        'groups': [
                          {'name': 'settings'},
                        ],
                      },
                    ],
                  },
                },
              ],
            'settings': [
              {
                'name': 'label',
                'type': 'string',
                'value': '',
                'description': 'name',
              },
              {'name': 'count', 'type': 'integer', 'value': 2},
            ],
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Args(
                scriptName: 'CDB',
                taskName: 'Task',
                argsController: editor,
                stagingMode: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find
            .descendant(
              of: find.byType(TextFormField),
              matching: find.byType(EditableText),
            )
            .first;
        await tester.showKeyboard(field);
        final focus = tester.widget<EditableText>(field).focusNode;
        for (final text in ['w', 'wo', '我', '我a']) {
          final editing = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: text.startsWith('w')
                ? TextRange(start: 0, end: text.length)
                : TextRange.empty,
          );
          tester.testTextInput.updateEditingValue(editing);
          expect(editor.findArgument('settings', 'label')?.value, text);
          await tester.pump(const Duration(milliseconds: 250));
          if (refresh) editor.groupsData.refresh();
          await tester.pumpAndSettle();
          expect(focus.hasFocus, isTrue, reason: text);
          expect(tester.widget<EditableText>(field).controller.value, editing);
        }
        final number = find
            .descendant(
              of: find.byType(TextFormField),
              matching: find.byType(EditableText),
            )
            .last;
        await tester.showKeyboard(number);
        final node = tester.widget<EditableText>(number).focusNode;
        for (final text in ['', '1', '12', '123']) {
          tester.testTextInput.enterText(text);
          if (refresh) editor.groupsData.refresh();
          await tester.pumpAndSettle();
          expect(node.hasFocus, isTrue);
          expect(editor.findArgument('settings', 'count')?.value, text);
        }
      },
    );
  }
}
