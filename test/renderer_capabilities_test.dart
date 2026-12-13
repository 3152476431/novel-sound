import 'package:flutter_test/flutter_test.dart';
import 'package:fqapp/services/renderer_capabilities.dart';
import 'package:fqapp/widgets/classic_shell_dock.dart';
import 'package:fqapp/widgets/shell_dock.dart';
import 'package:fqapp/widgets/wenku/wenku_theme.dart';
import 'package:fqapp/widgets/wenku/src/performance_preferences.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(resetRendererCapabilitiesForTest);

  test(
    'probeRendererCapabilities enables fallback only when GLES 2.0 is absent',
    () async {
      await probeRendererCapabilities(queryHasHardwareGles2: () async => false);
      expect(usesSoftwareGpuRendering, isTrue);

      await probeRendererCapabilities(queryHasHardwareGles2: () async => true);
      expect(usesSoftwareGpuRendering, isFalse);

      await probeRendererCapabilities(queryHasHardwareGles2: () async => null);
      expect(usesSoftwareGpuRendering, isFalse);

      softwareGpuRenderingNotifier.value = false;
      await probeRendererCapabilities(
        queryHasHardwareGles2: () async => throw StateError('unavailable'),
      );
      expect(usesSoftwareGpuRendering, isFalse);
    },
  );

  test(
    'shellDockStaticMaterial uses lightweight material on software GLES',
    () {
      softwareGpuRenderingNotifier.value = false;
      expect(shellDockStaticMaterial(overVideo: false), isFalse);

      softwareGpuRenderingNotifier.value = true;
      expect(shellDockStaticMaterial(overVideo: false), isTrue);
    },
  );

  testWidgets(
    'WenkuScope disables shaders, blur, and motion on software GLES',
    (tester) async {
      softwareGpuRenderingNotifier.value = true;
      late PerformancePreferences captured;
      late bool capturedDisableAnimations;

      await tester.pumpWidget(
        MaterialApp(
          home: WenkuScope(
            child: Builder(
              builder: (context) {
                captured = PerformanceScope.of(context);
                capturedDisableAnimations = MediaQuery.disableAnimationsOf(
                  context,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(captured.enabled, isTrue);
      expect(captured.glass, isFalse);
      expect(captured.blur, isFalse);
      expect(captured.edgeBlur, isFalse);
      expect(captured.motion, isFalse);
      expect(captured.animatedIcons, isFalse);
      expect(captured.shelf3d, isFalse);
      expect(capturedDisableAnimations, isTrue);
    },
  );

  testWidgets(
    'ClassicShellDock drops BackdropFilter and blur shadows on software GLES',
    (tester) async {
      softwareGpuRenderingNotifier.value = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: ClassicShellDock(
              selectedIndex: 0,
              onSelected: (_) {},
              overVideo: false,
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, isNull);
        }
      }
    },
  );
}
