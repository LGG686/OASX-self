import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/modules/common/widgets/desktop_controls.dart';
import 'package:oasx/modules/common/widgets/app_update_dialog.dart';
import 'package:oasx/modules/server/index.dart';
import 'package:oasx/modules/home/tool_view.dart';
import 'package:oasx/modules/home/updater_view.dart';
import 'package:oasx/api/update_info_model.dart';
import 'package:oasx/api/github_release_model.dart';
import 'package:oasx/service/app_update/models/app_update_plan.dart';
import 'package:oasx/service/app_update_service.dart';
import 'package:oasx/translation/i18n.dart';
import 'review_capture.dart';

class _Server extends ServerController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final temp = Directory.systemTemp.createTempSync('oasx-settings-view-');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => temp.path,
      );
  setUpAll(() async {
    await loadPreviewFonts();
    await GetStorage('GetStorage', temp.path).initStorage;
  });
  tearDown(() => Get.reset());
  final key = GlobalKey();
  Future<void> render(
    WidgetTester t,
    Widget child,
    Size size, {
    bool dark = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: desktopControls(
          ThemeData(
            fontFamily: reviewDir == null ? null : 'ReviewSans',
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
        ),
        home: RepaintBoundary(
          key: key,
          child: Scaffold(body: child),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets(
    'Deploy workspace reflows with valid and missing paths and preserves YAML edits',
    (t) async {
      final server = Get.put<ServerController>(_Server());
      server.rootPathAuthenticated.value = false;
      await render(t, const DeployWorkspace(), const Size(520, 280));
      expect(find.text('启动部署'), findsOneWidget);
      server.rootPathServer.value = 'C:/Demo/OAS';
      server.deployContent.value =
          'Deploy:\n  Git:\n    Repository: https://example.org/demo\n    Branch: main\n    AutoUpdate: false\n    KeepLocalChanges: true\n  Python:\n    PythonExecutable: python.exe\n  ADB:\n    Port: 5555\n';
      server.rootPathAuthenticated.value = true;
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.text('Python').first);
      await t.pumpAndSettle();
      expect(find.text('PythonExecutable'), findsOneWidget);
      t.view.physicalSize = const Size(1104, 750);
      await t.pumpAndSettle();
      await t.tap(find.text('Git').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'dev');
      await t.pumpAndSettle();
      await t.tap(find.text('Python').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Git').first);
      await t.pumpAndSettle();
      expect(find.text('dev'), findsOneWidget);
      expect(t.takeException(), isNull);
      await capture(t, key, 'deployment');
    },
  );
  testWidgets('Notification form fits a small desktop viewport', (t) async {
    await render(
      t,
      const Center(
        child: DesktopDialog(
          title: '推送测试',
          icon: Icons.notifications_outlined,
          child: NotifyTest(),
        ),
      ),
      const Size(520, 320),
    );
    expect(find.byType(TextFormField), findsNWidgets(3));
    t.view.physicalSize = const Size(750, 560);
    await t.pumpAndSettle();
    await capture(t, key, 'notification');
  });
  testWidgets('Backend updater renders short hashes and commit data', (
    t,
  ) async {
    await render(
      t,
      Center(
        child: DesktopDialog(
          title: '更新器',
          icon: Icons.system_update_alt,
          width: 820,
          child: UpdaterView(
            load: () async => UpdateInfoModel()
              ..isUpdate = true
              ..branch = 'dev'
              ..currentCommit = ['a12', 'OAS', '12-12', '本地提交']
              ..latestCommit = ['b34', 'OAS', '12-13', '远端提交']
              ..commit = [
                ['b34', 'OAS', '12-13', '更新任务配置'],
              ],
          ),
        ),
      ),
      const Size(520, 320),
    );

    expect(find.textContaining('dev'), findsOneWidget);
    t.view.physicalSize = const Size(910, 590);
    await t.pumpAndSettle();
    await capture(t, key, 'backend-update');
  });
  testWidgets('Client update progress and release notes fit in dark mode', (
    t,
  ) async {
    final updater = AppUpdateService();
    await render(
      t,
      Center(
        child: AppUpdateDialog(
          service: updater,
          plan: AppUpdatePlan(
            currentVersion: 'v1.0.1',
            release: GithubReleaseModel(
              version: 'v1.1.0',
              body: '## 更新内容\n优化工作台与设置页面',
            ),
            asset: null,
            canInstallInApp: true,
            installActionKey: '下载更新',
          ),
        ),
      ),
      const Size(520, 320),
      dark: true,
    );
    updater.isInstalling.value = true;
    updater.downloadProgress.value = .4;
    updater.downloadProgressLabel.value = '40%';
    await t.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(790, 520);
    await t.pumpAndSettle();
    await capture(t, key, 'app-update');
  });
}
