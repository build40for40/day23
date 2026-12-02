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

  /// Whether the family has set the next thing to show on the lock screen
  /// all day, not only when a reminder fires.
  static Future<bool> alwaysOn() async {
    try {
      return await _channel.invokeMethod<bool>('alwaysOn') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> setAlwaysOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('setAlwaysOn', on);
    } on MissingPluginException {
      return;
    }
  }

  Future<void> check() async {
    try {
      value = await _channel.invokeMethod<bool>('isLocked') ?? false;
    } on MissingPluginException {
      value = false;
    }
  }
}
