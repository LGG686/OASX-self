import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/args/index.dart';

void main() {
  test(
    'API text overrides stale client translations and carries selection rules',
    () {
      Get.addTranslations({
        'zh_CN': {
          'mode': 'stale client title',
          'old_help': 'stale description',
        },
      });
      Get.locale = const Locale('zh', 'CN');
      addTearDown(Get.reset);
      final model = ArgumentModel.fromJson({
        'name': 'mode',
        'type': 'multi_enum',
        'value': ['A'],
        'description': 'old_help',
        'ui_text': {
          'zh_CN': {
            'title': 'Backend title',
            'description': 'Backend description',
            'options': {'A': 'Backend option'},
          },
        },
        'ui_exclusive_groups': [
          ['A', 'B'],
        ],
      });
      expect(model.label, 'Backend title');
      expect(model.descriptionText, 'Backend description');
      expect(model.optionLabel('A'), 'Backend option');
      expect(model.exclusiveGroups, [
        ['A', 'B'],
      ]);
    },
  );
  testWidgets(
    'preset instructions appear on hover even with legacy placement flags',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = Get.put(ArgsController());
      addTearDown(Get.reset);
      controller.groupsName.value = ['presets'];
      controller.groupsData.value = {
        'presets': GroupsModel(
          groupName: 'presets',
          members: [
            ArgumentModel.fromJson({
              'name': 'first_preset',
              'type': 'string',
              'value': '1,2',
            }),
            ArgumentModel.fromJson({
              'name': 'last_preset',
              'type': 'string',
              'value': '3,4',
              'description': 'Preset format',
              'ui_description_below': true,
            }),
            ArgumentModel.fromJson({
              'name': 'enabled',
              'type': 'boolean',
              'value': false,
            }),
            ArgumentModel.fromJson({
              'name': 'mark_type',
              'type': 'enum',
              'enumEnum': ['a', 'b'],
              'value': 'a',
            }),
          ],
        ),
      };
      await tester.pumpWidget(
        const GetMaterialApp(
          home: Scaffold(
            body: Args(scriptName: 'TEST', taskName: 'PresetTask'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final inputs = find.byType(TextFormField);
      final instructions = find.text('Preset format');
      expect(inputs, findsNWidgets(2));
      final labels = find.byType(SelectableText);
      final controls = [
        inputs.first,
        inputs.last,
        find.byType(Checkbox),
        find.byType(DropdownButtonFormField<String>),
      ];
      for (var i = 0; i < controls.length; i++) {
        expect(
          tester.getCenter(labels.at(i)).dy,
          closeTo(tester.getCenter(controls[i]).dy, 0.5),
        );
      }
      expect(instructions, findsNothing);
      expect(find.byTooltip('Preset format'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(inputs.last));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(instructions, findsOneWidget);
      await mouse.removePointer();
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'hidden backend layout control preserves layout and server can disable it',
    (tester) async {
      final controller = Get.put(ArgsController());
      addTearDown(Get.reset);
      final rows = <String, List<Map<String, dynamic>>>{
        'display': [
          {
            'name': 'enabled',
            'ui_hidden': true,
            'type': 'boolean',
            'value': true,
            'ui_layout': {
              'version': 1,
              'sections': [
                {
                  'id': 'combined',
                  'title': 'API combined section',
                  'variants': [
                    {
                      'id': 'first',
                      'label': 'First option',
                      'groups': [
                        {'name': 'first_group'},
                      ],
                    },
                    {
                      'id': 'second',
                      'label': 'Second option',
                      'groups': [
                        {'name': 'second_group'},
                      ],
                    },
                  ],
                },
              ],
            },
          },
        ],
        'first_group': [
          {'name': 'first_value', 'type': 'string', 'value': 'first'},
        ],
        'second_group': [
          {'name': 'second_value', 'type': 'string', 'value': 'second'},
        ],
        'future_group': [
          {'name': 'future_value', 'type': 'string', 'value': 'future'},
        ],
      };
      controller.groupsData.value = rows.map(
        (name, fields) => MapEntry(
          name,
          GroupsModel(
            groupName: name,
            members: fields.map(ArgumentModel.fromJson).toList(),
          ),
        ),
      );
      controller.groupsName.value = rows.keys.toList();
      controller.isDraftMode.value = true;
      await tester.pumpWidget(
        const GetMaterialApp(
          home: Scaffold(
            body: Args(
              scriptName: 'TEST',
              taskName: 'ArbitraryTask',
              groupDraggable: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('API combined section'), findsOneWidget);
      expect(find.text('first_value'), findsOneWidget);
      expect(find.text('second_value'), findsNothing);
      expect(find.text('future_group'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('api-combined-category')));
      await tester.pumpAndSettle();
      final option = find.text('Second option').last;
      final align = tester.widget<Align>(
        find.ancestor(of: option, matching: find.byType(Align)).first,
      );
      expect(align.alignment, Alignment.centerRight);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(find.text('second_value'), findsOneWidget);
      expect(find.text('first_value'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('display'), findsNothing);
      controller.findArgument('display', 'enabled')!.value = false;
      controller.groupsData.refresh();
      await tester.pumpAndSettle();
      expect(find.text('API combined section'), findsNothing);
      expect(find.text('first_group'), findsOneWidget);
      expect(find.text('second_group'), findsOneWidget);
      expect(controller.findArgument('display', 'enabled')!.value, false);
      expect(
        controller.findArgument('first_group', 'first_value')!.value,
        'first',
      );
      expect(
        controller.findArgument('second_group', 'second_value')!.value,
        'second',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
