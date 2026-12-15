import 'dart:convert';
import 'dart:ui' as ui;
import 'package:oasx/modules/home/widgets/windows_tool_pane.dart';
import 'package:oasx/service/illustration_service.dart';
import 'package:oasx/service/app_exit_service.dart';
import 'package:oasx/service/dock_preferences.dart';
import 'package:oasx/modules/common/widgets/desktop_controls.dart';
import 'review_capture.dart';
import 'package:oasx/modules/log/script_log_browser_controller.dart';
import 'package:oasx/modules/log/log_browser_models.dart';
import 'package:oasx/modules/common/models/config_drag_payload.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_nb_net/flutter_net.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/api/api_interceptor.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/controllers/statistics_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/taskitem_model.dart';
import 'package:oasx/modules/home/widgets/config_workbench.dart';
import 'package:oasx/modules/home/widgets/desktop_workbench.dart';
import 'package:oasx/modules/home/widgets/task_parameter_panel.dart';
import 'package:oasx/modules/home/widgets/task_status_panel.dart';
import 'package:oasx/modules/home/widgets/task_status_row.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/service/websocket_service.dart';
import 'package:oasx/translation/i18n.dart';

class _Storage implements HomeDashboardStorage {
  final data = <String, dynamic>{};
  @override
  dynamic read(String key) => data[key];
  @override
  void write(String key, dynamic value) {
    data[key] = value;
  }
}

class _Scripts extends ScriptService {
  @override
  // Fixture initialization deliberately omits production network subscriptions.
  // ignore: must_call_super
  Future<void> onInit() async {}
  @override
  Future<void> onClose() async {}
}

class _Stats extends HomeStatisticsController {
  @override
  // Fixture initialization deliberately omits production SSE subscriptions.
  // ignore: must_call_super
  void onInit() {}
  @override
  void onClose() {}
}

class _Adapter implements HttpClientAdapter {
  static final copies = <Map<String, dynamic>>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path == '/config/task/copy') {
      expect(options.method, 'PUT');
      copies.add(Map.of(options.queryParameters));
      // Capture the request without applying a real change or refreshing a live backend.
      return ResponseBody.fromString(
        'false',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final data = options.uri.path == '/script_menu'
        ? {
            'SoulZones': [
              'Orochi',
              'Sougenbi',
              'FallenSun',
              'EternitySea',
              'SixRealms',
              'OtherWorldTwilight',
            ],
            'DailyTask': ['Chess', 'Duel'],
          }
        : options.uri.path.endsWith('/args')
        ? {
            'scheduler': [
              {'name': 'priority', 'value': 2, 'type': 'int'},
              {
                'name': 'success_interval',
                'value': '0 06:00:00',
                'type': 'str',
              },
            ],
          }
        : options.uri.path.startsWith('/stats/')
        ? {
            'script_name': 'CDB',
            'total_runtime_seconds': 7200,
            'total_task_run_count': 37,
            'total_battle_count': 104,
            'tasks': {},
          }
        : options.uri.path.startsWith('/logs/')
        ? {'lines': <Object>[]}
        : <String, dynamic>{};
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Quiet extends ApiInterceptor {
  @override
  void showNetErrCodeSnackBar(String msg, int code) {}
  @override
  void showErrSnackBar(String title, int code, String msg) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final temp = Directory.systemTemp.createTempSync('oasx-desktop-layout-');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => 'wifi',
      );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => temp.path,
      );
  setUpAll(() async {
    await loadPreviewFonts();
    await GetStorage('GetStorage', temp.path).initStorage;
    await GetStorage().write('temporaryDirectory', temp.path);
    ApiClient().setAddress('http://desktop-layout.invalid');
    NetOptions.instance.dio.httpClientAdapter = _Adapter();
    NetOptions.instance.dio.interceptors.removeWhere(
      (entry) => entry is ApiInterceptor,
    );
    NetOptions.instance.dio.interceptors.removeWhere(
      (i) => i.runtimeType.toString() == 'DioCacheInterceptor',
    );
    NetOptions.instance.dio.interceptors.add(_Quiet());
    expect((await ApiClient().getScriptMenu()).keys, contains('SoulZones'));
  });
  tearDown(() => Get.reset());

  HomeDashboardController setup() {
    Get.put(WebSocketService());
    final scripts = Get.put<ScriptService>(_Scripts());
    final now = DateTime.now();
    for (var i = 0; i < 25; i++) {
      final name = i == 0 ? 'CDB' : 'CDB-$i';
      final model = ScriptModel(name)..state.value = ScriptState.inactive;
      model.waitingTaskList.value = [
        for (var j = 0; j < 10; j++)
          TaskItemModel(
            name,
            [
              'Orochi',
              'Sougenbi',
              'FallenSun',
              'EternitySea',
              'Chess',
              'Duel',
              'RealmRaid',
              'RyouToppa',
              'Hunt',
              'TalismanPass',
            ][j],
            DateTime(
              now.year,
              now.month,
              now.day + j % 4,
              9,
              j,
            ).toIso8601String().replaceFirst('T', ' ').substring(0, 19),
          ),
      ];
      scripts.scriptModelMap[name] = model;
      scripts.scriptOrderList.add(name);
    }
    final controller = Get.put(HomeDashboardController(storage: _Storage()));
    controller.activeScriptName.value = 'CDB';
    controller.activeWorkbenchSidebarTab.value = HomeWorkbenchTab.stats;
    Get.put(ArgsController());
    Get.put<HomeStatisticsController>(_Stats());
    return controller;
  }

  test(
    'decorative alpha halves while foreground and theme remain unchanged',
    () {
      final original = ThemeData(colorSchemeSeed: const Color(0xff6750a4));
      final faded = desktopWorkbenchTheme(original);
      expect(
        faded.colorScheme.surfaceContainerHigh.a,
        closeTo(original.colorScheme.surfaceContainerHigh.a * .5, .001),
      );
      expect(faded.colorScheme.onSurface, original.colorScheme.onSurface);
      expect(faded.colorScheme.primary, original.colorScheme.primary);
      expect(original.colorScheme.surfaceContainerHigh.a, 1);
    },
  );

  test(
    'Windows restores confirmation for legacy profiles and remembers explicit choices',
    () async {
      final store = GetStorage();
      await store.write('skipExitConfirmDialog', true);
      final exit = AppExitService()..onInit();
      expect(exit.skipExitConfirmDialog.value, isFalse);
      exit.updateSkipExitConfirmDialog(true);
      final next = AppExitService()..onInit();
      expect(next.skipExitConfirmDialog.value, isTrue);
      next.updateSkipExitConfirmDialog(false);
      expect((AppExitService()..onInit()).skipExitConfirmDialog.value, isFalse);
      await store.remove('skipExitConfirmDialog');
      await store.remove('confirmWorkbenchExit');
    },
    skip: !Platform.isWindows,
  );
  test(
    'dock memory requires opt-in and clears all positions on disable',
    () async {
      final prefs = DockPreferences(GetStorage());
      await prefs.toggle(false);
      prefs.save(245, 150, 120);
      expect(prefs.read('width'), isNull);
      await prefs.toggle(true);
      prefs.save(245, 150, 120);
      final reopened = DockPreferences(GetStorage());
      expect(reopened.read('width'), 245);
      expect(reopened.read('instances'), 150);
      expect(reopened.read('logs'), 120);
      await reopened.toggle(false);
      expect(prefs.enabled, isFalse);
      for (final name in ['width', 'instances', 'logs']) {
        expect(prefs.read(name), isNull);
      }
    },
  );
  Future<void> previewLogs() async {
    final log = Get.find<ScriptLogBrowserController>(tag: 'CDB');
    await log.stopStream();
    log.infoError.value = '';
    log.lines.assignAll([
      for (final (i, text) in [
        'Read configuration: CDB',
        'Page switch: page_town -> page_main',
        'Next task: 八岐大蛇 09:00:00',
        'Scheduler ready',
      ].indexed)
        ScriptLogLine(
          fileName: 'fixture',
          lineNo: i + 1,
          offset: i * 64,
          byteLength: 64,
          text: '12-13 08:59:5$i.000  | INFO | $text',
          lineTruncated: false,
        ),
    ]);
  }

  testWidgets(
    'tool tabs reuse their surface, resize and close independently',
    (tester) async {
      final controller = setup();
      Get.put(IllustrationService());
      final boundary = GlobalKey();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1920, 1080);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final target = Platform.environment['OASX_TOOL_REVIEW'];
      final pages = <String, ui.Image>{};
      if (target != null) {
        await tester.runAsync(() async {
          for (final tool in WorkbenchTool.values) {
            for (final size in ['wide', 'medium']) {
              final name = '${tool.name}-$size';
              pages[name] = await decodeImageFromList(
                await File('$target/$name.png').readAsBytes(),
              );
            }
          }
        });
      }
      WindowsToolPane.preview = (tool) => LayoutBuilder(
        builder: (_, box) {
          final size = box.maxWidth > 1000 ? 'wide' : 'medium';
          final image = pages['${tool.name}-$size'];
          return image == null
              ? Text('page-${tool.name}')
              : RawImage(image: image, fit: BoxFit.contain);
        },
      );
      addTearDown(() {
        WindowsToolPane.preview = null;
        for (final image in pages.values) {
          image.dispose();
        }
      });
      await tester.pumpWidget(
        GetMaterialApp(
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          theme: desktopControls(
            ThemeData(fontFamily: reviewDir == null ? null : 'ReviewSans'),
          ),
          home: Scaffold(
            body: RepaintBoundary(
              key: boundary,
              child: ConfigWorkbench(
                controller: controller,
                scriptService: Get.find<ScriptService>(),
                loadingAddScript: false,
                refreshingScripts: false,
                onAddScriptTap: () {},
                onRefreshScriptsTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (final tool in WorkbenchTool.values) {
        expect(
          tester.getCenter(find.byTooltip(tool.label)).dy,
          lessThan(tester.getCenter(find.byTooltip('壁画')).dy),
        );
        await tester.tap(find.byTooltip(tool.label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(WindowsToolPane), findsOneWidget);
        expect(find.byKey(ValueKey('tab-frame-${tool.id}')), findsOneWidget);
      }
      for (final size in [
        const Size(1920, 1080),
        const Size(1104, 790),
        const Size(520, 320),
      ]) {
        tester.view.physicalSize = size;
        await tester.pump();
        for (final tool in WorkbenchTool.values) {
          await tester.ensureVisible(find.byTooltip(tool.label));
          await tester.tap(find.byTooltip(tool.label));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            find.byType(WindowsToolPane, skipOffstage: false),
            findsNWidgets(2),
          );
          if (size.width > 520) {
            if (target != null) await previewLogs();
            expect(
              tester.getSize(find.byType(WindowsToolPane)),
              Size(size.width - 392, size.height - 248),
            );
            if (target != null) {
              await capture(
                tester,
                boundary,
                'dock-${tool.name}-${size.width.toInt()}',
              );
            }
          }
          expect(tester.takeException(), isNull);
        }
      }
      tester.view.physicalSize = const Size(1920, 1080);
      await tester.pump();
      await tester.tap(find.byTooltip('关闭 棋局阵容'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(WindowsToolPane, skipOffstage: false), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
    skip: !Platform.isWindows,
  );

  testWidgets(
    'content-sized headers, centered distribution and horizontal overflow at 1600 and 1200',
    (tester) async {
      final controller = setup();
      final boundary = GlobalKey();
      tester.view.resetPhysicalSize();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1600, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        GetMaterialApp(
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          theme: desktopControls(
            ThemeData(fontFamily: reviewDir == null ? null : 'ReviewSans'),
          ),
          home: Scaffold(
            body: RepaintBoundary(
              key: boundary,
              child: Padding(
                padding: EdgeInsets.zero,
                child: ConfigWorkbench(
                  controller: controller,
                  scriptService: Get.find<ScriptService>(),
                  loadingAddScript: false,
                  refreshingScripts: false,
                  onAddScriptTap: () {},
                  onRefreshScriptsTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      if (Platform.isWindows) {
        final linker = find.byKey(const ValueKey('instance-link-toggle'));
        expect(
          tester.getCenter(linker).dx,
          lessThan(tester.getCenter(find.byTooltip('新增脚本')).dx),
        );
        expect(find.byTooltip(I18n.turnOnTheLinker.tr), findsOneWidget);
        await tester.tap(linker);
        await tester.pump();
        expect(controller.isLinkModeEnabled.value, isTrue);
        expect(find.byTooltip(I18n.closeTheLinker.tr), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('instance-CDB')),
            matching: find.byType(Checkbox),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('管理脚本'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        final managedLinker = find.descendant(
          of: find.byType(Dialog),
          matching: find.byTooltip(I18n.closeTheLinker.tr),
        );
        expect(managedLinker, findsOneWidget);
        await tester.tap(managedLinker);
        await tester.pump();
        expect(tester.widget<IconButton>(linker).isSelected, isFalse);
        Navigator.of(tester.element(find.byType(Dialog))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(linker);
        await tester.pump();
        await tester.tap(find.byTooltip('脚本联动'));
        await tester.pump();
        expect(tester.widget<IconButton>(linker).isSelected, isFalse);
        for (final size in const [
          Size(1920, 1080),
          Size(1440, 900),
          Size(1184, 790),
          Size(800, 500),
          Size(520, 994),
          Size(1581, 320),
          Size(520, 320),
          Size(1440, 900),
        ]) {
          tester.view.physicalSize = size;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: size.toString());
          expect(find.text('任务总览'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('desktop-task-catalog')),
            findsOneWidget,
          );
        }
        tester.view.physicalSize = const Size(1104, 790);
        await tester.pump();
        expect(find.text('任务详情'), findsOneWidget);
        expect(find.text('任务日期分布'), findsOneWidget);
        expect(find.byKey(const ValueKey('instance-task-CDB')), findsOneWidget);
        expect(find.text('运行日志'), findsOneWidget);
        if (reviewDir != null) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 650)),
          );
          await tester.pump(const Duration(milliseconds: 300));
          for (var i = 0; i < 6; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 90)),
            );
            await tester.pump(const Duration(milliseconds: 90));
          }
          await previewLogs();
          final folder = find.byIcon(Icons.folder_open_outlined);
          if (folder.evaluate().isNotEmpty) {
            await tester.tap(folder.first);
            await tester.pump();
          }
        }
        await capture(tester, boundary, 'overview');
        final selectedModel = Get.find<ScriptService>().scriptModelMap['CDB']!;
        final preview = find.byKey(const ValueKey('instance-task-CDB'));
        expect(
          find.descendant(
            of: preview,
            matching: find.textContaining('09:00:00'),
          ),
          findsOneWidget,
        );
        selectedModel.runningTask.value = TaskItemModel('CDB', 'Chess', '');
        await tester.pump();
        expect(
          find.descendant(of: preview, matching: find.text('百鬼棋局')),
          findsOneWidget,
        );
        selectedModel.runningTask.value = TaskItemModel('CDB', '', '');
        await tester.pump();
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        final thirdDay = DateTime.now().add(const Duration(days: 2));
        expect(
          tester
              .getSize(find.byKey(ValueKey('day-bar-${tomorrow.day}')))
              .height,
          greaterThan(
            tester
                .getSize(find.byKey(ValueKey('day-bar-${thirdDay.day}')))
                .height,
          ),
        );
        if (reviewDir != null) {
          tester.view.physicalSize = const Size(1920, 1080);
          await tester.pump();
          await capture(tester, boundary, 'wide');
        }
        tester.view.physicalSize = const Size(520, 320);
        await tester.pump();
        Future<void> track(String id, Offset change) async {
          final grip = find.byKey(ValueKey(id));
          final start = tester.getCenter(grip);
          final drag = await tester.startGesture(start);
          await drag.moveTo(start + change * .25);
          await drag.moveTo(start + change);
          await tester.pump();
          expect(
            (tester.getCenter(grip) - (start + change)).distance,
            lessThan(1),
            reason: id,
          );
          await drag.moveTo(start + change * 8);
          await tester.pump();
          await drag.moveTo(start);
          await tester.pump();
          expect(
            (tester.getCenter(grip) - start).distance,
            lessThan(1),
            reason: '$id should track reversal after clamping',
          );
          await drag.up();
          expect(tester.takeException(), isNull);
        }

        await track('sidebar-grip', const Offset(-62, 0));
        await track('instances-grip', const Offset(0, 68));
        controller.dockCommand!('logs');
        await tester.pump();
        await track('logs-grip', const Offset(0, 62));
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pump();
        await tester.drag(
          find.byKey(const ValueKey('instances-grip')),
          const Offset(0, 138),
        );
        await tester.pump();
        expect(controller.canUseDesktopDragCopy, isTrue);
        final schedule = find.byKey(const ValueKey('desktop-task-schedule'));
        final source = find
            .descendant(
              of: schedule,
              matching: find.byType(LongPressDraggable<ConfigDragPayload>),
            )
            .first;
        final finger = await tester.startGesture(tester.getCenter(source));
        await tester.pump(const Duration(milliseconds: 400));
        expect(controller.activeDragPayload.value?.taskName, 'Orochi');
        await finger.cancel();
        await tester.pump();
        expect(controller.activeDragPayload.value, isNull);
        expect(_Adapter.copies, isEmpty);
        Future<void> drop(Offset target) async {
          final gesture = await tester.startGesture(tester.getCenter(source));
          await tester.pump(const Duration(milliseconds: 400));
          await gesture.moveTo(target);
          await tester.pump();
          expect(_Adapter.copies, isEmpty);
          await gesture.up();
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 90)),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(controller.activeDragPayload.value, isNull);
        }

        await drop(const Offset(8, 480));
        expect(_Adapter.copies, isEmpty);
        await drop(
          tester.getCenter(find.byKey(const ValueKey('instance-CDB'))),
        );
        expect(_Adapter.copies, isEmpty);
        await drop(
          tester.getCenter(find.byKey(const ValueKey('instance-CDB-1'))),
        );
        expect(_Adapter.copies, [
          {
            'task_name': 'Orochi',
            'source_config_name': 'CDB',
            'dest_config_name': 'CDB-1',
          },
        ]);
        await tester.tap(
          find
              .descendant(
                of: schedule,
                matching: find.byIcon(Icons.tune_rounded),
              )
              .first,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(TaskParameterPanel), findsOneWidget);
        ArgsController activeEditor() => tester
            .widget<TaskParameterPanel>(find.byType(TaskParameterPanel))
            .editor!;
        final firstEditor = activeEditor();
        final frame = find.byKey(const ValueKey('tab-frame-Orochi'));
        for (final tab in ['@home', '@stats', '@analysis']) {
          expect(
            tester.getBottomLeft(find.byKey(ValueKey('tab-frame-$tab'))).dy,
            tester.getBottomLeft(frame).dy,
          );
        }
        await tester.tap(find.text('任务总览'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(schedule, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('tab-frame-@home'))).dx,
          tester.getTopLeft(schedule).dx,
        );
        if (reviewDir != null) {
          for (var i = 0; i < 8; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 90)),
            );
            await tester.pump(const Duration(milliseconds: 90));
          }
          await previewLogs();
          await capture(tester, boundary, 'tabs');
        }
        await tester.tap(
          find
              .descendant(
                of: schedule,
                matching: find.byIcon(Icons.tune_rounded),
              )
              .at(1),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));
        final otherEditor = activeEditor();
        expect(identical(otherEditor, firstEditor), isFalse);
        final second = find.byKey(const ValueKey('tab-frame-Sougenbi'));
        expect(
          tester.getCenter(second).dx,
          greaterThan(tester.getCenter(frame).dx),
        );
        final dragTab = await tester.startGesture(tester.getCenter(second));
        await tester.pump(const Duration(milliseconds: 80));
        await dragTab.moveBy(const Offset(-25, 0));
        await tester.pump(const Duration(milliseconds: 100));
        await dragTab.moveBy(const Offset(-148, 0));
        await tester.pump(const Duration(milliseconds: 350));
        await dragTab.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(
          tester.getCenter(second).dx,
          lessThan(tester.getCenter(frame).dx),
        );
        expect(
          tester.getCenter(second).dx,
          greaterThan(
            tester
                .getCenter(find.byKey(const ValueKey('tab-frame-@analysis')))
                .dx,
          ),
        );
        await tester.tap(find.text('任务总览'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await firstEditor.loadGroups(
          config: 'CDB',
          task: 'Orochi',
          stagingMode: true,
          initialGroups: {
            'scheduler': [
              {
                'name': 'priority',
                'title': 'priority',
                'type': 'integer',
                'value': 2,
              },
            ],
          },
        );
        firstEditor.stageArgumentChange('scheduler', 'priority', 7, 'integer');
        expect(firstEditor.hasDraftChanges, isTrue);
        await tester.tap(frame);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(activeEditor(), same(firstEditor));
        expect(activeEditor().findArgument('scheduler', 'priority')?.value, 7);
        await tester.tap(find.text('任务总览'));
        await tester.pump();
        expect(find.byType(AlertDialog), findsNothing);
        final closeFirst = find.descendant(
          of: frame,
          matching: find.byIcon(Icons.close),
        );
        for (final accept in [false, true]) {
          await tester.tap(closeFirst);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          final dialog = find.byType(AlertDialog);
          expect(dialog, findsOneWidget);
          await tester.tap(
            find.descendant(
              of: dialog,
              matching: accept
                  ? find.byType(FilledButton)
                  : find.byType(TextButton),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          if (!accept) expect(firstEditor.hasDraftChanges, isTrue);
        }
        expect(otherEditor.hasDraftChanges, isFalse);
        expect(frame, findsNothing);
        expect(find.text('任务总览'), findsOneWidget);
      } else {
        final strip = find.byKey(const ValueKey('desktop-script-strip'));
        final stripTask = find.byKey(const ValueKey('script-strip-task-CDB'));
        expect(
          find.descendant(
            of: stripTask,
            matching: find.textContaining('09:00:00'),
          ),
          findsOneWidget,
        );
        final script = Get.find<ScriptService>().scriptModelMap['CDB']!;
        script.runningTask.value = TaskItemModel('CDB', 'Chess', '');
        await tester.pump();
        expect(
          find.descendant(of: stripTask, matching: find.text('百鬼棋局')),
          findsOneWidget,
        );
        script.runningTask.value = TaskItemModel('CDB', '', '');
        await tester.pump();
        expect(
          find.descendant(
            of: stripTask,
            matching: find.textContaining('09:00:00'),
          ),
          findsOneWidget,
        );
        expect(tester.getSize(strip).height, lessThanOrEqualTo(66));
        final scrollbarTheme = tester
            .widget<ScrollbarTheme>(
              find
                  .ancestor(of: strip, matching: find.byType(ScrollbarTheme))
                  .first,
            )
            .data;
        expect(scrollbarTheme.thumbColor!.resolve({})!.a, closeTo(.10, .005));
        expect(
          scrollbarTheme.thumbColor!.resolve({WidgetState.dragged})!.a,
          greaterThan(.5),
        );
        expect(
          (tester.widget<ListView>(strip).padding! as EdgeInsets).bottom,
          16,
        );
        controller.toggleLinkMode();
        await tester.pump();
        final linkCheckbox = find
            .descendant(of: strip, matching: find.byType(Checkbox))
            .first;
        expect(tester.widget<Checkbox>(linkCheckbox).value, isFalse);
        await tester.tap(linkCheckbox);
        await tester.pump();
        expect(controller.isScriptLinked('CDB'), isTrue);
        expect(tester.widget<Checkbox>(linkCheckbox).value, isTrue);
        await tester.tap(linkCheckbox);
        await tester.pump();
        expect(controller.isScriptLinked('CDB'), isFalse);
        expect(tester.widget<Checkbox>(linkCheckbox).value, isFalse);
        controller.toggleLinkMode();
        await tester.pump();
        final scroll = tester.widget<ListView>(strip).controller!;
        final before = scroll.offset;
        await tester.tap(find.byTooltip('向右滚动'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(scroll.offset, greaterThan(before));
        final distribution = find.byType(TaskDateDistribution);
        final panel = tester.getRect(distribution);
        controller.activeWorkbenchSidebarTab.value = HomeWorkbenchTab.logs;
        await tester.pump(const Duration(milliseconds: 400));
        final logControls = tester.getRect(
          find.byKey(const ValueKey('desktop-log-controls')),
        );
        expect(logControls.height, lessThan(140));
        final dateCard = tester.getRect(
          find.ancestor(of: distribution, matching: find.byType(Card)).first,
        );
        expect(logControls.bottom, lessThan(dateCard.bottom));
        controller.activeWorkbenchSidebarTab.value = HomeWorkbenchTab.stats;
        await tester.pump(const Duration(milliseconds: 400));
        final bodyCenter = tester.getCenter(
          find.byKey(const ValueKey('task-date-distribution-center')),
        );
        expect(bodyCenter.dy, greaterThan(panel.top + 40));
        expect(bodyCenter.dy, lessThan(panel.bottom - 35));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(1200, 800);
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(strip, findsOneWidget);
        await tester.drag(
          find.byKey(const ValueKey('home-workbench-right-divider')),
          const Offset(-600, 0),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('compact-left-logs')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('home-workbench-expand-right-sidebar')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(
          find.byKey(const ValueKey('home-workbench-expand-right-sidebar')),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('compact-left-logs')), findsNothing);
        tester.view.physicalSize = const Size(1000, 800);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('compact-left-logs')), findsOneWidget);
        expect(find.text('执行列表'), findsNothing);
        expect(find.text('任务'), findsWidgets);
        expect(find.text('任务总览'), findsNothing);
        expect(find.text('总览'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Navigation must update without another window layout pass.
        for (var cycle = 0; cycle < 2; cycle++) {
          controller.activeTaskName.value = 'Chess';
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byType(TaskParameterPanel), findsOneWidget);
          expect(
            find.byKey(const ValueKey('desktop-task-schedule')),
            findsNothing,
          );
          final back = find.descendant(
            of: find.byType(TaskParameterPanel),
            matching: find.byIcon(Icons.arrow_back_rounded),
          );
          await tester.tap(back);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byType(TaskParameterPanel), findsNothing);
          final schedule = find.byKey(const ValueKey('desktop-task-schedule'));
          expect(schedule, findsOneWidget);
          expect(tester.getSize(schedule).width, greaterThan(300));
          expect(tester.takeException(), isNull);
        }
        tester.view.physicalSize = const Size(900, 760);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('compact-left-logs')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
  );

  testWidgets('task actions unlock immediately after stop without resizing', (
    tester,
  ) async {
    final controller = setup();
    final model = Get.find<ScriptService>().scriptModelMap['CDB']!;
    model.runningTask.value = TaskItemModel('CDB', 'Orochi', '');
    var waits = 0;
    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: TaskStatusPanel(
              controller: controller,
              scriptModel: model,
              compact: true,
              canQuickScheduleTask: (name) =>
                  controller.canQuickScheduleTask(model, name),
              onSetNextRun: (_, __) async {},
              onQuickRun: (_) async {},
              onQuickWait: (_) async {
                waits++;
              },
              onEditTask: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final row = find.byKey(const ValueKey('running::Orochi'));
    final wait = find.descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == I18n.homeQuickWait.tr,
      ),
    );
    for (var cycle = 0; cycle < 3; cycle++) {
      model.state.value = ScriptState.running;
      await tester.pump();
      expect(tester.widget<IconButton>(wait).onPressed, isNull);
      expect(tester.widget<TaskStatusRow>(row).swipeEnabled, isFalse);
      model.state.value = ScriptState.inactive;
      await tester.pump();
      expect(tester.widget<IconButton>(wait).onPressed, isNotNull);
      expect(tester.widget<TaskStatusRow>(row).swipeEnabled, isTrue);
      await tester.tap(wait);
      await tester.pump();
    }
    expect(waits, 3);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('date distribution toggles actual next-run filtering', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final model = ScriptModel('test');
    model.waitingTaskList.add(
      TaskItemModel(
        'test',
        'Chess',
        DateTime(today.year, today.month, today.day + 1, 9).toIso8601String(),
      ),
    );
    expect(scheduledDayCounts(model).values.single, 1);
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 190,
            child: StatefulBuilder(
              builder: (context, update) => TaskDateDistribution(
                script: model,
                selectedDate: selected,
                onSelected: (date) => update(() => selected = date),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('今天'));
    await tester.pump();
    expect(selected, today);
    await tester.tap(find.text('今天'));
    await tester.pump();
    expect(selected, isNull);
  });
}
