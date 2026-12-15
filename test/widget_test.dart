import 'dart:io';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/common/models/window_state.dart';
import 'package:oasx/service/window_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final temp = Directory.systemTemp.createTempSync('oasx-window-');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => temp.path,
      );
  setUpAll(() async {
    await GetStorage('GetStorage', temp.path).initStorage;
  });
  tearDownAll(() async {
    await GetStorage().erase();
    try {
      temp.deleteSync(recursive: true);
    } on PathAccessException {
      /* Windows keeps the storage handle until the test isolate exits. */
    }
  });
  test(
    'Windows restores a usable window even with an old small saved size',
    () {
      final service = WindowService();
      final options = service.buildWindowOptions(
        WindowStateModel(x: 0, y: 0, width: 260, height: 200),
      );
      expect(options.minimumSize, const Size(520, 320));
      expect(options.size, const Size(520, 320));
      expect(service.buildWindowOptions(null).size, const Size(1200, 800));
    },
    skip: !Platform.isWindows,
  );
}
