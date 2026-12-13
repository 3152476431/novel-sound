import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether the current Android host lacks hardware OpenGL ES 2.0+ support
/// (`reqGlEsVersion < 0x20000`) and therefore executes Skia OpenGL ES through
/// a CPU software driver (such as SwiftShader).
///
/// On such devices, compiling and software-rasterizing custom glass fragment
/// shaders (`liquid_glass_easy`) and live `BackdropFilter` blurs can stall the
/// raster thread for minutes per frame. When true, the UI degrades to opaque
/// lightweight surfaces without live shaders, backdrop blurs, or continuous
/// animations while preserving the user's chosen theme.
final ValueNotifier<bool> softwareGpuRenderingNotifier = ValueNotifier(false);

bool get usesSoftwareGpuRendering => softwareGpuRenderingNotifier.value;

const MethodChannel _rendererChannel = MethodChannel('fqapp/renderer');
Future<void>? _probeFuture;

/// Resets cached probe state for unit tests.
@visibleForTesting
void resetRendererCapabilitiesForTest() {
  _probeFuture = null;
  softwareGpuRenderingNotifier.value = false;
}

/// Queries Android's hardware GLES 2.0 capability once during startup.
///
/// Subsequent calls without a custom [queryHasHardwareGles2] reuse the in-flight
/// or completed probe future so both prewarm and local-data bootstrap can await
/// it without duplicating platform-channel calls.
///
/// Non-Android platforms, missing handlers (such as widget tests), and errors
/// conservatively leave [softwareGpuRenderingNotifier] as `false`.
Future<void> probeRendererCapabilities({
  Future<bool?> Function()? queryHasHardwareGles2,
}) {
  if (queryHasHardwareGles2 != null) {
    return _runProbe(queryHasHardwareGles2);
  }
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return Future<void>.value();
  }
  return _probeFuture ??= _runProbe(
    () => _rendererChannel.invokeMethod<bool>('hasHardwareGles2'),
  );
}

Future<void> _runProbe(Future<bool?> Function() query) async {
  try {
    final hasHardwareGles2 = await query();
    softwareGpuRenderingNotifier.value = hasHardwareGles2 == false;
  } catch (_) {
    // Missing channel or platform failure: keep default hardware-GPU path.
  }
}
