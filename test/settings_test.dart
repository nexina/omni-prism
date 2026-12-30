import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omni_prism/core/class/working_file.dart';
import 'package:omni_prism/core/config/app_settings.dart';
import 'package:omni_prism/core/di/injection_container.dart';
import 'package:omni_prism/core/router/app_router.dart';
import 'package:omni_prism/core/widgets/background_builder.dart';
import 'package:omni_prism/features/image_viewer/presentation/widgets/zoomable_image.dart';
import 'package:omni_prism/omni_prism_app.dart';

// 3x2 grey PNG
const _png = [
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  3,
  0,
  0,
  0,
  2,
  8,
  2,
  0,
  0,
  0,
  18,
  22,
  241,
  77,
  0,
  0,
  0,
  14,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  104,
  128,
  1,
  6,
  56,
  11,
  0,
  90,
  20,
  9,
  1,
  178,
  18,
  61,
  135,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
];

void main() {
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await init();
    dir = await Directory.systemTemp.createTemp('omni_prism_settings');
    File(p.join(dir.path, 'a.png')).writeAsBytesSync(_png);
  });

  tearDown(() async {
    await reset();
    await dir.delete(recursive: true);
  });

  testWidgets('settings apply to the viewer, which can rotate and measure',
      (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(const OmniPrismApp());
    AppRouter.navigateToSettings();
    await settle();
    await tester.tap(find.text('Open images in fullscreen'));
    await tester.tap(find.text('Transparent background'));
    await tester.pump();
    final settings = getIt<AppSettings>();
    expect(settings.openFullscreen, isFalse);
    expect(settings.transparentWindow, isFalse);

    final path = p.join(dir.path, 'a.png');
    AppRouter.navigateToImageViewer(
      WorkingFile(path: path, workingPath: path, size: _png.length),
    );
    await settle();

    // Windowed, on solid black
    expect(find.byTooltip('Fullscreen (F)'), findsOneWidget);
    expect(find.byTooltip('Close'), findsNothing);
    final background =
        tester.widget<BackgroundBuilder>(find.byType(BackgroundBuilder).last);
    expect(background.overlayOpacity, 1);

    int turns() =>
        tester.widget<ZoomableImage>(find.byType(ZoomableImage)).quarterTurns;
    await tester.tap(find.byTooltip('Rotate right (R)'));
    await tester.pump();
    expect(turns(), 1);
    await tester.tap(find.byTooltip('Rotate left (Shift+R)'));
    await tester.tap(find.byTooltip('Rotate left (Shift+R)'));
    await tester.pump();
    expect(turns(), 3);

    await tester.tap(find.byTooltip('Information (I)'));
    await settle();
    expect(find.text('Width'), findsOneWidget);
    expect(find.text('Height'), findsOneWidget);
    expect(find.text('3 px'), findsOneWidget);
    expect(find.text('2 px'), findsOneWidget);
  });
}
