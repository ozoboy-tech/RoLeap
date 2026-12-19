import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show ValueKey;

bool fontsReady = false;
Future<void> previewFonts(WidgetTester t) async {
  if (!fontsReady && const String.fromEnvironment('TEST_PREVIEW').isNotEmpty) {
    await t.runAsync(() async {
      for (final name in ['Inter', 'SpaceGrotesk', 'MaterialIcons']) {
        final asset = name == 'MaterialIcons'
            ? 'fonts/MaterialIcons-Regular.otf'
            : 'assets/fonts/$name.ttf';
        await (FontLoader(name)..addFont(rootBundle.load(asset))).load();
      }
    });
    fontsReady = true;
  }
}

Future<void> snap(WidgetTester t, String name) async {
  const dir = String.fromEnvironment('TEST_PREVIEW');
  if (dir.isEmpty) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('preview')),
  );
  await t.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
