import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether the phone is locked, as Android's lock screen sees it. A
/// reminder can bring the app over the lock, and then only Done is
/// reachable. Never locked where the app can't show over the lock.
class PhoneLock extends ValueNotifier<bool> {
  PhoneLock() : super(true) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'locked') value = call.arguments as bool;
    });
  }

  static const _channel = MethodChannel('day23/lock');

  Future<void> check() async {
    try {
      value = await _channel.invokeMethod<bool>('isLocked') ?? false;
    } on MissingPluginException {
      value = false;
    }
  }
}
