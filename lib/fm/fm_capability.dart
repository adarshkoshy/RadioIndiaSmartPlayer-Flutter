import 'package:flutter/services.dart';

/// Port of `FmRadioCapability.kt`: Android reports FM feature flags and the
/// installed system FM app as *hints only* — there is no universal public
/// API for controlling FM tuner hardware, and detection alone is not proof
/// that tuning works.
class FmCapability {
  static const _channel = MethodChannel('in.radioindia.smartplayer/fm');

  static Future<FmCapabilityInfo> detect() async {
    try {
      final result = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('detect');
      if (result == null) {
        return const FmCapabilityInfo([], false);
      }
      return FmCapabilityInfo(
        (result['features'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        result['systemApp'] as bool? ?? false,
      );
    } on PlatformException {
      return const FmCapabilityInfo([], false);
    } on MissingPluginException {
      return const FmCapabilityInfo([], false);
    }
  }

  /// Opens the system FM app if it exists (handoff, not tuning).
  static Future<bool> openSystemFmApp() async {
    try {
      return await _channel.invokeMethod<bool>('openSystemFmApp') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

class FmCapabilityInfo {
  const FmCapabilityInfo(this.advertisedFeatures, this.systemFmAppInstalled);

  final List<String> advertisedFeatures;
  final bool systemFmAppInstalled;

  bool get hardwareHintPresent => advertisedFeatures.isNotEmpty;
}
