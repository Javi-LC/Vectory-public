import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Windows-only host actions. Narrow windows hide the buttons, not the frame.
abstract final class WindowChrome {
  static const _channel = MethodChannel('vectory/window_chrome');

  static bool get available =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  static Future<void> minimize() => _invoke('minimize');
  static Future<void> toggleMaximize() => _invoke('toggleMaximize');
  static Future<bool> close() async {
    if (!available) return false;
    try {
      await _channel.invokeMethod<void>('close');
      return true;
    } on PlatformException catch (error) {
      debugPrint('Window close failed: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Window close unavailable: $error');
    }
    return false;
  }

  static Future<void> drag() => _invoke('drag');

  static void setCloseHandler(Future<void> Function()? handler) {
    if (!available) return;
    _channel.setMethodCallHandler(
      handler == null
          ? null
          : (call) async {
              if (call.method == 'requestClose') {
                await handler();
                return;
              }
              throw MissingPluginException(
                'Unknown window action ${call.method}',
              );
            },
    );
  }

  static Future<void> _invoke(String method) async {
    if (!available) return;
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException catch (error) {
      debugPrint('Window chrome action $method failed: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Window chrome action $method unavailable: $error');
    }
  }
}
