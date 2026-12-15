import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

final reviewDir = Platform.environment['OASX_REVIEW_DIR'];
Future<void> loadPreviewFonts() async {
  if (reviewDir == null) return;
  for (final pair in [
    ('Consolas', r'C:\Windows\Fonts\consola.ttf'),
    ('ReviewSans', r'C:\Windows\Fonts\msyh.ttc'),
    ('MaterialIcons', 'build/flutter_assets/fonts/MaterialIcons-Regular.otf'),
  ]) {
    final font = FontLoader(pair.$1)
      ..addFont(
        File(
          pair.$2,
        ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
    await font.load();
  }
}

Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
  if (reviewDir == null) return;
  await t.pump(const Duration(milliseconds: 200));
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final buffer = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$reviewDir/$name.png',
    ).writeAsBytes(buffer!.buffer.asUint8List());
    image.dispose();
  });
}
