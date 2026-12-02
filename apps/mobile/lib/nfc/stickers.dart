import 'dart:async';

import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager_ndef/nfc_manager_ndef.dart';

import 'sticker.dart';

enum NfcStatus { ready, off, missing }

enum StickerWrite { written, locked, tooSmall, failed, cancelled }

/// The phone's NFC, as far as stickers go. Swapped for a fake in tests.
abstract interface class Stickers {
  Future<NfcStatus> status();

  /// The card of every sticker tapped: one that opened the app, and any
  /// read while it's open.
  Stream<String> get taps;

  /// Starts reading stickers while the app is open. Safe to call again,
  /// for example when the app comes back to the front.
  Future<void> start();

  /// Writes [card] onto the next sticker held to the phone, over whatever
  /// was on it.
  Future<StickerWrite> write(String card);

  Future<void> cancelWrite();
}

/// A phone the app doesn't read stickers on.
class NoStickers implements Stickers {
  const NoStickers();

  @override
  Future<NfcStatus> status() async => NfcStatus.missing;

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<StickerWrite> write(String card) async => StickerWrite.failed;

  @override
  Future<void> cancelWrite() async {}
}

/// Reader mode while the app is open, so a tap lands here without the
/// system's chooser. A tap with the app closed opens it through the
/// sticker's Android Application Record, and `MainActivity` hands over the
/// link it was opened with.
class AndroidStickers implements Stickers {
  AndroidStickers() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link') _heard(Uri.tryParse('${call.arguments}'));
    });
  }

  static const _channel = MethodChannel('day23/stickers');

  final _taps = StreamController<String>.broadcast();
  var _launchChecked = false;
  ({String card, Completer<StickerWrite> done})? _writing;

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<NfcStatus> status() async =>
      switch (await NfcManager.instance.checkAvailability()) {
        NfcAvailability.enabled => NfcStatus.ready,
        NfcAvailability.disabled => NfcStatus.off,
        NfcAvailability.unsupported => NfcStatus.missing,
      };

  @override
  Future<void> start() async {
    if (!_launchChecked) {
      _launchChecked = true;
      _heard(
        Uri.tryParse(await _channel.invokeMethod<String>('launchLink') ?? ''),
      );
    }
    if (await status() != NfcStatus.ready) return;
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      onDiscovered: _found,
    );
  }

  void _heard(Uri? link) {
    final card = cardFromUri(link);
    if (card != null) _taps.add(card);
  }

  Future<void> _found(NfcTag tag) async {
    final writing = _writing;
    if (writing == null) {
      final card = cardFromMessage(Ndef.from(tag)?.cachedMessage);
      if (card != null) _taps.add(card);
      return;
    }
    _writing = null;
    writing.done.complete(await _writeTo(tag, writing.card));
  }

  Future<StickerWrite> _writeTo(NfcTag tag, String card) async {
    final message = stickerMessage(card);
    try {
      final ndef = Ndef.from(tag);
      if (ndef != null) {
        if (!ndef.isWritable) return StickerWrite.locked;
        if (message.byteLength > ndef.maxSize) return StickerWrite.tooSmall;
        await ndef.write(message: message);
        return StickerWrite.written;
      }
      final blank = NdefFormatableAndroid.from(tag);
      if (blank == null) return StickerWrite.failed;
      await blank.format(message);
      return StickerWrite.written;
    } on Object {
      return StickerWrite.failed;
    }
  }

  @override
  Future<StickerWrite> write(String card) async {
    if (await status() != NfcStatus.ready) return StickerWrite.failed;
    await cancelWrite();
    final done = Completer<StickerWrite>();
    _writing = (card: card, done: done);
    await start();
    return done.future;
  }

  @override
  Future<void> cancelWrite() async {
    final writing = _writing;
    _writing = null;
    if (writing != null && !writing.done.isCompleted) {
      writing.done.complete(StickerWrite.cancelled);
    }
  }
}
